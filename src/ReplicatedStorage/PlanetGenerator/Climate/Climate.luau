--!strict
--[[
  Climate · Planet Generator
  Etapa 4 - Clima y biomas (shared)

  Phase 4b.1: temperature and humidity at every point of the
  planet, for the biomes and colour of 4b.2 and the debug views of the test panel. The climate
  never changes the surface, so it does not touch the sea calibration or the seams.

  - Poles: an axis taken from the seed, spread evenly over the sphere, so each planet has its own
    (it will also serve for day and night). The latitude is measured from the true direction.
  - Temperature, °C: the planet's mean ("temperatureMean"), plus the latitude term (warmer at the
    equator, colder at the poles, "equatorPole" °C between them; the term averages 0 over the
    sphere, so the mean stays the mean: equator mean + 1/3, poles mean − 2/3 of it), minus the
    cooling with height, relative to the relief ("altitudeCooling" °C colder at the top of the
    relief, the same on any radius; under the sea the surface counts as height 0), plus noise
    ("temperatureNoise": about that many °C up or down).
  - Humidity, 0 to 1: a base calibrated when the record is made so the mean over the land is
    exactly "humidityMean" (like the sea share), plus the sea ("seaMoisture" more at the coast;
    half of it "seaReach" shelf widths inland), plus latitude bands like the Earth's (wet at the
    equator, dry about 30°, wet about 60°, dry at the poles; "latitudeBands" 1 = ±0.5), plus
    noise ("humidityNoise" %, up or down), kept within 0..1.
  - Both noises have 2 octaves; "climateScale" sets the size of their patches.

  Only plain arithmetic and math.noise on the way to a value (no exp or trigonometry), so the
  server and every player compute the same climate. Every layer takes its own seed from the
  planet's, so the climate never moves the relief and the other way round.
]]

local Relief = require(script.Parent.Relief)
local Seeds = require(script.Parent.Seeds)

type Descriptor = Relief.Descriptor
type NoiseLayer = Relief.NoiseLayer

local Climate = {}

export type Settings = {
  temperatureMean: number, -- °C, mean over the sphere at sea level
  equatorPole: number, -- °C between the equator and the poles
  altitudeCooling: number, -- °C colder at the top of the relief
  temperatureNoise: number, -- °C, about that much up or down
  humidityMean: number, -- %, mean over the land (calibrated)
  seaMoisture: number, -- 0..1 more humidity at the coast
  seaReach: number, -- shelf widths inland where the sea gives half of it
  latitudeBands: number, -- 0..1 strength of the latitude bands
  humidityNoise: number, -- %, about that much up or down
  climateScale: number, -- patch frequency of both noises: low = large patches
}

export type Layers = {
  axisX: number, -- polar axis (unit vector)
  axisY: number,
  axisZ: number,
  temperature: { NoiseLayer }, -- empty when temperatureNoise is 0
  humidity: { NoiseLayer }, -- empty when humidityNoise is 0
  humidityBase: number, -- calibrated so the land's mean humidity is humidityMean
  shelfWidth: number, -- from the relief: the unit of seaReach
}

local function descriptor(key: string, min: number, max: number, default: number, step: number, decimals: number): Descriptor
  return table.freeze({ key = key, min = min, max = max, default = default, step = step, decimals = decimals })
end

-- Order, ranges, defaults and steps approved by Miguel (4b.1, 22 nov).
Climate.SETTINGS = table.freeze({
  descriptor("temperatureMean", -200, 500, 15, 5, 0),
  descriptor("equatorPole", 0, 120, 50, 5, 0),
  descriptor("altitudeCooling", 0, 80, 30, 5, 0),
  descriptor("temperatureNoise", 0, 20, 4, 1, 0),
  descriptor("humidityMean", 0, 100, 50, 5, 0),
  descriptor("seaMoisture", 0, 1, 0.4, 0.05, 2),
  descriptor("seaReach", 0.25, 10, 1.5, 0.25, 2),
  descriptor("latitudeBands", 0, 1, 0.5, 0.05, 2),
  descriptor("humidityNoise", 0, 50, 15, 5, 0),
  descriptor("climateScale", 0.5, 12, 3, 0.5, 1),
})

-- ── Layer settings ──
local NOISE_PERIOD = 256 -- math.noise repeats every 256 units
local NOISE_OCTAVES = 2
local NOISE_LACUNARITY = 2.1
local NOISE_GAIN = 0.5
local NOISE_SPREAD = 2 -- noise to "about ±1": the 2-octave value rarely passes ±0.5
local BAND_SPREAD = 0.5 -- humidity swing of the bands at latitudeBands 1
local CALIBRATION_STEPS = 24
local GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5))

local noise = math.noise

-- ── Settings ──
local function roundTo(value: number, decimals: number): number
  local factor = 10 ^ decimals
  return math.round(value * factor) / factor
end

-- Full, valid settings: missing or broken values take their defaults, the rest are rounded to
-- their decimals and kept within range.
function Climate.sanitize(values: { [string]: number }?): Settings
  local out: { [string]: number } = {}
  for _, entry in Climate.SETTINGS do
    local value: number? = if values then values[entry.key] else nil
    if type(value) ~= "number" or value ~= value then
      value = entry.default
    end
    out[entry.key] = math.clamp(roundTo(value :: number, entry.decimals), entry.min, entry.max)
  end
  return table.freeze(out) :: any
end

function Climate.defaults(): Settings
  return Climate.sanitize(nil)
end

-- Value of one setting by key.
function Climate.get(settings: Settings, key: string): number
  return (settings :: any)[key]
end

-- Plain copy, as editable values.
function Climate.toValues(settings: Settings): { [string]: number }
  local out: { [string]: number } = {}
  for _, entry in Climate.SETTINGS do
    out[entry.key] = Climate.get(settings, entry.key)
  end
  return out
end

-- Text that is the same for the same settings (part of the planet's identity).
function Climate.key(settings: Settings): string
  local parts: { string } = table.create(#Climate.SETTINGS)
  for i, entry in Climate.SETTINGS do
    parts[i] = string.format("%.4f", Climate.get(settings, entry.key))
  end
  return table.concat(parts, ",")
end

-- Temperatures at sea level for the note of the planet sheet and the reports: equator and poles.
function Climate.extremes(settings: Settings): (number, number)
  return settings.temperatureMean + settings.equatorPole / 3, settings.temperatureMean - settings.equatorPole * 2 / 3
end

-- ── Layers ──
local function octaves(seed: number, frequency: number): { NoiseLayer }
  local layers: { NoiseLayer } = table.create(NOISE_OCTAVES)
  local amplitude, total = 1, 0
  for _ = 1, NOISE_OCTAVES do
    total += amplitude
    amplitude *= NOISE_GAIN
  end
  amplitude = 1
  for octave = 1, NOISE_OCTAVES do
    local octaveSeed = Seeds.derive(seed, "octave/" .. octave)
    layers[octave] = table.freeze({
      frequency = frequency,
      amplitude = amplitude / total,
      offsetX = Seeds.unit(Seeds.derive(octaveSeed, "x")) * NOISE_PERIOD,
      offsetY = Seeds.unit(Seeds.derive(octaveSeed, "y")) * NOISE_PERIOD,
      offsetZ = Seeds.unit(Seeds.derive(octaveSeed, "z")) * NOISE_PERIOD,
    })
    frequency *= NOISE_LACUNARITY
    amplitude *= NOISE_GAIN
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

-- Humidity before its calibrated base: the sea, the latitude bands and the noise. s is the sine
-- of the latitude (the direction along the polar axis); e the continent value from the coast.
local function humidityTerms(layers: Layers, settings: Settings, dx: number, dy: number, dz: number, s: number, e: number): number
  local sea = 1
  if e > 0 then
    local x = e / (settings.seaReach * layers.shelfWidth)
    sea = 1 / (1 + x * x)
  end
  -- cos(6 · latitude) from cos² of the latitude (Chebyshev): 1 at the equator, −1 near 30°,
  -- 1 near 60° and −1 at the poles
  local c2 = 1 - s * s
  local band = ((32 * c2 - 48) * c2 + 18) * c2 - 1
  local value = settings.seaMoisture * sea + settings.latitudeBands * BAND_SPREAD * band
  if #layers.humidity > 0 then
    value += settings.humidityNoise / 100 * NOISE_SPREAD * fbm(layers.humidity, dx, dy, dz)
  end
  return value
end

-- Climate layers of a planet: the polar axis and the noises from the seed, and the humidity base
-- calibrated over the land of the finished relief (the same 4,096 directions as the sea).
-- Returns the layers, the land's measured mean humidity (0 to 1; nil when there is no land) and
-- the land directions it measured, 5 numbers each (dx, dy, dz, height in relief units, e), so
-- the planet record can measure its biomes on them (Phase 4b.2).
function Climate.build(
  seed: number,
  settings: Settings,
  relief: Relief.Settings,
  reliefLayers: Relief.Layers,
  thresholds: Relief.Thresholds
): (Layers, number?, { number })
  -- polar axis: a direction spread evenly over the sphere
  local axisSeed = Seeds.derive(seed, "climate/axis")
  local z = Seeds.unit(Seeds.derive(axisSeed, "z")) * 2 - 1
  local angle = Seeds.unit(Seeds.derive(axisSeed, "angle")) * 2 * math.pi
  local ring = math.sqrt(1 - z * z)
  local draft: Layers = {
    axisX = ring * math.cos(angle),
    axisY = z,
    axisZ = ring * math.sin(angle),
    temperature = if settings.temperatureNoise > 0
      then octaves(Seeds.derive(seed, "climate/temperature"), settings.climateScale)
      else NO_LAYERS,
    humidity = if settings.humidityNoise > 0
      then octaves(Seeds.derive(seed, "climate/humidity"), settings.climateScale)
      else NO_LAYERS,
    humidityBase = 0,
    shelfWidth = relief.shelfWidth,
  }

  -- humidity of every land direction before the base
  local count = Relief.CALIBRATION_SAMPLES
  local terms: { number } = {}
  local land: { number } = {}
  for i = 0, count - 1 do
    local y = 1 - (i + 0.5) / count * 2
    local r = math.sqrt(1 - y * y)
    local turn = GOLDEN_ANGLE * i
    local dx, dz = math.cos(turn) * r, math.sin(turn) * r
    local n, e = Relief.evaluateWithCoast(reliefLayers, relief, thresholds, dx, y, dz)
    if n >= 0 then
      local s = dx * draft.axisX + y * draft.axisY + dz * draft.axisZ
      table.insert(terms, humidityTerms(draft, settings, dx, y, dz, s, e))
      table.insert(land, dx)
      table.insert(land, y)
      table.insert(land, dz)
      table.insert(land, n)
      table.insert(land, e)
    end
  end

  local target = settings.humidityMean / 100
  local function landMean(base: number): number
    local total = 0
    for _, value in terms do
      total += math.clamp(base + value, 0, 1)
    end
    return total / #terms
  end
  local measured: number? = nil
  if #terms > 0 then
    -- the mean grows with the base: bisection (every term is within ±3)
    local low, high = -4, 4
    for _ = 1, CALIBRATION_STEPS do
      local middle = (low + high) / 2
      if landMean(middle) < target then
        low = middle
      else
        high = middle
      end
    end
    draft.humidityBase = (low + high) / 2
    measured = landMean(draft.humidityBase)
  else
    draft.humidityBase = target
  end
  return table.freeze(draft), measured, land
end

-- Temperature (°C) and humidity (0 to 1) at a unit direction. n: the surface height in relief
-- units there (Relief.evaluateWithCoast); e: its continent value from the coast.
function Climate.at(layers: Layers, settings: Settings, dx: number, dy: number, dz: number, n: number, e: number): (number, number)
  local s = dx * layers.axisX + dy * layers.axisY + dz * layers.axisZ
  local temperature = settings.temperatureMean + settings.equatorPole * (1 / 3 - s * s)
  if n > 0 then
    temperature -= settings.altitudeCooling * n
  end
  if #layers.temperature > 0 then
    temperature += settings.temperatureNoise * NOISE_SPREAD * fbm(layers.temperature, dx, dy, dz)
  end
  local humidity = math.clamp(layers.humidityBase + humidityTerms(layers, settings, dx, dy, dz, s, e), 0, 1)
  return temperature, humidity
end

return table.freeze(Climate)
