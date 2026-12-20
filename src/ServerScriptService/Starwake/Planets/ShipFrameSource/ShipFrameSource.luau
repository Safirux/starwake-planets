--!strict
-- Read-only adapter for Flight's registered ships. It never moves or owns a ship.
-- A future transport may call sample() and publish its server-created packet.
local shared=game:GetService("ReplicatedStorage"):WaitForChild("Starwake"):WaitForChild("Planets")
local World=require(shared:WaitForChild("PlanetWorld"))
local Frames=require(shared:WaitForChild("CoordinateFrames"))
local Stream=require(shared:WaitForChild("EntityFrameStream"))
local WorldService=require(script.Parent:WaitForChild("PlanetWorldService"))
local ShipService=require(game:GetService("ServerScriptService"):WaitForChild("Starwake"):WaitForChild("Flight"):WaitForChild("ShipService"))
local Source={}
local cachedRevision=0
local sceneFrame:any=nil
local bodyFrame:any=nil

function Source.sample(ship:Model):(any?,string?)
 local snapshot=WorldService.snapshot()
 if not snapshot then return nil,"Planeta aún no publicado" end
 local record=ShipService.getRecord(ship)
 if not record or not record.Rig or not record.Rig.Root then return nil,"Nave no registrada" end
 local root=record.Rig.Root
 if not root:IsDescendantOf(workspace) then return nil,"Nave fuera de la escena" end
 if snapshot.revision~=cachedRevision then
  local scene,sceneError=World.sceneFrame(snapshot)
  if not scene then return nil,sceneError end
  local body,bodyError=World.frame(snapshot)
  if not body then return nil,bodyError end
  sceneFrame,bodyFrame=scene,body
  cachedRevision=snapshot.revision
 end
 local physical={entityId=record.ShipId,frameId="scene",
  position=root.Position,rotation=root.CFrame.Rotation,
  velocity=root.AssemblyLinearVelocity,time=workspace:GetServerTimeNow()}
 local ok,packet=pcall(function()
  local relative=Frames.transform(physical,sceneFrame,bodyFrame)
  return Stream.packet(snapshot,relative)
 end)
 if not ok then return nil,"Nave fuera del marco planetario" end
 return packet,nil
end

return table.freeze(Source)
