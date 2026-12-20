--!strict
--[[
  MeshBuilder · Planet Generator
  Etapa 6 - Mallas, materiales y mar (shared)

  Turns chunk data into a MeshPart: builds an EditableMesh with normals and vertex colours, bakes
  it (static mesh data, outside the live-mesh budget) and creates the part. The EditableMesh is
  destroyed right after baking, so at most one is alive at a time per builder.

  The part's origin is the mesh's origin (measured on 15 nov), so the part goes at
  planet centre + chunk origin with no rotation.

  Roblox refuses meshes whose bounding box passes 2,048 studs on any axis (measured on 15 nov:
  "Mesh extents size too large"), so such chunks are turned down before building.

  Skirts (Phase 3): with a skirt depth, every border edge of the chunk gets a strip
  that hangs that many studs towards the planet centre. Where a fine chunk meets a coarse one their
  borders do not match exactly; the skirts of both cover the crack, without depending on the
  neighbours, so nothing has to be baked again when a neighbour changes level. A skirt vertex
  keeps the normal and colour of the border vertex above it, so it looks like the ground.

  Sealed ring (Phase 3b): the chunks nearest the camera can be written into sealed
  (fixed-size) meshes that already exist, instead of building and baking a new mesh. buildTemplate
  makes a mesh with exactly the same triangles as a chunk with skirts (both are filled by fillMesh),
  mapSealed finds which vertex, normal and colour of a sealed copy is which, and writeSealed puts a
  chunk's data into it.

  Colours (Phase 4b.1): besides height, cube faces and quadtree levels, the debug views of the
  climate paint each vertex by its temperature or its humidity (PlanetField). Phase 4b.2: "biomes"
  paints the ground's own colour, worked out with the chunk data (Biomes).

  Material (Phase 4c.2): placePart gives the part the chunk's MaterialVariant (Materials), in the
  baked parts and in the sealed ring alike.

  Second layers (Phase 4c.3): a layer is the chunk's own mesh (same points, normals,
  colours and skirts) with the layer's transparency per vertex (ChunkData overlays). buildMesh and
  writeSealed take the layer's index; placeOverlay gives the part the layer's material, a little
  transparency of its own (OVERLAY_TRANSPARENCY: without it Roblox draws the vertex transparency
  as opaque, measured on 15 nov) and no shadow. A sealed slot that held a layer gets its
  transparency back to opaque when it is written with a chunk again.
  A baked layer is trimmed: it keeps only the triangles with the layer at one of
  their corners (about a third of the chunk), and the skirt pieces under those border segments;
  its points keep the chunk's own coordinates, so it lies exactly on the chunk (measured on 23
  nov: a part made from a mesh is drawn where the mesh's points say, not centred on its box).
  Layers in the sealed ring keep the whole template.
]]

local AssetService = game:GetService("AssetService")

local ChunkGenerator = require(script.Parent.ChunkGenerator)
local Materials = require(script.Parent.Materials)
local PlanetDefinition = require(script.Parent.PlanetDefinition)
local PlanetField = require(script.Parent.PlanetField)

type ChunkData = ChunkGenerator.ChunkData
type Definition = PlanetDefinition.Definition

export type ColorMode = "biomes" | "height" | "chunks" | "levels" | "temperature" | "humidity"

local MeshBuilder = {}

MeshBuilder.MAX_EXTENT = 2048
MeshBuilder.OVERLAY_TRANSPARENCY = 0.02 -- a layer part's own transparency (Phase 4c.3)

-- "chunks" mode: one muted tone per cube face, lighter and darker chunks in a checkerboard
local FACE_TINTS: { Color3 } = {
  Color3.fromRGB(176, 96, 88),
  Color3.fromRGB(88, 140, 96),
  Color3.fromRGB(196, 176, 98),
  Color3.fromRGB(96, 122, 168),
  Color3.fromRGB(150, 100, 168),
  Color3.fromRGB(98, 160, 160),
}
local CHECKER_DARKEN = 0.72

-- "levels" mode: one tone per quadtree level, shaded a little by height
local LEVEL_TINTS: { Color3 } = {
  Color3.fromRGB(120, 120, 120),
  Color3.fromRGB(150, 110, 170),
  Color3.fromRGB(96, 122, 176),
  Color3.fromRGB(88, 160, 168),
  Color3.fromRGB(96, 168, 104),
  Color3.fromRGB(176, 180, 96),
  Color3.fromRGB(200, 150, 88),
  Color3.fromRGB(196, 100, 88),
  Color3.fromRGB(200, 120, 160),
  Color3.fromRGB(230, 230, 230),
  Color3.fromRGB(150, 210, 230),
}

-- Triangles of one chunk mesh, with or without skirts.
function MeshBuilder.triangleCount(cells: number, withSkirts: boolean): number
  return cells * cells * 2 + (if withSkirts then cells * 8 else 0)
end

-- Skirt depth for a chunk (Phase 4a.1): at least the asked depth, and deep enough to hide the
-- step to a neighbour two levels coarser (the chunk's own border, measured when its data was
-- made, plus a margin). Steep relief, such as the edge of a continental shelf, gets a deeper
-- skirt; gentle relief keeps the one asked for. The caller still keeps the mesh within MAX_EXTENT.
MeshBuilder.SKIRT_STEP_MARGIN = 1.1

function MeshBuilder.skirtFor(data: ChunkData, minimum: number): number
  return math.max(minimum, data.stepTwo * MeshBuilder.SKIRT_STEP_MARGIN)
end

local function vertexColor(definition: Definition, data: ChunkData, mode: ColorMode, vertex: number): Color3
  if mode == "biomes" then
    local colors, at = data.colors, vertex * 3
    return Color3.fromRGB(buffer.readu8(colors, at), buffer.readu8(colors, at + 1), buffer.readu8(colors, at + 2))
  end
  local height = buffer.readf64(data.heights, vertex * 8)
  if mode == "temperature" then
    local r, g, b = PlanetField.temperatureColor(buffer.readf32(data.temperatures, vertex * 4), height)
    return Color3.new(r, g, b)
  end
  if mode == "humidity" then
    local r, g, b = PlanetField.humidityColor(buffer.readf32(data.humidities, vertex * 4), height)
    return Color3.new(r, g, b)
  end
  if mode == "chunks" then
    local tint = FACE_TINTS[data.address.face]
    if (data.address.x + data.address.y) % 2 == 1 then
      return Color3.new(tint.R * CHECKER_DARKEN, tint.G * CHECKER_DARKEN, tint.B * CHECKER_DARKEN)
    end
    return tint
  end
  if mode == "levels" then
    local tint = LEVEL_TINTS[math.clamp(data.address.level + 1, 1, #LEVEL_TINTS)]
    local shade = math.clamp(0.8 + height / definition.reliefHeight * 0.6, 0.55, 1.15)
    return Color3.new(math.min(tint.R * shade, 1), math.min(tint.G * shade, 1), math.min(tint.B * shade, 1))
  end
  local r, g, b = PlanetField.heightColor(definition, height)
  return Color3.new(r, g, b)
end

-- 0-based vertex indices around the chunk border, counter-clockwise seen from outside the planet
-- (the inside of the chunk on the left), each corner once.
local function borderLoop(side: number): { number }
  local cells = side - 1
  local loop: { number } = table.create(cells * 4)
  for i = 0, cells - 1 do -- bottom row, +u
    table.insert(loop, i)
  end
  for j = 0, cells - 1 do -- right column, +v
    table.insert(loop, j * side + cells)
  end
  for i = cells, 1, -1 do -- top row, -u
    table.insert(loop, cells * side + i)
  end
  for j = cells, 1, -1 do -- left column, -v
    table.insert(loop, j * side)
  end
  return loop
end

local loopCache: { [number]: { number } } = {}

local function cachedLoop(side: number): { number }
  local loop = loopCache[side]
  if loop == nil then
    loop = borderLoop(side)
    loopCache[side] = loop
  end
  return loop :: { number }
end

-- How one chunk mesh is filled: where each vertex goes, its normal and colour, and where the skirt
-- point under a border vertex goes (nil: no skirts). The real chunks and the sealed-ring template
-- are both filled through fillMesh, so they always have exactly the same triangles.
type Fill = {
  position: (vertex: number) -> Vector3,
  normal: (vertex: number) -> Vector3,
  color: (vertex: number) -> Color3,
  alpha: ((vertex: number) -> number)?, -- 0 to 1 (nil: opaque)
  lowered: ((vertex: number) -> Vector3)?,
  -- trimmed meshes (Phase 4c.3): a triangle is kept when one of its corners is present, a skirt
  -- piece when one end of its border segment is (nil: every triangle)
  present: ((vertex: number) -> boolean)?,
}

local function fillMesh(mesh: EditableMesh, side: number, fill: Fill)
  local cells = side - 1
  local count = side * side
  local vertexIds: { number } = table.create(count)
  local normalIds: { number } = table.create(count)
  local colorIds: { number } = table.create(count)
  local alphaAt = fill.alpha
  local present = fill.present

  -- vertex, normal and colour of a grid vertex (0-based), made the first time it is used
  local function ensure(vertex: number)
    local index = vertex + 1
    if vertexIds[index] == nil then
      vertexIds[index] = mesh:AddVertex(fill.position(vertex))
      normalIds[index] = mesh:AddNormal(fill.normal(vertex))
      colorIds[index] = mesh:AddColor(fill.color(vertex), if alphaAt then alphaAt(vertex) else 1)
    end
  end
  local function kept(a: number, b: number, c: number): boolean
    return present == nil or present(a) or present(b) or present(c)
  end

  if present == nil then
    for vertex = 0, count - 1 do
      ensure(vertex)
    end
  end

  -- one triangle of 0-based grid vertices
  local function addTriangle(a: number, b: number, c: number)
    ensure(a)
    ensure(b)
    ensure(c)
    local ia, ib, ic = a + 1, b + 1, c + 1
    local face = mesh:AddTriangle(vertexIds[ia], vertexIds[ib], vertexIds[ic])
    mesh:SetFaceNormals(face, { normalIds[ia], normalIds[ib], normalIds[ic] })
    mesh:SetFaceColors(face, { colorIds[ia], colorIds[ib], colorIds[ic] })
  end

  -- Quad (a, b, c, d) with a = (column, row), b = next column, c = next both, d = next row.
  -- Both triangles wind so that u x v (outwards) is their front.
  for row = 0, cells - 1 do
    for column = 0, cells - 1 do
      local a = row * side + column
      local b, c, d = a + 1, a + side + 1, a + side
      if kept(a, b, c) then
        addTriangle(a, b, c)
      end
      if kept(a, c, d) then
        addTriangle(a, c, d)
      end
    end
  end

  local lowerAt = fill.lowered
  if lowerAt then
    -- one lowered copy of every border vertex (of the kept segments), towards the planet centre
    local loop = cachedLoop(side)
    local lowered: { number } = table.create(#loop)
    local function low(index: number): number
      local id = lowered[index]
      if id == nil then
        id = mesh:AddVertex(lowerAt(loop[index]))
        lowered[index] = id
      end
      return id :: number
    end
    if present == nil then
      for index = 1, #loop do
        low(index)
      end
    end
    -- for each border segment a -> b (inside on the left): triangles (a, a', b') and (a, b', b) face outwards
    for index = 1, #loop do
      local nextIndex = if index == #loop then 1 else index + 1
      local va, vb = loop[index], loop[nextIndex]
      if present == nil or present(va) or present(vb) then
        ensure(va)
        ensure(vb)
        local a, b = va + 1, vb + 1
        local aLow, bLow = low(index), low(nextIndex)
        local first = mesh:AddTriangle(vertexIds[a], aLow, bLow)
        mesh:SetFaceNormals(first, { normalIds[a], normalIds[a], normalIds[b] })
        mesh:SetFaceColors(first, { colorIds[a], colorIds[a], colorIds[b] })
        local second = mesh:AddTriangle(vertexIds[a], bLow, vertexIds[b])
        mesh:SetFaceNormals(second, { normalIds[a], normalIds[b], normalIds[b] })
        mesh:SetFaceColors(second, { colorIds[a], colorIds[b], colorIds[b] })
      end
    end
  end
end

local function vertexPosition(data: ChunkData, vertex: number): Vector3
  local p = vertex * 24
  return Vector3.new(
    buffer.readf64(data.positions, p),
    buffer.readf64(data.positions, p + 8),
    buffer.readf64(data.positions, p + 16)
  )
end

local function vertexNormal(data: ChunkData, vertex: number): Vector3
  local n = vertex * 12
  return Vector3.new(
    buffer.readf32(data.normals, n),
    buffer.readf32(data.normals, n + 4),
    buffer.readf32(data.normals, n + 8)
  )
end

-- Transparency of a layer at a vertex, 0 to 1 (Phase 4c.3).
local function overlayAlpha(data: ChunkData, overlay: number, vertex: number): number
  return buffer.readu8(data.overlays[overlay].alpha, vertex) / 255
end

-- Whether a layer is at a vertex at all (trimmed layers keep the triangles that touch it).
local function overlayPresent(data: ChunkData, overlay: number): (vertex: number) -> boolean
  local alpha = data.overlays[overlay].alpha
  return function(vertex: number): boolean
    return buffer.readu8(alpha, vertex) > 0
  end
end

-- Triangles of a trimmed (baked) layer, with or without its skirt pieces: what buildMesh makes for
-- it, so its room in the budget can be asked for exactly (Phase 4c.3).
function MeshBuilder.overlayTriangleCount(data: ChunkData, overlay: number, withSkirts: boolean): number
  local present = overlayPresent(data, overlay)
  local side = data.side
  local count = 0
  for row = 0, side - 2 do
    for column = 0, side - 2 do
      local a = row * side + column
      local b, c, d = a + 1, a + side + 1, a + side
      local pa, pc = present(a), present(c)
      if pa or pc or present(b) then
        count += 1
      end
      if pa or pc or present(d) then
        count += 1
      end
    end
  end
  if withSkirts then
    local loop = cachedLoop(side)
    for index = 1, #loop do
      local nextIndex = if index == #loop then 1 else index + 1
      if present(loop[index]) or present(loop[nextIndex]) then
        count += 2
      end
    end
  end
  return count
end

-- The skirt point under a border vertex: skirtDepth studs towards the planet centre.
local function loweredPoint(data: ChunkData, vertex: number, skirtDepth: number): Vector3
  local p = vertex * 24
  local positions = data.positions
  local lx, ly, lz = buffer.readf64(positions, p), buffer.readf64(positions, p + 8), buffer.readf64(positions, p + 16)
  local wx, wy, wz = data.originX + lx, data.originY + ly, data.originZ + lz
  local length = math.sqrt(wx * wx + wy * wy + wz * wz)
  return Vector3.new(lx - wx / length * skirtDepth, ly - wy / length * skirtDepth, lz - wz / length * skirtDepth)
end

-- EditableMesh with the chunk's grid (and skirts when skirtDepth is given); nil when the player's
-- mesh budget has no room. overlay: the index of one of the chunk's second layers (Phase 4c.3):
-- the mesh takes its transparency per vertex and is trimmed to the triangles it touches (as many as
-- overlayTriangleCount says); nil for the chunk itself.
function MeshBuilder.buildMesh(
  definition: Definition,
  data: ChunkData,
  mode: ColorMode,
  skirtDepth: number?,
  overlay: number?
): EditableMesh?
  if overlay ~= nil then
    assert(data.overlays[overlay] ~= nil, "MeshBuilder.buildMesh: the chunk has no such layer")
  end
  local created: EditableMesh? = AssetService:CreateEditableMesh()
  if created == nil then
    return nil
  end
  local mesh = created :: EditableMesh
  local depth = skirtDepth or 0
  fillMesh(mesh, data.side, {
    position = function(vertex: number): Vector3
      return vertexPosition(data, vertex)
    end,
    normal = function(vertex: number): Vector3
      return vertexNormal(data, vertex)
    end,
    color = function(vertex: number): Color3
      return vertexColor(definition, data, mode, vertex)
    end,
    alpha = if overlay ~= nil
      then function(vertex: number): number
        return overlayAlpha(data, overlay, vertex)
      end
      else nil,
    present = if overlay ~= nil then overlayPresent(data, overlay) else nil,
    lowered = if depth > 0
      then function(vertex: number): Vector3
        return loweredPoint(data, vertex, depth)
      end
      else nil,
  })
  return mesh
end

-- ── Sealed ring (Phase 3b) ──

-- Side of the template's box (studs). The sealed parts keep this Size, so it must hold any chunk
-- they will be written with (the finest chunks are about 70 studs across).
MeshBuilder.TEMPLATE_SIZE = 400

export type SealedMap = {
  cells: number,
  vertices: { number }, -- vertex id of each grid vertex (0-based grid index + 1)
  normals: { number }, -- its normal id
  colors: { number }, -- its colour id
  lowered: { number }, -- vertex id of each skirt point, in border-loop order
  -- normal and colour ids at each skirt point: after baking every vertex has its own, so they are
  -- written with the values of the border vertex above (nil where it uses the border's ids)
  loweredNormals: { [number]: number },
  loweredColors: { [number]: number },
}

-- Live mesh with the triangles of a chunk of cells x cells with skirts: a flat square of
-- TEMPLATE_SIZE studs on top and its skirt points half that size below. nil when there is no room.
function MeshBuilder.buildTemplate(cells: number): EditableMesh?
  local created: EditableMesh? = AssetService:CreateEditableMesh()
  if created == nil then
    return nil
  end
  local side = cells + 1
  local size = MeshBuilder.TEMPLATE_SIZE
  local function grid(vertex: number): (number, number)
    return (vertex % side / cells - 0.5) * size, (vertex // side / cells - 0.5) * size
  end
  fillMesh(created :: EditableMesh, side, {
    position = function(vertex: number): Vector3
      local x, z = grid(vertex)
      return Vector3.new(x, 0, z)
    end,
    normal = function(_vertex: number): Vector3
      return Vector3.yAxis
    end,
    color = function(_vertex: number): Color3
      return Color3.new(1, 1, 1)
    end,
    lowered = function(vertex: number): Vector3
      local x, z = grid(vertex)
      return Vector3.new(x, -size / 2, z)
    end,
  })
  return created
end

-- Which vertex, normal and colour of a sealed copy of the template is which. The grid position of
-- every vertex is read back from where the template put it (a shift of the whole mesh does not
-- matter). nil when the copy does not look like the template.
function MeshBuilder.mapSealed(mesh: EditableMesh, cells: number): SealedMap?
  local side = cells + 1
  local surfaceCount = side * side
  local loop = cachedLoop(side)
  local vertexIds = mesh:GetVertices()
  if #vertexIds ~= surfaceCount + #loop then
    return nil
  end
  local minX, minY, minZ = math.huge, math.huge, math.huge
  local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
  local points: { Vector3 } = table.create(#vertexIds)
  for index, id in vertexIds do
    local p = mesh:GetPosition(id)
    points[index] = p
    minX, maxX = math.min(minX, p.X), math.max(maxX, p.X)
    minY, maxY = math.min(minY, p.Y), math.max(maxY, p.Y)
    minZ, maxZ = math.min(minZ, p.Z), math.max(maxZ, p.Z)
  end
  if maxX - minX <= 0 or maxZ - minZ <= 0 or maxY - minY <= 0 then
    return nil
  end
  local loopIndexOf: { [number]: number } = {}
  for index, vertex in loop do
    loopIndexOf[vertex] = index
  end
  local vertices: { [number]: number } = {}
  local lowered: { [number]: number } = {}
  local gridOf: { [number]: number } = {} -- vertex id -> grid index + 1 (surface only)
  local loopOf: { [number]: number } = {} -- vertex id -> border-loop index (skirt points only)
  local middleY = (minY + maxY) / 2
  for index, id in vertexIds do
    local p = points[index]
    local column = math.round((p.X - minX) / (maxX - minX) * cells)
    local row = math.round((p.Z - minZ) / (maxZ - minZ) * cells)
    local vertex = row * side + column
    if p.Y > middleY then
      if vertices[vertex + 1] ~= nil then
        return nil
      end
      vertices[vertex + 1] = id
      gridOf[id] = vertex + 1
    else
      local loopIndex = loopIndexOf[vertex]
      if loopIndex == nil or lowered[loopIndex] ~= nil then
        return nil
      end
      lowered[loopIndex] = id
      loopOf[id] = loopIndex
    end
  end
  -- normals and colours through the faces, corner by corner
  local normals: { [number]: number } = {}
  local colors: { [number]: number } = {}
  local loweredNormals: { [number]: number } = {}
  local loweredColors: { [number]: number } = {}
  for _, face in mesh:GetFaces() do
    local corners = mesh:GetFaceVertices(face)
    local faceNormals = mesh:GetFaceNormals(face)
    local faceColors = mesh:GetFaceColors(face)
    for k = 1, 3 do
      local corner = corners[k]
      local gridIndex = gridOf[corner]
      if gridIndex then
        if normals[gridIndex] ~= nil and normals[gridIndex] ~= faceNormals[k] then
          return nil -- a grid vertex with two normals: not the template
        end
        normals[gridIndex] = faceNormals[k]
        colors[gridIndex] = faceColors[k]
      else
        local loopIndex = loopOf[corner]
        if loopIndex then
          loweredNormals[loopIndex] = faceNormals[k]
          loweredColors[loopIndex] = faceColors[k]
        end
      end
    end
  end
  local map: SealedMap = {
    cells = cells,
    vertices = table.create(surfaceCount),
    normals = table.create(surfaceCount),
    colors = table.create(surfaceCount),
    lowered = table.create(#loop),
    loweredNormals = {},
    loweredColors = {},
  }
  -- every grid vertex needs its own normal and colour, or one write would change two vertices
  local usedNormals: { [number]: boolean } = {}
  local usedColors: { [number]: boolean } = {}
  for index = 1, surfaceCount do
    local vertexId, normalId, colorId = vertices[index], normals[index], colors[index]
    if vertexId == nil or normalId == nil or colorId == nil or usedNormals[normalId] or usedColors[colorId] then
      return nil
    end
    usedNormals[normalId] = true
    usedColors[colorId] = true
    map.vertices[index] = vertexId
    map.normals[index] = normalId
    map.colors[index] = colorId
  end
  for index, vertex in loop do
    local id = lowered[index]
    if id == nil then
      return nil
    end
    map.lowered[index] = id
    -- a skirt point with ids of its own (not the border vertex's) is written separately
    local normalId, colorId = loweredNormals[index], loweredColors[index]
    if normalId ~= nil and normalId ~= map.normals[vertex + 1] then
      if usedNormals[normalId] then
        return nil
      end
      map.loweredNormals[index] = normalId
    end
    if colorId ~= nil and colorId ~= map.colors[vertex + 1] then
      if usedColors[colorId] then
        return nil
      end
      map.loweredColors[index] = colorId
    end
  end
  return map
end

-- Writes a chunk (its grid, normals, colours and skirts) into a sealed copy of the template.
-- overlay: one of the chunk's second layers, whose transparency per vertex is written too (Phase
-- 4c.3); with no layer and resetAlpha, every colour is made opaque again (the slot held a layer).
function MeshBuilder.writeSealed(
  mesh: EditableMesh,
  map: SealedMap,
  definition: Definition,
  data: ChunkData,
  mode: ColorMode,
  skirtDepth: number?,
  overlay: number?,
  resetAlpha: boolean?
)
  assert(data.cells == map.cells, "MeshBuilder.writeSealed: the chunk and the sealed mesh have different cells")
  if overlay ~= nil then
    assert(data.overlays[overlay] ~= nil, "MeshBuilder.writeSealed: the chunk has no such layer")
  end
  local writeAlpha = overlay ~= nil or resetAlpha == true
  local function alphaAt(vertex: number): number
    return if overlay ~= nil then overlayAlpha(data, overlay, vertex) else 1
  end
  local vertices, normals, colors = map.vertices, map.normals, map.colors
  for vertex = 0, data.vertexCount - 1 do
    local index = vertex + 1
    mesh:SetPosition(vertices[index], vertexPosition(data, vertex))
    mesh:SetNormal(normals[index], vertexNormal(data, vertex))
    mesh:SetColor(colors[index], vertexColor(definition, data, mode, vertex))
    if writeAlpha then
      mesh:SetColorAlpha(colors[index], alphaAt(vertex))
    end
  end
  local depth = skirtDepth or 0
  local lowered, loweredNormals, loweredColors = map.lowered, map.loweredNormals, map.loweredColors
  for index, vertex in cachedLoop(data.side) do
    mesh:SetPosition(lowered[index], loweredPoint(data, vertex, depth))
    local normalId = loweredNormals[index]
    if normalId then
      mesh:SetNormal(normalId, vertexNormal(data, vertex))
    end
    local colorId = loweredColors[index]
    if colorId then
      mesh:SetColor(colorId, vertexColor(definition, data, mode, vertex))
      if writeAlpha then
        mesh:SetColorAlpha(colorId, alphaAt(vertex))
      end
    end
  end
end

-- Serialize engine content operations shared by terrain and sea. Always release after pcall.
local contentBusy = false
local function acquireContent()
  while contentBusy do task.wait() end
  contentBusy = true
end

-- Static content from an EditableMesh. Returns nil and the reason when Roblox refuses it.
function MeshBuilder.bake(mesh: EditableMesh): (Content?, string?)
  acquireContent()
  local ok, first, second = pcall(function()
    return (AssetService :: any):CreateDataModelContentAsync(Content.fromObject(mesh))
  end)
  contentBusy = false
  if not ok then
    return nil, tostring(first)
  end
  if typeof(first) == "EnumItem" then
    if first ~= Enum.CreateContentResult.Success then
      return nil, tostring(first)
    end
    return second, nil
  end
  return first, nil
end

function MeshBuilder.makePart(content: Content): (MeshPart?, string?)
  acquireContent()
  local ok, result = pcall(function()
    return AssetService:CreateMeshPartAsync(content, {
      CollisionFidelity = Enum.CollisionFidelity.Box,
      RenderFidelity = Enum.RenderFidelity.Precise,
    })
  end)
  contentBusy = false
  if not ok then
    return nil, tostring(result)
  end
  if result == nil then
    return nil, "CreateMeshPartAsync returned nothing"
  end
  return result, nil
end

-- Settings and place of a chunk part: at planet centre + chunk origin, no rotation. Chunk parts do
-- not collide, take no queries and no touches (movement comes in Phase 5). Its material is the
-- chunk's (Phase 4c.2, Materials), at every level of detail and in every colour mode; the colour
-- stays the vertices'.
-- Material of a chunk or layer part: its surface and slot (Materials.forChunk), or SmoothPlastic
-- with no variant when materials are off (the panel's switch, Phase 4c.3).
function MeshBuilder.applyMaterial(definition: Definition, part: MeshPart, surface: number, slot: number, on: boolean)
  if on then
    local material, variant = Materials.forChunk(definition.materialLayers, surface, slot)
    part.Material = material
    part.MaterialVariant = variant
  else
    part.Material = Enum.Material.SmoothPlastic
    part.MaterialVariant = ""
  end
end

function MeshBuilder.placePart(definition: Definition, data: ChunkData, part: MeshPart)
  part.Name = data.address.key
  part.Anchored = true
  part.CanCollide = false
  part.CanQuery = false
  part.CanTouch = false
  part.CastShadow = true
  part.Transparency = 0 -- a sealed slot may have held a layer
  MeshBuilder.applyMaterial(definition, part, data.materialSurface, data.materialSlot, true)
  part.Color = Color3.new(1, 1, 1)
  part.CFrame = CFrame.new(
    definition.centerX + data.originX,
    definition.centerY + data.originY,
    definition.centerZ + data.originZ
  )
  part:SetAttribute("ChunkKey", data.address.key)
  part:SetAttribute("Overlay", nil)
end

-- Settings and place of a second-layer part (Phase 4c.3): where its chunk goes, with the layer's
-- material, a little transparency of its own and no shadow (the chunk under it casts one).
function MeshBuilder.placeOverlay(definition: Definition, data: ChunkData, part: MeshPart, overlay: number)
  local layer = data.overlays[overlay]
  assert(layer ~= nil, "MeshBuilder.placeOverlay: the chunk has no such layer")
  part.Name = data.address.key .. "/layer" .. overlay
  part.Anchored = true
  part.CanCollide = false
  part.CanQuery = false
  part.CanTouch = false
  part.CastShadow = false
  part.Transparency = MeshBuilder.OVERLAY_TRANSPARENCY
  MeshBuilder.applyMaterial(definition, part, layer.surface, layer.slot, true)
  part.Color = Color3.new(1, 1, 1)
  part.CFrame = CFrame.new(
    definition.centerX + data.originX,
    definition.centerY + data.originY,
    definition.centerZ + data.originZ
  )
  part:SetAttribute("ChunkKey", data.address.key)
  part:SetAttribute("Overlay", overlay)
end

-- Whole pipeline for one chunk: mesh, bake and placed part, returned unparented.
function MeshBuilder.buildPart(definition: Definition, data: ChunkData, mode: ColorMode, skirtDepth: number?): (MeshPart?, string?)
  if data.extent + 2 * (skirtDepth or 0) > MeshBuilder.MAX_EXTENT then
    return nil, "too large"
  end
  local mesh = MeshBuilder.buildMesh(definition, data, mode, skirtDepth)
  if mesh == nil then
    return nil, "no room in the mesh budget"
  end
  local content, bakeError = MeshBuilder.bake(mesh)
  mesh:Destroy()
  if content == nil then
    return nil, bakeError or "bake failed"
  end
  local part, partError = MeshBuilder.makePart(content)
  if part == nil then
    return nil, partError
  end
  MeshBuilder.placePart(definition, data, part)
  return part, nil
end

return table.freeze(MeshBuilder)
