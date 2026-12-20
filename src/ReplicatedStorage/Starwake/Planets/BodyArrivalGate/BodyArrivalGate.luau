--!strict
-- Phase 10b.4c: geometric arrival evaluation, never a physics trigger.
-- The caller must supply its own maximum nominal surface gap.
local World=require(script.Parent.PlanetWorld)
local Frames=require(script.Parent.CoordinateFrames)
local Gate={}

local function vector(v:any):boolean
 return typeof(v)=="Vector3" and v.X==v.X and v.Y==v.Y and v.Z==v.Z
  and math.max(math.abs(v.X),math.abs(v.Y),math.abs(v.Z))<=Frames.MAX_LOCAL_DISTANCE
end

function Gate.evaluate(snapshot:any,route:any,position:any,velocity:any,maxGap:any):(any?,string?)
 if not vector(position) or not vector(velocity) then return nil,"Estado físico inválido" end
 if type(maxGap)~="number" or maxGap~=maxGap or maxGap<0
  or maxGap>Frames.MAX_LOCAL_DISTANCE then return nil,"Umbral de llegada inválido" end
 local valid,reason=World.validateCatalog(snapshot)
 if not valid then return nil,reason end
 if type(route)~="table" or route.revision~=snapshot.revision
  or type(route.targetIndex)~="number" or route.targetIndex%1~=0
  or route.targetIndex<2 or not snapshot.planets[route.targetIndex]
  or route.targetIdentity~=snapshot.planets[route.targetIndex].identity then
  return nil,"Ruta desactualizada"
 end
 local scene,sceneReason=World.sceneFrame(snapshot)
 if not scene then return nil,sceneReason end
 local nearestIndex:number?=nil
 local nearestGap=math.huge
 local targetCenter:Vector3?=nil
 local targetDistance=0
 local targetGap=0
 for index,record in snapshot.planets do
  local origin=record.origin
  local logical=Frames.position(origin.sx,origin.sy,origin.sz,origin.x,origin.y,origin.z)
  local center=Frames.toLocal(scene,logical)
  local distance=(position-center).Magnitude
  local gap=distance-record.radius
  if gap<nearestGap then nearestGap=gap; nearestIndex=index end
  if index==route.targetIndex then
   targetCenter=center
   targetDistance=distance
   targetGap=gap
  end
 end
 if not targetCenter then return nil,"Centro de destino no encontrado" end
 local radial=if targetDistance>0 then (position-targetCenter):Dot(velocity)/targetDistance else 0
 local eligible=nearestIndex==route.targetIndex and targetGap>=0 and targetGap<=maxGap
 local status=if targetGap<0 then "Dentro de la esfera nominal"
  else if nearestIndex~=route.targetIndex then "Otro cuerpo es más cercano"
  else if targetGap>maxGap then "Fuera del umbral de llegada" else "Candidato geométrico"
 return table.freeze({
  eligible=eligible,status=status,revision=snapshot.revision,
  targetIndex=route.targetIndex,nearestIndex=nearestIndex,
  centerInScene=targetCenter,distance=targetDistance,
  surfaceGap=targetGap,radialSpeed=radial,maxGap=maxGap,
 }),nil
end

return table.freeze(Gate)