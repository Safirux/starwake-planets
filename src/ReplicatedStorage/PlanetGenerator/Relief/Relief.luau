--!strict
--[[
  Relief · Planet Generator
  Etapa 3 - Relieve (shared)

  Generator v2 relief: the relief settings of the planet record, the noise layers built from the
  seed, the thresholds measured when the record is made, and the height function in relief units
  (−1 to 1; times the relief height it gives studs).

  Shape:
  - Continents (4a.1): low-frequency noise on a warped direction decides land and sea. The
    continent value minus the coast threshold ("e") is positive on land and negative under the sea.
  - Coast profile (4a.1): on land the ground rises gently from the coast (height 0) to the land
    height; under the sea it drops over a shallow shelf, then down a steeper slope to the sea floor.
  - Gentle relief (4a.1): the Phase 1 noise (8 octaves, same seed path, so the same shape as in
    v1), scaled by "roughness", over everything. Near the coast it makes islands and bays.
  - Mountains (4a.2, approved on 22 nov): ranges inland. A low-frequency mask on the warped
    direction picks where ranges run ("mountainCoverage": share of the land). They start
    "mountainInland" shelf widths from the coast and rise over one more (the foothills), so they
    never reach the sea. Ridged multifractal noise (5 octaves, each weighted by the one before):
    sharp crests and smooth valleys; "sharpness" goes from broad crests (0) to very sharp (1). The
    ridged value is spread to 0..1 with ranges measured for each sharpness; the peaks reach
    "mountainHeight" above the land.
  - Hills (4a.3, approved on 22 nov): zones picked by their own mask ("hillCoverage"), with plains
    between them; rolling 3-octave noise up to "hillHeight", starting where the beach ends.
  - Plateaus (4a.3): zones by their own mask ("plateauCoverage"); flat-topped mesas whose height
    is cut into "plateauSteps" terraces with short rounded risers (0 steps: one flat top with a
    steep edge). The zone shrinks the mesas towards its border instead of lowering them, so the
    edges stay steep. Near the sea the mesas end in a steep drop just inland of the beach. Mesas
    and dunes stay out of the mountain ranges.
  - Dunes (4a.3): zones by their own mask ("duneCoverage"). Sizes in studs, the same on any
    radius: crests every "duneSpacing" studs along the angle from a wind axis taken from the seed
    (crests are circles around that axis, evenly spaced everywhere), bent by noise, with a long gentle windward side and a short steep
    lee side, "duneHeight" studs high. Since 4b.2 they show only in the dry biomes (Desierto and
    Estepa fría): evaluateParts gives them apart and PlanetField scales them by that share.
  - Canyons (4a.4, approved on 22 nov): zones by their own mask ("canyonCoverage"). Channels run
    where a 2-octave noise crosses 0 ("canyonWidth" each side, in that noise's units), with a flat
    floor and walls cut into "canyonSteps" terraces with wide rounded risers (0: smooth walls),
    "canyonDepth" deep. They
    start inland and the cut never takes the floor below CANYON_DRY above the sea, so canyons
    never flood or change the coast.
  - Craters (4a.4): everywhere, land and sea floor. Three sizes between "craterMin" and
    "craterMax" studs (the same on any radius), each on two lattices of equal-angle cells over
    the six faces of the cube around the sphere (the second moved half a cell). A cell holds a
    crater with chance "craterDensity", centred at random and only if the whole crater, rim
    included, fits inside the cell, so a point only ever looks at its own cell in each lattice
    and chunks always agree. Bowl with a raised rim; depth "craterDepth" times the diameter for
    the small ones; the larger they are, the shallower, with a wider flat floor and a central
    peak (complex craters). Overlapping craters add up.
  - Soft limit: heights beyond 0.8 are compressed, so the result never leaves −1..1 (the
    quadtree uses the relief height as the ground's bound).

  Every feature is computed only where its zone is, so the sea, the coast and the plains cost
  what they did. Every feature but the craters stays on land (e > 0).

  Sea level is always the base radius (height 0). When the record is made, 4,096 directions spread
  over the sphere are measured: the coast threshold leaves the asked share of them below 0
  (craters included), and each zone mask threshold gives its feature the asked share of the land.

  Every layer takes its own seed from the planet's, so changing one setting never moves the
  others. Plain numbers only, so the server and every player compute the same surface.
]]

local Seeds = require(script.Parent.Seeds)

local Relief = {}

export type Settings = {
  reliefPercent: number, -- relief height, % of the radius
  seaPercent: number, -- share of the surface below sea level, %
  continentScale: number, -- continent frequency: low = few large continents, high = many small ones
  warp: number, -- 0 = round shapes, 1 = twisted shapes
  shelfWidth: number, -- width of the coast transition, in continent-noise units
  oceanDepth: number, -- sea floor depth, fraction of the relief height
  landHeight: number, -- base height of the land, fraction of the relief height
  roughness: number, -- weight of the gentle relief
  mountainHeight: number, -- peaks above the land, fraction of the relief height
  mountainCoverage: number, -- share of the land with mountain ranges, %
  mountainScale: number, -- range frequency: low = few long ranges, high = many short ones
  sharpness: number, -- 0 = broad crests, 1 = very sharp crests
  mountainInland: number, -- where the foothills start, in shelf widths from the coast
  hillHeight: number, -- hills above the land, fraction of the relief height
  hillCoverage: number, -- share of the land with hills, %
  hillScale: number, -- hill frequency: low = large hills, high = small ones
  plateauHeight: number, -- mesa tops above the land, fraction of the relief height
  plateauCoverage: number, -- share of the land with mesas, %
  plateauScale: number, -- mesa frequency: low = large mesas, high = small ones
  plateauSteps: number, -- terraces of a mesa (0: one flat top)
  duneHeight: number, -- studs
  duneSpacing: number, -- studs between two crests
  duneCoverage: number, -- share of the land with dunes, %
  craterDensity: number, -- 0 = none, 1 = a crater in every cell (a moon)
  craterMax: number, -- diameter of the largest craters, studs
  craterMin: number, -- diameter of the smallest craters, studs
  craterDepth: number, -- depth of the small craters, share of their diameter
  canyonDepth: number, -- canyon depth, fraction of the relief height
  canyonCoverage: number, -- share of the land with canyons, %
  canyonScale: number, -- canyon frequency: low = large and long, high = small
  canyonWidth: number, -- channel half width, in channel-noise units
  canyonSteps: number, -- terraces on the canyon walls (0: smooth walls)
}

-- One lattice of craters of one size: cells of equal angle on each face of the cube around the
-- sphere; a cell holds at most one crater, which never leaves its cell.
export type CraterScale = {
  seed: number,
  cells: number, -- cells per face side
  shift: number, -- cells the lattice is moved by: 0, or 0.5 for the second lattice of a size
  radiusLow: number, -- crater radius, in radians, from this...
  radiusHigh: number, -- ...to this
}

export type Descriptor = {
  key: string,
  min: number,
  max: number,
  default: number,
  step: number,
  decimals: number,
}

export type NoiseLayer = {
  frequency: number,
  amplitude: number,
  offsetX: number,
  offsetY: number,
  offsetZ: number,
}

export type Layers = {
  continents: { NoiseLayer },
  warp: { NoiseLayer }, -- the three components (x, y, z) of the warp, at one frequency
  warpAmount: number, -- unit-sphere displacement per unit of warp noise (0: no warp)
  detail: { NoiseLayer }, -- empty when the roughness is 0
  -- each feature: its zone mask and its shape; both empty when the feature is off
  ranges: { NoiseLayer },
  ridges: { NoiseLayer },
  ridgePower: number, -- crest shape from the sharpness
  ridgeLow: number, -- ridged values spread to 0..1 between these two
  ridgeHigh: number,
  hillZones: { NoiseLayer },
  hills: { NoiseLayer },
  plateauZones: { NoiseLayer },
  plateaus: { NoiseLayer },
  duneZones: { NoiseLayer },
  duneBend: NoiseLayer, -- bends the crests
  duneSize: NoiseLayer, -- varies their height
  duneAxisX: number, -- wind axis (unit vector): crests are circles around it
  duneAxisY: number,
  duneAxisZ: number,
  duneFrequency: number, -- crests per radian of angle from the wind axis (radius / spacing)
  duneAmount: number, -- dune height in relief units
  canyonZones: { NoiseLayer },
  canyons: { NoiseLayer }, -- the channels run where this noise crosses 0
  craterScales: { CraterScale }, -- empty when there are no craters
  craterLimit: number, -- cell hashes below this hold a crater
  craterDepth: number, -- depth / diameter of the smallest craters
  craterLogLow: number, -- log of the smallest and largest diameters (studs), for the shape
  craterLogHigh: number,
  radius: number, -- studs
  reliefHeight: number, -- studs
}

-- Zone thresholds of a planet: mask values where each feature starts (the coast for the sea).
-- math.huge: the feature is off; -math.huge: it covers all the land.
export type Thresholds = {
  sea: number,
  ranges: number,
  hills: number,
  plateaus: number,
  dunes: number,
  canyons: number,
}

local function descriptor(key: string, min: number, max: number, default: number, step: number, decimals: number): Descriptor
  return table.freeze({ key = key, min = min, max = max, default = default, step = step, decimals = decimals })
end

-- Order, ranges, defaults and steps approved by Miguel (4a.1 to 4a.4, 22 nov).
Relief.SETTINGS = table.freeze({
  descriptor("reliefPercent", 2, 8, 5, 0.5, 1),
  descriptor("seaPercent", 0, 90, 60, 5, 0),
  descriptor("continentScale", 0.5, 4, 1.5, 0.25, 2),
  descriptor("warp", 0, 1, 0.5, 0.05, 2),
  descriptor("shelfWidth", 0.02, 0.3, 0.08, 0.01, 2),
  descriptor("oceanDepth", 0.2, 1, 0.7, 0.05, 2),
  descriptor("landHeight", 0, 0.5, 0.15, 0.05, 2),
  descriptor("roughness", 0, 0.6, 0.3, 0.05, 2),
  descriptor("mountainHeight", 0, 0.8, 0.5, 0.05, 2),
  descriptor("mountainCoverage", 0, 100, 35, 5, 0),
  descriptor("mountainScale", 0.5, 6, 2.5, 0.25, 2),
  descriptor("sharpness", 0, 1, 0.6, 0.05, 2),
  descriptor("mountainInland", 0, 6, 1, 0.25, 2), -- 1 after seeing 2 and 1 (Miguel, 22 nov)
  descriptor("hillHeight", 0, 0.3, 0.08, 0.01, 2),
  descriptor("hillCoverage", 0, 100, 40, 5, 0),
  descriptor("hillScale", 1, 12, 6, 0.5, 1),
  descriptor("plateauHeight", 0, 0.5, 0.12, 0.01, 2),
  descriptor("plateauCoverage", 0, 100, 15, 5, 0),
  descriptor("plateauScale", 1, 12, 4, 0.5, 1),
  descriptor("plateauSteps", 0, 8, 3, 1, 0),
  descriptor("duneHeight", 0, 40, 10, 1, 0),
  descriptor("duneSpacing", 30, 400, 120, 10, 0),
  descriptor("duneCoverage", 0, 100, 10, 5, 0),
  descriptor("craterDensity", 0, 1, 0.15, 0.05, 2),
  descriptor("craterMax", 100, 6000, 1500, 100, 0),
  descriptor("craterMin", 20, 1000, 60, 10, 0),
  descriptor("craterDepth", 0.05, 0.3, 0.15, 0.01, 2),
  descriptor("canyonDepth", 0, 0.4, 0.15, 0.01, 2),
  descriptor("canyonCoverage", 0, 100, 20, 5, 0),
  descriptor("canyonScale", 1, 12, 5, 0.5, 1),
  descriptor("canyonWidth", 0.02, 0.2, 0.06, 0.01, 2),
  descriptor("canyonSteps", 0, 6, 2, 1, 0),
})

Relief.CALIBRATION_SAMPLES = 4096

-- ── Layer settings ──
local NOISE_PERIOD = 256 -- math.noise repeats every 256 units, so larger offsets add nothing
-- Gentle relief: the Phase 1 noise, unchanged
local DETAIL_OCTAVES = 8
local DETAIL_FREQUENCY = 1.6
local DETAIL_LACUNARITY = 2.03
local DETAIL_GAIN = 0.5
-- Continents (base frequency = continentScale, features across the unit sphere)
local CONTINENT_OCTAVES = 4
local CONTINENT_LACUNARITY = 2.11
local CONTINENT_GAIN = 0.5
local WARP_FREQUENCY = 1.3 -- warp noise frequency, relative to the continents'
local WARP_REACH = 1.2 -- displacement at warp 1, in continent features per unit of warp noise
-- Coast profile
local SHELF_SHARE = 0.12 -- share of the sea floor depth reached at the edge of the shelf
local SLOPE_WIDTHS = 1.5 -- the slope after the shelf spans this many shelf widths
local LAND_WIDTHS = 2 -- the land reaches its base height after this many shelf widths
-- Zones (all features)
local ZONE_OCTAVES = 2
local ZONE_LACUNARITY = 2.1
local ZONE_EDGE = 0.1 -- mask units over which a zone fades in, centred on its threshold
-- Mountains (base frequency of the range mask = mountainScale)
local FOOT_WIDTHS = 1 -- the foothills span this many shelf widths
local RIDGE_OCTAVES = 5
local RIDGE_FREQUENCY = 4 -- crest frequency, relative to the range mask's
local RIDGE_LACUNARITY = 2.07
local RIDGE_SCALE = 1.6 -- noise distance from the crest line where a crest ends
local RIDGE_WEIGHT_GAIN = 2 -- how much a crest lets the next octave through (multifractal)
local SHARP_POWER = 2 -- crest power = 1 + SHARP_POWER × sharpness
-- 5th and 99.5th percentiles of the ridged value at sharpness 0, 0.25, 0.5, 0.75 and 1
-- (measured on 22 nov over 30,000 points); the ridged value is spread to 0..1 between them.
local RIDGE_LOWS = { 0.214, 0.079, 0.031, 0.013, 0.005 }
local RIDGE_HIGHS = { 0.927, 0.895, 0.868, 0.842, 0.820 }
-- Hills (shape frequency = hillScale; zones are twice as large)
local HILL_OCTAVES = 3
local HILL_LACUNARITY = 2.05
local HILL_SPREAD = 1.5 -- noise to 0..1: 0.5 + value × this
local HILL_COAST_WIDTHS = 1 -- hills reach full height one shelf width from the coast
-- Plateaus (shape frequency = plateauScale; zones are twice as large)
local PLATEAU_OCTAVES = 2
local PLATEAU_LACUNARITY = 2.2
local MESA_RISE = 0.25 -- noise units from a mesa's outline to its highest tier
local MESA_EDGE = 0.04 -- noise units of the edge of a mesa without terraces
local TERRACE_EDGE = 0.12 -- share of each terrace band taken by its riser (about 50° cliffs)
local ZONE_SHRINK = 0.5 -- noise units a mesa shrinks by at the border of its zone
local PLATEAU_COAST_WIDTHS = 0.35 -- mesas end this many shelf widths from the coast
-- Dunes
local DUNE_ZONE_FREQUENCY = 3 -- zones across the unit sphere
local DUNE_BEND = 1.2 -- crest spacings the crests bend by
local DUNE_BEND_SPACINGS = 10 -- the bend changes over this many spacings
local DUNE_SIZE_SPACINGS = 6 -- the height changes over this many spacings
local DUNE_LEE = 0.25 -- share of a dune taken by its steep lee side
-- Craters (sizes in studs; three sizes, two lattices each)
local CRATER_SIZES = 3
local CRATER_LATTICES = 2
local CRATER_FILL = 0.3 -- largest crater radius of a size, as a share of its cell
local RIM_WIDTH = 0.35 -- the rim spreads this share of the radius on each side of the edge
local CRATER_REACH = 1 + RIM_WIDTH
local RIM_SHARE = 0.22 -- rim height, share of the depth
local FLOOR_SHARE = 0.45 -- flat floor of the largest craters, share of the radius
local PEAK_SHARE = 0.35 -- central peak of the largest craters, share of the depth
local PEAK_WIDTH = 0.2 -- central peak radius, share of the crater radius
local COMPLEX_SHALLOWER = 0.5 -- the largest craters are this much shallower (depth / diameter)
local QUARTER = math.pi / 4
local TWO_POW_32 = 4294967296
-- Canyons (channel frequency = canyonScale; zones are twice as large)
local CANYON_OCTAVES = 2
local CANYON_LACUNARITY = 2.3
local CANYON_FLOOR = 0.3 -- flat floor, share of the channel's half width
-- Share of each wall terrace taken by its riser. The walls are narrow, so the mesas' 12 % made
-- risers thinner than a cell at mid distance and the walls looked jagged (Miguel, 22 nov: 40 %).
local CANYON_TERRACE_EDGE = 0.4
local CANYON_DRY = 0.02 -- the floor stays at least this far above the sea, relief units
-- Soft limit
local KNEE = 0.8
-- Calibration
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
function Relief.sanitize(values: { [string]: number }?): Settings
  local out: { [string]: number } = {}
  for _, entry in Relief.SETTINGS do
    local value: number? = if values then values[entry.key] else nil
    if type(value) ~= "number" or value ~= value then
      value = entry.default
    end
    out[entry.key] = math.clamp(roundTo(value :: number, entry.decimals), entry.min, entry.max)
  end
  return table.freeze(out) :: any
end

function Relief.defaults(): Settings
  return Relief.sanitize(nil)
end

-- Value of one setting by key.
function Relief.get(settings: Settings, key: string): number
  return (settings :: any)[key]
end

-- Plain copy, as editable values.
function Relief.toValues(settings: Settings): { [string]: number }
  local out: { [string]: number } = {}
  for _, entry in Relief.SETTINGS do
    out[entry.key] = Relief.get(settings, entry.key)
  end
  return out
end

-- Text that is the same for the same settings (part of the planet's identity).
function Relief.key(settings: Settings): string
  local parts: { string } = table.create(#Relief.SETTINGS)
  for i, entry in Relief.SETTINGS do
    parts[i] = string.format("%.4f", Relief.get(settings, entry.key))
  end
  return table.concat(parts, ",")
end

-- ── Layers ──
local function offsetLayer(seed: number, frequency: number, amplitude: number): NoiseLayer
  return table.freeze({
    frequency = frequency,
    amplitude = amplitude,
    offsetX = Seeds.unit(Seeds.derive(seed, "x")) * NOISE_PERIOD,
    offsetY = Seeds.unit(Seeds.derive(seed, "y")) * NOISE_PERIOD,
    offsetZ = Seeds.unit(Seeds.derive(seed, "z")) * NOISE_PERIOD,
  })
end

-- Octaves whose amplitudes add up to 1.
local function octaves(seed: number, count: number, frequency: number, lacunarity: number, gain: number): { NoiseLayer }
  local amplitudes: { number } = table.create(count)
  local amplitude, total = 1, 0
  for octave = 1, count do
    amplitudes[octave] = amplitude
    total += amplitude
    amplitude *= gain
  end
  local layers: { NoiseLayer } = table.create(count)
  for octave = 1, count do
    layers[octave] = offsetLayer(Seeds.derive(seed, "octave/" .. octave), frequency, amplitudes[octave] / total)
    frequency *= lacunarity
  end
  return table.freeze(layers)
end

-- Value of a table measured at sharpness 0, 0.25, 0.5, 0.75 and 1, for any sharpness.
local function bySharpness(values: { number }, sharpness: number): number
  local position = math.clamp(sharpness, 0, 1) * (#values - 1) + 1
  local below = math.floor(position)
  if below >= #values then
    return values[#values]
  end
  local t = position - below
  return values[below] + (values[below + 1] - values[below]) * t
end

local NO_LAYERS: { NoiseLayer } = table.freeze({})

-- Crater lattices: three sizes between the smallest and largest diameters, two lattices each
-- (the second moved half a cell), so craters can sit anywhere and overlap.
local function craterScales(seed: number, settings: Settings, radius: number): { CraterScale }
  local scales: { CraterScale } = {}
  if settings.craterDensity <= 0 then
    return table.freeze(scales)
  end
  local high = math.max(settings.craterMax, settings.craterMin)
  local low = math.min(settings.craterMax, settings.craterMin)
  local ratio = (high / low) ^ (1 / CRATER_SIZES)
  for size = 1, CRATER_SIZES do
    local diameterHigh = high / ratio ^ (size - 1)
    local radiusHigh = diameterHigh / 2 / radius -- radians
    local radiusLow = radiusHigh / ratio
    local cells = math.max(1, math.floor(math.pi / 2 / (radiusHigh / CRATER_FILL)))
    -- a crater larger than a face allows is made smaller
    radiusHigh = math.min(radiusHigh, math.pi / 2 / cells * CRATER_FILL)
    radiusLow = math.min(radiusLow, radiusHigh)
    for lattice = 1, CRATER_LATTICES do
      table.insert(
        scales,
        table.freeze({
          seed = Seeds.derive(seed, "craters/" .. size .. "/" .. lattice),
          cells = cells,
          shift = if lattice % 2 == 0 then 0.5 else 0,
          radiusLow = radiusLow,
          radiusHigh = radiusHigh,
        })
      )
    end
  end
  return table.freeze(scales)
end

-- radius: studs, for the features measured in studs (dunes and craters).
function Relief.buildLayers(seed: number, settings: Settings, radius: number): Layers
  local continentFrequency = settings.continentScale
  local warpSeed = Seeds.derive(seed, "warp")
  local warpFrequency = continentFrequency * WARP_FREQUENCY
  local reliefHeight = radius * settings.reliefPercent / 100
  local mountains = settings.mountainHeight > 0 and settings.mountainCoverage > 0
  local hills = settings.hillHeight > 0 and settings.hillCoverage > 0
  local plateaus = settings.plateauHeight > 0 and settings.plateauCoverage > 0
  local dunes = settings.duneHeight > 0 and settings.duneCoverage > 0
  local canyons = settings.canyonDepth > 0 and settings.canyonCoverage > 0
  local duneFrequency = radius / settings.duneSpacing
  local craterHigh = math.max(settings.craterMax, settings.craterMin)
  local craterLow = math.min(settings.craterMax, settings.craterMin)

  -- wind axis from the seed: a direction spread evenly over the sphere
  local axisSeed = Seeds.derive(seed, "dunes/axis")
  local z = Seeds.unit(Seeds.derive(axisSeed, "z")) * 2 - 1
  local angle = Seeds.unit(Seeds.derive(axisSeed, "angle")) * 2 * math.pi
  local ring = math.sqrt(1 - z * z)

  local layers: Layers = {
    continents = octaves(
      Seeds.derive(seed, "continents"),
      CONTINENT_OCTAVES,
      continentFrequency,
      CONTINENT_LACUNARITY,
      CONTINENT_GAIN
    ),
    warp = table.freeze({
      offsetLayer(Seeds.derive(warpSeed, "x"), warpFrequency, 1),
      offsetLayer(Seeds.derive(warpSeed, "y"), warpFrequency, 1),
      offsetLayer(Seeds.derive(warpSeed, "z"), warpFrequency, 1),
    }),
    warpAmount = settings.warp * WARP_REACH / continentFrequency,
    detail = if settings.roughness > 0
      then octaves(Seeds.derive(seed, "height"), DETAIL_OCTAVES, DETAIL_FREQUENCY, DETAIL_LACUNARITY, DETAIL_GAIN)
      else NO_LAYERS,
    ranges = if mountains
      then octaves(Seeds.derive(seed, "ranges"), ZONE_OCTAVES, settings.mountainScale, ZONE_LACUNARITY, 0.5)
      else NO_LAYERS,
    ridges = if mountains
      then octaves(
        Seeds.derive(seed, "ridges"),
        RIDGE_OCTAVES,
        settings.mountainScale * RIDGE_FREQUENCY,
        RIDGE_LACUNARITY,
        0.5
      )
      else NO_LAYERS,
    ridgePower = 1 + SHARP_POWER * settings.sharpness,
    ridgeLow = bySharpness(RIDGE_LOWS, settings.sharpness),
    ridgeHigh = bySharpness(RIDGE_HIGHS, settings.sharpness),
    hillZones = if hills
      then octaves(Seeds.derive(seed, "hills/zones"), ZONE_OCTAVES, settings.hillScale / 2, ZONE_LACUNARITY, 0.5)
      else NO_LAYERS,
    hills = if hills
      then octaves(Seeds.derive(seed, "hills"), HILL_OCTAVES, settings.hillScale, HILL_LACUNARITY, 0.5)
      else NO_LAYERS,
    plateauZones = if plateaus
      then octaves(Seeds.derive(seed, "plateaus/zones"), ZONE_OCTAVES, settings.plateauScale / 2, ZONE_LACUNARITY, 0.5)
      else NO_LAYERS,
    plateaus = if plateaus
      then octaves(Seeds.derive(seed, "plateaus"), PLATEAU_OCTAVES, settings.plateauScale, PLATEAU_LACUNARITY, 0.5)
      else NO_LAYERS,
    duneZones = if dunes
      then octaves(Seeds.derive(seed, "dunes/zones"), ZONE_OCTAVES, DUNE_ZONE_FREQUENCY, ZONE_LACUNARITY, 0.5)
      else NO_LAYERS,
    duneBend = offsetLayer(Seeds.derive(seed, "dunes/bend"), duneFrequency / DUNE_BEND_SPACINGS, DUNE_BEND),
    duneSize = offsetLayer(Seeds.derive(seed, "dunes/size"), duneFrequency / DUNE_SIZE_SPACINGS, 1),
    duneAxisX = ring * math.cos(angle),
    duneAxisY = z,
    duneAxisZ = ring * math.sin(angle),
    duneFrequency = duneFrequency,
    duneAmount = if reliefHeight > 0 then settings.duneHeight / reliefHeight else 0,
    canyonZones = if canyons
      then octaves(Seeds.derive(seed, "canyons/zones"), ZONE_OCTAVES, settings.canyonScale / 2, ZONE_LACUNARITY, 0.5)
      else NO_LAYERS,
    canyons = if canyons
      then octaves(Seeds.derive(seed, "canyons"), CANYON_OCTAVES, settings.canyonScale, CANYON_LACUNARITY, 0.5)
      else NO_LAYERS,
    craterScales = craterScales(seed, settings, radius),
    craterLimit = settings.craterDensity * TWO_POW_32,
    craterDepth = settings.craterDepth,
    craterLogLow = math.log(craterLow),
    craterLogHigh = math.log(craterHigh),
    radius = radius,
    reliefHeight = reliefHeight,
  }
  return table.freeze(layers)
end

-- ── Raw layer values ──
local function fbm(layers: { NoiseLayer }, x: number, y: number, z: number): number
  local value = 0
  for _, layer in layers do
    local f = layer.frequency
    value += noise(x * f + layer.offsetX, y * f + layer.offsetY, z * f + layer.offsetZ) * layer.amplitude
  end
  return value
end

-- Continent value (about −0.7 to 0.7), gentle relief (about −1 to 1) and the warped direction
-- the continents, zones and shapes are measured on.
local function sampleBase(layers: Layers, dx: number, dy: number, dz: number): (number, number, number, number, number)
  local px, py, pz = dx, dy, dz
  local amount = layers.warpAmount
  if amount > 0 then
    local warp = layers.warp
    local wx, wy, wz = warp[1], warp[2], warp[3]
    local f = wx.frequency
    local sx, sy, sz = dx * f, dy * f, dz * f
    px = dx + noise(sx + wx.offsetX, sy + wx.offsetY, sz + wx.offsetZ) * amount
    py = dy + noise(sx + wy.offsetX, sy + wy.offsetY, sz + wy.offsetZ) * amount
    pz = dz + noise(sx + wz.offsetX, sy + wz.offsetY, sz + wz.offsetZ) * amount
  end
  return fbm(layers.continents, px, py, pz), fbm(layers.detail, dx, dy, dz), px, py, pz
end

-- ── Height ──
local function smooth(x: number): number
  if x <= 0 then
    return 0
  elseif x >= 1 then
    return 1
  end
  return x * x * (3 - 2 * x)
end

-- Share of a zone at a point: 0 outside, 1 inside, fading in around the threshold.
local function zoneWeight(zones: { NoiseLayer }, threshold: number, px: number, py: number, pz: number): number
  if threshold == -math.huge then
    return 1
  end
  return smooth((fbm(zones, px, py, pz) - threshold) / ZONE_EDGE + 0.5)
end

-- Coast profile in relief units: e > 0 on land, e < 0 under the sea, 0 at sea level.
function Relief.profile(settings: Settings, e: number): number
  local width = settings.shelfWidth
  if e >= 0 then
    return settings.landHeight * smooth(e / (width * LAND_WIDTHS))
  end
  local t = -e / width
  return -settings.oceanDepth * (SHELF_SHARE * smooth(t) + (1 - SHELF_SHARE) * smooth((t - 1) / SLOPE_WIDTHS))
end

-- Heights beyond the knee are compressed so the result never leaves −1..1.
function Relief.limit(n: number): number
  local size = math.abs(n)
  if size <= KNEE then
    return n
  end
  local limited = KNEE + (1 - KNEE) * math.tanh((size - KNEE) / (1 - KNEE))
  return if n < 0 then -limited else limited
end

-- Mountains in relief units (0 where there is no range, without computing anything there), and
-- how much of a range the point is in (0..1; mesas and dunes stay out of the ranges).
local function mountainAt(
  layers: Layers,
  settings: Settings,
  threshold: number,
  e: number,
  px: number,
  py: number,
  pz: number
): (number, number)
  if threshold == math.huge or #layers.ridges == 0 then
    return 0, 0
  end
  local start = settings.mountainInland * settings.shelfWidth
  if e <= start then
    return 0, 0
  end
  local weight = smooth((e - start) / (settings.shelfWidth * FOOT_WIDTHS))
  if weight <= 0 then
    return 0, 0
  end
  weight *= zoneWeight(layers.ranges, threshold, px, py, pz)
  if weight <= 0 then
    return 0, 0
  end
  local power = layers.ridgePower
  local carry, sum = 1, 0
  for _, layer in layers.ridges do
    local f = layer.frequency
    local k = math.abs(noise(px * f + layer.offsetX, py * f + layer.offsetY, pz * f + layer.offsetZ)) * RIDGE_SCALE
    if k > 1 then
      k = 1
    end
    local r = (1 - k) ^ power * carry
    carry = math.clamp(r * RIDGE_WEIGHT_GAIN, 0, 1)
    sum += r * layer.amplitude
  end
  local crest = math.clamp((sum - layers.ridgeLow) / (layers.ridgeHigh - layers.ridgeLow), 0, 1)
  return settings.mountainHeight * weight * crest, weight
end

-- Hills in relief units.
local function hillAt(layers: Layers, settings: Settings, threshold: number, e: number, px: number, py: number, pz: number): number
  if threshold == math.huge or #layers.hills == 0 or e <= 0 then
    return 0
  end
  local weight = smooth(e / (settings.shelfWidth * HILL_COAST_WIDTHS))
  weight *= zoneWeight(layers.hillZones, threshold, px, py, pz)
  if weight <= 0 then
    return 0
  end
  local shape = smooth(fbm(layers.hills, px, py, pz) * HILL_SPREAD + 0.5)
  return settings.hillHeight * weight * shape
end

-- Height of a terraced shape (0..1) from how far inside its outline a point is (0..1); edge is
-- the share of each terrace band taken by its riser.
local function terrace(t: number, steps: number, edge: number): number
  local x = t * steps
  local band = math.floor(x)
  if band >= steps then
    return 1
  end
  local riser = smooth((x - band - (1 - edge)) / edge)
  return (band + riser) / steps
end

-- Plateaus in relief units; clear is 1 outside the mountain ranges, 0 inside.
local function plateauAt(
  layers: Layers,
  settings: Settings,
  threshold: number,
  e: number,
  clear: number,
  px: number,
  py: number,
  pz: number
): number
  if threshold == math.huge or #layers.plateaus == 0 or e <= 0 or clear <= 0 then
    return 0
  end
  local weight = smooth(e / (settings.shelfWidth * PLATEAU_COAST_WIDTHS)) * clear
  weight *= zoneWeight(layers.plateauZones, threshold, px, py, pz)
  if weight <= 0 then
    return 0
  end
  -- the zone shrinks the mesas towards its border (their edges stay steep)
  local inside = fbm(layers.plateaus, px, py, pz) - (1 - weight) * ZONE_SHRINK
  if inside <= 0 then
    return 0
  end
  local steps = settings.plateauSteps
  local top = if steps <= 0 then smooth(inside / MESA_EDGE) else terrace(math.clamp(inside / MESA_RISE, 0, 1), steps, TERRACE_EDGE)
  return settings.plateauHeight * top
end

-- Dunes in relief units (their size is in studs).
local function duneAt(
  layers: Layers,
  threshold: number,
  e: number,
  shelfWidth: number,
  clear: number,
  px: number,
  py: number,
  pz: number,
  dx: number,
  dy: number,
  dz: number
): number
  if threshold == math.huge or #layers.duneZones == 0 or e <= 0 or clear <= 0 then
    return 0
  end
  local weight = smooth(e / shelfWidth) * clear
  weight *= zoneWeight(layers.duneZones, threshold, px, py, pz)
  if weight <= 0 then
    return 0
  end
  local bend = layers.duneBend
  local fb = bend.frequency
  -- angle from the wind axis: the same crest spacing everywhere (only right at the two poles of
  -- the axis the crests close into small rings)
  local ax, ay, az = layers.duneAxisX, layers.duneAxisY, layers.duneAxisZ
  local cx, cy, cz = dy * az - dz * ay, dz * ax - dx * az, dx * ay - dy * ax
  local angle = math.atan2(math.sqrt(cx * cx + cy * cy + cz * cz), dx * ax + dy * ay + dz * az)
  local phase = angle * layers.duneFrequency
    + noise(dx * fb + bend.offsetX, dy * fb + bend.offsetY, dz * fb + bend.offsetZ) * bend.amplitude
  local s = phase - math.floor(phase)
  local profile = if s < 1 - DUNE_LEE then smooth(s / (1 - DUNE_LEE)) else smooth((1 - s) / DUNE_LEE)
  local size = layers.duneSize
  local fs = size.frequency
  local height = 0.6 + 0.4 * smooth(noise(dx * fs + size.offsetX, dy * fs + size.offsetY, dz * fs + size.offsetZ) * 1.5 + 0.5)
  return layers.duneAmount * weight * profile * height
end

-- Height of one crater in relief units at x = distance / radius. depth: relief units;
-- complexity: 0 for the smallest craters (a plain bowl), 1 for the largest (flat floor and peak).
local function craterShape(x: number, depth: number, complexity: number): number
  local h = 0
  if x < 1 then
    -- bowl; the largest ones get a flat floor and a central peak
    local floor = FLOOR_SHARE * complexity
    local inner = math.max(x, floor)
    h = -depth * (1 - (inner * inner - floor * floor) / (1 - floor * floor))
    if x < PEAK_WIDTH and complexity > 0 then
      h += PEAK_SHARE * depth * complexity * (1 - smooth(x / PEAK_WIDTH))
    end
  end
  local rim = (x - 1) / RIM_WIDTH
  if rim > -1 and rim < 1 then
    local k = 1 - rim * rim
    h += RIM_SHARE * depth * k * k
  end
  return h
end

-- Distance from a centre direction to a lattice boundary of the face: the boundary at equal-angle
-- coordinate a0 is a great circle (u = tan(a0 · π/4) in the face's own coordinates).
local function boundaryDistance(a0: number, cMinor: number, cMajor: number): number
  local u0 = math.tan(a0 * QUARTER)
  return math.abs(cMinor - u0 * cMajor) / math.sqrt(1 + u0 * u0)
end

-- The crater of one cell, if it has one. Neighbouring vertices (and the normal's samples) almost
-- always share their cells, so each lattice keeps the last cell it worked out. One cache per
-- Luau VM (every worker has its own); it only remembers, it never changes a result.
type CraterCell = {
  face: number,
  ia: number,
  ib: number,
  present: boolean,
  cMajor: number, -- centre, in the face's own axes
  c1: number,
  c2: number,
  radius: number, -- radians
  reach: number, -- radians, rim included
  depth: number, -- relief units
  complexity: number, -- 0..1, from the diameter
}
local lastCells: { [Layers]: { CraterCell } } = setmetatable({}, { __mode = "k" }) :: any

local function cellsOf(layers: Layers): { CraterCell }
  local list: { CraterCell } = table.create(#layers.craterScales)
  for i = 1, #layers.craterScales do
    list[i] = {
      face = 0, -- no face: the first call always works its cell out
      ia = 0,
      ib = 0,
      present = false,
      cMajor = 0,
      c1 = 0,
      c2 = 0,
      radius = 0,
      reach = 0,
      depth = 0,
      complexity = 0,
    }
  end
  lastCells[layers] = list
  return list
end

local function fillCell(layers: Layers, scale: CraterScale, found: CraterCell, face: number, ia: number, ib: number)
  found.face, found.ia, found.ib, found.present = face, ia, ib, false
  local h = Seeds.mix(face * 1000003 + ia * 73856093 + ib * 19349663 + scale.seed)
  if h >= layers.craterLimit then
    return
  end
  local cells = scale.cells
  local shift = scale.shift
  local u1 = Seeds.mix(h + 1) / TWO_POW_32
  local u2 = Seeds.mix(h + 2) / TWO_POW_32
  local u3 = Seeds.mix(h + 3) / TWO_POW_32
  local radius = scale.radiusLow * (scale.radiusHigh / scale.radiusLow) ^ u3
  local reach = radius * CRATER_REACH
  local margin = reach / (math.pi / 2 / cells) -- share of the cell kept free on each side
  if margin >= 0.5 then
    return
  end
  local lowA = (ia - shift) / cells * 2 - 1
  local highA = (ia + 1 - shift) / cells * 2 - 1
  local lowB = (ib - shift) / cells * 2 - 1
  local highB = (ib + 1 - shift) / cells * 2 - 1
  local ca = lowA + (highA - lowA) * (margin + (1 - 2 * margin) * u1)
  local cb = lowB + (highB - lowB) * (margin + (1 - 2 * margin) * u2)
  if ca <= -1 or ca >= 1 or cb <= -1 or cb >= 1 then
    return
  end
  local cu, cv = math.tan(ca * QUARTER), math.tan(cb * QUARTER)
  local length = math.sqrt(1 + cu * cu + cv * cv)
  local cMajor, c1, c2 = 1 / length, cu / length, cv / length
  -- the whole crater stays in its cell and on this face (cells are bounded by great circles)
  if
    boundaryDistance(math.max(lowA, -1), c1, cMajor) < reach
    or boundaryDistance(math.min(highA, 1), c1, cMajor) < reach
    or boundaryDistance(math.max(lowB, -1), c2, cMajor) < reach
    or boundaryDistance(math.min(highB, 1), c2, cMajor) < reach
  then
    return
  end
  local diameter = 2 * radius * layers.radius -- studs
  local span = layers.craterLogHigh - layers.craterLogLow
  local complexity = if span > 0 then math.clamp((math.log(diameter) - layers.craterLogLow) / span, 0, 1) else 0
  found.present = true
  found.cMajor, found.c1, found.c2 = cMajor, c1, c2
  found.radius, found.reach = radius, reach
  found.complexity = complexity
  found.depth = if layers.reliefHeight > 0
    then layers.craterDepth * diameter * (1 - COMPLEX_SHALLOWER * complexity) / layers.reliefHeight
    else 0
end

-- Craters in relief units at a unit direction (every lattice; 0 where there is none).
local function craterAt(layers: Layers, dx: number, dy: number, dz: number): number
  local scales = layers.craterScales
  if #scales == 0 then
    return 0
  end
  -- the cube face the point leans on, and its two equal-angle coordinates (−1..1)
  local ax, ay, az = math.abs(dx), math.abs(dy), math.abs(dz)
  local face: number, major: number, m1: number, m2: number
  if ax >= ay and ax >= az then
    face, major, m1, m2 = if dx > 0 then 1 else 2, ax, dy, dz
  elseif ay >= az then
    face, major, m1, m2 = if dy > 0 then 3 else 4, ay, dz, dx
  else
    face, major, m1, m2 = if dz > 0 then 5 else 6, az, dx, dy
  end
  -- 0..1 across the face
  local ga = (math.atan(m1 / major) / QUARTER + 1) / 2
  local gb = (math.atan(m2 / major) / QUARTER + 1) / 2
  local list = lastCells[layers] or cellsOf(layers)
  local total = 0
  for k, scale in scales do
    local cells, shift = scale.cells, scale.shift
    local ia = math.floor(ga * cells + shift)
    local ib = math.floor(gb * cells + shift)
    local cell = list[k]
    if cell.ia ~= ia or cell.ib ~= ib or cell.face ~= face then
      fillCell(layers, scale, cell, face, ia, ib)
    end
    if cell.present then
      local ex, ey, ez = major - cell.cMajor, m1 - cell.c1, m2 - cell.c2
      local reach = cell.reach
      local squared = ex * ex + ey * ey + ez * ez
      if squared < reach * reach then
        total += craterShape(math.sqrt(squared) / cell.radius, cell.depth, cell.complexity)
      end
    end
  end
  return total
end

-- How deep the canyons cut at a point, in relief units: never below CANYON_DRY above the sea.
local function canyonAt(
  layers: Layers,
  settings: Settings,
  threshold: number,
  e: number,
  ground: number,
  px: number,
  py: number,
  pz: number
): number
  if threshold == math.huge or #layers.canyons == 0 or e <= 0 then
    return 0
  end
  local available = ground - CANYON_DRY
  if available <= 0 then
    return 0
  end
  local weight = smooth(e / settings.shelfWidth)
  weight *= zoneWeight(layers.canyonZones, threshold, px, py, pz)
  if weight <= 0 then
    return 0
  end
  local t = math.abs(fbm(layers.canyons, px, py, pz)) / settings.canyonWidth
  if t >= 1 then
    return 0
  end
  local inside = math.clamp((1 - t) / (1 - CANYON_FLOOR), 0, 1)
  local steps = settings.canyonSteps
  local shape = if steps > 0 then terrace(inside, steps, CANYON_TERRACE_EDGE) else smooth(inside)
  return math.min(settings.canyonDepth * weight * shape, available)
end

-- Everything above the coast profile and the gentle relief, in relief units: the mountains, hills
-- and mesas, and the dunes apart (the biomes decide where they show, Phase 4b.2).
local function featuresAt(
  layers: Layers,
  settings: Settings,
  thresholds: Thresholds,
  e: number,
  px: number,
  py: number,
  pz: number,
  dx: number,
  dy: number,
  dz: number
): (number, number)
  if e <= 0 then
    return 0, 0
  end
  local mountain, ranged = mountainAt(layers, settings, thresholds.ranges, e, px, py, pz)
  local clear = 1 - ranged
  return mountain
    + hillAt(layers, settings, thresholds.hills, e, px, py, pz)
    + plateauAt(layers, settings, thresholds.plateaus, e, clear, px, py, pz),
    duneAt(layers, thresholds.dunes, e, settings.shelfWidth, clear, px, py, pz, dx, dy, dz)
end

-- The parts of the height at a unit direction, before the soft limit (Phase 4b.2): everything but
-- the dunes, the dunes alone (the planet's surface shows them only in the dry biomes:
-- PlanetField), and the point's continent value from the coast ("e": > 0 inland, < 0 under the
-- sea). The canyons cut the ground without the dunes. The surface is limit(base + dunes × share).
function Relief.evaluateParts(
  layers: Layers,
  settings: Settings,
  thresholds: Thresholds,
  dx: number,
  dy: number,
  dz: number
): (number, number, number)
  local c, d, px, py, pz = sampleBase(layers, dx, dy, dz)
  local e = c - thresholds.sea
  local n = Relief.profile(settings, e) + settings.roughness * d
  local dunes = 0
  if e > 0 then
    local features: number
    features, dunes = featuresAt(layers, settings, thresholds, e, px, py, pz, dx, dy, dz)
    n += features
    n -= canyonAt(layers, settings, thresholds.canyons, e, n, px, py, pz)
  end
  return n + craterAt(layers, dx, dy, dz), dunes, e
end

-- Height in relief units (−1 to 1) at a unit direction with every dune, and the point's continent
-- value from the coast (the climate uses it for the distance to the sea, Phase 4b.1). The sea
-- and humidity calibrations measure this: dunes are a few studs, so where the biomes hide them
-- the coast moves by nothing that shows.
function Relief.evaluateWithCoast(
  layers: Layers,
  settings: Settings,
  thresholds: Thresholds,
  dx: number,
  dy: number,
  dz: number
): (number, number)
  local base, dunes, e = Relief.evaluateParts(layers, settings, thresholds, dx, dy, dz)
  return Relief.limit(base + dunes), e
end

-- Height in relief units (−1 to 1) at a unit direction, with the thresholds of the planet record.
function Relief.evaluate(layers: Layers, settings: Settings, thresholds: Thresholds, dx: number, dy: number, dz: number): number
  return (Relief.evaluateWithCoast(layers, settings, thresholds, dx, dy, dz))
end

-- ── Calibration ──
-- Thresholds of a planet and the share of the surface that really ends below sea level (0 to 1,
-- every feature included), measured over the calibration directions (Fibonacci lattice):
-- the coast leaves the asked share below 0, and each zone gets the asked share of the land.
function Relief.calibrate(layers: Layers, settings: Settings): (Thresholds, number)
  local count = Relief.CALIBRATION_SAMPLES
  local continents: { number } = table.create(count, 0)
  local details: { number } = table.create(count, 0)
  local points: { number } = table.create(count * 6, 0) -- warped and true direction
  local craters: { number } = table.create(count, 0) -- craters do not depend on the coast
  local low, high = math.huge, -math.huge
  for i = 0, count - 1 do
    local y = 1 - (i + 0.5) / count * 2
    local r = math.sqrt(1 - y * y)
    local angle = GOLDEN_ANGLE * i
    local dx, dz = math.cos(angle) * r, math.sin(angle) * r
    local c, d, px, py, pz = sampleBase(layers, dx, y, dz)
    continents[i + 1], details[i + 1] = c, d
    local base = i * 6
    points[base + 1], points[base + 2], points[base + 3] = px, py, pz
    points[base + 4], points[base + 5], points[base + 6] = dx, y, dz
    craters[i + 1] = craterAt(layers, dx, y, dz)
    if c < low then
      low = c
    end
    if c > high then
      high = c
    end
  end

  -- Coast: a higher threshold moves the coast inland (more sea). One unit past the extremes puts
  -- every direction beyond the widest coast transition (0.3 × 2.5). First without the features
  -- (their zones are measured on the land this gives), then again with each direction's features
  -- added (they only raise the land, so the coast moves a little inland).
  local roughness = settings.roughness
  local extras: { number }? = nil
  local function seaShare(threshold: number): number
    local under = 0
    for i = 1, count do
      local e = continents[i] - threshold
      local n = Relief.profile(settings, e) + roughness * details[i] + craters[i]
      if extras and e > 0 then
        n += extras[i]
      end
      if n < 0 then
        under += 1
      end
    end
    return under / count
  end
  local target = settings.seaPercent / 100
  local function findCoast(): number
    local lo, hi = low - 1, high + 1
    for _ = 1, CALIBRATION_STEPS do
      local mid = (lo + hi) / 2
      if seaShare(mid) < target then
        lo = mid
      else
        hi = mid
      end
    end
    return (lo + hi) / 2
  end
  local sea = findCoast()

  -- Zones: the mask value above which the asked share of the land lies.
  local landIndices: { number } = {}
  for i = 1, count do
    if Relief.profile(settings, continents[i] - sea) + roughness * details[i] + craters[i] >= 0 then
      table.insert(landIndices, i)
    end
  end
  local function zoneThreshold(zones: { NoiseLayer }, coveragePercent: number): number
    local coverage = coveragePercent / 100
    if #zones == 0 or coverage <= 0 or #landIndices == 0 then
      return math.huge
    end
    if coverage >= 1 then
      return -math.huge
    end
    local masks: { number } = table.create(#landIndices)
    for n, i in landIndices do
      local base = (i - 1) * 6
      masks[n] = fbm(zones, points[base + 1], points[base + 2], points[base + 3])
    end
    table.sort(masks)
    return masks[math.clamp(math.floor((1 - coverage) * #masks) + 1, 1, #masks)]
  end
  local zones: Thresholds = {
    sea = sea,
    ranges = zoneThreshold(layers.ranges, settings.mountainCoverage),
    hills = zoneThreshold(layers.hillZones, settings.hillCoverage),
    plateaus = zoneThreshold(layers.plateauZones, settings.plateauCoverage),
    dunes = zoneThreshold(layers.duneZones, settings.duneCoverage),
    canyons = zoneThreshold(layers.canyonZones, settings.canyonCoverage),
  }

  -- Coast again with the features of each direction, canyons included (measured at the first
  -- coast; near it they barely change when the coast moves this little).
  local measuredExtras: { number } = table.create(count, 0)
  for i = 1, count do
    local e = continents[i] - sea
    if e > 0 then
      local base = (i - 1) * 6
      local px, py, pz = points[base + 1], points[base + 2], points[base + 3]
      local features, dunes =
        featuresAt(layers, settings, zones, e, px, py, pz, points[base + 4], points[base + 5], points[base + 6])
      local ground = Relief.profile(settings, e) + roughness * details[i] + features
      measuredExtras[i] = features + dunes - canyonAt(layers, settings, zones.canyons, e, ground, px, py, pz)
    end
  end
  extras = measuredExtras
  sea = findCoast()
  zones.sea = sea
  local thresholds: Thresholds = table.freeze(zones)

  -- What the sea really covers, every feature included (the same sum as Relief.evaluateWithCoast).
  local under = 0
  for i = 1, count do
    local e = continents[i] - sea
    local base = (i - 1) * 6
    local n = Relief.profile(settings, e) + roughness * details[i]
    if e > 0 then
      local px, py, pz = points[base + 1], points[base + 2], points[base + 3]
      local features, dunes =
        featuresAt(layers, settings, thresholds, e, px, py, pz, points[base + 4], points[base + 5], points[base + 6])
      n += features
      n -= canyonAt(layers, settings, thresholds.canyons, e, n, px, py, pz)
      n += dunes
    end
    if n + craters[i] < 0 then
      under += 1
    end
  end
  return thresholds, under / count
end

return table.freeze(Relief)
