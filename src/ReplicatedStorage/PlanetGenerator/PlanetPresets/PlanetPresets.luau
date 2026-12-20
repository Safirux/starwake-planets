--!strict
--[[
  PlanetPresets - Planet Generator
  Etapa 2 - Ficha y presets (shared)
]]

-- Ten editable Phase 4e.1 starting sheets. A preset changes settings, not the seed or radius.
local Seeds = require(script.Parent.Seeds)
local PlanetPresets = {}
export type Preset = {
	id: string,
	name: string,
	relief: { [string]: number },
	climate: { [string]: number },
	biomes: { [string]: number },
	sea: { [string]: number },
}
PlanetPresets.LIST = table.freeze({
	{
		id = "temperate",
		name = "Templado tipo Tierra",
		relief = { seaPercent = 60, mountainCoverage = 35, duneCoverage = 5 },
		climate = { temperatureMean = 15, humidityMean = 55 },
		biomes = {},
		sea = { seaLiquidType = 1 },
	},
	{
		id = "desert",
		name = "Desértico",
		relief = {
			seaPercent = 8,
			shelfWidth = 0.04,
			mountainCoverage = 25,
			plateauCoverage = 35,
			duneCoverage = 65,
			duneHeight = 18,
			canyonCoverage = 35,
		},
		climate = { temperatureMean = 38, equatorPole = 25, humidityMean = 12, seaMoisture = 0.1 },
		biomes = { desertColor = 0xC8A572, sandColor = 0xC7AA7D, beachHeight = 2 },
		sea = { seaLiquidType = 0 },
	},
	{
		id = "frozen",
		name = "Helado",
		relief = { seaPercent = 48, mountainCoverage = 40, duneCoverage = 0 },
		climate = { temperatureMean = -28, equatorPole = 30, humidityMean = 35 },
		biomes = {
			iceColor = 0xDCE8ED,
			snowColor = 0xEFF3F5,
			sandColor = 0xB6CCD5,
			mudColor = 0x7E9CAC,
			beachHeight = 0,
		},
		sea = { seaLiquidType = 0 },
	},
	{
		id = "volcanic",
		name = "Volcánico",
		relief = {
			seaPercent = 45,
			reliefPercent = 6,
			mountainHeight = 0.7,
			mountainCoverage = 70,
			sharpness = 0.8,
			duneCoverage = 0,
		},
		climate = { temperatureMean = 65, humidityMean = 10 },
		biomes = {
			rockColor = 0x423E3D,
			desertColor = 0x65584C,
			sandColor = 0x554A42,
			mudColor = 0x302E30,
			rockStart = 15,
			rockFull = 30,
			beachHeight = 0,
		},
		sea = { seaLiquidType = 2, seaShallowOpacity = 0.7, seaDeepOpacity = 1, seaWaveHeight = 0.3 },
	},
	{
		id = "oceanic",
		name = "Oceánico con islas",
		relief = { seaPercent = 82, continentScale = 2.5, landHeight = 0.1, mountainInland = 0.5 },
		climate = { temperatureMean = 24, humidityMean = 75, seaMoisture = 0.7 },
		biomes = { beachHeight = 10 },
		sea = { seaLiquidType = 1 },
	},
	{
		id = "jungle",
		name = "Selvático",
		relief = { seaPercent = 55, hillCoverage = 65, mountainCoverage = 25, duneCoverage = 0 },
		climate = { temperatureMean = 29, equatorPole = 30, humidityMean = 85, seaMoisture = 0.6 },
		biomes = { jungleColor = 0x245D32, temperateForestColor = 0x396A37 },
		sea = { seaLiquidType = 1 },
	},
	{
		id = "rocky",
		name = "Rocoso árido",
		relief = { seaPercent = 12, mountainCoverage = 55, plateauCoverage = 45, canyonCoverage = 45, duneCoverage = 5 },
		climate = { temperatureMean = 22, humidityMean = 15 },
		biomes = { rockColor = 0x82766E, rockStart = 12, rockFull = 30, beachHeight = 0 },
		sea = { seaLiquidType = 0 },
	},
	{
		id = "toxic",
		name = "Exótico o tóxico",
		relief = { seaPercent = 62, mountainCoverage = 35, craterDensity = 0.25 },
		climate = { temperatureMean = 31, humidityMean = 70 },
		biomes = { jungleColor = 0x4B5C49, grasslandColor = 0x84936B, rockColor = 0x625B66 },
		sea = { seaLiquidType = 3, seaShallowOpacity = 0.35, seaDeepOpacity = 0.96 },
	},
	{
		id = "moon",
		name = "Luna con cráteres",
		relief = {
			seaPercent = 0,
			reliefPercent = 4,
			mountainCoverage = 5,
			hillCoverage = 15,
			plateauCoverage = 0,
			duneCoverage = 0,
			craterDensity = 0.8,
			craterMax = 2800,
			canyonCoverage = 0,
		},
		climate = { temperatureMean = -70, humidityMean = 0, seaMoisture = 0 },
		biomes = {
			iceColor = 0x908F8C,
			tundraColor = 0x89847D,
			taigaColor = 0x77746F,
			grasslandColor = 0x8C8880,
			rockColor = 0x77736E,
			sandColor = 0x98938A,
			mudColor = 0x66625E,
			snowColor = 0xB7B6B2,
			beachHeight = 0,
		},
		sea = { seaLiquidType = 0 },
	},
	{
		id = "icy_moon",
		name = "Luna helada",
		relief = {
			seaPercent = 0,
			reliefPercent = 3,
			mountainCoverage = 10,
			hillCoverage = 20,
			plateauCoverage = 0,
			duneCoverage = 0,
			craterDensity = 0.55,
			canyonCoverage = 0,
		},
		climate = { temperatureMean = -110, humidityMean = 0, seaMoisture = 0 },
		biomes = {
			iceColor = 0xC6D8E2,
			tundraColor = 0xA2B4BE,
			rockColor = 0x8B9EAA,
			snowColor = 0xE0EBF0,
			beachHeight = 0,
		},
		sea = { seaLiquidType = 0 },
	},
} :: { Preset })
function PlanetPresets.get(id: string): Preset?
	for _, preset in PlanetPresets.LIST do
		if preset.id == id then
			return preset
		end
	end
	return nil
end
function PlanetPresets.apply(defaults: { [string]: number }, id: string): { [string]: number }
	local preset = PlanetPresets.get(id)
	assert(preset, "Unknown planet preset")
	local result = table.clone(defaults)
	for _, group in { preset.relief, preset.climate, preset.biomes, preset.sea } do
		for key, value in group do
			assert(result[key] ~= nil, "Unknown preset setting: " .. key)
			result[key] = value
		end
	end
	return result
end
-- One seed chooses a type and controlled variation within that type.
-- Liquid and dry moons are fixed by the template; only the toxic template may choose exotic.
function PlanetPresets.random(defaults: { [string]: number }, seed: number): ({ [string]: number }, Preset)
	assert(seed >= 0 and seed <= 4294967295 and seed % 1 == 0, "Invalid planet seed")
	local index = Seeds.derive(seed, "preset/type") % #PlanetPresets.LIST + 1
	local preset = PlanetPresets.LIST[index]
	local values = PlanetPresets.apply(defaults, preset.id)
	local function variation(key: string, span: number, label: string, minimum: number, maximum: number, step: number)
		local u = Seeds.unit(Seeds.derive(seed, "preset/" .. label))
		values[key] = math.clamp(math.round((values[key] + (u * 2 - 1) * span) / step) * step, minimum, maximum)
	end
	variation("continentScale", 0.5, "continent", 0.5, 4, 0.25)
	variation("mountainCoverage", 10, "mountains", 0, 100, 5)
	variation("craterDensity", 0.05, "craters", 0, 1, 0.05)
	variation("temperatureMean", 5, "temperature", -200, 500, 5)
	variation("humidityMean", 10, "humidity", 0, 100, 5)
	if preset.id ~= "moon" and preset.id ~= "icy_moon" then
		variation("seaPercent", 8, "sea", 0, 90, 5)
	end
	if preset.id == "toxic" and Seeds.derive(seed, "preset/exotic") % 2 == 0 then
		values.seaLiquidType = 4
	end
	return values, preset
end
-- Use the three radii already available in the lab; no new scale setting.
function PlanetPresets.radius(preset: Preset, seed: number): number
	if preset.id == "moon" or preset.id == "icy_moon" then
		return 4000
	end
	if preset.id == "oceanic" then
		return 22000
	end
	local options = { 4000, 10000, 22000 }
	return options[Seeds.derive(seed, "preset/radius") % #options + 1]
end
function PlanetPresets.traits(preset: Preset): { atmosphere: boolean, flora: boolean }
	local moon = preset.id == "moon" or preset.id == "icy_moon"
	local flora = not moon and preset.id ~= "volcanic" and preset.id ~= "rocky"
	return { atmosphere = not moon, flora = flora }
end
return table.freeze(PlanetPresets)
