--!strict
--[[
  Sea - Planet Generator
  Etapa 6 - Mallas, materiales y mar (shared)
]]

-- Shared sea settings and deterministic wave field (Phase 4d.1).
local Sea = {}
export type Settings = { [string]: number }
Sea.SETTINGS = table.freeze({
	{ key = "seaEnabled", default = 1, min = 0, max = 1, step = 1, decimals = 0 },
	{ key = "seaLiquidType", default = 1, min = 0, max = 4, step = 1, decimals = 0 }, -- 0 none, 1 water, 2 lava, 3 toxic, 4 exotic
	{ key = "seaShallowColor", default = 0x66BDB5, min = 0, max = 16777215, step = 1, decimals = 0 },
	{ key = "seaDeepColor", default = 0x163B58, min = 0, max = 16777215, step = 1, decimals = 0 },
	{ key = "lavaShallowColor", default = 0xF38B36, min = 0, max = 16777215, step = 1, decimals = 0 },
	{ key = "lavaDeepColor", default = 0x76260E, min = 0, max = 16777215, step = 1, decimals = 0 },
	{ key = "toxicShallowColor", default = 0x8BCC53, min = 0, max = 16777215, step = 1, decimals = 0 },
	{ key = "toxicDeepColor", default = 0x285C35, min = 0, max = 16777215, step = 1, decimals = 0 },
	{ key = "exoticShallowColor", default = 0xB58FE2, min = 0, max = 16777215, step = 1, decimals = 0 },
	{ key = "exoticDeepColor", default = 0x462869, min = 0, max = 16777215, step = 1, decimals = 0 },
	{ key = "seaDepthRange", default = 40, min = 1, max = 500, step = 5, decimals = 0 },
	{ key = "seaShallowOpacity", default = 0.18, min = 0, max = 1, step = 0.05, decimals = 2 },
	{ key = "seaDeepOpacity", default = 0.92, min = 0, max = 1, step = 0.05, decimals = 2 },
	{ key = "seaReflectance", default = 0.12, min = 0, max = 0.5, step = 0.02, decimals = 2 },
	{ key = "seaWaveHeight", default = 0.6, min = 0, max = 5, step = 0.1, decimals = 1 },
	{ key = "seaWaveLength", default = 90, min = 20, max = 500, step = 10, decimals = 0 },
	{ key = "seaWaveSpeed", default = 12, min = 0, max = 60, step = 1, decimals = 0 },
	{ key = "seaWaveDistance", default = 800, min = 100, max = 3000, step = 100, decimals = 0 },
	{ key = "seaBottomLayersDepth", default = 12, min = 0, max = 100, step = 2, decimals = 0 },
})
Sea.COLOR_KEYS = table.freeze({
	seaShallowColor = true,
	seaDeepColor = true,
	lavaShallowColor = true,
	lavaDeepColor = true,
	toxicShallowColor = true,
	toxicDeepColor = true,
	exoticShallowColor = true,
	exoticDeepColor = true,
})
local PALETTES = table.freeze({
	[1] = { "seaShallowColor", "seaDeepColor" },
	[2] = { "lavaShallowColor", "lavaDeepColor" },
	[3] = { "toxicShallowColor", "toxicDeepColor" },
	[4] = { "exoticShallowColor", "exoticDeepColor" },
})
function Sea.sanitize(values: Settings?): Settings
	local out = {}
	for _, d in Sea.SETTINGS do
		local v = values and values[d.key]
		if type(v) ~= "number" or v ~= v then
			v = d.default
		end
		out[d.key] = math.clamp(v :: number, d.min, d.max)
	end
	out.seaEnabled = math.round(out.seaEnabled)
	out.seaLiquidType = math.round(out.seaLiquidType)
	for key in Sea.COLOR_KEYS do
		out[key] = math.round(out[key])
	end
	return table.freeze(out)
end
function Sea.key(s: Settings): string
	local a = {}
	for _, d in Sea.SETTINGS do
		table.insert(a, tostring(s[d.key]))
	end
	return table.concat(a, ",")
end
function Sea.appearance(s: Settings, depth: number): (Color3, number)
	local t = math.clamp(depth / s.seaDepthRange, 0, 1)
	t = t * t * (3 - 2 * t)
	local palette = PALETTES[s.seaLiquidType] or PALETTES[1]
	local color = Color3.fromHex(string.format("%06X", s[palette[1]]))
		:Lerp(Color3.fromHex(string.format("%06X", s[palette[2]])), t)
	local alpha = (s.seaShallowOpacity + (s.seaDeepOpacity - s.seaShallowOpacity) * t) * math.clamp(depth / 1.5, 0, 1)
	return color, alpha
end
function Sea.wave(s: Settings, point: Vector3, time: number, seed: number): number
	local k = 2 * math.pi / s.seaWaveLength
	local phase = (seed % 65536) * 0.01
	return s.seaWaveHeight
		* (
			0.65 * math.sin(k * (point.X * 0.8 + point.Z * 0.6) - k * s.seaWaveSpeed * time + phase)
			+ 0.35
				* math.sin(
					k * (point.X * -0.3 + point.Y * 0.8 + point.Z * 0.52) * 1.73
						- k * s.seaWaveSpeed * time * 0.8
						+ phase * 0.7
				)
		)
end
return table.freeze(Sea)
