--!strict
--[[
  PlanetWorldClient - Planet Generator
  Etapa 9 - Servidor y autoridad (player)
]]

-- Read the server sheet without letting local lab settings modify the canonical planet.
local shared = game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator")
local World = require(shared:WaitForChild("PlanetWorld"))
local value = shared:WaitForChild("WorldSnapshot") :: StringValue
local Client = {}
local cachedPayload = ""
local cachedSnapshot: any = nil
local cachedDefinitions: { [number]: any } = {}
local cachedError: string? = nil
local previewIndex = 1

function Client.read(index: number?): (any?, any?, string?)
	local payload = value.Value
	if payload == "" then
		return nil, nil, "El servidor aún no publicó el planeta"
	end
	if payload ~= cachedPayload then
		cachedPayload = payload
		cachedSnapshot, cachedError = World.decode(payload)
		table.clear(cachedDefinitions)
		if cachedSnapshot and (type(cachedSnapshot.planets) ~= "table" or previewIndex > #cachedSnapshot.planets) then
			previewIndex = 1
		end
	end
	if not cachedSnapshot then
		return nil, nil, cachedError
	end
	local selected = index or 1
	if cachedDefinitions[selected] then
		return cachedSnapshot, cachedDefinitions[selected], nil
	end
	local definition, reason = World.resolve(cachedSnapshot, selected)
	if definition then
		cachedDefinitions[selected] = definition
	end
	return cachedSnapshot, definition, reason
end

-- The target is an informational preview. The active physical scene stays on primary.
function Client.selectPreview(index: number): (boolean, string?)
	local _, definition, reason = Client.read(index)
	if not definition then
		return false, reason
	end
	previewIndex = index
	return true, nil
end

function Client.preview(): (any?, any?, string?)
	return Client.read(previewIndex)
end

function Client.previewIndex(): number
	return previewIndex
end

function Client.catalog(): (any?, string?)
	local snapshot, definition, reason = Client.read()
	if not definition then
		return nil, reason
	end
	if type(snapshot.planets) ~= "table" or #snapshot.planets < 2 or #snapshot.planets > 6 then
		return nil, "Catálogo de planetas incompleto"
	end
	local rows = {}
	for index, record in snapshot.planets do
		rows[index] = table.freeze({
			index = index,
			id = record.id,
			name = record.name,
			seed = record.seed,
			radius = record.radius,
			origin = table.freeze(table.clone(record.origin)),
			identity = record.identity,
		})
	end
	return table.freeze(rows), nil
end

function Client.observe(callback: () -> ()): RBXScriptConnection
	return value:GetPropertyChangedSignal("Value"):Connect(callback)
end

return table.freeze(Client)
