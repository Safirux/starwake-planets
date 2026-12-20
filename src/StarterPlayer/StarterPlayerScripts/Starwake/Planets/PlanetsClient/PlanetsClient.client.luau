--!strict
--[[
	PlanetsClient · Starwake planets (player)
	Starts the planet tools on this player's machine. Phase 1: the PlanetLab test panel (F6).
]]

local PlanetLab = require(script.Parent:WaitForChild("PlanetLab"))
local DistantBodyMarkers = require(script.Parent:WaitForChild("DistantBodyMarkers"))

PlanetLab.init()
DistantBodyMarkers.init()
