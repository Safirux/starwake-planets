--!strict
-- One canonical sheet per server session. The replicated StringValue also serves late joiners.
local Service=require(script.Parent:WaitForChild("PlanetWorldService"))
Service.init()
