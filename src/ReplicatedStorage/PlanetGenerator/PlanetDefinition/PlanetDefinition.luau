--!strict
--[[
  PlanetDefinition · Planet Generator
  Etapa 2 - Ficha y presets (shared)

  The planet's record: generator version, seed, radius, where its centre sits, the detail grid
  and the relief (its settings, the noise layers derived from the seed and the coast threshold;
  see Relief). A definition never changes once created, and the same version, seed, radius and
  relief settings always give the same planet; "identity" holds them as one text. The detail grid
  only decides how the surface is drawn, never what the surface is.

  Generator v2 (Phase 4a.1, 22 nov): continents, coast and sea level replace the Phase 1
  placeholder relief, so a seed gives a different planet than in v1 (no planet was canon yet).
  Phase 4a.2 adds mountain ranges, 4a.3 hills, mesas and dunes, and 4a.4 craters and canyons;
  their settings are part of the identity, so changing them never reuses old chunk data.

  Phase 4b.1 adds the climate (Climate): its settings, its layers (polar axis, noises and the
  humidity base calibrated over the land) and the land's measured humidity. The climate never
  changes the surface, but its settings are part of the identity too: the chunk data carries
  the temperature and humidity of every vertex.

  Phase 4b.2 adds the biomes (Biomes): their settings (limits, blends, rock, colours), their layers
  and the share of the land each biome takes, measured on the same land directions as the
  humidity. Their settings are part of the identity: the chunk data carries the colour and the
  main biome of every vertex, and the dunes show only in the dry biomes.

  Phase 4c.2 adds the materials (Materials): the list of each surface, the patches and what the
  seed picks for this planet. Part of the identity too: the chunk data carries the material of
  the chunk.
]]

local Biomes = require(script.Parent.Biomes)
local Climate = require(script.Parent.Climate)
local Materials = require(script.Parent.Materials)
local Relief = require(script.Parent.Relief)
local Seeds = require(script.Parent.Seeds)
local Sea = require(script.Parent.Sea)

local PlanetDefinition = {}

PlanetDefinition.GENERATOR_VERSION = 2
PlanetDefinition.TEST_RADII = table.freeze({ 4000, 10000, 22000 })
PlanetDefinition.MIN_RADIUS = 500
PlanetDefinition.MAX_RADIUS = 40000
-- Phase 1 puts the planet below the origin: the top of the base sphere sits this many studs down.
PlanetDefinition.SURFACE_GAP = 1000
-- Detail grid approved for Phase 1: quadtree level 2 (4 × 4 chunks per face), 32 × 32 cells each.
PlanetDefinition.DEFAULT_CHUNK_LEVEL = 2
PlanetDefinition.DEFAULT_CELLS_PER_CHUNK = 32

export type NoiseLayer = Relief.NoiseLayer
export type ReliefSettings = Relief.Settings
export type ClimateSettings = Climate.Settings
export type BiomeSettings = Biomes.Settings

export type Definition = {
  generatorVersion: number,
  seed: number,
  radius: number,
  -- centre in world studs, kept as plain numbers (a Vector3 only holds 32-bit values)
  centerX: number,
  centerY: number,
  centerZ: number,
  chunkLevel: number,
  cellsPerChunk: number,
  relief: ReliefSettings,
  -- studs: the ground never goes further than this above or below the base radius (sea level)
  reliefHeight: number,
  layers: Relief.Layers,
  seaThreshold: number, -- continent value at the coast (the same as thresholds.sea)
  seaMeasured: number, -- share of the calibration directions below sea level (0 to 1)
  thresholds: Relief.Thresholds, -- coast and zone thresholds measured when the record is made
  climate: ClimateSettings,
  climateLayers: Climate.Layers,
  humidityMeasured: number?, -- land's mean humidity over the calibration directions (nil: no land)
  biomes: BiomeSettings,
  biomeLayers: Biomes.Layers,
  biomeShares: { number }, -- share of the land of each biome (Biomes.LIST order; all 0 with no land)
  materials: Materials.Settings,
  materialLayers: Materials.Layers, -- the seed's picks and the patch noise
  sea: Sea.Settings,
 world: {preset:string,atmosphere:boolean,flora:boolean}, -- phase 4e.2 metadata; renderers come later
  identity: string, -- version, seed, radius, relief, climate, biome and material settings: same text, same planet
}

export type Params = {
  seed: number,
  radius: number,
  chunkLevel: number?,
  cellsPerChunk: number?,
  -- relief settings by key (Relief.SETTINGS); missing ones take their defaults
  relief: { [string]: number }?,
  -- climate settings by key (Climate.SETTINGS); missing ones take their defaults
  climate: { [string]: number }?,
  -- biome settings by key (Biomes.SETTINGS); missing ones take their defaults
  biomes: { [string]: number }?,
  -- material settings (Materials.toValues: numbers and lists); missing ones take their defaults
  materials: { [string]: any }?,
  sea: { [string]: number }?,
 world: {preset:string,atmosphere:boolean,flora:boolean}?,
}

-- Share of the land each biome takes, from the land directions the climate measured.
local function measureBiomes(
  climate: Climate.Settings,
  climateLayers: Climate.Layers,
  biomes: Biomes.Settings,
  biomeLayers: Biomes.Layers,
  land: { number }
): { number }
  local shares: { number } = table.create(#Biomes.LIST, 0)
  local weights: { number } = table.create(#Biomes.LIST, 0)
  local count = #land // 5
  for i = 0, count - 1 do
    local base = i * 5
    local dx, dy, dz = land[base + 1], land[base + 2], land[base + 3]
    local temperature, humidity = Climate.at(climateLayers, climate, dx, dy, dz, land[base + 4], land[base + 5])
    Biomes.weights(biomeLayers, biomes, temperature, humidity, dx, dy, dz, weights)
    for id, weight in weights do
      shares[id] += weight
    end
  end
  if count > 0 then
    for id = 1, #shares do
      shares[id] /= count
    end
  end
  return table.freeze(shares)
end

function PlanetDefinition.new(params: Params): Definition
  local seed, radius = params.seed, params.radius
  assert(Seeds.isValid(seed), "PlanetDefinition: seed must be a whole number from 0 to 4294967295")
  assert(
    radius >= PlanetDefinition.MIN_RADIUS and radius <= PlanetDefinition.MAX_RADIUS,
    "PlanetDefinition: radius out of range"
  )
  local level = params.chunkLevel or PlanetDefinition.DEFAULT_CHUNK_LEVEL
  local cells = params.cellsPerChunk or PlanetDefinition.DEFAULT_CELLS_PER_CHUNK
  assert(math.floor(level) == level and level >= 0 and level <= 8, "PlanetDefinition: chunk level from 0 to 8")
  assert(math.floor(cells) == cells and cells >= 2 and cells <= 64 and cells % 2 == 0, "PlanetDefinition: even cell count from 2 to 64")

  local relief = Relief.sanitize(params.relief)
  local layers = Relief.buildLayers(seed, relief, radius)
  local thresholds, measured = Relief.calibrate(layers, relief)
  local climate = Climate.sanitize(params.climate)
  local climateLayers, humidityMeasured, land = Climate.build(seed, climate, relief, layers, thresholds)
  local biomes = Biomes.sanitize(params.biomes)
  local biomeLayers = Biomes.build(seed, biomes, radius)
  local materials = Materials.sanitize(params.materials)
  local sea = Sea.sanitize(params.sea)
 local requested=params.world
 local world=table.freeze({
  preset=if requested then requested.preset else "custom",
  atmosphere=if requested then requested.atmosphere else true,
  flora=if requested then requested.flora else true,
 })
  local definition: Definition = {
    generatorVersion = PlanetDefinition.GENERATOR_VERSION,
    seed = seed,
    radius = radius,
    centerX = 0,
    centerY = -(radius + PlanetDefinition.SURFACE_GAP),
    centerZ = 0,
    chunkLevel = level,
    cellsPerChunk = cells,
    relief = relief,
    reliefHeight = radius * relief.reliefPercent / 100,
    layers = layers,
    seaThreshold = thresholds.sea,
    seaMeasured = measured,
    thresholds = thresholds,
    climate = climate,
    climateLayers = climateLayers,
    humidityMeasured = humidityMeasured,
    biomes = biomes,
    biomeLayers = biomeLayers,
    biomeShares = measureBiomes(climate, climateLayers, biomes, biomeLayers, land),
    materials = materials,
    materialLayers = Materials.build(seed, materials, radius),
    sea = sea,
  world=world,
    identity = string.format(
      "%d:%d:%s:%s:%s:%s:%s:%s:%s:%s:%s",
      PlanetDefinition.GENERATOR_VERSION,
      seed,
      tostring(radius),
      Relief.key(relief),
      Climate.key(climate),
      Biomes.key(biomes),
      Materials.key(materials),
      Sea.key(sea),
   world.preset,
   tostring(world.atmosphere),
   tostring(world.flora)
    ),
  }
  return table.freeze(definition)
end

-- The inputs that make this same planet again (with its detail grid).
function PlanetDefinition.paramsOf(definition: Definition): Params
  return {
    seed = definition.seed,
    radius = definition.radius,
    chunkLevel = definition.chunkLevel,
    cellsPerChunk = definition.cellsPerChunk,
    relief = Relief.toValues(definition.relief),
    climate = Climate.toValues(definition.climate),
    biomes = Biomes.toValues(definition.biomes),
    materials = Materials.toValues(definition.materials),
    sea = table.clone(definition.sea),
  world=table.clone(definition.world),
  }
end

-- The same planet drawn with another number of cells per chunk (Phase 3: far chunks use fewer).
-- Shares everything else, so the surface is exactly the same.
function PlanetDefinition.withCells(definition: Definition, cells: number): Definition
  if definition.cellsPerChunk == cells then
    return definition
  end
  assert(math.floor(cells) == cells and cells >= 2 and cells <= 64 and cells % 2 == 0, "PlanetDefinition: even cell count from 2 to 64")
  local copy = table.clone(definition)
  copy.cellsPerChunk = cells
  return table.freeze(copy)
end

-- Same planet (version, seed, radius, relief, climate and biomes), whatever the detail grid.
function PlanetDefinition.samePlanet(a: Definition, b: Definition): boolean
  return a.identity == b.identity
end

function PlanetDefinition.chunksPerSide(definition: Definition): number
  return bit32.lshift(1, definition.chunkLevel)
end

function PlanetDefinition.chunkCount(definition: Definition): number
  local side = PlanetDefinition.chunksPerSide(definition)
  return 6 * side * side
end

function PlanetDefinition.triangleCount(definition: Definition): number
  return PlanetDefinition.chunkCount(definition) * definition.cellsPerChunk * definition.cellsPerChunk * 2
end

return table.freeze(PlanetDefinition)
