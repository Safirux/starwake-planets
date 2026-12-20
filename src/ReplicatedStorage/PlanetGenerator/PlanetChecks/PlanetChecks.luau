--!strict
--[[
  PlanetChecks · Planet Generator
  Etapa 2 - Ficha y presets (shared)

  Checks for the deterministic planet:
  - Planet fingerprint: a hash of the height (to the thousandth of a stud) at 4,096 fixed
    directions. It depends only on the planet's identity (version, seed, radius and relief
    settings), never on the detail grid, so the same planet gives the same fingerprint on any
    machine and at any detail.
  - Surface fingerprint: the same hash over every vertex of every chunk, in the fixed chunk
    order. Building twice with the same detail must give the same value.
  - Seams: every lattice point on a chunk border must be found in at least one other chunk (no
    holes), at exactly the same place in the generator's numbers. The gap is also measured after
    rounding to the 32-bit numbers a mesh and a part store, which is what ends up on screen.
]]

local ChunkGenerator = require(script.Parent.ChunkGenerator)
local PlanetDefinition = require(script.Parent.PlanetDefinition)
local PlanetField = require(script.Parent.PlanetField)
local Seeds = require(script.Parent.Seeds)

type ChunkData = ChunkGenerator.ChunkData
type Definition = PlanetDefinition.Definition

local PlanetChecks = {}

local TWO_POW_32 = 4294967296
local PLANET_SAMPLES = 4096
local GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5))

export type Fingerprint = { value: number, vertices: number }

export type SeamCheck = {
  points: { [number]: { number } },
  comparisons: number,
  maxGapData: number,
  maxGapMesh: number,
}

export type SeamReport = {
  sharedPoints: number, -- border points found in two or more chunks
  unmatched: number, -- border points only one chunk has (a hole)
  comparisons: number,
  maxGapData: number, -- largest distance between copies of a point, in the generator's numbers
  maxGapMesh: number, -- the same after rounding to 32-bit numbers, as stored in the mesh and part
}

function PlanetChecks.newFingerprint(): Fingerprint
  return { value = 2166136261, vertices = 0 }
end

function PlanetChecks.addToFingerprint(fingerprint: Fingerprint, data: ChunkData)
  local value = fingerprint.value
  local heights = data.heights
  for vertex = 0, data.vertexCount - 1 do
    local quantised = math.round(buffer.readf64(heights, vertex * 8) * 1000) % TWO_POW_32
    value = Seeds.mix(bit32.bxor(value, quantised))
  end
  fingerprint.value = value
  fingerprint.vertices += data.vertexCount
end

function PlanetChecks.fingerprintText(fingerprint: Fingerprint): string
  return Seeds.hex(fingerprint.value)
end

-- Fingerprint of the planet itself: heights at fixed directions spread over the sphere
-- (Fibonacci lattice), independent of how the surface is cut into chunks.
function PlanetChecks.planetFingerprint(definition: Definition): string
  local value = 2166136261
  for i = 0, PLANET_SAMPLES - 1 do
    local y = 1 - (i + 0.5) / PLANET_SAMPLES * 2
    local r = math.sqrt(1 - y * y)
    local angle = GOLDEN_ANGLE * i
    local h = PlanetField.heightAt(definition, math.cos(angle) * r, y, math.sin(angle) * r)
    value = Seeds.mix(bit32.bxor(value, math.round(h * 1000) % TWO_POW_32))
  end
  return Seeds.hex(value)
end

function PlanetChecks.newSeamCheck(): SeamCheck
  return { points = {}, comparisons = 0, maxGapData = 0, maxGapMesh = 0 }
end

local function distance(ax: number, ay: number, az: number, bx: number, by: number, bz: number): number
  local dx, dy, dz = ax - bx, ay - by, az - bz
  return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function PlanetChecks.addToSeamCheck(check: SeamCheck, definition: Definition, data: ChunkData)
  -- the part sits at centre + origin, stored as a 32-bit Vector3
  local partPosition = Vector3.new(
    definition.centerX + data.originX,
    definition.centerY + data.originY,
    definition.centerZ + data.originZ
  )
  local positions = data.positions
  for n, vertex in data.borderVertices do
    local key = data.borderKeys[n]
    local base = (n - 1) * 3
    -- exact surface point, relative to the planet centre
    local ex, ey, ez = data.borderPoints[base + 1], data.borderPoints[base + 2], data.borderPoints[base + 3]
    -- what the mesh stores (32-bit local vertex) placed by the part (32-bit position), in world studs
    local stored = Vector3.new(
      buffer.readf64(positions, vertex * 24),
      buffer.readf64(positions, vertex * 24 + 8),
      buffer.readf64(positions, vertex * 24 + 16)
    )
    local mx, my, mz = partPosition.X + stored.X, partPosition.Y + stored.Y, partPosition.Z + stored.Z

    local seen = check.points[key]
    if seen == nil then
      check.points[key] = { ex, ey, ez, mx, my, mz, 1 }
    else
      seen[7] += 1
      check.comparisons += 1
      local gapData = distance(seen[1], seen[2], seen[3], ex, ey, ez)
      local gapMesh = distance(seen[4], seen[5], seen[6], mx, my, mz)
      if gapData > check.maxGapData then
        check.maxGapData = gapData
      end
      if gapMesh > check.maxGapMesh then
        check.maxGapMesh = gapMesh
      end
    end
  end
end

function PlanetChecks.seamReport(check: SeamCheck): SeamReport
  local shared, unmatched = 0, 0
  for _, point in check.points do
    if point[7] >= 2 then
      shared += 1
    else
      unmatched += 1
    end
  end
  return {
    sharedPoints = shared,
    unmatched = unmatched,
    comparisons = check.comparisons,
    maxGapData = check.maxGapData,
    maxGapMesh = check.maxGapMesh,
  }
end

return table.freeze(PlanetChecks)
