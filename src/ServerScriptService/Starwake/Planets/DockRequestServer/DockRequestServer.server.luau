--!strict
-- Client asks only which port; the server derives ship, pilot, frame and pose.
local Players=game:GetService("Players")
local shared=game:GetService("ReplicatedStorage").Starwake.Planets
local remote=shared:WaitForChild("DockRequest") :: RemoteFunction
local Authority=require(script.Parent.DockingAuthority)
local ShipService=require(game:GetService("ServerScriptService").Starwake.Flight.ShipService)
local lastRequest:{[Player]:number}=setmetatable({}, {__mode="k"}) :: any
local MIN_INTERVAL=0.35

-- All physics in this place currently uses one Roblox Workspace frame.
-- Region transfers will update this assignment when the physical system exists.
ShipService.onShipRegistered(function(record)
 Authority.assignShipRegion(record.Ship,"scene")
end)

local function pilotShip(player:Player):any?
 for _,record in ShipService.getRecords() do
  if record.Pilot==player then return record end
 end
 return nil
end

remote.OnServerInvoke=function(player:Player,portId:any)
 if type(portId)~="string" or #portId<1 or #portId>128 then
  return {ok=false,reason="Puerto inválido"}
 end
 local now=os.clock()
 if now-(lastRequest[player] or -math.huge)<MIN_INTERVAL then
  return {ok=false,reason="Espera antes de repetir la solicitud"}
 end
 lastRequest[player]=now
 local record=pilotShip(player)
 if not record or not record.Rig or not record.Rig.Root then
  return {ok=false,reason="No pilotas una nave registrada"}
 end
 local root=record.Rig.Root
 local attachment=record.Ship:FindFirstChild("DockingPoint",true)
 local localPose=CFrame.identity
 if attachment and attachment:IsA("Attachment") and attachment:IsDescendantOf(record.Ship) then
  localPose=root.CFrame:ToObjectSpace(attachment.WorldCFrame)
 end
 -- In ships without an authored DockingPoint the root centre is provisional.
 local reserved,reason=Authority.reserve(player,record.Ship,portId,localPose)
 if not reserved then return {ok=false,reason=reason or "Atraque rechazado"} end
 return {ok=true,expires=reserved.expires,portId=portId}
end

Players.PlayerRemoving:Connect(function(player)
 lastRequest[player]=nil
end)
