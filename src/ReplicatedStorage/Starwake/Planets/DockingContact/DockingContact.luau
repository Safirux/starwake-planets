--!strict
-- Pure Phase 8 contact test. Both poses and velocities come from server physics.
local Docking={}
export type Limits={distance:number,speed:number,angularSpeed:number,facing:number,up:number}
local function finite(n:number):boolean
 return type(n)=="number" and n==n and math.abs(n)<math.huge
end
function Docking.validLimits(limits:any):boolean
 return type(limits)=="table" and finite(limits.distance) and limits.distance>0
  and finite(limits.speed) and limits.speed>=0
  and finite(limits.angularSpeed) and limits.angularSpeed>=0
  and finite(limits.facing) and limits.facing>=-1 and limits.facing<=1
  and finite(limits.up) and limits.up>=-1 and limits.up<=1
end
function Docking.evaluate(shipPort:CFrame,shipVelocity:Vector3,shipAngular:Vector3,
 stationPort:CFrame,stationVelocity:Vector3,stationAngular:Vector3,
 limits:Limits):(any,string?)
 assert(Docking.validLimits(limits),"Invalid docking limits")
 local distance=(shipPort.Position-stationPort.Position).Magnitude
 local speed=(shipVelocity-stationVelocity).Magnitude
 local angularSpeed=(shipAngular-stationAngular).Magnitude
 local facing=shipPort.LookVector:Dot(-stationPort.LookVector)
 local up=shipPort.UpVector:Dot(stationPort.UpVector)
 local reason:string?=nil
 if distance>limits.distance then reason="Fuera del puerto"
 elseif speed>limits.speed then reason="Velocidad relativa excesiva"
 elseif angularSpeed>limits.angularSpeed then reason="Giro relativo excesivo"
 elseif facing<limits.facing then reason="Nave desalineada"
 elseif up<limits.up then reason="Orientación vertical desalineada" end
 return {ready=reason==nil,distance=distance,speed=speed,angularSpeed=angularSpeed,
  facing=facing,up=up},reason
end
return table.freeze(Docking)
