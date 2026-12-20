--!strict
--[[
  PlanetWorld - Planet Generator
  Etapa 9 - Servidor y autoridad (shared)
]]

-- Phase 6: the server publishes a complete, versioned planet sheet.
-- Clients derive the same immutable definition and verify its identity.
local HttpService = game:GetService("HttpService")
local Relief = require(script.Parent.Relief)
local Climate = require(script.Parent.Climate)
local Biomes = require(script.Parent.Biomes)
local Materials = require(script.Parent.Materials)
local Sea = require(script.Parent.Sea)
local Seeds = require(script.Parent.Seeds)
local Presets = require(script.Parent.PlanetPresets)
local Definition = require(script.Parent.PlanetDefinition)
local Frames = require(script.Parent.CoordinateFrames)
local PlanetWorld = {}
PlanetWorld.SCHEMA = 2

local function planetCount(worldSeed: number): number
	return 2 + Seeds.derive(worldSeed, "planet/count") % 5
end

local function bodyId(index: number): string
	return if index == 1 then "primary" else "planet/" .. index
end

-- Logical catalogue only. Additional surfaces are not placed in the current scene.
local function bodyOrigin(index: number): any
	return Frames.position(index - 1, 0, 0, 0, 0, 0)
end

local function defaultValues(): { [string]: any }
	local values = Materials.toValues(Materials.defaults())
	for _, list in { Relief.SETTINGS, Climate.SETTINGS, Biomes.SETTINGS, Sea.SETTINGS } do
		for _, item in list do
			values[item.key] = item.default
		end
	end
	return values
end

local function makeRecord(worldSeed: number, index: number): any
	local seed = Seeds.derive(worldSeed, "planet/" .. index)
	local values, preset = Presets.random(defaultValues(), seed)
	local traits = Presets.traits(preset)
	local params = {
		seed = seed,
		radius = Presets.radius(preset, seed),
		chunkLevel = 0,
		cellsPerChunk = 32,
		relief = values,
		climate = values,
		biomes = values,
		materials = values,
		sea = values,
		world = { preset = preset.id, atmosphere = traits.atmosphere, flora = traits.flora },
	}
	local definition = Definition.new(params)
	-- Send only the editable sheet, not the derived noise layers or mesh buffers.
	params.relief = table.clone(definition.relief)
	params.climate = table.clone(definition.climate)
	params.biomes = table.clone(definition.biomes)
	params.materials = Materials.toValues(definition.materials)
	params.sea = table.clone(definition.sea)
	params.generatorVersion = definition.generatorVersion
	-- JSON normalizes signed zero; derive the identity from the wire representation.
	params = HttpService:JSONDecode(HttpService:JSONEncode(params))
	definition = Definition.new(params)
	return {
		id = bodyId(index),
		name = preset.name,
		seed = seed,
		radius = definition.radius,
		origin = bodyOrigin(index),
		vegetationSeed = Seeds.derive(seed, "vegetation"),
		objectsSeed = Seeds.derive(seed, "objects"),
		identity = definition.identity,
		generatorVersion = definition.generatorVersion,
		params = params,
	}
end

function PlanetWorld.make(worldSeed: number): any
	assert(type(worldSeed) == "number" and Seeds.isValid(worldSeed), "Invalid world seed")
	local planets = {}
	for index = 1, planetCount(worldSeed) do
		planets[index] = makeRecord(worldSeed, index)
	end
	return { schema = PlanetWorld.SCHEMA, revision = 1, worldSeed = worldSeed, planets = planets }
end

function PlanetWorld.resolve(snapshot: any, index: number?): (any?, string?)
	if type(snapshot) ~= "table" or snapshot.schema ~= PlanetWorld.SCHEMA then
		return nil, "Formato de planeta incompatible"
	end
	if type(snapshot.worldSeed) ~= "number" or not Seeds.isValid(snapshot.worldSeed) then
		return nil, "Semilla de sistema inválida"
	end
	if type(snapshot.revision) ~= "number" or snapshot.revision < 1 or snapshot.revision % 1 ~= 0 then
		return nil, "Revisión inválida"
	end
	local selected = index or 1
	if
		type(selected) ~= "number"
		or selected % 1 ~= 0
		or selected < 1
		or selected > planetCount(snapshot.worldSeed)
	then
		return nil, "Índice de planeta inválido"
	end
	local record = type(snapshot.planets) == "table" and snapshot.planets[selected]
	if type(record) ~= "table" or type(record.params) ~= "table" or type(record.identity) ~= "string" then
		return nil, "Ficha del planeta incompleta"
	end
	if record.id ~= bodyId(selected) or type(record.origin) ~= "table" then
		return nil, "Marco planetario incompleto"
	end
	local origin = record.origin
	local validOrigin, normalized =
		pcall(Frames.position, origin.sx, origin.sy, origin.sz, origin.x, origin.y, origin.z)
	if not validOrigin then
		return nil, "Origen lógico inválido"
	end
	for _, key in { "sx", "sy", "sz", "x", "y", "z" } do
		if normalized[key] ~= origin[key] then
			return nil, "Origen lógico sin normalizar"
		end
	end
	local expected = bodyOrigin(selected)
	for _, key in { "sx", "sy", "sz", "x", "y", "z" } do
		if origin[key] ~= expected[key] then
			return nil, "Origen de planeta incoherente"
		end
	end
	if
		record.seed ~= Seeds.derive(snapshot.worldSeed, "planet/" .. selected)
		or record.params.seed ~= record.seed
		or record.params.radius ~= record.radius
	then
		return nil, "Identidad de planeta incoherente"
	end
	local ok, definition = pcall(Definition.new, record.params)
	if not ok then
		return nil, "No se pudo construir la ficha: " .. tostring(definition)
	end
	if
		record.generatorVersion ~= Definition.GENERATOR_VERSION
		or record.params.generatorVersion ~= record.generatorVersion
	then
		return nil, "Versión del generador incompatible"
	end
	if
		record.vegetationSeed ~= Seeds.derive(record.seed, "vegetation")
		or record.objectsSeed ~= Seeds.derive(record.seed, "objects")
	then
		return nil, "Semillas secundarias incoherentes"
	end
	if definition.identity ~= record.identity then
		return nil, "La superficie no coincide con el servidor"
	end
	return definition, nil
end

function PlanetWorld.validateCatalog(snapshot: any): (boolean, string?)
	if
		type(snapshot) ~= "table"
		or type(snapshot.planets) ~= "table"
		or type(snapshot.worldSeed) ~= "number"
		or not Seeds.isValid(snapshot.worldSeed)
		or #snapshot.planets ~= planetCount(snapshot.worldSeed)
	then
		return false, "Catálogo de planetas incompleto"
	end
	for index = 1, #snapshot.planets do
		local definition, reason = PlanetWorld.resolve(snapshot, index)
		if not definition then
			return false, reason
		end
	end
	return true, nil
end

function PlanetWorld.reconfigure(snapshot: any, params: any, name: string?, index: number?): any
	local selected = index or 1
	local validCatalog, catalogReason = PlanetWorld.validateCatalog(snapshot)
	assert(validCatalog, catalogReason or "Catálogo inválido")
	local previous, err = PlanetWorld.resolve(snapshot, selected)
	assert(previous, err or "Ficha inválida")
	assert(type(params) == "table" and params.seed == previous.seed, "El cambio debe conservar la semilla del sistema")
	local wireParams = HttpService:JSONDecode(HttpService:JSONEncode(params))
	local definition = Definition.new(wireParams)
	local normalized = Definition.paramsOf(definition)
	normalized.generatorVersion = definition.generatorVersion
	local old = snapshot.planets[selected]
	local record = {
		id = old.id,
		name = name or old.name,
		seed = definition.seed,
		radius = definition.radius,
		origin = old.origin,
		vegetationSeed = Seeds.derive(definition.seed, "vegetation"),
		objectsSeed = Seeds.derive(definition.seed, "objects"),
		generatorVersion = definition.generatorVersion,
		identity = definition.identity,
		params = normalized,
	}
	local planets = table.clone(snapshot.planets)
	planets[selected] = record
	local revised = {
		schema = PlanetWorld.SCHEMA,
		revision = snapshot.revision + 1,
		worldSeed = snapshot.worldSeed,
		planets = planets,
	}
	local valid, reason = PlanetWorld.validateCatalog(revised)
	assert(valid, reason or "No se pudo revisar la ficha")
	return revised
end

function PlanetWorld.frame(snapshot: any, index: number?): (any?, string?)
	local definition, err = PlanetWorld.resolve(snapshot, index)
	if not definition then
		return nil, err
	end
	local record = snapshot.planets[index or 1]
	local origin = record.origin
	return Frames.frame(record.id, Frames.position(origin.sx, origin.sy, origin.sz, origin.x, origin.y, origin.z)), nil
end

-- Current Roblox scene origin expressed in the logical universe. The main planet
-- is visually below (0,0,0), while its body frame is centered on the planet.
function PlanetWorld.sceneFrame(snapshot: any): (any?, string?)
	local body, err = PlanetWorld.frame(snapshot)
	if not body then
		return nil, err
	end
	local definition = PlanetWorld.resolve(snapshot)
	local displacement = Vector3.new(-definition.centerX, -definition.centerY, -definition.centerZ)
	return Frames.frame("scene", Frames.add(body.origin, displacement)), nil
end

function PlanetWorld.encode(snapshot: any): string
	return HttpService:JSONEncode(snapshot)
end

function PlanetWorld.decode(payload: string): (any?, string?)
	if type(payload) ~= "string" or payload == "" then
		return nil, "El servidor aún no publicó el planeta"
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, payload)
	if not ok or type(data) ~= "table" then
		return nil, "Ficha del servidor inválida"
	end
	return data, nil
end

return table.freeze(PlanetWorld)
