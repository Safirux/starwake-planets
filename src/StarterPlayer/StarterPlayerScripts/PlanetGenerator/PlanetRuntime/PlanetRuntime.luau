--!strict
--[[
  PlanetRuntime · Planet Generator
  Etapa 7 - Presupuesto e hilos (player)

  What the planet tools of this player share:
  - one chunk-data cache and one scheduler (one bake pipeline for everything);
  - the release queue: parts that are no longer wanted are destroyed a few per frame
    (RELEASE_PER_FRAME), so clearing a whole planet never removes 96 or more parts in one frame;
    their triangles go back to MeshBudget when they are really destroyed;
  - the local folder, memory readings and frame-time watches for the tests;
  - the sealed ring (Phase 3b): made once when this module loads; a ring part handed to the
    release queue is not destroyed but given back to the ring;
  - the chunk workers (Phase 4a.1): Actors that compute chunk data off the main thread, started
    when this module loads.

  The folder lives inside the current Camera (Phase 3): Roblox draws what is there
  the same way, but keeps it out of physics, which with hundreds of large chunks saved about
  900 MB in the tests. Contact with the ground goes its own way (Phase 5). If the Camera is
  replaced, the folder moves to the new one.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkCache = require(Shared:WaitForChild("ChunkCache"))
local ChunkScheduler = require(script.Parent:WaitForChild("ChunkScheduler"))
local ChunkWorkers = require(script.Parent:WaitForChild("ChunkWorkers"))
local MeshBudget = require(script.Parent:WaitForChild("MeshBudget"))
local SealedRing = require(script.Parent:WaitForChild("SealedRing"))

export type MemorySnapshot = { total: number, tags: { [string]: number } }

export type PhaseFrames = { frames: number, over50: number, over100: number, maxMs: number }

export type FrameReport = {
  frames: number,
  seconds: number,
  maxMs: number,
  maxPhase: string,
  over50: number, -- frames longer than 50 ms (a hitch you can feel)
  over100: number, -- frames longer than 100 ms
  phases: { [string]: PhaseFrames },
}

local PlanetRuntime = {}

local ROOT_FOLDER_NAME = "PlanetLab"
PlanetRuntime.RELEASE_PER_FRAME = 8

PlanetRuntime.cache = ChunkCache.new()
PlanetRuntime.scheduler = ChunkScheduler.new(PlanetRuntime.cache)

-- ── Slow calls (diagnosis of long frames, Phase 3) ──

PlanetRuntime.SLOW_CALL = 0.05 -- seconds: a single engine call longer than this is reported

-- Reports a call that took too long (label, seconds).
function PlanetRuntime.noteCall(label: string, seconds: number)
  if seconds > PlanetRuntime.SLOW_CALL then
    warn(string.format("[Planets] slow call: %s took %.0f ms", label, seconds * 1000))
  end
end

-- ── Local folder ──

local rootFolder: Folder? = nil

-- Local folder for everything the planet tools draw (only on this player's screen), inside the
-- current Camera.
function PlanetRuntime.rootFolder(): Folder
  local camera = Workspace.CurrentCamera
  local folder = rootFolder
  if folder and folder.Parent ~= camera then
    -- a folder destroyed with an old Camera cannot be parented again: make a new one
    if not pcall(function()
      (folder :: Folder).Parent = camera
    end) then
      folder = nil
    end
  end
  if folder == nil then
    local created = Instance.new("Folder")
    created.Name = ROOT_FOLDER_NAME
    created.Parent = camera
    rootFolder = created
    return created
  end
  return folder
end

-- A new Camera takes the folder with it.
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
  if rootFolder and Workspace.CurrentCamera then
    PlanetRuntime.rootFolder()
  end
end)

-- ── Release queue ──

type ReleaseItem = { instance: Instance, triangles: number }
local releaseQueue: { ReleaseItem } = {}
local releaseHead = 1

-- The part is destroyed within a few frames, and its triangles given back to the budget then.
-- A sealed-ring part is not destroyed: it is hidden and its slot is free at once.
function PlanetRuntime.releasePart(part: Instance, triangles: number)
  if SealedRing.owns(part) then
    SealedRing.release(part)
    return
  end
  table.insert(releaseQueue, { instance = part, triangles = triangles })
end

-- The folder is destroyed after every part queued before it (so its parts never go all at once).
function PlanetRuntime.releaseFolder(folder: Instance)
  table.insert(releaseQueue, { instance = folder, triangles = 0 })
end

function PlanetRuntime.pendingReleases(): number
  return #releaseQueue - releaseHead + 1
end

RunService.Heartbeat:Connect(function()
  local destroyed = 0
  while releaseHead <= #releaseQueue and destroyed < PlanetRuntime.RELEASE_PER_FRAME do
    local item = releaseQueue[releaseHead]
    releaseHead += 1
    destroyed += 1
    local started = os.clock()
    item.instance:Destroy()
    PlanetRuntime.noteCall("Destroy " .. item.instance.Name, os.clock() - started)
    if item.triangles > 0 then
      MeshBudget.releaseBaked(item.triangles)
    end
  end
  if releaseHead > #releaseQueue and releaseHead > 1 then
    table.clear(releaseQueue)
    releaseHead = 1
  end
end)

-- ── Memory ──

-- Total memory of this player's Roblox (MB) and by Roblox's memory tags.
function PlanetRuntime.memorySnapshot(): MemorySnapshot
  local tags: { [string]: number } = {}
  for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
    local ok, value = pcall(function()
      return Stats:GetMemoryUsageMbForTag(tag :: any)
    end)
    if ok and type(value) == "number" then
      tags[tag.Name] = value
    end
  end
  return { total = Stats:GetTotalMemoryUsageMb(), tags = tags }
end

-- ── Frame-time watch ──

type WatchFields = {
  phase: string,
  frames: number,
  seconds: number,
  maxMs: number,
  maxPhase: string,
  over50: number,
  over100: number,
  phases: { [string]: PhaseFrames },
  connection: RBXScriptConnection?,
}

local FrameWatch = {}
FrameWatch.__index = FrameWatch

export type FrameWatch = typeof(setmetatable({} :: WatchFields, FrameWatch))

local function phaseEntry(self: FrameWatch, phase: string): PhaseFrames
  local entry = self.phases[phase]
  if entry == nil then
    entry = { frames = 0, over50 = 0, over100 = 0, maxMs = 0 }
    self.phases[phase] = entry
  end
  return entry :: PhaseFrames
end

-- Starts measuring every frame (time between two Heartbeats), tagged with the current phase.
function PlanetRuntime.watchFrames(phase: string): FrameWatch
  local fields: WatchFields = {
    phase = phase,
    frames = 0,
    seconds = 0,
    maxMs = 0,
    maxPhase = phase,
    over50 = 0,
    over100 = 0,
    phases = {},
    connection = nil,
  }
  local self = setmetatable(fields, FrameWatch)
  self.connection = RunService.Heartbeat:Connect(function(deltaTime: number)
    local ms = deltaTime * 1000
    local entry = phaseEntry(self, self.phase)
    self.frames += 1
    self.seconds += deltaTime
    entry.frames += 1
    if ms > entry.maxMs then
      entry.maxMs = ms
    end
    if ms > self.maxMs then
      self.maxMs = ms
      self.maxPhase = self.phase
    end
    if ms > 50 then
      self.over50 += 1
      entry.over50 += 1
    end
    if ms > 100 then
      self.over100 += 1
      entry.over100 += 1
    end
  end)
  return self
end

function FrameWatch.setPhase(self: FrameWatch, phase: string)
  self.phase = phase
end

-- What has been measured so far (the watch keeps running).
function FrameWatch.peek(self: FrameWatch): FrameReport
  local phases: { [string]: PhaseFrames } = {}
  for name, entry in self.phases do
    phases[name] = { frames = entry.frames, over50 = entry.over50, over100 = entry.over100, maxMs = entry.maxMs }
  end
  return {
    frames = self.frames,
    seconds = self.seconds,
    maxMs = self.maxMs,
    maxPhase = self.maxPhase,
    over50 = self.over50,
    over100 = self.over100,
    phases = phases,
  }
end

function FrameWatch.stop(self: FrameWatch): FrameReport
  local connection = self.connection
  if connection then
    connection:Disconnect()
    self.connection = nil
  end
  return self:peek()
end

-- Joins several reports into one (for the whole cycles test).
function PlanetRuntime.mergeFrameReports(reports: { FrameReport }): FrameReport
  local merged: FrameReport = {
    frames = 0,
    seconds = 0,
    maxMs = 0,
    maxPhase = "",
    over50 = 0,
    over100 = 0,
    phases = {},
  }
  for _, report in reports do
    merged.frames += report.frames
    merged.seconds += report.seconds
    merged.over50 += report.over50
    merged.over100 += report.over100
    if report.maxMs > merged.maxMs then
      merged.maxMs = report.maxMs
      merged.maxPhase = report.maxPhase
    end
    for name, entry in report.phases do
      local target = merged.phases[name]
      if target == nil then
        target = { frames = 0, over50 = 0, over100 = 0, maxMs = 0 }
        merged.phases[name] = target
      end
      local into = target :: PhaseFrames
      into.frames += entry.frames
      into.over50 += entry.over50
      into.over100 += entry.over100
      into.maxMs = math.max(into.maxMs, entry.maxMs)
    end
  end
  return merged
end

-- the chunk workers and the sealed ring start in the background while nothing else builds yet
ChunkWorkers.start()
SealedRing.start(PlanetRuntime.rootFolder)

return PlanetRuntime
