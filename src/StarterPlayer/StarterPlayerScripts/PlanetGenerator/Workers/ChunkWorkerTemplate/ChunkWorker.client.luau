--!strict
--[[
  ChunkWorker - Planet Generator
  Etapa 7 - Presupuesto e hilos (worker)
]]

--[[
  ChunkWorker · Planet Generator (player, one copy per Actor)

  Computes chunk data in parallel (Phase 4a.1, approved by Miguel on 22 nov). ChunkWorkers sends a
  job with the planet's identity and parameters and the chunk address; the data is computed off
  the main thread with ChunkGenerator (the same code as on the main thread, so the result is the
  same bit for bit) and sent back through the Actor's "Results" event.

  Each worker keeps the last planet records it was asked for (RECORD_LIMIT), so the coast
  calibration of a planet runs once per worker.

  The template in the place stays disabled; ChunkWorkers enables each copy it makes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkAddress = require(Shared:WaitForChild("ChunkAddress"))
local ChunkGenerator = require(Shared:WaitForChild("ChunkGenerator"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))

type Definition = PlanetDefinition.Definition
type Params = PlanetDefinition.Params

local RECORD_LIMIT = 4 -- planet records kept (different planets or relief settings)

local actor = script:GetActor()
if actor == nil then
  error("ChunkWorker must run inside an Actor")
end
local results = actor:WaitForChild("Results") :: BindableEvent

local records: { [string]: Definition } = {}
local recordOrder: { string } = {}

local function recordFor(identity: string, params: Params): Definition
  local record = records[identity]
  if record then
    return record
  end
  local made = PlanetDefinition.new(params)
  if made.identity ~= identity then
    error("planet record does not match its identity (" .. made.identity .. ")")
  end
  records[identity] = made
  table.insert(recordOrder, identity)
  if #recordOrder > RECORD_LIMIT then
    local oldest = table.remove(recordOrder, 1)
    if oldest then
      records[oldest] = nil
    end
  end
  return made
end

actor:BindToMessageParallel(
  "Generate",
  function(jobId: number, identity: string, params: Params, cells: number, face: number, level: number, x: number, y: number)
    local ok, result = pcall(function()
      local definition = PlanetDefinition.withCells(recordFor(identity, params), cells)
      return ChunkGenerator.generate(definition, ChunkAddress.new(face, level, x, y))
    end)
    task.synchronize()
    if ok then
      results:Fire(jobId, result, nil)
    else
      results:Fire(jobId, nil, tostring(result))
    end
  end
)

actor:SetAttribute("Ready", true)
