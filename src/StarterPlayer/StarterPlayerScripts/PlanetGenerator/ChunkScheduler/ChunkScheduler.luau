--!strict
--[[
  ChunkScheduler · Planet Generator
  Etapa 7 - Presupuesto e hilos (player)

  Turns chunk requests into parts, most urgent first (lowest priority number), in stages that work
  at the same time:

  0. Data in parallel (Phase 4a.1): the most urgent requests whose data is not in
     the cache yet go to ChunkWorkers (Actors, off the main thread); each result is kept in the
     cache. While the workers run, a request is prepared only once its data is there. Until they
     are ready, or when a job fails or gets lost, the data is computed in stage 1 as before.
  1. Prepare (Lua work): chunk data, from the cache or computed, and its EditableMesh. Capped per
     frame, so building never freezes the game. One prepared chunk waits at most.
  2. Bake: static mesh data and its part, one after another. Roblox bakes in a row anyway (Phase
     1: four or eight at once took the same time as one), so while one chunk bakes the next one
     is prepared. At most two live meshes exist (MeshBudget.MAX_LIVE_MESHES).

  - Before preparing, room is reserved in MeshBudget. The most urgent request that fits is taken;
    a request may be limited to part of the budget (budgetShare, Phase 3 splits), and when nothing
    fits the queue waits. When Roblox answers nil for a mesh the chunk goes back to the queue and
    is tried again later.
  - A request can be cancelled or re-prioritised until its part is ready; one cancelled while it
    is prepared or baked is thrown away and its room given back.
  - On success the reserved room passes to whoever receives the part (the streamer), who gives
    it back when the part is released.
  - Sealed ring (Phase 3b): a request that prefers the ring (the finest chunks of
    the quadtree) takes a free SealedRing slot when it is prepared: its data is written into the
    slot's sealed mesh and the slot's part is handed over at once, with no live mesh, no bake and
    no room in the baked budget. With no free slot it is built and baked as usual.
  - Second layers (Phase 4c.3): a request can be for one of a chunk's layers
    (options.overlay, the index in its data): the same data, mesh and steps, with the layer's
    transparency per vertex and the layer's material (MeshBuilder.placeOverlay). A baked layer is
    trimmed, so it asks for its own triangles (options.triangles). Layers waiting for room do not
    count as "waiting for the budget": that is for chunks (TerrainLOD makes room for them).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkAddress = require(Shared:WaitForChild("ChunkAddress"))
local ChunkCache = require(Shared:WaitForChild("ChunkCache"))
local ChunkGenerator = require(Shared:WaitForChild("ChunkGenerator"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local ChunkWorkers = require(script.Parent:WaitForChild("ChunkWorkers"))
local MeshBudget = require(script.Parent:WaitForChild("MeshBudget"))
local SealedRing = require(script.Parent:WaitForChild("SealedRing"))

type Address = ChunkAddress.Address
type Cache = ChunkCache.ChunkCache
type ChunkData = ChunkGenerator.ChunkData
type ColorMode = MeshBuilder.ColorMode
type Definition = PlanetDefinition.Definition

export type RequestState = "queued" | "building" | "done" | "failed" | "cancelled"
export type DoneCallback = (part: MeshPart?, reason: string?) -> ()
export type RequestOptions = {
  overlay: number?, -- one of the chunk's second layers (Phase 4c.3); nil: the chunk itself
  triangles: number?, -- baked triangles it needs, when not a whole chunk's (a trimmed layer)
}

export type Request = {
  definition: Definition,
  address: Address,
  key: string, -- cache key of its data (ChunkCache.keyFor)
  mode: ColorMode,
  skirtDepth: number?, -- studs of skirt under the chunk borders (Phase 3), or nil for none
  priority: number,
  budgetShare: number, -- part of the mesh budget this chunk may fill up to (1 = all of it)
  preferRing: boolean, -- written into a free SealedRing slot when there is one (Phase 3b)
  overlay: number?, -- index of the chunk's second layer to build (Phase 4c.3); nil: the chunk
  state: RequestState,
  triangles: number,
  onDone: DoneCallback,
  order: number,
  waitedForBudget: boolean,
}

type Prepared = { request: Request, mesh: EditableMesh, data: ChunkData }

export type Stats = {
  queued: number,
  building: boolean,
  waitingForBudget: boolean,
  built: number,
  failed: number,
  cancelled: number,
  budgetWaits: number, -- requests that had to wait for room in the budget
  robloxRefusals: number, -- meshes Roblox refused (nil), tried again later
  dataSeconds: number,
  meshSeconds: number,
  bakeSeconds: number,
  partSeconds: number,
  ringWrites: number, -- chunks written into the sealed ring instead of baked
  ringSeconds: number,
  chunksPerSecond: number, -- over the last few seconds
  lastFailure: string?,
  workersReady: number, -- ChunkWorkers ready to take jobs (Phase 4a.1)
  computing: number, -- chunk data being computed by the workers right now
  workerChunks: number, -- chunk data computed by the workers since the start
  workerFailures: number, -- jobs that failed or got no answer (computed on the main thread instead)
}

type Fields = {
  cache: Cache,
  queue: { Request },
  preparing: Request?,
  prepared: Prepared?,
  baking: Request?,
  running: boolean,
  order: number,
  usedThisFrame: number,
  expectedCpu: number,
  retryAt: number,
  heartbeat: RBXScriptConnection?,
  waitingForBudget: boolean,
  built: number,
  failed: number,
  cancelled: number,
  budgetWaits: number,
  robloxRefusals: number,
  dataSeconds: number,
  meshSeconds: number,
  bakeSeconds: number,
  partSeconds: number,
  ringWrites: number,
  ringSeconds: number,
  recentBuilds: { number },
  lastFailure: string?,
  frame: number, -- frames since the start (stage 0 runs once per frame)
  sentFrame: number,
  computing: { [string]: boolean }, -- cache keys being computed by the workers
  computingCount: number,
  serialKeys: { [string]: boolean }, -- keys the workers could not compute: done in stage 1
  workerChunks: number,
  workerFailures: number,
}

local ChunkScheduler = {}
ChunkScheduler.__index = ChunkScheduler

export type ChunkScheduler = typeof(setmetatable({} :: Fields, ChunkScheduler))

-- Lua time per frame for chunk data and meshes (seconds). With the workers running only the meshes
-- are built here; computing one chunk of 32 x 32 on the main thread takes about 5 ms (generator v2).
ChunkScheduler.FRAME_BUDGET = 0.006
-- Most urgent requests whose data the workers compute ahead (stage 0).
ChunkScheduler.DATA_AHEAD = 8
local RATE_WINDOW = 3 -- seconds averaged for chunks per second
local ROBLOX_RETRY_DELAY = 0.25 -- seconds before trying again when Roblox refuses a mesh
local MIN_SKIRT = 0.5 -- studs: a skirt cut shorter than this to fit the mesh limit is not worth it
local SLOW_CALL = 0.05 -- seconds: a single step longer than this is reported (diagnosis, Phase 3)
local SLOW_WAIT = 1 -- seconds: a bake or part creation that waits longer than this is reported

-- A chunk part, or a second-layer part (Phase 4c.3), placed where it goes.
local SeaRenderer = require(script.Parent.SeaRenderer)
local function placeFor(request: Request, data: ChunkData, part: MeshPart)
  local overlay = request.overlay
  if overlay ~= nil then
    SeaRenderer.unregister(part) -- a sealed slot may previously have owned ground and water
    MeshBuilder.placeOverlay(request.definition, data, part, overlay)
  else
    MeshBuilder.placePart(request.definition, data, part)
    SeaRenderer.register(part, request.definition, data)
  end
end

-- Whether the data has what the request builds (a layer that is not there cannot be built).
local function hasLayer(request: Request, data: ChunkData): boolean
  return request.overlay == nil or data.overlays[request.overlay :: number] ~= nil
end

local function noteCall(label: string, seconds: number, limit: number?)
  if seconds > (limit or SLOW_CALL) then
    warn(string.format("[Planets] slow call: %s took %.0f ms", label, seconds * 1000))
  end
end

local function notify(request: Request, part: MeshPart?, reason: string?)
  local ok, message = pcall(request.onDone, part, reason)
  if not ok then
    warn("[Planets][ChunkScheduler] the receiver of chunk " .. request.address.key .. " failed: " .. tostring(message))
    if part then
      if SealedRing.owns(part) then
        SealedRing.release(part)
      else
        part:Destroy()
        MeshBudget.releaseBaked(request.triangles)
      end
    end
  end
end

-- While the workers run, a request is prepared only once its data is in the cache, or when its
-- data has to be computed on the main thread after a worker problem.
local function dataReady(self: ChunkScheduler, request: Request): boolean
  return self.cache:has(request.key) or self.serialKeys[request.key] == true
end

local function requeue(self: ChunkScheduler, request: Request)
  request.state = "queued"
  table.insert(self.queue, request)
end

local function failRequest(self: ChunkScheduler, request: Request, reason: string)
  request.state = "failed"
  self.failed += 1
  self.lastFailure = reason
  notify(request, nil, reason)
end

-- Removes and returns the most urgent queued request that fits in the mesh budget; drops cancelled
-- ones on the way. Second result: true when requests were left out because the budget is full.
local function popBest(self: ChunkScheduler): (Request?, boolean)
  local queue = self.queue
  local best: Request? = nil
  local bestIndex = 0
  local leftOut = false
  local waitForData = ChunkWorkers.isReady()
  local i = 1
  while i <= #queue do
    local request = queue[i]
    if request.state ~= "queued" then
      queue[i] = queue[#queue]
      queue[#queue] = nil
    elseif waitForData and not dataReady(self, request) then
      i += 1 -- its data is on the way (stage 0)
    else
      local current = best
      if
        current == nil
        or request.priority < current.priority
        or (request.priority == current.priority and request.order < current.order)
      then
        if
          (request.preferRing and SealedRing.hasFree())
          or MeshBudget.canReserveBaked(request.triangles, request.budgetShare)
        then
          best = request
          bestIndex = i
        elseif request.overlay == nil then
          leftOut = true
          if not request.waitedForBudget then
            request.waitedForBudget = true
            self.budgetWaits += 1
          end
        end
      end
      i += 1
    end
  end
  if best then
    queue[bestIndex] = queue[#queue]
    queue[#queue] = nil
  end
  return best, leftOut
end

function ChunkScheduler.new(cache: Cache): ChunkScheduler
  local fields: Fields = {
    cache = cache,
    queue = {},
    preparing = nil,
    prepared = nil,
    baking = nil,
    running = true,
    order = 0,
    usedThisFrame = 0,
    expectedCpu = 0.005,
    retryAt = 0,
    heartbeat = nil,
    waitingForBudget = false,
    built = 0,
    failed = 0,
    cancelled = 0,
    budgetWaits = 0,
    robloxRefusals = 0,
    dataSeconds = 0,
    meshSeconds = 0,
    bakeSeconds = 0,
    partSeconds = 0,
    ringWrites = 0,
    ringSeconds = 0,
    recentBuilds = {},
    lastFailure = nil,
    frame = 0,
    sentFrame = -1,
    computing = {},
    computingCount = 0,
    serialKeys = {},
    workerChunks = 0,
    workerFailures = 0,
  }
  local self = setmetatable(fields, ChunkScheduler)
  self.heartbeat = RunService.Heartbeat:Connect(function()
    self.usedThisFrame = 0
    self.frame += 1
  end)
  task.spawn(function()
    self:prepareLoop()
  end)
  task.spawn(function()
    self:bakeLoop()
  end)
  return self
end

function ChunkScheduler.request(
  self: ChunkScheduler,
  definition: Definition,
  address: Address,
  mode: ColorMode,
  priority: number,
  onDone: DoneCallback,
  skirtDepth: number?,
  budgetShare: number?,
  preferRing: boolean?,
  options: RequestOptions?
): Request
  self.order += 1
  local request: Request = {
    definition = definition,
    address = address,
    key = ChunkCache.keyFor(definition, address),
    mode = mode,
    skirtDepth = skirtDepth,
    priority = priority,
    budgetShare = budgetShare or 1,
    preferRing = preferRing == true and definition.cellsPerChunk == SealedRing.CELLS,
    overlay = if options then options.overlay else nil,
    state = "queued",
    triangles = if options and options.triangles
      then options.triangles
      else MeshBuilder.triangleCount(definition.cellsPerChunk, skirtDepth ~= nil and skirtDepth > 0),
    onDone = onDone,
    order = self.order,
    waitedForBudget = false,
  }
  table.insert(self.queue, request)
  return request
end

local function moreUrgent(a: Request, b: Request): boolean
  return a.priority < b.priority or (a.priority == b.priority and a.order < b.order)
end

-- Stage 0: the DATA_AHEAD most urgent queued requests get their data from the workers when it is
-- missing. Only those few: the quadtree cancels and asks again all the time, and data computed far
-- ahead would mostly be thrown away (measured on 22 nov: three times more than used, and the extra
-- garbage slowed the game). Each result goes into the cache; a failed or lost job marks its key
-- for stage 1.
function ChunkScheduler.sendToWorkers(self: ChunkScheduler)
  if self.sentFrame == self.frame then
    return
  end
  self.sentFrame = self.frame
  local room = ChunkWorkers.room()
  if room <= 0 then
    return
  end
  -- the most urgent queued requests that could be built now (as popBest picks them), in order
  local ahead = ChunkScheduler.DATA_AHEAD
  local top: { Request } = table.create(ahead)
  local ringFree = SealedRing.hasFree()
  for _, request in self.queue do
    if
      request.state == "queued"
      and ((request.preferRing and ringFree) or MeshBudget.canReserveBaked(request.triangles, request.budgetShare))
    then
      local count = #top
      if count < ahead or moreUrgent(request, top[count]) then
        local at = count + 1
        while at > 1 and moreUrgent(request, top[at - 1]) do
          at -= 1
        end
        table.insert(top, at, request)
        if #top > ahead then
          top[#top] = nil
        end
      end
    end
  end
  for _, chosen in top do
    if room <= 0 then
      return
    end
    local key = chosen.key
    if self.computing[key] or self.serialKeys[key] or self.cache:has(key) then
      continue
    end
    room -= 1
    self.computing[key] = true
    self.computingCount += 1
    local sent = ChunkWorkers.compute(chosen.definition, chosen.address, function(data: ChunkData?, problem: string?)
      if self.computing[key] then
        self.computing[key] = nil
        self.computingCount -= 1
      end
      if data then
        self.cache:put(key, data)
        self.workerChunks += 1
      else
        self.serialKeys[key] = true
        self.workerFailures += 1
        self.lastFailure = "worker: " .. tostring(problem)
      end
    end)
    if not sent then
      self.computing[key] = nil
      self.computingCount -= 1
      return
    end
  end
end

-- A queued request is dropped; one being prepared or baked is thrown away when that step ends.
function ChunkScheduler.cancel(self: ChunkScheduler, request: Request)
  if request.state == "queued" or request.state == "building" then
    request.state = "cancelled"
    self.cancelled += 1
  end
end

-- Sealed ring: the chunk's data goes into a slot's sealed mesh and the slot's part is handed over
-- at once (no live mesh, no bake, no room in the baked budget).
function ChunkScheduler.fillRing(self: ChunkScheduler, request: Request, slot: SealedRing.Slot)
  request.state = "building"
  local ok, problem = pcall(function()
    local cpuStart = os.clock()
    local data = self.cache:getOrGenerate(request.definition, request.address)
    self.serialKeys[request.key] = nil
    local dataDone = os.clock()
    self.dataSeconds += dataDone - cpuStart
    noteCall("chunk data " .. request.address.key, dataDone - cpuStart)
    if not hasLayer(request, data) then
      SealedRing.releaseSlot(slot)
      failRequest(self, request, "no such layer")
      return
    end
    local skirt = request.skirtDepth
    if skirt and skirt > 0 then
      skirt = MeshBuilder.skirtFor(data, skirt)
    end
    local part = SealedRing.write(slot, request.definition, data, request.mode, skirt, request.overlay)
    placeFor(request, data, part)
    local writeDone = os.clock()
    self.ringSeconds += writeDone - dataDone
    noteCall("ring write " .. request.address.key, writeDone - dataDone)
    self.usedThisFrame += writeDone - cpuStart
    request.state = "done"
    self.built += 1
    self.ringWrites += 1
    table.insert(self.recentBuilds, os.clock())
    notify(request, part, nil)
  end)
  if not ok then
    warn("[Planets][ChunkScheduler] writing chunk " .. request.address.key .. " into the ring failed: " .. tostring(problem))
    if request.state == "building" then
      SealedRing.releaseSlot(slot)
      failRequest(self, request, tostring(problem))
    end
  end
end

-- Stage 1: data and mesh for one request. Returns the prepared chunk, or nil when the request
-- failed, was cancelled, went back to the queue or went into the sealed ring.
function ChunkScheduler.prepare(self: ChunkScheduler, request: Request): Prepared?
  if self.usedThisFrame > 0 and self.usedThisFrame + self.expectedCpu > ChunkScheduler.FRAME_BUDGET then
    RunService.Heartbeat:Wait()
  end
  if request.state ~= "queued" then
    return nil -- cancelled while waiting for the frame
  end
  if request.preferRing then
    local slot = SealedRing.acquire()
    if slot then
      self:fillRing(request, slot)
      return nil
    end
  end
  if not MeshBudget.reserveBaked(request.triangles) then
    requeue(self, request)
    return nil
  end
  request.state = "building"
  local holdsBaked = true
  local holdsLive = false
  local mesh: EditableMesh? = nil

  local function giveBack()
    if mesh then
      mesh:Destroy()
      mesh = nil
    end
    if holdsLive then
      MeshBudget.releaseLive()
      holdsLive = false
    end
    if holdsBaked then
      MeshBudget.releaseBaked(request.triangles)
      holdsBaked = false
    end
  end

  local ok, result = pcall(function(): Prepared?
    local cpuStart = os.clock()
    local data = self.cache:getOrGenerate(request.definition, request.address)
    self.serialKeys[request.key] = nil
    local dataDone = os.clock()
    self.dataSeconds += dataDone - cpuStart
    noteCall("chunk data " .. request.address.key, dataDone - cpuStart)
    local skirt = request.skirtDepth or 0
    if skirt > 0 then
      -- as deep as this chunk's own relief needs (Phase 4a.1)
      skirt = MeshBuilder.skirtFor(data, skirt)
    end
    if skirt > 0 and data.extent + 2 * skirt > MeshBuilder.MAX_EXTENT then
      -- a shallower skirt so the mesh still fits Roblox's limit (coarse chunks, Phase 3)
      skirt = (MeshBuilder.MAX_EXTENT - data.extent) / 2
      if skirt < MIN_SKIRT then
        skirt = math.huge -- no room left even for a thin skirt: too large
      end
    end
    if data.extent + 2 * skirt > MeshBuilder.MAX_EXTENT then
      self.usedThisFrame += dataDone - cpuStart
      giveBack()
      failRequest(self, request, "too large")
      return nil
    end
    if not hasLayer(request, data) then
      self.usedThisFrame += dataDone - cpuStart
      giveBack()
      failRequest(self, request, "no such layer")
      return nil
    end
    holdsLive = MeshBudget.acquireLive()
    if not holdsLive then
      giveBack()
      requeue(self, request)
      return nil
    end
    local built = MeshBuilder.buildMesh(request.definition, data, request.mode, if skirt > 0 then skirt else nil, request.overlay)
    mesh = built
    local meshDone = os.clock()
    self.meshSeconds += meshDone - dataDone
    noteCall("build mesh " .. request.address.key, meshDone - dataDone)
    self.usedThisFrame += meshDone - cpuStart
    self.expectedCpu = self.expectedCpu * 0.8 + (meshDone - cpuStart) * 0.2
    if built == nil then
      -- Roblox has no room for one more mesh right now: try again a bit later
      MeshBudget.noteRobloxRefusal()
      self.robloxRefusals += 1
      giveBack()
      requeue(self, request)
      self.retryAt = os.clock() + ROBLOX_RETRY_DELAY
      return nil
    end
    return { request = request, mesh = built :: EditableMesh, data = data }
  end)

  if ok then
    return result
  end
  warn("[Planets][ChunkScheduler] preparing chunk " .. request.address.key .. " failed: " .. tostring(result))
  giveBack()
  if request.state == "building" then
    failRequest(self, request, tostring(result))
  end
  return nil
end

-- Stage 2: bake a prepared chunk and make its part.
function ChunkScheduler.finish(self: ChunkScheduler, item: Prepared)
  local request = item.request
  local mesh: EditableMesh? = item.mesh
  local holdsBaked = true

  local function giveBack()
    if mesh then
      mesh:Destroy()
      mesh = nil
      MeshBudget.releaseLive()
    end
    if holdsBaked then
      MeshBudget.releaseBaked(request.triangles)
      holdsBaked = false
    end
  end

  if request.state == "cancelled" then
    giveBack()
    return
  end

  local ok, problem = pcall(function()
    local bakeStart = os.clock()
    local content, bakeError = MeshBuilder.bake(item.mesh)
    self.bakeSeconds += os.clock() - bakeStart
    noteCall("bake " .. request.address.key, os.clock() - bakeStart, SLOW_WAIT)
    local destroyStart = os.clock()
    item.mesh:Destroy()
    noteCall("destroy editable mesh " .. request.address.key, os.clock() - destroyStart)
    mesh = nil
    MeshBudget.releaseLive()
    if request.state == "cancelled" then
      giveBack()
      return
    end
    if content == nil then
      giveBack()
      failRequest(self, request, bakeError or "bake failed")
      return
    end

    local partStart = os.clock()
    local part, partError = MeshBuilder.makePart(content :: Content)
    self.partSeconds += os.clock() - partStart
    noteCall("make part " .. request.address.key, os.clock() - partStart, SLOW_WAIT)
    if request.state == "cancelled" then
      if part then
        part:Destroy()
      end
      giveBack()
      return
    end
    if part == nil then
      giveBack()
      failRequest(self, request, partError or "part failed")
      return
    end

    local placeStart = os.clock()
    placeFor(request, item.data, part :: MeshPart)
    noteCall("place part " .. request.address.key, os.clock() - placeStart)
    request.state = "done"
    holdsBaked = false -- the room now belongs to the receiver of the part
    self.built += 1
    table.insert(self.recentBuilds, os.clock())
    notify(request, part, nil)
  end)

  if not ok then
    warn("[Planets][ChunkScheduler] baking chunk " .. request.address.key .. " failed: " .. tostring(problem))
    giveBack()
    if request.state == "building" then
      failRequest(self, request, tostring(problem))
    end
  end
end

function ChunkScheduler.prepareLoop(self: ChunkScheduler)
  while self.running do
    self:sendToWorkers()
    if self.prepared ~= nil or os.clock() < self.retryAt then
      RunService.Heartbeat:Wait()
      continue
    end
    local request, leftOut = popBest(self)
    self.waitingForBudget = leftOut
    if request == nil then
      -- nothing queued, or nothing that fits: wait until something is asked for or released
      RunService.Heartbeat:Wait()
      continue
    end
    self.preparing = request
    local item = self:prepare(request)
    self.preparing = nil
    if item == nil and request.state == "queued" then
      -- Another builder may hold the live slots. Let it finish before retrying.
      RunService.Heartbeat:Wait()
    end
    if item then
      if self.running then
        self.prepared = item
      else
        item.mesh:Destroy()
        MeshBudget.releaseLive()
        MeshBudget.releaseBaked(request.triangles)
      end
    end
  end
end

function ChunkScheduler.bakeLoop(self: ChunkScheduler)
  while self.running do
    local item = self.prepared
    if item == nil then
      RunService.Heartbeat:Wait()
      continue
    end
    self.prepared = nil
    self.baking = item.request
    self:finish(item)
    self.baking = nil
  end
end

function ChunkScheduler.stats(self: ChunkScheduler): Stats
  local now = os.clock()
  local recent = self.recentBuilds
  local keep = 0
  for _, at in recent do
    if now - at <= RATE_WINDOW then
      keep += 1
      recent[keep] = at
    end
  end
  for i = #recent, keep + 1, -1 do
    recent[i] = nil
  end
  local queued = 0
  for _, request in self.queue do
    if request.state == "queued" then
      queued += 1
    end
  end
  return {
    queued = queued,
    building = self.preparing ~= nil or self.prepared ~= nil or self.baking ~= nil,
    waitingForBudget = self.waitingForBudget,
    built = self.built,
    failed = self.failed,
    cancelled = self.cancelled,
    budgetWaits = self.budgetWaits,
    robloxRefusals = self.robloxRefusals,
    dataSeconds = self.dataSeconds,
    meshSeconds = self.meshSeconds,
    bakeSeconds = self.bakeSeconds,
    partSeconds = self.partSeconds,
    ringWrites = self.ringWrites,
    ringSeconds = self.ringSeconds,
    chunksPerSecond = keep / RATE_WINDOW,
    lastFailure = self.lastFailure,
    workersReady = ChunkWorkers.stats().ready,
    computing = self.computingCount,
    workerChunks = self.workerChunks,
    workerFailures = self.workerFailures,
  }
end

function ChunkScheduler.destroy(self: ChunkScheduler)
  self.running = false
  local connection = self.heartbeat
  if connection then
    connection:Disconnect()
    self.heartbeat = nil
  end
  for _, request in self.queue do
    self:cancel(request)
  end
  table.clear(self.queue)
  local item = self.prepared
  if item then
    self.prepared = nil
    item.mesh:Destroy()
    MeshBudget.releaseLive()
    MeshBudget.releaseBaked(item.request.triangles)
  end
end

return ChunkScheduler
