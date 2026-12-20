--!strict
--[[
  Biomes · Planet Generator
  Etapa 4 - Clima y biomas (shared)

  Phase 4b.2: the biome of every point and the colour of the
  ground, from the climate (Climate), the slope and the depth.

  - Nine biomes like the Earth's, chosen by temperature and humidity: Hielo below "iceLimit" °C;
    Tundra up to "tundraLimit"; cold up to "coldLimit" (Taiga, or Estepa fría where it is dry);
    temperate up to "warmLimit" (Estepa fría, Pradera or Bosque templado); hot from there
    (Desierto, Sabana or Selva). Dry below "dryLimit" %, wet from "wetLimit" % (in the cold band,
    Taiga from "dryLimit").
  - Soft blend: every limit is a smooth step "temperatureBlend" °C or "humidityBlend" % wide,
    centred on the limit, and the steps are chained, so the weights of the nine biomes always add
    up to 1. Before that, a noise moves the point's temperature and humidity a little
    ("irregularity", in step widths), so no border follows a climate line exactly. The colour is
    the weighted mix; the main biome is the heaviest.
  - Rock on steep slopes: it starts at "rockStart" degrees and covers everything from "rockFull".
  - Under the sea (until the water of 4d.1): sand near the coast, mud in the deep.
  - "colorVariation" % lighter and darker patches (noise in studs, the same on any radius).
  - The dunes show only in the dry biomes (Desierto and Estepa fría): desertShare.
  - Phase 4b.3: beaches, a strip of sand on land from sea level up
    to "beachHeight" studs (full up to 60 % of it), only on ground gentler than "beachSlope"
    (fading 5° each side); snow over any biome below "snowLimit" °C (a smooth step
    "snowBlend" wide), never on slopes steeper than "snowSlope" (fading 5° each side); and the
    shading of hollows and ridges (shade), applied by ChunkGenerator with the curvature of the
    chunk's grid: hollows up to "hollowShade" % darker, ridges up to "ridgeLight" % lighter,
    "shadeSensitivity" times the curvature. Order: biomes or sea floor, beach, rock, snow,
    colour patches; the shading last.
  - 23 nov (Miguel, pending 49): the curvature is measured with a fixed length (SHADE_LENGTH):
    the depth against the neighbours over the grid spacing squared, times 49 studs. A smooth hollow
    then gets the same shade at every level of detail, near and far (before, over the spacing
    alone, the shading faded away up close).
  - Phase 4c.2 (Miguel, 23 nov): colorAt can also give how much of the point each of the fourteen
    material surfaces covers (Materials.SURFACES: the nine biomes, rock, snow, beach, sand and
    mud), in the same order as the colour is mixed, so a chunk takes the material of what covers
    most of it.

  Colours are settings too (0xRRGGBB numbers; the sheet shows them as codes such as 7A9A50).
  Only plain arithmetic and math.noise on the way to a colour, so every machine paints the same.
]]

local Relief = require(script.Parent.Relief)
local Seeds = require(script.Parent.Seeds)

type Descriptor = Relief.Descriptor
type NoiseLayer = Relief.NoiseLayer

local Biomes = {}

export type Settings = {
  iceLimit: number, -- °C: colder than this is Hielo
  tundraLimit: number, -- °C: Tundra up to this
  coldLimit: number, -- °C: the cold band (Taiga, Estepa fría) up to this
  warmLimit: number, -- °C: the hot band (Desierto, Sabana, Selva) from this
  dryLimit: number, -- %: drier than this is Estepa fría or Desierto
  wetLimit: number, -- %: from this, Bosque templado or Selva
  temperatureBlend: number, -- °C: width of the blend across a temperature limit
  humidityBlend: number, -- %: width of the blend across a humidity limit
  irregularity: number, -- how much a noise moves the borders, in blend widths
  rockStart: number, -- degrees of slope where rock starts
  rockFull: number, -- degrees of slope from which everything is rock
  colorVariation: number, -- %: lighter and darker patches
  iceColor: number, -- 0xRRGGBB
  tundraColor: number,
  taigaColor: number,
  coldSteppeColor: number,
  grasslandColor: number,
  temperateForestColor: number,
  desertColor: number,
  savannaColor: number,
  jungleColor: number,
  rockColor: number,
  sandColor: number, -- sea floor near the coast
  mudColor: number, -- sea floor in the deep
  snowLimit: number, -- °C: snow below this (4b.3)
  snowBlend: number, -- °C: width of the snow's step
  snowSlope: number, -- degrees: no snow on steeper slopes
  snowColor: number,
  beachHeight: number, -- studs above the sea where the beach ends
  beachSlope: number, -- degrees: no beach on steeper ground
  beachColor: number,
  hollowShade: number, -- %: how much darker the hollows get at most
  ridgeLight: number, -- %: how much lighter the ridges get at most
  shadeSensitivity: number, -- curvature (see SHADE_LENGTH) times this reaches the most
}

export type Biome = { key: string, name: string }

-- The nine biomes; the index is the biome id stored with every vertex (0: the sea floor).
Biomes.LIST = table.freeze({
  table.freeze({ key = "ice", name = "Hielo" }),
  table.freeze({ key = "tundra", name = "Tundra" }),
  table.freeze({ key = "taiga", name = "Taiga" }),
  table.freeze({ key = "coldSteppe", name = "Estepa fría" }),
  table.freeze({ key = "grassland", name = "Pradera" }),
  table.freeze({ key = "temperateForest", name = "Bosque templado" }),
  table.freeze({ key = "desert", name = "Desierto" }),
  table.freeze({ key = "savanna", name = "Sabana" }),
  table.freeze({ key = "jungle", name = "Selva" }),
} :: { Biome })
Biomes.SEA_FLOOR = 0

local ICE, TUNDRA, TAIGA, COLD_STEPPE, GRASSLAND, TEMPERATE_FOREST, DESERT, SAVANNA, JUNGLE = 1, 2, 3, 4, 5, 6, 7, 8, 9
local BIOME_COUNT = 9

local function descriptor(key: string, min: number, max: number, default: number, step: number, decimals: number): Descriptor
  return table.freeze({ key = key, min = min, max = max, default = default, step = step, decimals = decimals })
end

local function color(key: string, default: number): Descriptor
  return descriptor(key, 0, 0xFFFFFF, default, 1, 0)
end

-- Order, ranges, defaults and steps approved by Miguel (4b.2, 22 nov). The sea floor colours were
-- left to this chat: sand C8B68C and mud 4E4A44.
Biomes.SETTINGS = table.freeze({
  descriptor("iceLimit", -200, 500, -12, 1, 0),
  descriptor("tundraLimit", -200, 500, -3, 1, 0),
  descriptor("coldLimit", -200, 500, 7, 1, 0),
  descriptor("warmLimit", -200, 500, 20, 1, 0),
  descriptor("dryLimit", 0, 100, 30, 5, 0),
  descriptor("wetLimit", 0, 100, 55, 5, 0),
  descriptor("temperatureBlend", 0.5, 20, 4, 0.5, 1),
  descriptor("humidityBlend", 1, 30, 8, 1, 0),
  descriptor("irregularity", 0, 2, 0.5, 0.1, 1),
  descriptor("rockStart", 0, 90, 30, 1, 0),
  descriptor("rockFull", 0, 90, 45, 1, 0),
  descriptor("colorVariation", 0, 30, 6, 1, 0),
  color("iceColor", 0xE6EDF2),
  color("tundraColor", 0x8C8A6C),
  color("taigaColor", 0x3F5B3B),
  color("coldSteppeColor", 0xA89D74),
  color("grasslandColor", 0x8DA650),
  color("temperateForestColor", 0x4D7B3B),
  color("desertColor", 0xD4B47C),
  color("savannaColor", 0xBCA75A),
  color("jungleColor", 0x2E6A2F),
  color("rockColor", 0x7C7269),
  color("sandColor", 0xC8B68C),
  color("mudColor", 0x4E4A44),
  -- 4b.3 (Miguel, 22 nov)
  descriptor("snowLimit", -200, 500, -5, 1, 0),
  descriptor("snowBlend", 0.5, 20, 4, 0.5, 1),
  descriptor("snowSlope", 0, 90, 40, 1, 0),
  color("snowColor", 0xF2F5F8),
  descriptor("beachHeight", 0, 50, 6, 1, 0),
  descriptor("beachSlope", 0, 90, 15, 1, 0),
  color("beachColor", 0xD9C79B),
  descriptor("hollowShade", 0, 80, 30, 5, 0),
  descriptor("ridgeLight", 0, 50, 15, 5, 0),
  descriptor("shadeSensitivity", 0, 20, 4, 0.5, 1),
})

-- Settings that are colours (shown as codes, with no − / + steps).
Biomes.COLOR_KEYS = table.freeze({
  iceColor = true,
  tundraColor = true,
  taigaColor = true,
  coldSteppeColor = true,
  grasslandColor = true,
  temperateForestColor = true,
  desertColor = true,
  savannaColor = true,
  jungleColor = true,
  rockColor = true,
  sandColor = true,
  mudColor = true,
  snowColor = true,
  beachColor = true,
} :: { [string]: boolean })

-- Colour setting of each biome, by biome id.
local BIOME_COLOR_KEYS: { string } = {
  "iceColor",
  "tundraColor",
  "taigaColor",
  "coldSteppeColor",
  "grasslandColor",
  "temperateForestColor",
  "desertColor",
  "savannaColor",
  "jungleColor",
}

-- ── Layer settings ──
local NOISE_PERIOD = 256 -- math.noise repeats every 256 units
local NOISE_SPREAD = 2 -- noise to "about ±1"
local EDGE_OCTAVES = 3
local EDGE_FREQUENCY = 6 -- border wiggles across the unit sphere
local EDGE_LACUNARITY = 2.3
local VARIATION_OCTAVES = 2
local VARIATION_SPACING = 300 -- studs between colour patches (the same on any radius)
local VARIATION_LACUNARITY = 2.6
local SAND_DEPTH = 0.04 -- sea floor: sand down to this share of the sea floor depth...
local MUD_DEPTH = 0.3 -- ...and mud from this one
local SLOPE_FADE = 5 -- degrees each side of the snow and beach slope limits
local BEACH_FULL = 0.6 -- the beach is full up to this share of its height

-- Studs: the curvature of the shading is the depth of a point below the mean of its four grid
-- neighbours, over the grid spacing squared, times this length. The
-- same on any radius and at every level of detail.
Biomes.SHADE_LENGTH = 49

local noise = math.noise

-- ── Settings ──
local function roundTo(value: number, decimals: number): number
  local factor = 10 ^ decimals
  return math.round(value * factor) / factor
end

-- Full, valid settings: missing or broken values take their defaults, the rest are rounded to
-- their decimals and kept within range.
function Biomes.sanitize(values: { [string]: number }?): Settings
  local out: { [string]: number } = {}
  for _, entry in Biomes.SETTINGS do
    local value: number? = if values then values[entry.key] else nil
    if type(value) ~= "number" or value ~= value then
      value = entry.default
    end
    out[entry.key] = math.clamp(roundTo(value :: number, entry.decimals), entry.min, entry.max)
  end
  return table.freeze(out) :: any
end

function Biomes.defaults(): Settings
  return Biomes.sanitize(nil)
end

-- Value of one setting by key.
function Biomes.get(settings: Settings, key: string): number
  return (settings :: any)[key]
end

-- Plain copy, as editable values.
function Biomes.toValues(settings: Settings): { [string]: number }
  local out: { [string]: number } = {}
  for _, entry in Biomes.SETTINGS do
    out[entry.key] = Biomes.get(settings, entry.key)
  end
  return out
end

-- Text that is the same for the same settings (part of the planet's identity).
function Biomes.key(settings: Settings): string
  local parts: { string } = table.create(#Biomes.SETTINGS)
  for i, entry in Biomes.SETTINGS do
    parts[i] = string.format("%.4f", Biomes.get(settings, entry.key))
  end
  return table.concat(parts, ",")
end

-- Colour code ("7A9A50") of a colour setting.
function Biomes.colorCode(value: number): string
  return string.format("%06X", math.clamp(math.floor(value), 0, 0xFFFFFF))
end

-- Colour setting from a typed code ("7A9A50" or "#7A9A50"); nil when it is not one.
function Biomes.parseColorCode(text: string): number?
  local code = string.match(text, "^%s*#?(%x%x%x%x%x%x)%s*$")
  if code == nil then
    return nil
  end
  return tonumber(code, 16)
end

-- ── Layers ──
export type Layers = {
  edgeTemperature: { NoiseLayer }, -- moves the temperature a little before the choice (empty: no irregularity)
  edgeHumidity: { NoiseLayer },
  variation: { NoiseLayer }, -- lighter and darker patches (empty: no variation)
  palette: { number }, -- r, g, b (0 to 1) of each biome, in id order
  rockR: number,
  rockG: number,
  rockB: number,
  sandR: number,
  sandG: number,
  sandB: number,
  mudR: number,
  mudG: number,
  mudB: number,
  rockStartCos: number, -- cosine of the slopes where rock starts and where it covers everything
  rockFullCos: number,
  snowR: number,
  snowG: number,
  snowB: number,
  beachR: number,
  beachG: number,
  beachB: number,
  snowStartCos: number, -- snow fades out between these two slopes
  snowEndCos: number,
  beachStartCos: number, -- the beach fades out between these two slopes
  beachEndCos: number,
}

local function octaves(seed: number, count: number, frequency: number, lacunarity: number): { NoiseLayer }
  local layers: { NoiseLayer } = table.create(count)
  local amplitude, total = 1, 0
  for _ = 1, count do
    total += amplitude
    amplitude *= 0.5
  end
  amplitude = 1
  for octave = 1, count do
    local octaveSeed = Seeds.derive(seed, "octave/" .. octave)
    layers[octave] = table.freeze({
      frequency = frequency,
      amplitude = amplitude / total,
      offsetX = Seeds.unit(Seeds.derive(octaveSeed, "x")) * NOISE_PERIOD,
      offsetY = Seeds.unit(Seeds.derive(octaveSeed, "y")) * NOISE_PERIOD,
      offsetZ = Seeds.unit(Seeds.derive(octaveSeed, "z")) * NOISE_PERIOD,
    })
    frequency *= lacunarity
    amplitude *= 0.5
  end
  return table.freeze(layers)
end

local NO_LAYERS: { NoiseLayer } = table.freeze({} :: { NoiseLayer })

local function fbm(layers: { NoiseLayer }, x: number, y: number, z: number): number
  local value = 0
  for _, layer in layers do
    local f = layer.frequency
    value += noise(x * f + layer.offsetX, y * f + layer.offsetY, z * f + layer.offsetZ) * layer.amplitude
  end
  return value
end

local function channels(value: number): (number, number, number)
  local code = math.clamp(math.floor(value), 0, 0xFFFFFF)
  local r = math.floor(code / 65536)
  local g = math.floor(code / 256) % 256
  local b = code % 256
  return r / 255, g / 255, b / 255
end

-- radius: studs, for the colour patches measured in studs.
function Biomes.build(seed: number, settings: Settings, radius: number): Layers
  local palette: { number } = table.create(BIOME_COUNT * 3, 0)
  for id, key in BIOME_COLOR_KEYS do
    local r, g, b = channels(Biomes.get(settings, key))
    palette[id * 3 - 2], palette[id * 3 - 1], palette[id * 3] = r, g, b
  end
  local rockR, rockG, rockB = channels(settings.rockColor)
  local sandR, sandG, sandB = channels(settings.sandColor)
  local mudR, mudG, mudB = channels(settings.mudColor)
  local snowR, snowG, snowB = channels(settings.snowColor)
  local beachR, beachG, beachB = channels(settings.beachColor)
  local function slopeCos(degrees: number): number
    return math.cos(math.rad(math.clamp(degrees, 0, 90)))
  end
  local irregular = settings.irregularity > 0
  return table.freeze({
    edgeTemperature = if irregular
      then octaves(Seeds.derive(seed, "biomes/edge/temperature"), EDGE_OCTAVES, EDGE_FREQUENCY, EDGE_LACUNARITY)
      else NO_LAYERS,
    edgeHumidity = if irregular
      then octaves(Seeds.derive(seed, "biomes/edge/humidity"), EDGE_OCTAVES, EDGE_FREQUENCY, EDGE_LACUNARITY)
      else NO_LAYERS,
    variation = if settings.colorVariation > 0
      then octaves(
        Seeds.derive(seed, "biomes/variation"),
        VARIATION_OCTAVES,
        radius / VARIATION_SPACING,
        VARIATION_LACUNARITY
      )
      else NO_LAYERS,
    palette = table.freeze(palette),
    rockR = rockR,
    rockG = rockG,
    rockB = rockB,
    sandR = sandR,
    sandG = sandG,
    sandB = sandB,
    mudR = mudR,
    mudG = mudG,
    mudB = mudB,
    rockStartCos = math.cos(math.rad(settings.rockStart)),
    rockFullCos = math.cos(math.rad(settings.rockFull)),
    snowR = snowR,
    snowG = snowG,
    snowB = snowB,
    beachR = beachR,
    beachG = beachG,
    beachB = beachB,
    snowStartCos = slopeCos(settings.snowSlope - SLOPE_FADE),
    snowEndCos = slopeCos(settings.snowSlope + SLOPE_FADE),
    beachStartCos = slopeCos(settings.beachSlope - SLOPE_FADE),
    beachEndCos = slopeCos(settings.beachSlope + SLOPE_FADE),
  })
end

-- ── Weights ──
local function smooth(x: number): number
  if x <= 0 then
    return 0
  elseif x >= 1 then
    return 1
  end
  return x * x * (3 - 2 * x)
end

-- 0 well below the limit, 1 well above it, a smooth step "width" wide centred on it.
local function above(value: number, limit: number, width: number): number
  return smooth((value - limit) / width + 0.5)
end

-- Band weights: the five temperature bands and the three humidity ones (each set adds up to 1).
local function bands(
  layers: Layers,
  settings: Settings,
  temperature: number,
  humidity: number,
  dx: number,
  dy: number,
  dz: number
): (number, number, number, number, number, number, number, number)
  local tWidth = settings.temperatureBlend
  local hWidth = settings.humidityBlend / 100
  local t, h = temperature, humidity
  if #layers.edgeTemperature > 0 then
    local swing = settings.irregularity * NOISE_SPREAD
    t += swing * tWidth * fbm(layers.edgeTemperature, dx, dy, dz)
    h += swing * hWidth * fbm(layers.edgeHumidity, dx, dy, dz)
  end
  -- chained steps (each band starts where the one below ends), so the weights add up to 1
  local c1 = above(t, settings.iceLimit, tWidth)
  local c2 = c1 * above(t, settings.tundraLimit, tWidth)
  local c3 = c2 * above(t, settings.coldLimit, tWidth)
  local c4 = c3 * above(t, settings.warmLimit, tWidth)
  local moist = above(h, settings.dryLimit / 100, hWidth)
  local wet = moist * above(h, settings.wetLimit / 100, hWidth)
  return 1 - c1, c1 - c2, c2 - c3, c3 - c4, c4, 1 - moist, moist - wet, wet
end

-- Weight of each biome at a point (they add up to 1), written into out[1..9].
function Biomes.weights(
  layers: Layers,
  settings: Settings,
  temperature: number,
  humidity: number,
  dx: number,
  dy: number,
  dz: number,
  out: { number }
)
  local ice, tundra, cold, temperate, hot, dry, middle, wet = bands(layers, settings, temperature, humidity, dx, dy, dz)
  out[ICE] = ice
  out[TUNDRA] = tundra
  out[TAIGA] = cold * (1 - dry)
  out[COLD_STEPPE] = (cold + temperate) * dry
  out[GRASSLAND] = temperate * middle
  out[TEMPERATE_FOREST] = temperate * wet
  out[DESERT] = hot * dry
  out[SAVANNA] = hot * middle
  out[JUNGLE] = hot * wet
end

-- Share of the dry biomes (Desierto and Estepa fría) at a point: where the dunes show.
function Biomes.desertShare(
  layers: Layers,
  settings: Settings,
  temperature: number,
  humidity: number,
  dx: number,
  dy: number,
  dz: number
): number
  local _, _, cold, temperate, hot, dry = bands(layers, settings, temperature, humidity, dx, dy, dz)
  return (cold + temperate + hot) * dry
end

-- ── Colour ──
local scratch: { number } = table.create(BIOME_COUNT, 0)

-- 1 on slopes gentler than the first cosine, 0 on slopes steeper than the second, smooth between.
local function gentle(slopeCos: number, startCos: number, endCos: number): number
  if startCos <= endCos then
    return if slopeCos >= startCos then 1 else 0
  end
  return smooth((slopeCos - endCos) / (startCos - endCos))
end

-- Material surfaces (4c.2; ids as Materials.SURFACES: 1 to 9 are the biomes).
local SURFACE_ROCK, SURFACE_SNOW, SURFACE_BEACH, SURFACE_SAND, SURFACE_MUD = 10, 11, 12, 13, 14
local SURFACE_COUNT = 14

-- Lays an overlay of the given share over the surfaces (the rest shrink in proportion).
local function overlay(surfaces: { number }, id: number, amount: number)
  local keep = 1 - amount
  for i = 1, SURFACE_COUNT do
    surfaces[i] *= keep
  end
  surfaces[id] += amount
end

-- Ground colour (r, g, b from 0 to 1, before the shading) and main biome of a point. n: height
-- in relief units; studs: the same height in studs; oceanDepth: the sea floor depth in relief
-- units; slopeCos: cosine of the slope (the surface normal against the point's direction, 1 on
-- flat ground). surfaces (optional, 4c.2): gets the share of each material surface at the point
-- (14 numbers that add up to 1).

function Biomes.colorAt(
  layers: Layers,
  settings: Settings,
  dx: number,
  dy: number,
  dz: number,
  n: number,
  studs: number,
  oceanDepth: number,
  temperature: number,
  humidity: number,
  slopeCos: number,
  surfaces: { number }?
): (number, number, number, number)
  local r, g, b = 0, 0, 0
  local main = Biomes.SEA_FLOOR
  if surfaces then
    for i = 1, SURFACE_COUNT do
      surfaces[i] = 0
    end
  end
  if n < 0 then
    -- sea floor: sand near the coast, mud in the deep
    local depth = if oceanDepth > 0 then -n / oceanDepth else 1
    local k = smooth((depth - SAND_DEPTH) / (MUD_DEPTH - SAND_DEPTH))
    r = layers.sandR + (layers.mudR - layers.sandR) * k
    g = layers.sandG + (layers.mudG - layers.sandG) * k
    b = layers.sandB + (layers.mudB - layers.sandB) * k
    if surfaces then
      surfaces[SURFACE_SAND] = 1 - k
      surfaces[SURFACE_MUD] = k
    end
  else
    Biomes.weights(layers, settings, temperature, humidity, dx, dy, dz, scratch)
    local palette = layers.palette
    local heaviest = -1
    for id = 1, BIOME_COUNT do
      local w = scratch[id]
      if w > 0 then
        r += palette[id * 3 - 2] * w
        g += palette[id * 3 - 1] * w
        b += palette[id * 3] * w
        if w > heaviest then
          heaviest, main = w, id
        end
        if surfaces then
          surfaces[id] = w
        end
      end
    end
  end

  -- beach: sand on land near the sea, on gentle ground (4b.3)
  if n >= 0 and settings.beachHeight > 0 then
    local height = settings.beachHeight
    local beach = 1 - smooth((studs - height * BEACH_FULL) / (height * (1 - BEACH_FULL)))
    if beach > 0 then
      beach *= gentle(slopeCos, layers.beachStartCos, layers.beachEndCos)
      r += (layers.beachR - r) * beach
      g += (layers.beachG - g) * beach
      b += (layers.beachB - b) * beach
      if surfaces and beach > 0 then
        overlay(surfaces, SURFACE_BEACH, beach)
      end
    end
  end

  -- rock on steep slopes
  local startCos, fullCos = layers.rockStartCos, layers.rockFullCos
  local rock: number
  if startCos > fullCos then
    rock = smooth((startCos - slopeCos) / (startCos - fullCos))
  else
    rock = if slopeCos < startCos then 1 else 0
  end
  if rock > 0 then
    r += (layers.rockR - r) * rock
    g += (layers.rockG - g) * rock
    b += (layers.rockB - b) * rock
    if surfaces then
      overlay(surfaces, SURFACE_ROCK, rock)
    end
  end

  -- snow on land where it is cold enough, except on steep slopes (4b.3)
  if n >= 0 then
    local snow = 1 - above(temperature, settings.snowLimit, settings.snowBlend)
    if snow > 0 then
      snow *= gentle(slopeCos, layers.snowStartCos, layers.snowEndCos)
      r += (layers.snowR - r) * snow
      g += (layers.snowG - g) * snow
      b += (layers.snowB - b) * snow
      if surfaces and snow > 0 then
        overlay(surfaces, SURFACE_SNOW, snow)
      end
    end
  end

  -- lighter and darker patches
  if #layers.variation > 0 then
    local shade = 1 + settings.colorVariation / 100 * NOISE_SPREAD * fbm(layers.variation, dx, dy, dz)
    r = math.clamp(r * shade, 0, 1)
    g = math.clamp(g * shade, 0, 1)
    b = math.clamp(b * shade, 0, 1)
  end
  return r, g, b, main
end

-- Brightness factor of the shading (4b.3) from the curvature of the ground: the mean height of
-- the four grid neighbours minus the point's own, over the grid spacing squared, times
-- SHADE_LENGTH (> 0 in a hollow, < 0 on a ridge).
function Biomes.shade(settings: Settings, curvature: number): number
  local amount = math.min(math.abs(curvature) * settings.shadeSensitivity, 1)
  if curvature > 0 then
    return 1 - settings.hollowShade / 100 * amount
  end
  return 1 + settings.ridgeLight / 100 * amount
end

return table.freeze(Biomes)
