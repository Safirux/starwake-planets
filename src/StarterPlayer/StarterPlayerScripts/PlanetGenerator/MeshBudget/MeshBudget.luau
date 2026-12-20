--!strict
--[[
  MeshBudget · Planet Generator
  Etapa 7 - Presupuesto e hilos (player)

  The player's mesh budget manager. Roblox keeps a fixed budget for live and sealed meshes and
  answers nothing (nil) when it is used up (Phase 0: 8 live meshes, about 70,000 sealed
  triangles). Baked meshes have no Roblox cap, so this manager sets one: 1,000,000 triangles of
  baked ground (Miguel, 16 nov: 500,000 in Phase 2, raised in Phase 3 because the quadtree wants
  about 480,000 at 300 studs over the ground). Builders reserve before building and give back
  what they release, so the planet never asks for more than fits.

  Sealed meshes: the sealed ring of Phase 3b (SealedRing) takes most of Roblox's budget for them,
  after holding room for MAX_LIVE_MESHES live meshes; terrain that changes after it is made
  (Phase 15) will use the same ring.
]]

local MeshBudget = {}

MeshBudget.DEFAULT_MAX_BAKED_TRIANGLES = 1000000
-- Roblox allows 8 live meshes; the planet uses at most this many, the rest stay free for others.
MeshBudget.MAX_LIVE_MESHES = 2

export type Stats = {
  bakedTriangles: number,
  bakedChunks: number,
  maxBakedTriangles: number,
  liveMeshes: number,
  maxLiveMeshes: number,
  robloxRefusals: number, -- times Roblox answered nil when creating a mesh
}

local bakedTriangles = 0
local bakedChunks = 0
local maxBakedTriangles = MeshBudget.DEFAULT_MAX_BAKED_TRIANGLES
local liveMeshes = 0
local robloxRefusals = 0

-- share: the part of the budget this chunk may fill up to (1 = all of it). Phase 3 splits use less,
-- so the end of the budget stays free for chunks that close a hole or give room back.
function MeshBudget.canReserveBaked(triangles: number, share: number?, seaTransition: boolean?): boolean
  -- Keep 5% inside the existing total for visible water and LOD joins. Without it,
  -- ground replacements can consume the room their water needs before old parts retire.
  local limit = math.min(maxBakedTriangles * (share or 1), maxBakedTriangles * (if seaTransition then 1 else 0.95))
  return bakedTriangles + triangles <= limit
end

-- Reserves room for one baked chunk. False when it does not fit.
function MeshBudget.reserveBaked(triangles: number, seaTransition: boolean?): boolean
  if not MeshBudget.canReserveBaked(triangles, nil, seaTransition) then
    return false
  end
  bakedTriangles += triangles
  bakedChunks += 1
  return true
end

function MeshBudget.releaseBaked(triangles: number)
  bakedTriangles = math.max(0, bakedTriangles - triangles)
  bakedChunks = math.max(0, bakedChunks - 1)
end

function MeshBudget.acquireLive(): boolean
  if liveMeshes >= MeshBudget.MAX_LIVE_MESHES then
    return false
  end
  liveMeshes += 1
  return true
end

function MeshBudget.releaseLive()
  liveMeshes = math.max(0, liveMeshes - 1)
end

function MeshBudget.noteRobloxRefusal()
  robloxRefusals += 1
end

function MeshBudget.setMaxBakedTriangles(triangles: number)
  maxBakedTriangles = math.max(0, triangles)
end

function MeshBudget.stats(): Stats
  return {
    bakedTriangles = bakedTriangles,
    bakedChunks = bakedChunks,
    maxBakedTriangles = maxBakedTriangles,
    liveMeshes = liveMeshes,
    maxLiveMeshes = MeshBudget.MAX_LIVE_MESHES,
    robloxRefusals = robloxRefusals,
  }
end

return MeshBudget
