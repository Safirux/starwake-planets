--!strict
--[[
  ChunkGenerator · Planet Generator
  Etapa 5 - Datos de trozo (shared)

  Computes one chunk's data, with no instances: vertex positions relative to the chunk's own
  origin, normals, heights and the lattice points on its border. Pure and deterministic, so the
  server, a player or a check can call it and get the same result.

  The origin is the centre of the chunk's bounding box, so the mesh sits around its part.

  Normals come from the height function with a fixed angular step (NORMAL_STEP), the same at
  every quadtree level and on every face: a point gets the same normal in a coarse chunk and in a
  fine one, so no lines of light show where levels meet (Phase 3). Three Cartesian height samples
  give a gradient projected onto the sphere's tangent plane, with no helper-axis switch.

  Border steps (Phase 4a.1): how far the border vertices stand from the straight edge a neighbour
  one or two levels coarser draws between its own vertices. The skirt uses the two-level step, so
  each chunk's skirt is as deep as its own relief needs (MeshBuilder.skirtFor).

  Climate (Phase 4b.1): every vertex also carries its temperature and humidity (Climate), for
  the debug colours now and the biomes of 4b.2.

  Biomes (Phase 4b.2): every vertex carries its ground colour and its main biome (Biomes), worked
  out here, in the compute threads, from its climate, height and slope (its normal).

  Shading (Phase 4b.3): a second pass darkens the hollows and lightens the ridges of the ground
  colour (Biomes.shade) by the curvature of the grid: the mean height of a vertex's four grid
  neighbours minus its own, over the cell size squared, times Biomes.SHADE_LENGTH (a fixed length,
  so the shading looks the same at every level of detail; 23 nov). The neighbours past the chunk's edge come from a
  ring of heights one step outside it, taken from the same lattice (CubeSphere.wrap folds a step off
  a face onto the next face), so a vertex two chunks share gets the same colour from both. The two
  opposite neighbours are added in pairs, and the pairs together, which gives the same bits
  whichever face computes it; at the eight cube corners a vertex has three neighbours, sorted
  before they are added.

  Material (Phase 4c.2): the chunk takes the material of what covers most of it. Every vertex
  gives the share of each of the fourteen material surfaces (Biomes.colorAt), split into the
  planet's main material and its patches (Materials.patchWeight). Since 4c.3 the shares are added
  by the material they show (Materials groups), and the heaviest group wins (materialSurface and
  materialSlot of its first surface and slot). MeshBuilder puts it on the part.

  Second layers (Phase 4c.3): in chunks with cells of up to
  Materials.OVERLAY_MAX_CELL studs, up to Materials.MAX_OVERLAYS other groups that weigh
  Materials.OVERLAY_MIN_PEAK or more at some vertex become layers, heaviest first; none when the
  whole chunk is under the sea. Each layer has a transparency per vertex (overlays[i].alpha, u8):
  the weights of the chunk's material and its layers are shared out among them (what the other
  materials weigh is left out), and layer 2 is drawn over layer 1, so with weights w0, w1 and w2
  the second layer's alpha is w2 / total and the first's w1 / total / (1 - that).
]]

local Biomes = require(script.Parent.Biomes)
local ChunkAddress = require(script.Parent.ChunkAddress)
local Materials = require(script.Parent.Materials)
local CubeSphere = require(script.Parent.CubeSphere)
local PlanetDefinition = require(script.Parent.PlanetDefinition)
local PlanetField = require(script.Parent.PlanetField)

type Address = ChunkAddress.Address
type Definition = PlanetDefinition.Definition

-- A second layer of a chunk (Phase 4c.3): its material and its transparency per vertex.
export type Overlay = {
  surface: number, -- Materials.SURFACES id of its material
  slot: number, -- 1: main material of that surface, 2: its patch material
  alpha: buffer, -- u8 per vertex: 0 (not there) to 255 (only this material)
}

export type ChunkData = {
  address: Address,
  cells: number,
  side: number, -- vertices per side (cells + 1)
  vertexCount: number,
  triangleCount: number, -- surface only (skirts are added by MeshBuilder)
  cellSize: number, -- studs along the surface between two vertices (at the base radius)
  -- origin relative to the planet centre (the part goes at centre + origin)
  originX: number,
  originY: number,
  originZ: number,
  positions: buffer, -- f64 x, y, z per vertex, relative to the origin; index = row * side + column
  normals: buffer, -- f32 x, y, z per vertex, unit length
  heights: buffer, -- f64 per vertex, studs above the base radius
  temperatures: buffer, -- f32 per vertex, °C
  humidities: buffer, -- f32 per vertex, 0 to 1
  colors: buffer, -- u8 r, g, b per vertex: the ground colour (biomes, beach, rock, snow, sea floor, shading)
  biomes: buffer, -- u8 per vertex: main biome (Biomes.LIST index; 0 under the sea)
  borderVertices: { number }, -- 0-based indices of the vertices on the chunk border
  borderKeys: { number }, -- lattice key of each of those vertices
  borderPoints: { number }, -- their exact surface points relative to the planet centre (x, y, z, ...)
  minHeight: number,
  maxHeight: number,
  extent: number, -- largest side of the chunk's bounding box, in studs
  stepOne: number, -- studs: largest border step against a neighbour one level coarser
  stepTwo: number, -- the same against a neighbour two levels coarser
  materialSurface: number, -- material surface that covers most of the chunk (Materials.SURFACES id)
  materialSlot: number, -- 1: the planet's main material of that surface, 2: its patch material
  overlays: { Overlay }, -- second layers, heaviest first (empty: none)
}

local ChunkGenerator = {}

-- Fixed direction-space offset for the three Cartesian height samples.
ChunkGenerator.NORMAL_STEP = 1 / 2048

local function sampleHeight(definition: Definition, x: number, y: number, z: number): number
  local length = math.sqrt(x * x + y * y + z * z)
  return PlanetField.heightAt(definition, x / length, y / length, z / length)
end

-- Outward normal from the height gradient projected onto the sphere's tangent plane.
-- Fixed axes avoid a lighting seam where a direction-dependent tangent helper would switch.
function ChunkGenerator.surfaceNormal(
  definition: Definition,
  dx: number,
  dy: number,
  dz: number,
  px: number,
  py: number,
  pz: number
): (number, number, number)
  local step = ChunkGenerator.NORMAL_STEP
  local radius = math.sqrt(px * px + py * py + pz * pz)
  local height = radius - definition.radius
  local gx = (sampleHeight(definition, dx + step, dy, dz) - height) / step
  local gy = (sampleHeight(definition, dx, dy + step, dz) - height) / step
  local gz = (sampleHeight(definition, dx, dy, dz + step) - height) / step
  local radial = gx * dx + gy * dy + gz * dz
  local nx = dx - (gx - radial * dx) / radius
  local ny = dy - (gy - radial * dy) / radius
  local nz = dz - (gz - radial * dz) / radius
  local length = math.sqrt(nx * nx + ny * ny + nz * nz)
  return nx / length, ny / length, nz / length
end

-- Largest distance of the border vertices from the straight line a coarser neighbour draws
-- between its own vertices (every 2nd vertex for one level coarser, every 4th for two).
local function borderSteps(positions: buffer, side: number): (number, number)
  local cells = side - 1
  local one, two = 0, 0
  local function point(vertex: number): (number, number, number)
    local base = vertex * 24
    return buffer.readf64(positions, base), buffer.readf64(positions, base + 8), buffer.readf64(positions, base + 16)
  end
  -- the four edges: first vertex and the index step along the edge
  for edge = 1, 4 do
    local first, stride = 0, 1 -- bottom row
    if edge == 2 then
      first, stride = cells * side, 1 -- top row
    elseif edge == 3 then
      first, stride = 0, side -- left column
    else
      first, stride = cells, side -- right column
    end
    for k = 1, cells - 1 do
      local x, y, z = point(first + k * stride)
      if k % 2 == 1 then
        local ax, ay, az = point(first + (k - 1) * stride)
        local bx, by, bz = point(first + (k + 1) * stride)
        local dx, dy, dz = x - (ax + bx) / 2, y - (ay + by) / 2, z - (az + bz) / 2
        one = math.max(one, math.sqrt(dx * dx + dy * dy + dz * dz))
      end
      if k % 4 ~= 0 then
        local low = k - k % 4
        local high = math.min(low + 4, cells)
        local t = (k - low) / (high - low)
        local ax, ay, az = point(first + low * stride)
        local bx, by, bz = point(first + high * stride)
        local dx, dy, dz = x - (ax + (bx - ax) * t), y - (ay + (by - ay) * t), z - (az + (bz - az) * t)
        two = math.max(two, math.sqrt(dx * dx + dy * dy + dz * dz))
      end
    end
  end
  return one, two
end

-- Second pass of a chunk (4b.3): fills the ring of heights one step outside the chunk into grid
-- (padded: (side + 2) per row, the chunk's own heights already inside), shades the colours
-- red, green and blue (0 to 1) by the curvature, and writes them as u8 into colors.
function ChunkGenerator.shadeColors(
  definition: Definition,
  address: Address,
  side: number,
  grid: { number },
  red: { number },
  green: { number },
  blue: { number },
  cellSize: number,
  colors: buffer
)
  local cells = side - 1
  local padded = side + 2
  local half = ChunkAddress.chunksPerSide(address.level) * cells / 2
  local span = 2 * half
  local face = CubeSphere.FACES[address.face]
  local warp = CubeSphere.warpTable(half)
  local s0, t0 = address.x * cells, address.y * cells
  local settings = definition.biomes
  local shading = settings.shadeSensitivity > 0 and (settings.hollowShade > 0 or settings.ridgeLight > 0)
  -- depth below the neighbours to curvature: the same factor for every chunk of a level
  local curvatureScale = Biomes.SHADE_LENGTH / (cellSize * cellSize)

  if shading then
    -- the ring: one step past each of the four edges (its four corners are not needed)
    local function ringHeight(i: number, j: number)
      local x, y, z = CubeSphere.latticePoint(face, s0 + i, t0 + j, half)
      x, y, z = CubeSphere.wrap(face, x, y, z, half)
      local dx, dy, dz = CubeSphere.direction(x, y, z, warp)
      grid[(j + 1) * padded + i + 2] = PlanetField.heightAt(definition, dx, dy, dz)
    end
    for k = 0, cells do
      ringHeight(k, -1)
      ringHeight(k, side)
      ringHeight(-1, k)
      ringHeight(side, k)
    end
  end

  local three: { number } = { 0, 0, 0 }
  for j = 0, cells do
    for i = 0, cells do
      local vertex = j * side + i
      local r, g, b = red[vertex + 1], green[vertex + 1], blue[vertex + 1]
      if shading then
        local at = (j + 1) * padded + i + 2
        local h = grid[at]
        local s, t = s0 + i, t0 + j
        local mean: number
        if (s == 0 or s == span) and (t == 0 or t == span) then
          -- a cube corner: the two steps off the face fold onto the same point, so three
          -- neighbours, sorted so every face adds them in the same order
          three[1] = grid[if s == 0 then at + 1 else at - 1]
          three[2] = grid[if t == 0 then at + padded else at - padded]
          three[3] = grid[if s == 0 then at - 1 else at + 1]
          table.sort(three)
          mean = (three[1] + three[2] + three[3]) / 3
        else
          mean = ((grid[at - 1] + grid[at + 1]) + (grid[at - padded] + grid[at + padded])) * 0.25
        end
        local factor = Biomes.shade(settings, (mean - h) * curvatureScale)
        r = math.clamp(r * factor, 0, 1)
        g = math.clamp(g * factor, 0, 1)
        b = math.clamp(b * factor, 0, 1)
      end
      buffer.writeu8(colors, vertex * 3, math.round(r * 255))
      buffer.writeu8(colors, vertex * 3 + 1, math.round(g * 255))
      buffer.writeu8(colors, vertex * 3 + 2, math.round(b * 255))
    end
  end
end

function ChunkGenerator.generate(definition: Definition, address: Address): ChunkData
  local cells = definition.cellsPerChunk
  local side = cells + 1
  local chunksPerSide = ChunkAddress.chunksPerSide(address.level)
  local half = chunksPerSide * cells / 2
  local face = CubeSphere.FACES[address.face]
  local warp = CubeSphere.warpTable(half)
  local s0, t0 = address.x * cells, address.y * cells

  local vertexCount = side * side
  local px: { number } = table.create(vertexCount, 0)
  local py: { number } = table.create(vertexCount, 0)
  local pz: { number } = table.create(vertexCount, 0)
  local heights = buffer.create(vertexCount * 8)
  local temperatures = buffer.create(vertexCount * 4)
  local humidities = buffer.create(vertexCount * 4)
  local colors = buffer.create(vertexCount * 3)
  local biomes = buffer.create(vertexCount)
  local normals = buffer.create(vertexCount * 12)
  local biomeLayers, biomeSettings = definition.biomeLayers, definition.biomes
  local reliefHeight, oceanDepth = definition.reliefHeight, definition.relief.oceanDepth
  -- colours before the shading, and the heights on a grid with one more row all round (the ring)
  local red: { number } = table.create(vertexCount, 0)
  local green: { number } = table.create(vertexCount, 0)
  local blue: { number } = table.create(vertexCount, 0)
  local padded = side + 2
  local grid: { number } = table.create(padded * padded, 0)
  -- material: the surfaces of the vertex, added up by the material they show (Materials groups);
  -- over the chunk, each group's sum and its largest weight at one vertex
  local materialLayers = definition.materialLayers
  local groupOf, groupCount = materialLayers.groupOf, materialLayers.groupCount
  local surfaces: { number } = table.create(Materials.COUNT, 0)
  local groupSums: { number } = table.create(groupCount, 0)
  local groupPeaks: { number } = table.create(groupCount, 0)
  local vertexWeights: { number } = table.create(groupCount, 0)
  local touched: { number } = table.create(groupCount * 2, 0)
  local cellSize = math.pi / 2 * definition.radius / (chunksPerSide * cells)
  -- second layers (4c.3): the weight of every group at every vertex, only for the chunks near the
  -- camera; vertex v's pairs are pairGroups/pairWeights[pairStart[v + 1] .. pairStart[v + 2] - 1]
  local keepWeights = cellSize <= Materials.OVERLAY_MAX_CELL
  local pairStart: { number } = if keepWeights then table.create(vertexCount + 1, 0) else {}
  local pairGroups: { number } = {}
  local pairWeights: { number } = {}
  local borderVertices: { number } = {}
  local borderKeys: { number } = {}
  local borderPoints: { number } = {}
  local minHeight, maxHeight = math.huge, -math.huge
  local minX, minY, minZ = math.huge, math.huge, math.huge
  local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge

  for j = 0, cells do
    for i = 0, cells do
      local x, y, z = CubeSphere.latticePoint(face, s0 + i, t0 + j, half)
      local dx, dy, dz = CubeSphere.direction(x, y, z, warp)
      local wx, wy, wz, h, temperature, humidity = PlanetField.sampleAt(definition, dx, dy, dz)
      local vertex = j * side + i
      px[vertex + 1], py[vertex + 1], pz[vertex + 1] = wx, wy, wz
      buffer.writef64(heights, vertex * 8, h)
      buffer.writef32(temperatures, vertex * 4, temperature)
      buffer.writef32(humidities, vertex * 4, humidity)

      local nx, ny, nz = ChunkGenerator.surfaceNormal(definition, dx, dy, dz, wx, wy, wz)
      buffer.writef32(normals, vertex * 12, nx)
      buffer.writef32(normals, vertex * 12 + 4, ny)
      buffer.writef32(normals, vertex * 12 + 8, nz)

      local r, g, b, biome = Biomes.colorAt(
        biomeLayers,
        biomeSettings,
        dx,
        dy,
        dz,
        h / reliefHeight,
        h,
        oceanDepth,
        temperature,
        humidity,
        nx * dx + ny * dy + nz * dz,
        surfaces
      )
      local touchedCount = 0
      for id = 1, Materials.COUNT do
        local share = surfaces[id]
        if share > 0 then
          local patch = Materials.patchWeight(materialLayers, id, dx, dy, dz)
          local index = id * 2 - 1
          local main = share * (1 - patch)
          if main > 0 then
            local group = groupOf[index]
            if vertexWeights[group] == 0 then
              touchedCount += 1
              touched[touchedCount] = group
            end
            vertexWeights[group] += main
          end
          local patched = share * patch
          if patched > 0 then
            local group = groupOf[index + 1]
            if vertexWeights[group] == 0 then
              touchedCount += 1
              touched[touchedCount] = group
            end
            vertexWeights[group] += patched
          end
        end
      end
      if keepWeights then
        pairStart[vertex + 1] = #pairGroups + 1
      end
      for k = 1, touchedCount do
        local group = touched[k]
        local weight = vertexWeights[group]
        if weight > 0 then
          vertexWeights[group] = 0
          groupSums[group] += weight
          if weight > groupPeaks[group] then
            groupPeaks[group] = weight
          end
          if keepWeights then
            table.insert(pairGroups, group)
            table.insert(pairWeights, weight)
          end
        end
      end
      red[vertex + 1], green[vertex + 1], blue[vertex + 1] = r, g, b
      grid[(j + 1) * padded + i + 2] = h
      buffer.writeu8(biomes, vertex, biome)

      if h < minHeight then
        minHeight = h
      end
      if h > maxHeight then
        maxHeight = h
      end
      minX, maxX = math.min(minX, wx), math.max(maxX, wx)
      minY, maxY = math.min(minY, wy), math.max(maxY, wy)
      minZ, maxZ = math.min(minZ, wz), math.max(maxZ, wz)
      if i == 0 or i == cells or j == 0 or j == cells then
        table.insert(borderVertices, vertex)
        table.insert(borderKeys, CubeSphere.latticeKey(x, y, z, half))
        table.insert(borderPoints, wx)
        table.insert(borderPoints, wy)
        table.insert(borderPoints, wz)
      end
    end
  end

  if keepWeights then
    pairStart[vertexCount + 1] = #pairGroups + 1
  end
  ChunkGenerator.shadeColors(definition, address, side, grid, red, green, blue, cellSize, colors)

  -- the chunk's material: the heaviest group (the first one on a tie)
  local baseGroup, heaviest = 0, 0
  for group = 1, groupCount do
    local sum = groupSums[group]
    if sum > heaviest then
      heaviest, baseGroup = sum, group
    end
  end
  local materialSurface, materialSlot = 0, 1
  if baseGroup > 0 then
    materialSurface, materialSlot = Materials.surfaceSlot(materialLayers.groupFirst[baseGroup])
  end

  -- second layers (4c.3): other groups that weigh OVERLAY_MIN_PEAK or more at some vertex,
  -- heaviest first (the first one on a tie), at most MAX_OVERLAYS; none under the sea
  local overlays: { Overlay } = {}
  if keepWeights and baseGroup > 0 and maxHeight > -definition.sea.seaBottomLayersDepth then
    local chosen: { number } = {}
    for group = 1, groupCount do
      if group ~= baseGroup and groupPeaks[group] >= Materials.OVERLAY_MIN_PEAK then
        local at = #chosen + 1
        while at > 1 and groupSums[group] > groupSums[chosen[at - 1]] do
          at -= 1
        end
        table.insert(chosen, at, group)
      end
    end
    for k = #chosen, Materials.MAX_OVERLAYS + 1, -1 do
      chosen[k] = nil
    end
    if #chosen > 0 then
      local first, second = chosen[1], chosen[2]
      local alphaOne = buffer.create(vertexCount)
      local alphaTwo: buffer? = if second then buffer.create(vertexCount) else nil
      for vertex = 0, vertexCount - 1 do
        local w0, w1, w2 = 0, 0, 0
        for p = pairStart[vertex + 1], pairStart[vertex + 2] - 1 do
          local group = pairGroups[p]
          if group == baseGroup then
            w0 = pairWeights[p]
          elseif group == first then
            w1 = pairWeights[p]
          elseif group == second then
            w2 = pairWeights[p]
          end
        end
        local a1, a2 = 0, 0
        local total = w0 + w1 + w2
        if total > 1e-6 then
          a2 = w2 / total
          if a2 < 1 then
            a1 = w1 / total / (1 - a2)
          end
        end
        local depthLimit=definition.sea.seaBottomLayersDepth
    local depth=-buffer.readf64(heights,vertex*8)
    local visibility=if depth<=0 then 1 elseif depthLimit>0 then 1-math.clamp((depth-depthLimit*0.7)/(depthLimit*0.3),0,1) else 0
    a1*=visibility
    a2*=visibility
        buffer.writeu8(alphaOne, vertex, math.round(math.clamp(a1, 0, 1) * 255))
        if alphaTwo then
          buffer.writeu8(alphaTwo, vertex, math.round(math.clamp(a2, 0, 1) * 255))
        end
      end
      for k, group in chosen do
        local surface, slot = Materials.surfaceSlot(materialLayers.groupFirst[group])
        local alpha = if k == 1 then alphaOne else alphaTwo :: buffer
        table.insert(overlays, { surface = surface, slot = slot, alpha = alpha })
      end
    end
  end

  local originX, originY, originZ = (minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2
  local positions = buffer.create(vertexCount * 24)
  for vertex = 0, vertexCount - 1 do
    buffer.writef64(positions, vertex * 24, px[vertex + 1] - originX)
    buffer.writef64(positions, vertex * 24 + 8, py[vertex + 1] - originY)
    buffer.writef64(positions, vertex * 24 + 16, pz[vertex + 1] - originZ)
  end
  local stepOne, stepTwo = borderSteps(positions, side)

  local data: ChunkData = {
    address = address,
    cells = cells,
    side = side,
    vertexCount = vertexCount,
    triangleCount = cells * cells * 2,
    cellSize = cellSize,
    originX = originX,
    originY = originY,
    originZ = originZ,
    positions = positions,
    normals = normals,
    heights = heights,
    temperatures = temperatures,
    humidities = humidities,
    colors = colors,
    biomes = biomes,
    borderVertices = borderVertices,
    borderKeys = borderKeys,
    borderPoints = borderPoints,
    minHeight = minHeight,
    maxHeight = maxHeight,
    extent = math.max(maxX - minX, maxY - minY, maxZ - minZ),
    stepOne = stepOne,
    stepTwo = stepTwo,
    materialSurface = materialSurface,
    materialSlot = materialSlot,
    overlays = overlays,
  }
  return data
end

return table.freeze(ChunkGenerator)
