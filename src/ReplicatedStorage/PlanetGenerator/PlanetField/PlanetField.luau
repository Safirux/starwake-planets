--!strict
--[[
  PlanetField · Planet Generator
  Etapa 3 - Relieve (shared)

  The planet's surface as a function of direction: height above the base radius (sea level), the
  surface point and a test colour by height. The shape comes from the relief of the planet record
  (Relief, generator v2). Plain numbers only (a Vector3 holds 32-bit values), so the server and
  every player compute the same surface.

  Phase 4b.1: the climate of a point (Climate) comes with its surface point (sampleAt), and the
  debug colours of the test panel show temperature and humidity.

  Phase 4b.2: the dunes show only in the dry biomes. The relief gives them apart
  (Relief.evaluateParts) and they are scaled by the share of Desierto and Estepa fría there,
  with the climate of the ground without them (a few studs, a fraction of a degree). The climate
  and the biomes are only worked out where there are dunes, so the rest costs what it did.
]]

local Biomes = require(script.Parent.Biomes)
local Climate = require(script.Parent.Climate)
local PlanetDefinition = require(script.Parent.PlanetDefinition)
local Relief = require(script.Parent.Relief)

type Definition = PlanetDefinition.Definition

local PlanetField = {}

local evaluateParts = Relief.evaluateParts
local limit = Relief.limit
local climateAt = Climate.at
local desertShare = Biomes.desertShare

-- Height in relief units at a unit direction (the dunes only where the biomes are dry), and the
-- height without dunes and the continent value the climate uses.
local function surfaceHeight(definition: Definition, dx: number, dy: number, dz: number): (number, number, number)
  local base, dunes, e = evaluateParts(definition.layers, definition.relief, definition.thresholds, dx, dy, dz)
  local ground = limit(base)
  if dunes > 0 then
    local temperature, humidity = climateAt(definition.climateLayers, definition.climate, dx, dy, dz, ground, e)
    dunes *= desertShare(definition.biomeLayers, definition.biomes, temperature, humidity, dx, dy, dz)
    if dunes > 0 then
      return limit(base + dunes), ground, e
    end
  end
  return ground, ground, e
end

-- Height in studs above the base radius (sea level) for a unit direction. Never beyond
-- ± the relief height.
function PlanetField.heightAt(definition: Definition, dx: number, dy: number, dz: number): number
  return (surfaceHeight(definition, dx, dy, dz)) * definition.reliefHeight
end

-- Surface point relative to the planet centre, and its height.
function PlanetField.surfaceAt(definition: Definition, dx: number, dy: number, dz: number): (number, number, number, number)
  local h = PlanetField.heightAt(definition, dx, dy, dz)
  local r = definition.radius + h
  return dx * r, dy * r, dz * r, h
end

-- Surface point relative to the planet centre, its height, and its climate: temperature (°C) and
-- humidity (0 to 1). The same surface as surfaceAt.
function PlanetField.sampleAt(
  definition: Definition,
  dx: number,
  dy: number,
  dz: number
): (number, number, number, number, number, number)
  local n, ground, e = surfaceHeight(definition, dx, dy, dz)
  local h = n * definition.reliefHeight
  local r = definition.radius + h
  local temperature, humidity = climateAt(definition.climateLayers, definition.climate, dx, dy, dz, ground, e)
  return dx * r, dy * r, dz * r, h, temperature, humidity
end

-- Test colour by height ("Altura" in the panel; the ground's own colour comes from the biomes
-- since 4b.2): under the sea, blues that darken with depth; above it, the Phase 1 ramp counted
-- from the coast (approved 22 nov).
type Stop = { at: number, r: number, g: number, b: number }

local function stop(at: number, r: number, g: number, b: number): Stop
  return table.freeze({ at = at, r = r / 255, g = g / 255, b = b / 255 })
end

-- "at": depth as a fraction of the sea floor depth
local SEA_RAMP: { Stop } = table.freeze({
  stop(0, 84, 152, 166),
  stop(0.06, 52, 116, 152),
  stop(0.3, 30, 74, 122),
  stop(1, 16, 34, 72),
})

-- "at": height above the sea as a fraction of the relief height
local LAND_RAMP: { Stop } = table.freeze({
  stop(0, 194, 180, 132),
  stop(0.025, 116, 140, 80),
  stop(0.12, 86, 112, 64),
  stop(0.22, 112, 98, 84),
  stop(0.32, 150, 146, 142),
  stop(0.4, 236, 238, 242),
})

local function rampColor(ramp: { Stop }, t: number): (number, number, number)
  local first = ramp[1]
  if t <= first.at then
    return first.r, first.g, first.b
  end
  for i = 1, #ramp - 1 do
    local a, b = ramp[i], ramp[i + 1]
    if t <= b.at then
      local k = (t - a.at) / (b.at - a.at)
      return a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k
    end
  end
  local last = ramp[#ramp]
  return last.r, last.g, last.b
end

function PlanetField.heightColor(definition: Definition, height: number): (number, number, number)
  local t = height / definition.reliefHeight
  if t < 0 then
    return rampColor(SEA_RAMP, -t / definition.relief.oceanDepth)
  end
  return rampColor(LAND_RAMP, t)
end

-- Debug views of the climate (Phase 4b.1, approved 22 nov). Under the sea the same colours,
-- darker, so the continents stand out.
local SEA_DARKEN = 0.6

-- "at": °C, fixed from −50 to +50 (beyond, the colour of the end); white at 0 °C, where it freezes
local TEMPERATURE_RAMP: { Stop } = table.freeze({
  stop(-50, 24, 32, 110),
  stop(-25, 52, 100, 196),
  stop(-0.5, 150, 198, 238),
  stop(0, 244, 244, 244),
  stop(10, 238, 222, 112),
  stop(25, 236, 150, 52),
  stop(50, 186, 40, 32),
})

-- "at": humidity, 0 (dry) to 1 (wet)
local HUMIDITY_RAMP: { Stop } = table.freeze({
  stop(0, 168, 128, 84),
  stop(0.25, 204, 182, 112),
  stop(0.5, 132, 162, 80),
  stop(0.75, 62, 138, 88),
  stop(1, 36, 112, 132),
})

local function darkenUnderSea(height: number, r: number, g: number, b: number): (number, number, number)
  if height < 0 then
    return r * SEA_DARKEN, g * SEA_DARKEN, b * SEA_DARKEN
  end
  return r, g, b
end

function PlanetField.temperatureColor(temperature: number, height: number): (number, number, number)
  local r, g, b = rampColor(TEMPERATURE_RAMP, temperature)
  return darkenUnderSea(height, r, g, b)
end

function PlanetField.humidityColor(humidity: number, height: number): (number, number, number)
  local r, g, b = rampColor(HUMIDITY_RAMP, humidity)
  return darkenUnderSea(height, r, g, b)
end

return table.freeze(PlanetField)
