--!strict
--[[
  ChunkStreamer · Planet Generator
  Etapa 7 - Presupuesto e hilos (player)

  Shows a set of chunks of one planet. Given the list of chunks that should be visible (each with
  a priority), it asks the scheduler for the missing ones, updates the priority of those still
  waiting, cancels the ones no longer wanted before they are built and releases the parts that
  are no longer wanted. Released parts go to PlanetRuntime's release queue, which destroys a few
  per frame and gives their triangles back to MeshBudget.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkAddress = require(Shared:WaitForChild("ChunkAddress"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local ChunkScheduler = require(script.Parent:WaitForChild("ChunkScheduler"))
local MeshBudget = require(script.Parent:WaitForChild("MeshBudget"))
local PlanetRuntime = require(script.Parent:WaitForChild("PlanetRuntime"))

type Address = ChunkAddress.Address
type ColorMode = MeshBuilder.ColorMode
type Definition = PlanetDefinition.Definition
type Request = ChunkScheduler.Request
type Scheduler = ChunkScheduler.ChunkScheduler

export type Wanted = { address: Address, priority: number }

type EntryState = "pending" | "shown" | "failed"
type Entry = {
  address: Address,
  state: EntryState,
  request: Request?,
  part: MeshPart?,
  triangles: number,
  reason: string?,
}

export type Stats = {
  wanted: number,
  shown: number,
  pending: number,
  failed: number,
  triangles: number,
  built: number, -- parts received since the streamer was created
  released: number, -- parts released since the streamer was created
  cancelled: number, -- requests cancelled before their part was ready
  reasons: { [string]: number }, -- failures by reason
}

type Fields = {
  definition: Definition,
  scheduler: Scheduler,
  mode: ColorMode,
  folder: Folder,
  entries: { [string]: Entry },
  destroyed: boolean,
  triangles: number,
  built: number,
  released: number,
  cancelled: number,
}

local ChunkStreamer = {}
ChunkStreamer.__index = ChunkStreamer

export type ChunkStreamer = typeof(setmetatable({} :: Fields, ChunkStreamer))

function ChunkStreamer.new(
  definition: Definition,
  scheduler: Scheduler,
  parent: Instance,
  mode: ColorMode,
  name: string
): ChunkStreamer
  local folder = Instance.new("Folder")
  folder.Name = name
  folder.Parent = parent
  local fields: Fields = {
    definition = definition,
    scheduler = scheduler,
    mode = mode,
    folder = folder,
    entries = {},
    destroyed = false,
    triangles = 0,
    built = 0,
    released = 0,
    cancelled = 0,
  }
  return setmetatable(fields, ChunkStreamer)
end

local function onBuilt(self: ChunkStreamer, key: string, entry: Entry, part: MeshPart?, reason: string?)
  if self.destroyed or self.entries[key] ~= entry then
    -- no longer wanted: give the part and its room back
    if part then
      PlanetRuntime.releasePart(part, self.definition.cellsPerChunk * self.definition.cellsPerChunk * 2)
    end
    return
  end
  entry.request = nil
  if part then
    entry.state = "shown"
    entry.part = part
    entry.triangles = self.definition.cellsPerChunk * self.definition.cellsPerChunk * 2
    self.triangles += entry.triangles
    self.built += 1
    part.Parent = self.folder
  else
    entry.state = "failed"
    entry.reason = reason or "unknown"
  end
end

local function release(self: ChunkStreamer, key: string, entry: Entry)
  self.entries[key] = nil
  if entry.state == "pending" then
    local request = entry.request
    if request then
      self.scheduler:cancel(request)
      self.cancelled += 1
    end
  elseif entry.state == "shown" then
    local part = entry.part
    if part then
      PlanetRuntime.releasePart(part, entry.triangles)
    else
      MeshBudget.releaseBaked(entry.triangles)
    end
    self.triangles -= entry.triangles
    self.released += 1
  end
  entry.part = nil
  entry.request = nil
end

-- The chunks that should be visible now. Missing ones are requested, the rest are released.
function ChunkStreamer.setWanted(self: ChunkStreamer, wanted: { Wanted })
  if self.destroyed then
    return
  end
  local seen: { [string]: boolean } = {}
  for _, item in wanted do
    local key = item.address.key
    seen[key] = true
    local entry = self.entries[key]
    if entry == nil then
      local newEntry: Entry = {
        address = item.address,
        state = "pending",
        request = nil,
        part = nil,
        triangles = 0,
        reason = nil,
      }
      self.entries[key] = newEntry
      newEntry.request = self.scheduler:request(
        self.definition,
        item.address,
        self.mode,
        item.priority,
        function(part: MeshPart?, reason: string?)
          onBuilt(self, key, newEntry, part, reason)
        end
      )
    elseif entry.state == "pending" then
      local request = entry.request
      if request then
        request.priority = item.priority
      end
    end
  end
  for key, entry in self.entries do
    if not seen[key] then
      release(self, key, entry)
    end
  end
end

-- Releases everything (the streamer can be used again).
function ChunkStreamer.clear(self: ChunkStreamer)
  for key, entry in self.entries do
    release(self, key, entry)
  end
end

function ChunkStreamer.destroy(self: ChunkStreamer)
  if self.destroyed then
    return
  end
  self:clear()
  self.destroyed = true
  -- after its parts, which the release queue destroys a few per frame
  PlanetRuntime.releaseFolder(self.folder)
end

function ChunkStreamer.stats(self: ChunkStreamer): Stats
  local wanted, shown, pending, failed = 0, 0, 0, 0
  local reasons: { [string]: number } = {}
  for _, entry in self.entries do
    wanted += 1
    if entry.state == "shown" then
      shown += 1
    elseif entry.state == "pending" then
      pending += 1
    else
      failed += 1
      local reason = entry.reason or "unknown"
      reasons[reason] = (reasons[reason] or 0) + 1
    end
  end
  return {
    wanted = wanted,
    shown = shown,
    pending = pending,
    failed = failed,
    triangles = self.triangles,
    built = self.built,
    released = self.released,
    cancelled = self.cancelled,
    reasons = reasons,
  }
end

return ChunkStreamer
