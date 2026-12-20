--!strict
-- Opt-in request entry point for a future station UI. No automatic docking.
local remote=game:GetService("ReplicatedStorage"):WaitForChild("Starwake"):WaitForChild("Planets"):WaitForChild("DockRequest") :: RemoteFunction
local DockClient={}
function DockClient.request(portId:string):(boolean,string?,number?)
 if type(portId)~="string" or portId=="" or #portId>128 then
  return false,"Puerto inválido",nil
 end
 local ok,result=pcall(function() return remote:InvokeServer(portId) end)
 if not ok or type(result)~="table" then return false,"No respondió el servidor",nil end
 return result.ok==true,result.reason,result.expires
end
return table.freeze(DockClient)
