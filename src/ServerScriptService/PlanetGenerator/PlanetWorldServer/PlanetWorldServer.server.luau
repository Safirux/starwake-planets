--!strict
--[[
  PlanetWorldServer - Planet Generator
  Etapa 9 - Servidor y autoridad (server)
]]

-- One canonical sheet per server session. The replicated StringValue also serves late joiners.
local Service = require(script.Parent:WaitForChild("PlanetWorldService"))
Service.init()
