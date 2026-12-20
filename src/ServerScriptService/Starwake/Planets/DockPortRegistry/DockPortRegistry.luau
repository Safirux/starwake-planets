--!strict
-- Phase 8b: discover and configure station ports from tagged Attachments.
local CollectionService=game:GetService("CollectionService")
local Authority=require(script.Parent.DockingAuthority)
local Registry={}
Registry.TAG="StarwakeDockPort"
local watched:{[Attachment]:{RBXScriptConnection}}={}
local active:{[Attachment]:string}={}

local function unregister(port:Attachment)
 local id=active[port]
 if id then Authority.unregister(id);active[port]=nil end
end

local function update(port:Attachment)
 unregister(port)
 if not port:IsDescendantOf(workspace) or port:GetAttribute("Enabled")~=true then return end
 local id=port:GetAttribute("DockId")
 local regionId=port:GetAttribute("RegionId")
 local limits={
  distance=port:GetAttribute("MaxDistance"),
  speed=port:GetAttribute("MaxSpeed"),
  angularSpeed=port:GetAttribute("MaxAngularSpeed"),
  facing=port:GetAttribute("MinFacing"),
  up=port:GetAttribute("MinUp"),
 }
 local holdSeconds=port:GetAttribute("HoldSeconds")
 local ok,err=pcall(Authority.register,id,port,regionId,limits,holdSeconds)
 if ok then active[port]=id else warn("[StarwakeDock] Puerto ignorado: "..tostring(err)) end
end

local ATTRIBUTES={"Enabled","DockId","RegionId","MaxDistance","MaxSpeed",
 "MaxAngularSpeed","MinFacing","MinUp","HoldSeconds"}
local function watch(instance:Instance)
 if not instance:IsA("Attachment") or watched[instance] then return end
 local port=instance
 local connections:{RBXScriptConnection}={}
 for _,attribute in ATTRIBUTES do
  table.insert(connections,port:GetAttributeChangedSignal(attribute):Connect(function() update(port) end))
 end
 table.insert(connections,port.AncestryChanged:Connect(function() update(port) end))
 watched[port]=connections
 update(port)
end
local function unwatch(instance:Instance)
 if not instance:IsA("Attachment") then return end
 local port=instance
 unregister(port)
 local connections=watched[port]
 if connections then
  for _,connection in connections do connection:Disconnect() end
  watched[port]=nil
 end
end

local started=false
function Registry.init()
 if started then return end
 started=true
 CollectionService:GetInstanceAddedSignal(Registry.TAG):Connect(watch)
 CollectionService:GetInstanceRemovedSignal(Registry.TAG):Connect(unwatch)
 for _,port in CollectionService:GetTagged(Registry.TAG) do watch(port) end
end
return table.freeze(Registry)
