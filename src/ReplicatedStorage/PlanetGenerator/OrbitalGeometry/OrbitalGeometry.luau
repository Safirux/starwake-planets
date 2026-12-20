--!strict
--[[
  OrbitalGeometry - Planet Generator
  Etapa 11 - Orbita y cuerpos lejanos (shared)
]]

-- OrbitalGeometry · Phase 9a. Same six Cube Sphere faces and PlanetField as the near terrain.
-- The scale is uniform: local vertex + chunk origin are both multiplied, so the projected
-- silhouette and the shared surface samples keep their geographic identity.
local ChunkAddress = require(script.Parent.ChunkAddress)
local ChunkGenerator = require(script.Parent.ChunkGenerator)
local PlanetDefinition = require(script.Parent.PlanetDefinition)

local OrbitalGeometry = {}
OrbitalGeometry.CELLS = 32
OrbitalGeometry.DISPLAY_RADIUS = 300
OrbitalGeometry.FACE_COUNT = 6
OrbitalGeometry.TRIANGLES = 6 * OrbitalGeometry.CELLS ^ 2 * 2

function OrbitalGeometry.scaleOf(definition)
  assert(definition.radius > 0, "OrbitalGeometry: radius must be positive")
  return OrbitalGeometry.DISPLAY_RADIUS / definition.radius
end

function OrbitalGeometry.face(definition, face, cells)
  assert(face >= 1 and face <= 6 and face % 1 == 0, "OrbitalGeometry: face 1-6")
  local resolution = cells or OrbitalGeometry.CELLS
  assert(resolution == 8 or resolution == OrbitalGeometry.CELLS, "OrbitalGeometry: unsupported resolution")
  local low = PlanetDefinition.withCells(definition, resolution)
  local original = ChunkGenerator.generate(low, ChunkAddress.new(face, 0, 0, 0))
  local scale = OrbitalGeometry.scaleOf(definition)
  local scaled = table.clone(original)
  local positions = buffer.create(buffer.len(original.positions))
  for offset = 0, buffer.len(positions) - 24, 24 do
    buffer.writef64(positions, offset, buffer.readf64(original.positions, offset) * scale)
    buffer.writef64(positions, offset + 8, buffer.readf64(original.positions, offset + 8) * scale)
    buffer.writef64(positions, offset + 16, buffer.readf64(original.positions, offset + 16) * scale)
  end
  scaled.positions = positions
  scaled.originX = original.originX * scale
  scaled.originY = original.originY * scale
  scaled.originZ = original.originZ * scale
  scaled.extent = original.extent * scale
  scaled.cellSize = original.cellSize * scale
  -- All colors, normals and biome samples are the original planet's; only the
  -- local geometric coordinates are scaled for the ViewportFrame.
  return scaled, original, scale
end

return table.freeze(OrbitalGeometry)
