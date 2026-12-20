--!strict
-- Server-owned route intent for one registered piloted ship.
-- This does not switch physical regions or move a ship.
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Starwake"):WaitForChild("Planets")
local Plan = require(shared:WaitForChild("BodyRoutePlan"))
local Gate = require(shared:WaitForChild("BodyArrivalGate"))
local Manifest = require(script.Parent:WaitForChild("BodyTransferManifest"))
local Preflight = require(script.Parent:WaitForChild("BodyHandoffPreflight"))
local WorldService = require(script.Parent:WaitForChild("PlanetWorldService"))
local ShipService = require(game:GetService("ServerScriptService"):WaitForChild("Starwake"):WaitForChild("Flight"):WaitForChild("ShipService"))
local Service = {}
local routes:{[Model]:any} = setmetatable({}, {__mode="k"}) :: any

local function pilotedRecord(player:Player):any?
 for _,record in ShipService.getRecords() do
  if record.Pilot == player then return record end
 end
 return nil
end

function Service.request(player:Player,index:any):any
 if type(index) ~= "number" or index % 1 ~= 0 or index < 1 then
  return {ok=false,reason="Índice de destino inválido"}
 end
 local snapshot = WorldService.snapshot()
 if not snapshot then return {ok=false,reason="Sistema planetario aún no publicado"} end
 local record = pilotedRecord(player)
 if not record or not record.Rig or not record.Rig.Root
  or not record.Ship:IsDescendantOf(workspace)
  or not record.Rig.Root:IsDescendantOf(workspace) then
  return {ok=false,reason="No pilotas una nave registrada en la escena"}
 end
 if index == 1 then
  routes[record.Ship] = nil
  return {ok=true,cancelled=true,revision=snapshot.revision}
 end
 if record.State ~= "Flying" then
  return {ok=false,reason="La nave debe estar en vuelo"}
 end
 local plan,reason = Plan.prepare(snapshot,index,record.Rig.Root.Position)
 if not plan then return {ok=false,reason=reason or "Destino inválido"} end
 local manifest,manifestReason=Manifest.capture(record,snapshot,plan)
 if not manifest then return {ok=false,reason=manifestReason or "Tripulación incompleta"} end
 routes[record.Ship] = {pilot=player,plan=plan}
 return {ok=true,route=plan,passengerCount=manifest.passengerCount}
end

function Service.current(ship:Model):any?
 local entry=routes[ship]
 if not entry then return nil end
 local snapshot=WorldService.snapshot()
 local record=ShipService.getRecord(ship)
 if not snapshot or not record or record.Pilot ~= entry.pilot or record.State ~= "Flying"
  or not record.Rig or not record.Rig.Root
  or not ship:IsDescendantOf(workspace) or not record.Rig.Root:IsDescendantOf(workspace)
  or snapshot.revision ~= entry.plan.revision
  or not snapshot.planets[entry.plan.targetIndex]
  or snapshot.planets[entry.plan.targetIndex].identity ~= entry.plan.targetIdentity then
  routes[ship]=nil
  return nil
 end
 return entry.plan
end

function Service.manifest(ship:Model):(any?,string?)
 local plan=Service.current(ship)
 if not plan then return nil,"Nave sin ruta vigente" end
 local snapshot=WorldService.snapshot()
 local record=ShipService.getRecord(ship)
 if not snapshot or not record then return nil,"Nave o catálogo no disponible" end
 return Manifest.capture(record,snapshot,plan)
end

-- Server-only observations. The caller supplies the approach envelope;
-- no automatic travel threshold or physical switch is chosen here.
function Service.arrival(ship:Model,maxGap:number):(any?,string?)
 local route=Service.current(ship)
 if not route then return nil,"Nave sin ruta vigente" end
 local snapshot=WorldService.snapshot()
 local record=ShipService.getRecord(ship)
 if not snapshot or not record or not record.Rig or not record.Rig.Root then
  return nil,"Nave o catálogo no disponible"
 end
 return Gate.evaluate(snapshot,route,record.Rig.Root.Position,
  record.Rig.Root.AssemblyLinearVelocity,maxGap)
end

function Service.preflight(ship:Model,maxGap:number,aux:any):(any?,string?)
 local arrival,reason=Service.arrival(ship,maxGap)
 if not arrival then return nil,reason end
 if not arrival.eligible then return nil,arrival.status end
 local route=Service.current(ship)
 local snapshot=WorldService.snapshot()
 local manifest,manifestReason=Service.manifest(ship)
 if not route or not snapshot or not manifest then
  return nil,manifestReason or "Ruta o grupo desactualizado"
 end
 return Preflight.prepare(snapshot,route,manifest,arrival,aux)
end

function Service.clearForPlayer(player:Player)
 for ship,entry in routes do
  if entry.pilot == player then routes[ship]=nil end
 end
end

return table.freeze(Service)