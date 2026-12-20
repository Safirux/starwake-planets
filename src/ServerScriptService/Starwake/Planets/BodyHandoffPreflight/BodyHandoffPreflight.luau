--!strict
-- Phase 10b.4c: all-or-nothing dry run for a future physical coordinator.
-- No Model:PivotTo, region transfer, or camera write is performed here.
local shared=game:GetService("ReplicatedStorage"):WaitForChild("Starwake"):WaitForChild("Planets")
local World=require(shared:WaitForChild("PlanetWorld"))
local Rebase=require(shared:WaitForChild("SceneRebase"))
local Preflight={}

function Preflight.prepare(snapshot:any,route:any,manifest:any,arrival:any,aux:any):(any?,string?)
 if type(snapshot)~="table" or type(route)~="table" or type(manifest)~="table"
  or type(arrival)~="table" or arrival.eligible~=true
  or type(snapshot.planets)~="table" or not snapshot.planets[route.targetIndex]
  or snapshot.planets[route.targetIndex].identity~=route.targetIdentity
  or snapshot.revision~=route.revision or manifest.revision~=snapshot.revision
  or arrival.revision~=snapshot.revision or arrival.targetIndex~=route.targetIndex
  or manifest.targetIndex~=route.targetIndex or manifest.targetFrameId~=route.targetFrameId then
  return nil,"Llegada, ruta o grupo no coinciden"
 end
 if type(aux)~="table" or aux.flightReady~=true or aux.terrainReady~=true
  or aux.crewComplete~=true or aux.projectilesComplete~=true
  or typeof(aux.camera)~="CFrame" or typeof(aux.focus)~="CFrame"
  or type(aux.histories)~="table" or type(aux.projectiles)~="table"
  or type(aux.projectileModels)~="table" then
  return nil,"Dependencias físicas y visuales incompletas"
 end
 local source,sourceError=World.sceneFrame(snapshot)
 if not source then return nil,sourceError end
 local destination,destinationError=World.frame(snapshot,route.targetIndex)
 if not destination then return nil,destinationError end
 if manifest.sourceFrameId~=source.id or destination.id~=route.targetFrameId
  or type(manifest.memberIds)~="table" or type(manifest.states)~="table"
  or type(manifest.models)~="table" then return nil,"Marcos o miembros incompletos" end
 local entities={}
 local memberIds={}
 for _,id in manifest.memberIds do
  if type(id)~="string" or id=="" or entities[id]~=nil
   or not manifest.states[id] or not manifest.models[id] then
   return nil,"Miembro de tripulación incompleto"
  end
  entities[id]=manifest.states[id]
  table.insert(memberIds,id)
 end
 if #memberIds<2 or memberIds[1]~=manifest.shipId then
  return nil,"Faltan nave o piloto"
 end
 for id in manifest.states do
  if entities[id]==nil then return nil,"Estado de grupo no registrado" end
 end
 local projectileIds={}
 for id,state in aux.projectiles do
  if type(id)~="string" or id=="" or entities[id]~=nil
   or not aux.projectileModels[id] then
   return nil,"Proyectil duplicado o incompleto"
  end
  entities[id]=state
  table.insert(projectileIds,id)
 end
 table.sort(projectileIds)
 local histories={}
 for id in entities do
  if type(aux.histories[id])~="table" then
   return nil,"Falta historial de entidad: "..id
  end
  histories[id]=aux.histories[id]
 end
 local ok,prepared=pcall(Rebase.prepare,source,destination,{
  camera=aux.camera,focus=aux.focus,entities=entities,histories=histories,
 })
 if not ok then return nil,"No se pudo transformar el grupo completo" end
 return table.freeze({
  dryRun=true,revision=snapshot.revision,targetIndex=route.targetIndex,
  sourceFrameId=source.id,targetFrameId=destination.id,
  memberIds=memberIds,projectileIds=projectileIds,
  models=manifest.models,projectileModels=aux.projectileModels,
  relativeToShip=manifest.relativeToShip,prepared=prepared,
 }),nil
end

return table.freeze(Preflight)