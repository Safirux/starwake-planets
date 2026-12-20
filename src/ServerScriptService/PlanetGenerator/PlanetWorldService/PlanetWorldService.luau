--!strict
--[[
  PlanetWorldService - Planet Generator
  Etapa 9 - Servidor y autoridad (server)
]]

-- Trusted server API for the session's single canonical planet.
local shared = game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator")
local World = require(shared:WaitForChild("PlanetWorld"))
local Seeds = require(shared:WaitForChild("Seeds"))
local value = shared:WaitForChild("WorldSnapshot") :: StringValue
local Service = {}
local current: any = nil

function Service.init()
	if current then
		return current
	end
	local job = game.JobId
	local worldSeed = Seeds.hashText(if job ~= "" then "starwake/" .. job else "studio/planets")
	local snapshot = World.make(worldSeed)
	local payload = World.encode(snapshot)
	current = snapshot
	value.Value = payload
	return current
end

function Service.snapshot()
	return current
end

-- Only the server changes a body sheet; a client's preview choice is never authority.
function Service.configureBody(index: number, params: any, name: string?)
	assert(current, "PlanetWorldService.init() has not run")
	local revised = World.reconfigure(current, params, name, index)
	local payload = World.encode(revised)
	current = revised
	value.Value = payload
	return revised
end

function Service.configure(params: any, name: string?)
	return Service.configureBody(1, params, name)
end

return table.freeze(Service)
