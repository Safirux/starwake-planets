--!strict
--[[
  RouteTest · Planet Generator
  Panel de pruebas (dev)

  Phase 2 "Recorrido" test. A point travels around the planet along a great circle at a set speed.
  Four times a second the chunks within LOAD_RADIUS of it are wanted (nearest first) and the rest
  are released, so chunks keep being built ahead and released behind, for as long as it runs.
  One fixed detail level with chunks of about 400 studs and 32 x 32 cells; the quadtree with
  several levels is Phase 3.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkAddress = require(Shared:WaitForChild("ChunkAddress"))
local ChunkCache = require(Shared:WaitForChild("ChunkCache"))
local CubeSphere = require(Shared:WaitForChild("CubeSphere"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local PlanetField = require(Shared:WaitForChild("PlanetField"))
local ChunkStreamer = require(script.Parent:WaitForChild("ChunkStreamer"))
local MeshBudget = require(script.Parent:WaitForChild("MeshBudget"))
local PlanetRuntime = require(script.Parent:WaitForChild("PlanetRuntime"))

type Address = ChunkAddress.Address
type ColorMode = MeshBuilder.ColorMode
type Definition = PlanetDefinition.Definition
type Streamer = ChunkStreamer.ChunkStreamer
type MemorySnapshot = PlanetRuntime.MemorySnapshot
type FrameReport = PlanetRuntime.FrameReport
type FrameWatch = PlanetRuntime.FrameWatch

export type RouteStats = {
  seconds: number,
  distance: number,
  speed: number,
  level: number,
  chunkSize: number,
  loadRadius: number,
  wanted: number,
  shown: number,
  pending: number,
  failed: number,
  triangles: number,
  maxTriangles: number,
  built: number,
  released: number,
  cancelled: number,
  maxPending: number,
  chunksPerSecond: number,
  budgetWaits: number,
  robloxRefusals: number,
  memoryMb: number,
  memoryPeakMb: number,
  slowestFrameMs: number,
  framesOver50: number,
}

export type RouteSummary = {
  definition: Definition,
  final: RouteStats,
  startMemory: MemorySnapshot,
  endMemory: MemorySnapshot,
  averageChunksPerSecond: number,
  cache: ChunkCache.Stats,
  frames: FrameReport, -- phases "startup" (first seconds), "running", "clear" and "settle"
  firstError: string?,
}

export type UpdateCallback = (stats: RouteStats) -> ()

local RouteTest = {}

RouteTest.LOAD_RADIUS = 1600 -- studs around the point
RouteTest.TARGET_CHUNK_SIZE = 400 -- studs, chooses the detail level for each radius
RouteTest.CELLS = 32
RouteTest.SPEEDS = table.freeze({ 250, 500, 1000 }) -- studs per second at the base radius
RouteTest.SETTLE_SECONDS = 2
RouteTest.STARTUP_SECONDS = 3 -- the first chunks are all asked for at once
local UPDATE_INTERVAL = 0.25

-- The route: a great circle through the top of the planet (the side under the origin).
local START_X, START_Y, START_Z = 0, 1, 0
local SIDE_X, SIDE_Y, SIDE_Z = -0.6, 0, 0.8 -- (axis (0.8, 0, 0.6)) x start

local running = false
local token = 0
local definition: Definition? = nil
local streamer: Streamer? = nil
local addresses: { Address } = {}
local centers: { number } = {}
local speed = 500
local startedAt = 0
local lastStats: RouteStats? = nil
local startMemory: MemorySnapshot? = nil
local watch: FrameWatch? = nil
local schedulerBase = { built = 0, budgetWaits = 0, robloxRefusals = 0 }

-- Level whose chunks come closest to TARGET_CHUNK_SIZE for this radius.
function RouteTest.levelFor(radius: number): number
  local faceEdge = math.pi / 2 * radius
  return math.clamp(math.round(math.log(faceEdge / RouteTest.TARGET_CHUNK_SIZE, 2)), 0, 7)
end

function RouteTest.chunkSizeFor(radius: number, level: number): number
  return math.pi / 2 * radius / ChunkAddress.chunksPerSide(level)
end

function RouteTest.isRunning(): boolean
  return running
end

function RouteTest.getDefinition(): Definition?
  return definition
end

function RouteTest.getStats(): RouteStats?
  return lastStats
end

local function routeDirection(seconds: number, radius: number): (number, number, number, number, number, number)
  local angle = speed * seconds / radius
  local c, s = math.cos(angle), math.sin(angle)
  return START_X * c + SIDE_X * s,
    START_Y * c + SIDE_Y * s,
    START_Z * c + SIDE_Z * s,
    -START_X * s + SIDE_X * c,
    -START_Y * s + SIDE_Y * c,
    -START_Z * s + SIDE_Z * c
end

-- Where the point is now (on the surface), the way it travels and the planet's up there.
function RouteTest.getView(): (Vector3?, Vector3?, Vector3?)
  local current = definition
  if not running or current == nil then
    return nil, nil, nil
  end
  local dx, dy, dz, fx, fy, fz = routeDirection(os.clock() - startedAt, current.radius)
  local x, y, z = PlanetField.surfaceAt(current, dx, dy, dz)
  return Vector3.new(current.centerX + x, current.centerY + y, current.centerZ + z),
    Vector3.new(fx, fy, fz),
    Vector3.new(dx, dy, dz)
end

local function computeCenters(current: Definition)
  addresses = ChunkAddress.all(current.chunkLevel)
  centers = table.create(#addresses * 3)
  local cells = current.cellsPerChunk
  local half = ChunkAddress.chunksPerSide(current.chunkLevel) * cells / 2
  local warp = CubeSphere.warpTable(half)
  for index, address in addresses do
    local face = CubeSphere.FACES[address.face]
    local x, y, z = CubeSphere.latticePoint(face, address.x * cells + cells / 2, address.y * cells + cells / 2, half)
    local dx, dy, dz = CubeSphere.direction(x, y, z, warp)
    local base = (index - 1) * 3
    centers[base + 1], centers[base + 2], centers[base + 3] = dx, dy, dz
  end
end

local function wantedAround(current: Definition, dx: number, dy: number, dz: number): { ChunkStreamer.Wanted }
  local chunkSize = RouteTest.chunkSizeFor(current.radius, current.chunkLevel)
  local limit = math.cos(math.min(math.pi, (RouteTest.LOAD_RADIUS + chunkSize / 2) / current.radius))
  local wanted: { ChunkStreamer.Wanted } = {}
  for index, address in addresses do
    local base = (index - 1) * 3
    local dot = centers[base + 1] * dx + centers[base + 2] * dy + centers[base + 3] * dz
    if dot >= limit then
      table.insert(wanted, { address = address, priority = 1 - dot })
    end
  end
  return wanted
end

local function collectStats(current: Definition, activeStreamer: Streamer, previous: RouteStats?): RouteStats
  local seconds = os.clock() - startedAt
  local streamed = activeStreamer:stats()
  local scheduled = PlanetRuntime.scheduler:stats()
  local memory = Stats:GetTotalMemoryUsageMb()
  local currentWatch = watch
  local frames = if currentWatch then currentWatch:peek() else nil
  return {
    seconds = seconds,
    distance = seconds * speed,
    speed = speed,
    level = current.chunkLevel,
    chunkSize = RouteTest.chunkSizeFor(current.radius, current.chunkLevel),
    loadRadius = RouteTest.LOAD_RADIUS,
    wanted = streamed.wanted,
    shown = streamed.shown,
    pending = streamed.pending,
    failed = streamed.failed,
    triangles = streamed.triangles,
    maxTriangles = math.max(streamed.triangles, if previous then previous.maxTriangles else 0),
    built = streamed.built,
    released = streamed.released,
    cancelled = streamed.cancelled,
    maxPending = math.max(streamed.pending, if previous then previous.maxPending else 0),
    chunksPerSecond = scheduled.chunksPerSecond,
    budgetWaits = scheduled.budgetWaits - schedulerBase.budgetWaits,
    robloxRefusals = scheduled.robloxRefusals - schedulerBase.robloxRefusals,
    memoryMb = memory,
    memoryPeakMb = math.max(memory, if previous then previous.memoryPeakMb else 0),
    slowestFrameMs = if frames then frames.maxMs else 0,
    framesOver50 = if frames then frames.over50 else 0,
  }
end

-- Settings of the planet sheet for the route: relief, climate and biomes by key, and the materials
-- (numbers and lists, 4c.2) (each optional).
export type PlanetSettings = {
  relief: { [string]: number }?,
  climate: { [string]: number }?,
  biomes: { [string]: number }?,
  materials: { [string]: any }?,
  sea: { [string]: number }?,
}

-- Starts the route on a planet of this seed, radius and settings (any route already running stops
-- first). Missing settings take their defaults.
function RouteTest.start(
  seed: number,
  radius: number,
  settings: PlanetSettings?,
  mode: ColorMode,
  speedValue: number,
  onUpdate: UpdateCallback?
)
  RouteTest.abort()
  token += 1
  local myToken = token
  local level = RouteTest.levelFor(radius)
  local current = PlanetDefinition.new({
    seed = seed,
    radius = radius,
    chunkLevel = level,
    cellsPerChunk = RouteTest.CELLS,
    relief = if settings then settings.relief else nil,
    climate = if settings then settings.climate else nil,
    biomes = if settings then settings.biomes else nil,
    materials = if settings then settings.materials else nil,
    sea = if settings then settings.sea else nil,
  })
  definition = current
  speed = speedValue
  computeCenters(current)
  startMemory = PlanetRuntime.memorySnapshot()
  local scheduled = PlanetRuntime.scheduler:stats()
  schedulerBase = {
    built = scheduled.built,
    budgetWaits = scheduled.budgetWaits,
    robloxRefusals = scheduled.robloxRefusals,
  }
  streamer = ChunkStreamer.new(
    current,
    PlanetRuntime.scheduler,
    PlanetRuntime.rootFolder(),
    mode,
    string.format("Route %d (R %d)", seed, radius)
  )
  lastStats = nil
  watch = PlanetRuntime.watchFrames("startup")
  running = true
  startedAt = os.clock()

  task.spawn(function()
    while running and myToken == token do
      local activeStreamer = streamer
      if activeStreamer == nil then
        break
      end
      local currentWatch = watch
      if currentWatch and os.clock() - startedAt > RouteTest.STARTUP_SECONDS then
        currentWatch:setPhase("running")
      end
      local dx, dy, dz = routeDirection(os.clock() - startedAt, current.radius)
      activeStreamer:setWanted(wantedAround(current, dx, dy, dz))
      local stats = collectStats(current, activeStreamer, lastStats)
      lastStats = stats
      if onUpdate then
        onUpdate(stats)
      end
      task.wait(UPDATE_INTERVAL)
    end
  end)
end

-- Stops without a report and releases everything right away.
function RouteTest.abort()
  running = false
  token += 1
  local currentWatch = watch
  watch = nil
  if currentWatch then
    currentWatch:stop()
  end
  local current = streamer
  streamer = nil
  if current then
    current:destroy()
  end
  definition = nil
  lastStats = nil
end

-- Stops the route, releases its chunks, waits for memory to settle and returns the summary.
function RouteTest.stop(): RouteSummary?
  local current = definition
  local currentStreamer = streamer
  if not running or current == nil or currentStreamer == nil then
    return nil
  end
  local final = collectStats(current, currentStreamer, lastStats)
  local streamed = currentStreamer:stats()
  local firstError: string? = nil
  for reason in streamed.reasons do
    firstError = reason
    break
  end
  local began = startMemory or PlanetRuntime.memorySnapshot()
  -- keep measuring frames while the route's parts are released and memory settles
  local currentWatch = watch or PlanetRuntime.watchFrames("clear")
  watch = nil
  currentWatch:setPhase("clear")
  RouteTest.abort()
  while PlanetRuntime.pendingReleases() > 0 do
    RunService.Heartbeat:Wait()
  end
  currentWatch:setPhase("settle")
  task.wait(RouteTest.SETTLE_SECONDS)
  RunService.Heartbeat:Wait()
  local frames = currentWatch:stop()
  return {
    definition = current,
    final = final,
    startMemory = began,
    endMemory = PlanetRuntime.memorySnapshot(),
    averageChunksPerSecond = if final.seconds > 0 then final.built / final.seconds else 0,
    cache = PlanetRuntime.cache:stats(),
    frames = frames,
    firstError = firstError,
  }
end

-- Budget in use, for the panel.
function RouteTest.budget(): MeshBudget.Stats
  return MeshBudget.stats()
end

return RouteTest
