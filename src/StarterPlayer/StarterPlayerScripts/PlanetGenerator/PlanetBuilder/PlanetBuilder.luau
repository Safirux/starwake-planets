--!strict
--[[
  PlanetBuilder · Planet Generator
  Panel de pruebas (dev)

  The whole planet at one detail level, on this player's screen only (Phase 1), now built through
  the shared pipeline (Phase 2): every chunk is wanted from a ChunkStreamer, the scheduler builds
  them one by one and the budget keeps count. Also runs the Phase 1 check (seams and
  repeatability) and the Phase 2 cycles test (build and clear the planet N times, measuring memory).
  One planet at a time: a new build, a cycles test or Clear cancels what was running.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkAddress = require(Shared:WaitForChild("ChunkAddress"))
local ChunkCache = require(Shared:WaitForChild("ChunkCache"))
local ChunkGenerator = require(Shared:WaitForChild("ChunkGenerator"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local PlanetChecks = require(Shared:WaitForChild("PlanetChecks"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local ChunkStreamer = require(script.Parent:WaitForChild("ChunkStreamer"))
local MeshBudget = require(script.Parent:WaitForChild("MeshBudget"))
local PlanetRuntime = require(script.Parent:WaitForChild("PlanetRuntime"))

type ColorMode = MeshBuilder.ColorMode
type Definition = PlanetDefinition.Definition
type Streamer = ChunkStreamer.ChunkStreamer
type MemorySnapshot = PlanetRuntime.MemorySnapshot
type FrameReport = PlanetRuntime.FrameReport

export type ProgressCallback = (done: number, total: number) -> ()
export type CycleProgressCallback = (cycle: number, cycles: number, phase: "build" | "clear", done: number, total: number) -> ()

export type BuildResult = {
  cancelled: boolean,
  total: number, -- chunks in the grid
  built: number,
  tooLarge: number, -- chunks past Roblox's 2,048-stud mesh limit (not drawn)
  failed: number, -- other failures
  triangles: number,
  seconds: number,
  generateSeconds: number, -- time spent computing chunk data (cache misses)
  memoryBeforeMb: number,
  memoryAfterMb: number,
  planetFingerprint: string,
  surfaceFingerprint: string,
  maxExtent: number,
  firstError: string?,
  frames: FrameReport?, -- frame times while building (phases "build" and "fingerprint")
}

export type CheckResult = {
  cancelled: boolean,
  seconds: number,
  chunks: number,
  planetFingerprint: string,
  planetSame: boolean, -- a fresh definition from the same seed and radius gives the same planet
  surfaceFingerprint: string,
  surfaceSame: boolean, -- computing every chunk again gives the same surface as the build
  seams: PlanetChecks.SeamReport,
}

export type CycleRow = {
  cycle: number,
  seconds: number,
  built: number,
  memoryBuiltMb: number, -- right after the planet is built
  memoryClearedMb: number, -- after clearing it and waiting SETTLE_SECONDS
  frames: FrameReport, -- frame times of the whole cycle (phases "build", "fingerprint", "clear", "settle")
}

export type CyclesReport = {
  cancelled: boolean,
  definition: Definition,
  cycles: number,
  rows: { CycleRow },
  startMemory: MemorySnapshot,
  endMemory: MemorySnapshot,
  seconds: number,
  cache: ChunkCache.Stats,
  budget: MeshBudget.Stats,
  frames: FrameReport, -- all cycles together
  firstError: string?,
}

local PlanetBuilder = {}

PlanetBuilder.SETTLE_SECONDS = 2 -- wait after clearing, before reading memory
local FRAME_BUDGET = 0.008 -- seconds of chunk computing per frame in checks and fingerprints
local PROGRESS_INTERVAL = 0.1

local token = 0
local building = false
local checking = false
local cycling = false
local currentDefinition: Definition? = nil
local lastResult: BuildResult? = nil
local currentStreamer: Streamer? = nil

function PlanetBuilder.isBuilding(): boolean
  return building
end

function PlanetBuilder.isChecking(): boolean
  return checking
end

function PlanetBuilder.isCycling(): boolean
  return cycling
end

function PlanetBuilder.getDefinition(): Definition?
  return currentDefinition
end

function PlanetBuilder.getLastResult(): BuildResult?
  return lastResult
end

local function releaseStreamer()
  local streamer = currentStreamer
  if streamer then
    currentStreamer = nil
    streamer:destroy()
  end
end

-- Stops any build, check or cycles test and removes the planet.
function PlanetBuilder.clear()
  token += 1
  building = false
  checking = false
  cycling = false
  currentDefinition = nil
  lastResult = nil
  releaseStreamer()
end

local function newResult(definition: Definition, total: number): BuildResult
  return {
    cancelled = false,
    total = total,
    built = 0,
    tooLarge = 0,
    failed = 0,
    triangles = 0,
    seconds = 0,
    generateSeconds = 0,
    memoryBeforeMb = Stats:GetTotalMemoryUsageMb(),
    memoryAfterMb = 0,
    planetFingerprint = PlanetChecks.planetFingerprint(definition),
    surfaceFingerprint = "",
    maxExtent = 0,
    firstError = nil,
    frames = nil,
  }
end

-- Builds the whole planet through a streamer; myToken stops it when it changes. phaseWatch, when
-- given, is told which step is running (so a cycles test can tag its frames).
local function buildInto(
  definition: Definition,
  mode: ColorMode,
  myToken: number,
  onProgress: ProgressCallback?,
  phaseWatch: PlanetRuntime.FrameWatch?
): BuildResult
  local scheduler = PlanetRuntime.scheduler
  local cache = PlanetRuntime.cache
  local addresses = ChunkAddress.all(definition.chunkLevel)
  local result = newResult(definition, #addresses)
  local wanted: { ChunkStreamer.Wanted } = table.create(#addresses)
  for index, address in addresses do
    wanted[index] = { address = address, priority = index }
  end
  local computeBefore = cache:stats().computeSeconds

  releaseStreamer()
  local streamer = ChunkStreamer.new(
    definition,
    scheduler,
    PlanetRuntime.rootFolder(),
    mode,
    string.format("Planet %d (R %d)", definition.seed, definition.radius)
  )
  currentStreamer = streamer
  local watch = PlanetRuntime.watchFrames("build")
  if phaseWatch then
    phaseWatch:setPhase("build")
  end
  local started = os.clock()
  streamer:setWanted(wanted)

  local lastProgress = 0
  while true do
    if myToken ~= token then
      result.cancelled = true
      result.frames = watch:stop()
      return result
    end
    local progress = streamer:stats()
    local finished = progress.pending == 0
    if onProgress and (finished or os.clock() - lastProgress >= PROGRESS_INTERVAL) then
      lastProgress = os.clock()
      onProgress(progress.shown + progress.failed, progress.wanted)
    end
    if finished then
      break
    end
    RunService.Heartbeat:Wait()
  end
  result.seconds = os.clock() - started

  local final = streamer:stats()
  result.built = final.shown
  result.triangles = final.triangles
  result.tooLarge = final.reasons["too large"] or 0
  result.failed = final.failed - result.tooLarge
  for reason in final.reasons do
    if reason ~= "too large" then
      result.firstError = reason
      break
    end
  end

  -- Surface fingerprint and largest chunk, in the fixed chunk order (data from the cache).
  watch:setPhase("fingerprint")
  if phaseWatch then
    phaseWatch:setPhase("fingerprint")
  end
  local fingerprint = PlanetChecks.newFingerprint()
  local frameStart = os.clock()
  for _, address in addresses do
    if myToken ~= token then
      result.cancelled = true
      result.frames = watch:stop()
      return result
    end
    local data = cache:getOrGenerate(definition, address)
    PlanetChecks.addToFingerprint(fingerprint, data)
    result.maxExtent = math.max(result.maxExtent, data.extent)
    if os.clock() - frameStart > FRAME_BUDGET then
      RunService.Heartbeat:Wait()
      frameStart = os.clock()
    end
  end
  result.surfaceFingerprint = PlanetChecks.fingerprintText(fingerprint)
  result.generateSeconds = cache:stats().computeSeconds - computeBefore

  -- let the frame settle before reading memory
  RunService.Heartbeat:Wait()
  RunService.Heartbeat:Wait()
  result.memoryAfterMb = Stats:GetTotalMemoryUsageMb()
  result.frames = watch:stop()
  if myToken ~= token then
    result.cancelled = true
  end
  return result
end

function PlanetBuilder.build(definition: Definition, mode: ColorMode, onProgress: ProgressCallback?): BuildResult
  PlanetBuilder.clear()
  local myToken = token
  building = true
  currentDefinition = definition
  local result = buildInto(definition, mode, myToken, onProgress)
  if result.cancelled or myToken ~= token then
    return result
  end
  building = false
  lastResult = result
  return result
end

-- Computes every chunk of the planet that is shown again (data only, no meshes and no cache) and
-- checks that borders close with no gap and that the surface and the planet come out the same.
function PlanetBuilder.check(onProgress: ProgressCallback?): CheckResult?
  local shown = currentDefinition
  local built = lastResult
  if shown == nil or built == nil or building or checking or cycling then
    return nil
  end
  local myToken = token
  checking = true
  local started = os.clock()

  -- a brand-new definition from the same inputs (relief included), so the whole chain is computed again
  local fresh = PlanetDefinition.new(PlanetDefinition.paramsOf(shown))
  local fingerprint = PlanetChecks.newFingerprint()
  local seams = PlanetChecks.newSeamCheck()
  local addresses = ChunkAddress.all(fresh.chunkLevel)
  local frameStart = os.clock()
  for index, address in addresses do
    if myToken ~= token then
      return {
        cancelled = true,
        seconds = os.clock() - started,
        chunks = index - 1,
        planetFingerprint = "",
        planetSame = false,
        surfaceFingerprint = "",
        surfaceSame = false,
        seams = PlanetChecks.seamReport(seams),
      }
    end
    local data = ChunkGenerator.generate(fresh, address)
    PlanetChecks.addToFingerprint(fingerprint, data)
    PlanetChecks.addToSeamCheck(seams, fresh, data)
    if onProgress then
      onProgress(index, #addresses)
    end
    if os.clock() - frameStart > FRAME_BUDGET then
      RunService.Heartbeat:Wait()
      frameStart = os.clock()
    end
  end

  local planetFingerprint = PlanetChecks.planetFingerprint(fresh)
  local surfaceFingerprint = PlanetChecks.fingerprintText(fingerprint)
  if myToken == token then
    checking = false
  end
  return {
    cancelled = myToken ~= token,
    seconds = os.clock() - started,
    chunks = #addresses,
    planetFingerprint = planetFingerprint,
    planetSame = planetFingerprint == built.planetFingerprint,
    surfaceFingerprint = surfaceFingerprint,
    surfaceSame = surfaceFingerprint == built.surfaceFingerprint,
    seams = PlanetChecks.seamReport(seams),
  }
end

-- Phase 2 cycles test: builds the whole planet and clears it, cycles times, reading the memory
-- after each build and after each clear (once it has settled).
function PlanetBuilder.runCycles(definition: Definition, mode: ColorMode, cycles: number, onProgress: CycleProgressCallback?): CyclesReport
  PlanetBuilder.clear()
  local myToken = token
  cycling = true
  local started = os.clock()
  local report: CyclesReport = {
    cancelled = false,
    definition = definition,
    cycles = cycles,
    rows = {},
    startMemory = PlanetRuntime.memorySnapshot(),
    endMemory = PlanetRuntime.memorySnapshot(),
    seconds = 0,
    cache = PlanetRuntime.cache:stats(),
    budget = MeshBudget.stats(),
    frames = PlanetRuntime.mergeFrameReports({}),
    firstError = nil,
  }
  local cycleFrames: { FrameReport } = {}

  for cycle = 1, cycles do
    currentDefinition = definition
    local watch = PlanetRuntime.watchFrames("build")
    local result = buildInto(definition, mode, myToken, function(done: number, total: number)
      if onProgress then
        onProgress(cycle, cycles, "build", done, total)
      end
    end, watch)
    if result.cancelled or myToken ~= token then
      watch:stop()
      report.cancelled = true
      break
    end
    report.firstError = report.firstError or result.firstError
    local builtMemory = Stats:GetTotalMemoryUsageMb()
    if onProgress then
      onProgress(cycle, cycles, "clear", 0, 0)
    end
    -- clear: the release queue destroys the parts a few per frame
    watch:setPhase("clear")
    releaseStreamer()
    currentDefinition = nil
    while PlanetRuntime.pendingReleases() > 0 and myToken == token do
      RunService.Heartbeat:Wait()
    end
    watch:setPhase("settle")
    task.wait(PlanetBuilder.SETTLE_SECONDS)
    local frames = watch:stop()
    if myToken ~= token then
      report.cancelled = true
      break
    end
    table.insert(cycleFrames, frames)
    table.insert(report.rows, {
      cycle = cycle,
      seconds = result.seconds,
      built = result.built,
      memoryBuiltMb = builtMemory,
      memoryClearedMb = Stats:GetTotalMemoryUsageMb(),
      frames = frames,
    })
  end

  report.frames = PlanetRuntime.mergeFrameReports(cycleFrames)
  report.seconds = os.clock() - started
  report.endMemory = PlanetRuntime.memorySnapshot()
  report.cache = PlanetRuntime.cache:stats()
  report.budget = MeshBudget.stats()
  if myToken == token then
    cycling = false
    currentDefinition = nil
  end
  return report
end

return PlanetBuilder
