--!strict
-- A client submits only a catalogue index; server derives pilot, ship and route.
local Players=game:GetService("Players")
local shared=game:GetService("ReplicatedStorage"):WaitForChild("Starwake"):WaitForChild("Planets")
local remote=shared:WaitForChild("BodyRouteRequest") :: RemoteFunction
local Service=require(script.Parent:WaitForChild("BodyRouteService"))
local lastRequest:{[Player]:number}=setmetatable({}, {__mode="k"}) :: any
local MIN_INTERVAL=0.35

remote.OnServerInvoke=function(player:Player,index:any)
 local now=os.clock()
 if now-(lastRequest[player] or -math.huge)<MIN_INTERVAL then
  return {ok=false,reason="Espera antes de cambiar la ruta"}
 end
 lastRequest[player]=now
 local ok,response=pcall(Service.request,player,index)
 if not ok then
  warn("[Planets][BodyRoute] " .. tostring(response))
  return {ok=false,reason="No se pudo preparar la ruta"}
 end
 return response
end

Players.PlayerRemoving:Connect(function(player)
 lastRequest[player]=nil
 Service.clearForPlayer(player)
end)