--!strict
--[[
  ChunkWorkers · Planet Generator
  Etapa 7 - Presupuesto e hilos (player)

  Chunk data computed in parallel (Phase 4a.1, approved by Miguel on 22 nov after a short test:
  96 chunks of 32 × 32 took 0.18 s over four Actors instead of 3.71 s on the main thread, with
  the same data bit for bit, and the main thread spent about 0.01 ms per chunk).

  WORKER_COUNT copies of the ChunkWorker template (an Actor with a disabled LocalScript, in the
  "Workers" folder) are made at start, each with its own "Results" event. A job goes to the ready
  worker with the fewest jobs in hand. The main thread only sends the job and receives the data.

  ChunkScheduler sends the most urgent chunks whose data is not in the cache yet and keeps each
  result in the cache. Until a worker is ready, or when a job fails or gets lost, the scheduler
  computes on the main thread as before.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkAddress = require(Shared:WaitForChild("ChunkAddress"))
local ChunkGenerator = require(Shared:WaitForChild("ChunkGenerator"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))

type Address = ChunkAddress.Address
type ChunkData = ChunkGenerator.ChunkData
type Definition = PlanetDefinition.Definition
type Params = PlanetDefinition.Params

export type DoneCallback = (data: ChunkData?, problem: string?) -> ()

export type Stats = {
  workers: number, -- workers made
  ready: number, -- workers that answered they are ready
  inFlight: number, -- jobs sent and not answered yet
  maxInFlight: number,
  sent: number,
  done: number,
  failed: number, -- jobs that came back with an error
  lost: number, -- jobs with no answer after JOB_TIMEOUT
  lastProblem: string?,
}

type Worker = {
  actor: Actor,
  ready: boolean,
  inHand: number,
}

type Job = {
  worker: Worker,
  sentAt: number,
  onDone: DoneCallback,
}

local ChunkWorkers = {}

ChunkWorkers.WORKER_COUNT = 4 -- Miguel, 22 nov
ChunkWorkers.MAX_IN_FLIGHT = 12 -- jobs sent and not answered yet, over all workers
local READY_TIMEOUT = 15 -- seconds a worker may take to start before it is left out
local JOB_TIMEOUT = 5 -- seconds without an answer before a job counts as lost

local workers: { Worker } = {}
local jobs: { [number]: Job } = {}
local nextJob = 0
local inFlight = 0
local started = false
local readyCount = 0
local counters = { maxInFlight = 0, sent = 0, done = 0, failed = 0, lost = 0 }
local lastProblem: string? = nil

-- Parameters of each planet record, made once (the record is frozen and lives as long as it is used).
local paramsByDefinition: { [Definition]: Params } = setmetatable({}, { __mode = "k" }) :: any

local function finishJob(jobId: number): Job?
  local job = jobs[jobId]
  if job == nil then
    return nil -- already counted as lost
  end
  jobs[jobId] = nil
  job.worker.inHand -= 1
  inFlight -= 1
  return job
end

local function onResult(jobId: number, data: ChunkData?, problem: string?)
  local job = finishJob(jobId)
  if job == nil then
    return
  end
  if data then
    counters.done += 1
  else
    counters.failed += 1
    lastProblem = problem or "no data"
    warn("[Planets][ChunkWorkers] a worker could not compute a chunk: " .. tostring(lastProblem))
  end
  local ok, message = pcall(job.onDone, data, if data then nil else lastProblem)
  if not ok then
    warn("[Planets][ChunkWorkers] the receiver of a chunk failed: " .. tostring(message))
  end
end

-- Jobs with no answer for too long are given up, so their chunks are computed on the main thread.
local function sweepLost()
  local now = os.clock()
  for jobId, job in jobs do
    if now - job.sentAt > JOB_TIMEOUT then
      finishJob(jobId)
      counters.lost += 1
      lastProblem = "no answer"
      local ok, message = pcall(job.onDone, nil, "no answer")
      if not ok then
        warn("[Planets][ChunkWorkers] the receiver of a chunk failed: " .. tostring(message))
      end
    end
  end
end

-- Makes the workers (once). They start in the background; isReady says when one can take jobs.
function ChunkWorkers.start()
  if started then
    return
  end
  started = true
  local template = script.Parent:WaitForChild("Workers"):WaitForChild("ChunkWorkerTemplate") :: Actor
  local folder = Instance.new("Folder")
  folder.Name = "RunningWorkers"
  folder.Parent = script.Parent
  for index = 1, ChunkWorkers.WORKER_COUNT do
    local actor = template:Clone()
    actor.Name = "ChunkWorker" .. index
    local results = Instance.new("BindableEvent")
    results.Name = "Results"
    results.Parent = actor
    local worker: Worker = { actor = actor, ready = false, inHand = 0 }
    table.insert(workers, worker)
    results.Event:Connect(onResult)
    actor.Parent = folder
    local workerScript = actor:FindFirstChild("ChunkWorker")
    if workerScript and workerScript:IsA("LocalScript") then
      workerScript.Enabled = true
    else
      warn("[Planets][ChunkWorkers] the worker template has no ChunkWorker script")
    end
    task.spawn(function()
      local waitedFrom = os.clock()
      while actor:GetAttribute("Ready") ~= true do
        if os.clock() - waitedFrom > READY_TIMEOUT then
          warn("[Planets][ChunkWorkers] worker " .. index .. " did not start; chunks are computed on the main thread")
          return
        end
        task.wait(0.1)
      end
      worker.ready = true
      readyCount += 1
    end)
  end
  RunService.Heartbeat:Connect(function()
    if inFlight > 0 then
      sweepLost()
    end
  end)
end

function ChunkWorkers.isReady(): boolean
  return readyCount > 0
end

-- Jobs that can be sent right now.
function ChunkWorkers.room(): number
  if readyCount == 0 then
    return 0
  end
  return math.max(0, ChunkWorkers.MAX_IN_FLIGHT - inFlight)
end

-- Sends one chunk to the ready worker with the fewest jobs in hand. onDone gets the data, or nil
-- and the problem (computed nothing, or no answer). False when there is no room or no worker.
function ChunkWorkers.compute(definition: Definition, address: Address, onDone: DoneCallback): boolean
  if ChunkWorkers.room() <= 0 then
    return false
  end
  local chosen: Worker? = nil
  for _, worker in workers do
    if worker.ready and (chosen == nil or worker.inHand < (chosen :: Worker).inHand) then
      chosen = worker
    end
  end
  if chosen == nil then
    return false
  end
  local params = paramsByDefinition[definition]
  if params == nil then
    local made = PlanetDefinition.paramsOf(definition)
    paramsByDefinition[definition] = made
    params = made
  end
  nextJob += 1
  local jobId = nextJob
  jobs[jobId] = { worker = chosen, sentAt = os.clock(), onDone = onDone }
  chosen.inHand += 1
  inFlight += 1
  counters.sent += 1
  counters.maxInFlight = math.max(counters.maxInFlight, inFlight)
  chosen.actor:SendMessage(
    "Generate",
    jobId,
    definition.identity,
    params,
    definition.cellsPerChunk,
    address.face,
    address.level,
    address.x,
    address.y
  )
  return true
end

function ChunkWorkers.stats(): Stats
  return {
    workers = #workers,
    ready = readyCount,
    inFlight = inFlight,
    maxInFlight = counters.maxInFlight,
    sent = counters.sent,
    done = counters.done,
    failed = counters.failed,
    lost = counters.lost,
    lastProblem = lastProblem,
  }
end

return ChunkWorkers
