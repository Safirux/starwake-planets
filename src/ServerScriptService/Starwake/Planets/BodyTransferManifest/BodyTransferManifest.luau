--!strict
-- Read-only manifest of a piloted ship and every seated player character.
-- The future physical coordinator must also handle camera, terrain and histories.
local Players=game:GetService("Players")
local shared=game:GetService("ReplicatedStorage"):WaitForChild("Starwake"):WaitForChild("Planets")
local Frames=require(shared:WaitForChild("CoordinateFrames"))
local World=require(shared:WaitForChild("PlanetWorld"))
local Manifest={}

function Manifest.capture(record:any,snapshot:any,route:any):(any?,string?)
 if not record or not record.Ship or not record.Rig or not record.Rig.Root
  or not record.Pilot or type(record.ShipId)~="string" or record.ShipId=="" then
  return nil,"Nave o piloto incompleto"
 end
 local root=record.Rig.Root
 if not record.Ship:IsDescendantOf(workspace) or not root:IsDescendantOf(workspace) then
  return nil,"Nave fuera de la escena"
 end
 if type(snapshot)~="table" or type(snapshot.planets)~="table"
  or type(route)~="table" or route.revision~=snapshot.revision
  or not snapshot.planets[route.targetIndex]
  or snapshot.planets[route.targetIndex].identity~=route.targetIdentity then
  return nil,"Ruta y catálogo no coinciden"
 end
 local scene,reason=World.sceneFrame(snapshot)
 if not scene then return nil,reason end
 local now=workspace:GetServerTimeNow()
 local ids={record.ShipId}
 local models={[record.ShipId]=record.Ship}
 local states={}
 local relative={}
 local function add(id:string,part:BasePart,model:Model)
  if states[id] then return false end
  local state={entityId=id,frameId=scene.id,position=part.Position,
   rotation=part.CFrame.Rotation,velocity=part.AssemblyLinearVelocity,time=now}
  local ok,validated=pcall(Frames.transform,state,scene,scene)
  if not ok then return false end
  states[id]=validated
  relative[id]=root.CFrame:ToObjectSpace(part.CFrame)
  models[id]=model
  return true
 end
 if not add(record.ShipId,root,record.Ship) then return nil,"Estado de nave inválido" end
 local occupants={}
 local pilotFound=false
 for _,part in record.Ship:GetDescendants() do
  if part:IsA("Seat") or part:IsA("VehicleSeat") then
   local humanoid=part.Occupant
   if humanoid then
    local character=humanoid.Parent
    if not character or not character:IsA("Model") or not character:IsDescendantOf(workspace) then
     return nil,"Personaje sentado inválido"
    end
    local player=Players:GetPlayerFromCharacter(character)
    local characterRoot=character:FindFirstChild("HumanoidRootPart")
    if not player or not characterRoot or not characterRoot:IsA("BasePart") then
     return nil,"Ocupante sin identidad o raíz física"
    end
    if player==record.Pilot then pilotFound=true end
    table.insert(occupants,{player=player,character=character,root=characterRoot})
   end
  end
 end
 if not pilotFound then return nil,"Piloto no sentado en la nave" end
 table.sort(occupants,function(a,b) return a.player.UserId<b.player.UserId end)
 for _,occupant in occupants do
  local id="player/"..occupant.player.UserId
  if not add(id,occupant.root,occupant.character) then
   return nil,"Ocupante duplicado o con estado inválido"
  end
  table.insert(ids,id)
 end
 return {
  schema=1,revision=snapshot.revision,sourceFrameId=scene.id,
  targetFrameId=route.targetFrameId,targetIndex=route.targetIndex,
  shipId=record.ShipId,memberIds=ids,states=states,
  relativeToShip=relative,models=models,passengerCount=#occupants-1,
  capturedAt=now,
 },nil
end

return table.freeze(Manifest)