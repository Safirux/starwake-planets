--!strict
-- Phase 10b.4a: an advisory route to a canonical body.
-- No transfer, physics move, or surface activation occurs here.
local World = require(script.Parent.PlanetWorld)
local Frames = require(script.Parent.CoordinateFrames)
local Plan = {}
Plan.SCHEMA = 1

local function finiteVector(v:any):boolean
 return typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z
  and math.max(math.abs(v.X),math.abs(v.Y),math.abs(v.Z)) <= Frames.MAX_LOCAL_DISTANCE
end

function Plan.prepare(snapshot:any,targetIndex:any,shipPosition:any):(any?,string?)
 if type(targetIndex) ~= "number" or targetIndex % 1 ~= 0 or targetIndex < 2 then
  return nil,"Destino inválido"
 end
 if not finiteVector(shipPosition) then return nil,"Posición de nave inválida" end
 local target,reason = World.resolve(snapshot,targetIndex)
 if not target then return nil,reason end
 local scene,sceneReason = World.sceneFrame(snapshot)
 if not scene then return nil,sceneReason end
 local body,bodyReason = World.frame(snapshot,targetIndex)
 if not body then return nil,bodyReason end
 local center = Frames.toLocal(scene,body.origin)
 local displacement = center - shipPosition
 local distance = displacement.Magnitude
 local record = snapshot.planets[targetIndex]
 return table.freeze({
  schema=Plan.SCHEMA,revision=snapshot.revision,
  targetIndex=targetIndex,targetId=record.id,targetName=record.name,
  targetIdentity=record.identity,targetFrameId=body.id,
  centerInScene=center,distance=distance,
  direction=if distance > 0 then displacement / distance else Vector3.zero,
  radius=target.radius,
 }),nil
end

return table.freeze(Plan)