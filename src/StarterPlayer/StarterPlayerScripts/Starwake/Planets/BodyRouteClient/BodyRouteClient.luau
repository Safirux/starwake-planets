--!strict
-- Flight navigation request. Selection is informational until a physical handoff exists.
local shared=game:GetService("ReplicatedStorage"):WaitForChild("Starwake"):WaitForChild("Planets")
local remote=shared:WaitForChild("BodyRouteRequest") :: RemoteFunction
local WorldClient=require(script.Parent:WaitForChild("PlanetWorldClient"))
local Client={}

function Client.request(index:number):(any?,string?)
 if type(index)~="number" or index%1~=0 or index<1 then
  return nil,"Índice de destino inválido"
 end
 local ok,response=pcall(remote.InvokeServer,remote,index)
 if not ok or type(response)~="table" then return nil,"No respondió el servidor de rutas" end
 if response.ok~=true then return nil,response.reason or "Ruta rechazada" end
 WorldClient.selectPreview(index)
 return response,nil
end

function Client.requestPreview():(any?,string?)
 local index=WorldClient.previewIndex()
 if index==1 then return nil,"Elige un planeta secundario" end
 return Client.request(index)
end

function Client.cancel():(any?,string?)
 return Client.request(1)
end

return table.freeze(Client)