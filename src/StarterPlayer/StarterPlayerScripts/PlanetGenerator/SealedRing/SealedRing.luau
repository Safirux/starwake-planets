--!strict
--[[
  SealedRing · Planet Generator
  Etapa 8 - Quadtree y anillo (player)

  A fixed set of sealed (fixed-size) meshes, each with its own part, for the chunks nearest the
  camera at the finest level (Phase 3b). A chunk that gets a slot is written into
  the slot's mesh instead of being built and baked, so no new baked mesh is made and none is
  thrown away. Roblox hangs after a few thousand distinct baked meshes have been shown in parts
  and destroyed (note: doc etapas/08); rewriting sealed meshes does not (6,000
  rewrites with no hang, 0.7 ms each).

  - The slots are made once per session, from one baked template with the same triangles as a
    chunk of CELLS cells with skirts (MeshBuilder.buildTemplate). Roblox's budget for live and
    sealed meshes is shared, so while the slots are made, room for the scheduler's live meshes
    (MeshBudget.MAX_LIVE_MESHES of the same size) is held: the bake pipeline never runs out.
  - A slot's part stays in the ring folder and is never destroyed: releasing it hides it and frees
    the slot. Its Size stays the template's (MeshBuilder.TEMPLATE_SIZE), larger than any chunk.
  - When every slot is taken, chunks are baked as before.
  - Second layers (Phase 4c.3): a slot can also hold a layer of a chunk (its
    transparency per vertex is written too); a slot that held a layer gets opaque colours back
    when it is written with a chunk.
]]

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkGenerator = require(Shared:WaitForChild("ChunkGenerator"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local MeshBudget = require(script.Parent:WaitForChild("MeshBudget"))

type ChunkData = ChunkGenerator.ChunkData
type ColorMode = MeshBuilder.ColorMode
type Definition = PlanetDefinition.Definition
type SealedMap = MeshBuilder.SealedMap

export type Slot = {
  mesh: EditableMesh,
  part: MeshPart,
  map: SealedMap,
  inUse: boolean,
  hasAlpha: boolean, -- its colours carry a layer's transparency (Phase 4c.3)
}

export type Stats = {
  ready: boolean,
  slots: number,
  inUse: number,
  maxInUse: number,
  writes: number,
  failure: string?, -- why the ring could not be made (or has fewer slots than MAX_SLOTS)
}

local SealedRing = {}

SealedRing.CELLS = 32 -- the ring holds chunks of this many cells per side, with skirts
SealedRing.MAX_SLOTS = 32

local slots: { Slot } = {}
local free: { Slot } = {}
local byPart: { [MeshPart]: Slot } = {}
local started = false
local ready = false
local inUse = 0
local maxInUse = 0
local writes = 0
local failure: string? = nil

local function makeRing(getFolder: () -> Instance)
  -- hold room for the scheduler's live meshes while the slots take the rest
  local reserves: { EditableMesh } = {}
  for _ = 1, MeshBudget.MAX_LIVE_MESHES do
    local reserve = MeshBuilder.buildTemplate(SealedRing.CELLS)
    if reserve == nil then
      break
    end
    table.insert(reserves, reserve)
  end
  local function dropReserves()
    for _, reserve in reserves do
      reserve:Destroy()
    end
    table.clear(reserves)
  end
  if #reserves < MeshBudget.MAX_LIVE_MESHES then
    failure = "no room for the scheduler's live meshes"
    dropReserves()
    return
  end

  local template = MeshBuilder.buildTemplate(SealedRing.CELLS)
  if template == nil then
    failure = "no room for the template"
    dropReserves()
    return
  end
  local content, bakeError = MeshBuilder.bake(template)
  template:Destroy()
  if content == nil then
    failure = "template bake failed: " .. tostring(bakeError)
    dropReserves()
    return
  end

  local folder = Instance.new("Folder")
  folder.Name = "SealedRing"
  folder.Parent = getFolder()
  for _ = 1, SealedRing.MAX_SLOTS do
    local ok, sealed = pcall(function(): EditableMesh?
      return AssetService:CreateEditableMeshAsync(content :: Content, { FixedSize = true })
    end)
    if not ok or sealed == nil then
      if not ok then
        failure = "sealed copy failed: " .. tostring(sealed)
      end
      break -- the budget is full: the ring keeps what it has
    end
    local mesh = sealed :: EditableMesh
    local map = MeshBuilder.mapSealed(mesh, SealedRing.CELLS)
    if map == nil then
      mesh:Destroy()
      failure = "the sealed copy does not match the template"
      break
    end
    local part, partError = MeshBuilder.makePart(Content.fromObject(mesh))
    if part == nil then
      mesh:Destroy()
      failure = "part failed: " .. tostring(partError)
      break
    end
    local slotPart = part :: MeshPart
    slotPart.Name = "Slot"
    slotPart.Anchored = true
    slotPart.CanCollide = false
    slotPart.CanQuery = false
    slotPart.CanTouch = false
    slotPart.LocalTransparencyModifier = 1
    slotPart.Parent = folder
    local slot: Slot = { mesh = mesh, part = slotPart, map = map :: SealedMap, inUse = false, hasAlpha = false }
    table.insert(slots, slot)
    table.insert(free, slot)
    byPart[slotPart] = slot
  end
  dropReserves()
  ready = #slots > 0
  if ready and #slots < SealedRing.MAX_SLOTS and failure == nil then
    failure = string.format("only %d of %d slots fit in Roblox's budget", #slots, SealedRing.MAX_SLOTS)
  end
end

-- Makes the slots once (in the background). getFolder gives the local folder they live in.
function SealedRing.start(getFolder: () -> Instance)
  if started then
    return
  end
  started = true
  task.spawn(function()
    local ok, problem = pcall(makeRing, getFolder)
    if not ok then
      failure = tostring(problem)
      warn("[Planets][SealedRing] could not make the ring: " .. tostring(problem))
    end
  end)
end

function SealedRing.isReady(): boolean
  return ready
end

function SealedRing.hasFree(): boolean
  return ready and #free > 0
end

-- Takes a free slot, or nil when there is none.
function SealedRing.acquire(): Slot?
  if not ready then
    return nil
  end
  local slot = table.remove(free)
  if slot == nil then
    return nil
  end
  slot.inUse = true
  inUse += 1
  maxInUse = math.max(maxInUse, inUse)
  return slot
end

-- Writes a chunk (or one of its second layers, overlay) into the slot and returns its part (hidden;
-- the caller places and shows it).
function SealedRing.write(
  slot: Slot,
  definition: Definition,
  data: ChunkData,
  mode: ColorMode,
  skirtDepth: number?,
  overlay: number?
): MeshPart
  MeshBuilder.writeSealed(slot.mesh, slot.map, definition, data, mode, skirtDepth, overlay, slot.hasAlpha)
  slot.hasAlpha = overlay ~= nil
  writes += 1
  return slot.part
end

function SealedRing.owns(part: Instance): boolean
  return byPart[part :: any] ~= nil
end

local function freeSlot(slot: Slot)
  if not slot.inUse then
    return
  end
  slot.inUse = false
  slot.part.LocalTransparencyModifier = 1
  inUse -= 1
  table.insert(free, slot)
end

-- Gives a slot back (after a failed write).
function SealedRing.releaseSlot(slot: Slot)
  freeSlot(slot)
end

-- Gives back the slot of a part that is no longer wanted: hidden, never destroyed.
function SealedRing.release(part: Instance)
  local slot = byPart[part :: any]
  if slot then
    freeSlot(slot)
  end
end

function SealedRing.stats(): Stats
  return {
    ready = ready,
    slots = #slots,
    inUse = inUse,
    maxInUse = maxInUse,
    writes = writes,
    failure = failure,
  }
end

return SealedRing
