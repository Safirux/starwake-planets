--!strict
-- Phase 8: server-side port registration and exclusive reservation.
-- This does not anchor, teleport, weld or change Flight's ship state.
local Players=game:GetService("Players")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local HttpService=game:GetService("HttpService")
local Contact=require(ReplicatedStorage.Starwake.Planets.DockingContact)
local ShipService=require(game:GetService("ServerScriptService").Starwake.Flight.ShipService)
local Service={}
type Port={attachment:Attachment,regionId:string,limits:any,holdSeconds:number}
type Reservation={ship:Model,player:Player,token:string,expires:number}
local ports:{[string]:Port}={}
local holds:{[string]:Reservation}={}
local shipRegions:{[Model]:string}=setmetatable({}, {__mode="k"}) :: any

function Service.register(id:string,attachment:Attachment,regionId:string,limits:any,holdSeconds:number)
 assert(type(id)=="string" and id~="" and #id<=128,"Invalid port id")
 assert(typeof(attachment)=="Instance" and attachment:IsA("Attachment")
  and attachment:IsDescendantOf(workspace),"Invalid port attachment")
 assert(type(regionId)=="string" and regionId~="","Invalid region")
 assert(Contact.validLimits(limits),"Invalid docking limits")
 assert(type(holdSeconds)=="number" and holdSeconds>0 and holdSeconds<=120,"Invalid hold time")
 assert(ports[id]==nil,"Port already registered")
 ports[id]={attachment=attachment,regionId=regionId,limits=table.clone(limits),holdSeconds=holdSeconds}
end

function Service.unregister(id:string)
 ports[id]=nil
 holds[id]=nil
end

-- The region is assigned by trusted server code when the ship enters a
-- SimulationRegions region; a client docking request never supplies it.
function Service.assignShipRegion(ship:Model,regionId:string?)
 assert(ShipService.getRecord(ship)~=nil,"Nave no registrada")
 assert(regionId==nil or (type(regionId)=="string" and regionId~=""),"Región inválida")
 shipRegions[ship]=regionId
end

function Service.inspect(ship:Model,id:string,shipPortLocal:CFrame):(any?,string?)
 local port=ports[id]
 if not port or not port.attachment:IsDescendantOf(workspace) then return nil,"Puerto no disponible" end
 if port.regionId~=shipRegions[ship] then return nil,"Nave fuera de la región" end
 local record=ShipService.getRecord(ship)
 if not record or not record.Rig or not record.Rig.Root then return nil,"Nave no registrada" end
 if typeof(shipPortLocal)~="CFrame" then return nil,"Punto de nave inválido" end
 local root=record.Rig.Root
 if not root:IsDescendantOf(workspace) then return nil,"Nave fuera de la escena" end
 local shipPose=root.CFrame*shipPortLocal
 local stationPose=port.attachment.WorldCFrame
 local stationPart=port.attachment:FindFirstAncestorWhichIsA("BasePart")
 local stationLinear=if stationPart then stationPart.AssemblyLinearVelocity else Vector3.zero
 local stationAngular=if stationPart then stationPart.AssemblyAngularVelocity else Vector3.zero
 local stationAtPort=stationLinear
 if stationPart then stationAtPort+=stationAngular:Cross(stationPose.Position-stationPart.Position) end
 local shipAtPort=root.AssemblyLinearVelocity
  +root.AssemblyAngularVelocity:Cross(shipPose.Position-root.Position)
 return Contact.evaluate(shipPose,shipAtPort,root.AssemblyAngularVelocity,
  stationPose,stationAtPort,stationAngular,port.limits)
end

-- Call from trusted server gameplay only. The caller supplies the ship's
-- approved port offset; region assignment stays on the server.
function Service.reserve(player:Player,ship:Model,id:string,shipPortLocal:CFrame):(any?,string?)
 if typeof(player)~="Instance" or not player:IsA("Player") or player.Parent~=Players then
  return nil,"Jugador inválido"
 end
 local record=ShipService.getRecord(ship)
 if not record or record.Pilot~=player then return nil,"Sin control de la nave" end
 local result,reason=Service.inspect(ship,id,shipPortLocal)
 if not result or not result.ready then return nil,reason end
 local now=workspace:GetServerTimeNow()
 local current=holds[id]
 if current and current.expires>now and current.ship~=ship then return nil,"Puerto ocupado" end
 local port=ports[id]
 local token=if current and current.ship==ship and current.expires>now
  then current.token else HttpService:GenerateGUID(false)
 holds[id]={ship=ship,player=player,token=token,expires=now+port.holdSeconds}
 return {token=token,expires=now+port.holdSeconds,contact=result},nil
end

function Service.release(id:string,ship:Model,token:string):boolean
 local current=holds[id]
 if not current or current.ship~=ship or current.token~=token then return false end
 holds[id]=nil
 return true
end

return table.freeze(Service)
