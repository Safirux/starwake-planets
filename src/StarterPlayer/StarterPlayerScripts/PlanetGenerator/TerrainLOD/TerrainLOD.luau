--!strict
--[[
  TerrainLOD · Planet Generator
  Etapa 8 - Quadtree y anillo (player)

  Quadtree level of detail for one planet (Phase 3). Every face of the cube is a tree of chunks
  (ChunkAddress: face, level, x, y). Around a focus point (the camera) a chunk splits into four
  finer ones when the point comes near, and four join back into one when it goes away. Splitting
  and joining use two distances (splitFactor and splitFactor x MERGE_RATIO times the chunk size),
  so the edge between two levels never flickers. Changes happen far away (Miguel, 16 nov).

  Rules:
  - The picture on screen moves towards the wanted one a step at a time, always by whole groups:
    a chunk that should be finer is replaced by its four children once the four are built, and
    four children that should be coarser are replaced by their parent once it is built. So a
    coarse chunk stays on screen until its replacement is ready (never a hole), and detail keeps
    growing near the camera even while it moves. The swap is done in one frame: the new parts
    are shown and the old ones hidden at once (LocalTransparencyModifier); the old ones are then
    destroyed by the release queue.
  - Areas with nothing on screen (at the start, or coming over the horizon) get their own chunk
    first, coarse before fine; the finer steps come after.
  - Levels: the coarsest is the first whose chunks fit Roblox's 2,048-stud mesh limit (estimated;
    a chunk Roblox still refuses as too large is split); the finest is the one whose cells come
    closest to TARGET_CELL studs (2 studs).
  - Chunks of the coarsest level cannot grow any larger, so far away they are drawn with fewer
    cells instead: 4, 8 or 16 per side before the full CELLS (Miguel 16 nov: far chunks with
    fewer cells). Each of these steps works like one level more in the tree, with one child (the
    same chunk with twice the cells) instead of four. Their vertices are a subset of the full
    grid, so the surface and the borders are exactly the same.
  - Chunks behind the horizon are not drawn (Miguel 16 nov: horizon with the real heights). The
    occluding sphere is the lowest ground of the planet and a chunk counts as tall as its own
    highest point (known once built; before that, its parent's plus a margin, or the planet's
    highest ground). The planet's lowest and highest ground are sampled when the quadtree starts.
  - At most MAX_ALIVE wanted chunks: Roblox hung for minutes with about 1,300
    parts alive while others were built and destroyed. Beyond that number the farthest are not
    drawn; on planets with an atmosphere that distance is already in the haze, and the far planet
    of Phase 9 will fill it.
  - Every chunk has skirts one of its cells deep (Miguel 16 nov: skirts), so the small steps where
    a fine chunk meets a coarse one are covered without rebuilding neighbours. The scheduler cuts a
    skirt shorter when a coarse chunk would otherwise pass the mesh limit.
  - Then splits, nearest first; the four children of a chunk share its priority, so a group
    completes together. Only the nearest splits are asked for (SPLIT_QUEUE chunks in the queue at
    most, about two seconds of baking), so the queue stays short and few requests are thrown away. "Nearest" is measured from where the focus will be in LOOKAHEAD seconds
    at its current speed, so in flight the chunks ahead come before the ones being left behind. Joins come last (JOIN_PRIORITY): they only give room back, so they are
    built when no split is waiting, or when the budget holds the splits back.
  - Large planets have thousands of coarsest chunks (6,144 at radius 22,000). They are grouped
    (ROOT_GROUP_SIDE x ROOT_GROUP_SIDE per group) and a group behind the horizon for two updates in
    a row is skipped whole, so the update only walks the part of the planet that can be seen.
  - Sealed ring (Phase 3b): chunks of the finest level ask for a SealedRing slot
    first; the nearest ones get it (they are asked for first) and are written into an existing
    sealed mesh instead of being baked. Roblox hangs after a few thousand distinct baked meshes
    have been shown and destroyed, and the finest level is the one that changes most while
    moving. A ring part is never destroyed: releasing it frees its slot (USE_SEALED_RING turns
    this off, to compare).
  - Kept parts (Phase 3b): a built part that is no longer wanted is kept hidden
    instead of destroyed, so it is used again without baking when it is wanted again: the parent
    of a split when its children join back, children when the camera comes back, chunks that went
    behind the horizon. Kept parts may take KEEP_SHARE of the baked budget; the oldest are let go
    first, and all that is needed when splits or holes wait for room (KEEP_HIDDEN turns this off).
    Ring parts are never kept: their slot is worth more free.
  - The total stays under MeshBudget: when it is full, finer chunks wait and the coarse ones stay.
    Splits may only fill the budget up to SPLIT_RESERVE before its end (the scheduler takes the
    most urgent request that fits); the rest is kept for areas with nothing on screen and for
    joins, which free room. So a full budget never blocks the chunks that close a hole or give
    room back, and far splits waiting in the queue never block nearer ones.
  - Second layers (Phase 4c.3): chunks of the two finest levels (OVERLAY_LEVELS)
    whose data has layers (ChunkGenerator: up to two other materials that weigh 50 % or more
    somewhere in the chunk; none for a chunk wholly under the sea) get one more part per layer:
    the same mesh with the other material and its weights as transparency per vertex. The chunk
    comes first: its layers are asked for once it is built, as urgent as a split at its distance,
    and they are shown, hidden, kept and released with it. Layers of the finest level take a
    free ring slot when there is one; a kept chunk keeps its baked layers and gives its ring
    layers back. setMaterials and setOverlays switch materials and layers while it runs.
    Layers give way to chunks: baked layers are trimmed (MeshBuilder) and ask
    for their own triangles; they are only built while the budget is under OVERLAY_SHARE, and
    when splits or holes wait for room, after the kept parts the layers of the farthest chunks
    are let go.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local ChunkAddress = require(Shared:WaitForChild("ChunkAddress"))
local CubeSphere = require(Shared:WaitForChild("CubeSphere"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local PlanetDefinition = require(Shared:WaitForChild("PlanetDefinition"))
local PlanetContact = require(Shared:WaitForChild("PlanetContact"))
local PlanetField = require(Shared:WaitForChild("PlanetField"))
local ChunkScheduler = require(script.Parent:WaitForChild("ChunkScheduler"))
local MeshBudget = require(script.Parent:WaitForChild("MeshBudget"))
local PlanetRuntime = require(script.Parent:WaitForChild("PlanetRuntime"))
local SealedRing = require(script.Parent:WaitForChild("SealedRing"))
local SeaRenderer = require(script.Parent:WaitForChild("SeaRenderer"))

type Address = ChunkAddress.Address
type ColorMode = MeshBuilder.ColorMode
type Definition = PlanetDefinition.Definition
type Request = ChunkScheduler.Request
type Scheduler = ChunkScheduler.ChunkScheduler
type FrameReport = PlanetRuntime.FrameReport
type FrameWatch = PlanetRuntime.FrameWatch
type MemorySnapshot = PlanetRuntime.MemorySnapshot

export type FocusFn = () -> Vector3

export type Options = {
  materials: boolean?, -- MaterialVariants on the chunks (Phase 4c.2; default on)
  overlays: boolean?, -- second layers on the finest chunks (Phase 4c.3; default on)
}

-- A second layer of a chunk (Phase 4c.3).
type Overlay = {
  index: number, -- the layer in the chunk's data (1 or 2)
  triangles: number, -- of the trimmed baked layer: what it holds in the budget
  part: MeshPart?,
  request: Request?,
  failed: boolean, -- not built; asked for again only when its chunk is built again
}

type Node = {
  key: string,
  address: Address,
  level: number,
  cells: number, -- cells per side: CELLS, or fewer for far chunks of the coarsest level
  size: number, -- studs along the surface, edge of the chunk
  detailSize: number, -- edge of a CELLS-cell chunk with the same cell size (decides splitting)
  cx: number, -- centre of the chunk on the base sphere, relative to the planet centre
  cy: number,
  cz: number,
  parent: Node?,
  children: { Node }?,
  part: MeshPart?,
  request: Request?,
  shown: boolean,
  triangles: number,
  tooLarge: boolean,
  failed: string?,
  split: boolean, -- split at the last update (for the merge distance)
  visible: boolean, -- in front of the horizon at the last update
  touched: number, -- last update that visited it
  distance: number, -- studs from the focus to the chunk (0 when inside its bounding sphere)
  urgency: number, -- the same from where the focus will be in LOOKAHEAD seconds (build order)
  maxHeight: number?, -- highest ground of the chunk (its own data, or its parent's plus a margin)
  materialSurface: number, -- the chunk's material (Materials), for setMaterials
  materialSlot: number,
  overlayCount: number, -- second layers in its data (0: none, or not one of the finest levels)
  overlayTriangles: { number }, -- triangles of each trimmed layer
  overlays: { Overlay }?, -- its layers while it has a part and layers are on (Phase 4c.3)
  keptTriangles: number, -- triangles it holds while kept (its part and its baked layers)
  contactData: any?,
  contactPreparing: boolean?,
}

-- baked / ring: chunks of this level built since the start, baked or written into the sealed ring
export type LevelStats = { level: number, cells: number, shown: number, targets: number, baked: number, ring: number }

-- Coarsest chunks near each other, culled together against the horizon.
type RootGroup = {
  roots: { Node },
  cx: number, -- centre on the base sphere, relative to the planet centre
  cy: number,
  cz: number,
  bound: number, -- radius that holds every chunk of the group, relief included
  far: boolean, -- behind the horizon at the last update
  skipped: boolean, -- not walked at this update
}

export type Stats = {
  minLevel: number,
  maxLevel: number,
  splitFactor: number,
  shown: number,
  targets: number,
  loading: number, -- requested, not built yet
  waiting: number, -- built, waiting for the rest of its group to be swapped in
  heldBack: number, -- splits waiting for room in the mesh budget
  maxHeldBack: number,
  cut: number, -- wanted chunks left out by the MAX_ALIVE cap
  cutDistance: number, -- studs: farther chunks are left out (math.huge when nothing is)
  maxCut: number,
  minGround: number, -- lowest and highest ground of the planet (sampled, with a margin)
  maxGround: number,
  holes: number, -- wanted chunks whose area has nothing on screen
  triangles: number, -- on screen
  maxShown: number,
  maxTriangles: number,
  levels: { LevelStats },
  swaps: number, -- parts put on screen since the start
  swapsPerSecond: number,
  built: number,
  baked: number, -- of built: new baked meshes (what makes Roblox hang when there are thousands)
  bakedPerMinute: number, -- since the start
  ringWrites: number, -- of built: written into the sealed ring
  ringReady: boolean,
  ringSlots: number,
  ringInUse: number,
  ringMaxInUse: number,
  ringFailure: string?, -- why the ring is missing or smaller than SealedRing.MAX_SLOTS
  kept: number, -- hidden parts kept for reuse right now
  keptTriangles: number,
  maxKept: number,
  reuses: number, -- bakes saved by reusing a kept part
  letGo: number, -- kept parts released (oldest first) for room
  failed: number,
  cancelled: number,
  focusAltitude: number, -- studs from the focus to the ground under it
  horizon: number, -- studs: farther chunks are not drawn
  nodes: number, -- quadtree nodes kept in memory
  updateMs: number, -- time of the last quadtree update
  maxUpdateMs: number,
  seconds: number,
  loaded: boolean, -- nothing missing and nothing loading at least once
  loadSeconds: number?, -- seconds until the first time everything wanted was on screen
  frames: FrameReport,
  -- materials and second layers (Phase 4c.3)
  materialsOn: boolean,
  overlaysOn: boolean,
  nearShown: number, -- chunks of the two finest levels on screen
  layeredShown: number, -- of those, chunks whose data has second layers
  overlaysShown: number, -- layer parts on screen (their triangles are in triangles)
  maxOverlaysShown: number,
  overlayTriangles: number,
  overlayLoading: number, -- layers asked for, not built yet
  overlayBaked: number, -- layer parts baked since the start (counted in baked too)
  overlayRing: number, -- layer parts written into the sealed ring (counted in ringWrites too)
  overlayFailed: number,
  overlaysLetGo: number, -- layers let go to make room for chunks
}

export type CheckReport = {
  shown: number,
  holes: number, -- areas in front of the horizon with nothing on screen
  -- the first holes found: chunk, its role (wanted, or split with every child behind the horizon)
  -- and its state, for the panel
  holeNotes: { string },
  overlaps: number, -- chunks drawn on top of another drawn chunk
  gapOneLevel: number, -- largest step against a neighbour one level coarser (studs)
  gapTwoLevels: number, -- the same against a neighbour two levels coarser
  skirtsShort: number, -- chunks whose skirt is shallower than their two-level step
  minSkirt: number,
  maxSkirt: number,
  seconds: number,
}

export type Summary = {
  definition: Definition,
  final: Stats,
  startMemory: MemorySnapshot,
  endMemory: MemorySnapshot,
  frames: FrameReport,
}

type Fields = {
  definition: Definition,
  definitions: { [number]: Definition }, -- by cells per side
  scheduler: Scheduler,
  mode: ColorMode,
  folder: Folder,
  getFocus: FocusFn,
  minLevel: number,
  maxLevel: number,
  faceEdge: number,
  splitFactor: number,
  roots: { Node },
  groups: { RootGroup },
  nodes: { [string]: Node },
  nodeCount: number,
  withRequest: { [Node]: boolean }, -- nodes with a request in the scheduler
  withPart: { [Node]: boolean }, -- nodes with a built part (shown or not)
  contactPinned: { Node },
  contactPending: number,
  targets: { [Node]: boolean },
  inner: { [Node]: boolean },
  wanted: { [Node]: boolean },
  splitCandidates: { Node },
  heldBack: number,
  maxHeldBack: number,
  cut: number,
  cutDistance: number,
  maxCut: number,
  minGround: number,
  maxGround: number,
  cameraTerm: number, -- part of the horizon distance that depends on the focus
  occluder2: number, -- squared radius of the occluding sphere
  running: boolean,
  updateId: number,
  swaps: number,
  swapTimes: { number },
  built: number,
  baked: number,
  ringWrites: number,
  builtByKey: { [number]: { baked: number, ring: number } }, -- level * 1000 + cells
  kept: { [Node]: number }, -- hidden parts kept for reuse, with the time they were kept
  keptCount: number,
  keptTriangles: number,
  maxKept: number,
  reuses: number, -- kept parts that were wanted again (a bake saved each time)
  letGo: number, -- kept parts released to make room or to stay within KEEP_SHARE
  failed: number,
  cancelled: number,
  holes: number,
  maxShown: number,
  maxTriangles: number,
  focusAltitude: number,
  horizon: number,
  updateMs: number,
  maxUpdateMs: number,
  -- focus movement, for the build order
  lastFocus: Vector3?,
  lastFocusAt: number,
  velocity: Vector3,
  predicted: Vector3, -- relative to the planet centre
  startedAt: number,
  loadSeconds: number?,
  watch: FrameWatch,
  startMemory: MemorySnapshot,
  orbitalOpacity: number,
  orbitalDormant: boolean,
  orbitalEpoch: number,
  materialsOn: boolean,
  overlaysOn: boolean,
  overlayBaked: number,
  overlayRing: number,
  overlayFailed: number,
  maxOverlaysShown: number,
  overlaysLetGo: number,
}

local TerrainLOD = {}
TerrainLOD.__index = TerrainLOD

export type TerrainLOD = typeof(setmetatable({} :: Fields, TerrainLOD))

TerrainLOD.CELLS = 32
TerrainLOD.COARSE_CELLS = 4 -- fewest cells per side, for the farthest chunks of the coarsest level
TerrainLOD.TARGET_CELL = 2 -- studs, finest cells near the camera (Miguel, 16 nov)
TerrainLOD.SKIRT_FACTOR = 1 -- skirt depth in cells of the chunk's own level
TerrainLOD.MERGE_RATIO = 1.25 -- join at 1.25 times the split distance
TerrainLOD.SPLIT_FACTORS = table.freeze({ 1.5, 2, 3 }) -- short, medium, long change distance
TerrainLOD.DEFAULT_SPLIT_FACTOR = 2
TerrainLOD.UPDATE_INTERVAL = 0.15
TerrainLOD.SETTLE_SECONDS = 2
TerrainLOD.SPLIT_RESERVE = 0.15 -- share of the mesh budget splits leave free (holes and joins)
TerrainLOD.SPLIT_QUEUE = 64 -- chunks of splits asked for at once, nearest first
TerrainLOD.MAX_ALIVE = 600 -- wanted chunks at most; the farthest beyond are not drawn
TerrainLOD.USE_SEALED_RING = true -- finest chunks into the sealed ring when there is a free slot
TerrainLOD.KEEP_HIDDEN = true -- parts no longer wanted are kept hidden for reuse
TerrainLOD.KEEP_SHARE = 0.25 -- most of the baked budget kept parts may take
TerrainLOD.OVERLAY_LEVELS = 2 -- finest levels whose chunks get second layers
TerrainLOD.OVERLAY_SHARE = 0.7 -- layers are only built while the budget is under this share
local GROUND_SAMPLES = 2048 -- directions sampled for the planet's lowest and highest ground
local GROUND_MARGIN = 0.1 -- of the relief range, added to the sampled extremes
local CHILD_MARGIN = 0.05 -- of the relief range, added to a parent's highest point for a child
local EXTENT_FACTOR = 1.15 -- estimated largest box side relative to the chunk size
local EXTENT_RELIEF = 0.35 -- share of the relief range a chunk's box may add
local BOUND_FACTOR = 0.75 -- radius of a chunk's bounding sphere relative to its size
local HOLE_PRIORITY = -1e9
local JOIN_PRIORITY = 1e8
local LOOKAHEAD = 1 -- seconds ahead of the focus for the build order
local MAX_PREDICTED_SPEED = 3000 -- studs/s; faster jumps (teleports) are not followed
local RATE_WINDOW = 3
local MAX_LEVEL_LIMIT = 14
local CHECK_SLICE = 0.004 -- seconds of check work per frame
local ROOT_GROUP_SIDE = 8 -- coarsest chunks per side of a culling group
local SLOW_UPDATE = 0.05 -- seconds: an update longer than this is reported in the output
local PRUNE_EVERY = 8 -- updates between two prunes of unused nodes

-- Coarsest and finest level for a planet (CELLS cells per chunk).
function TerrainLOD.levelsFor(radius: number, reliefHeight: number): (number, number)
  local faceEdge = math.pi / 2 * radius
  local cells = TerrainLOD.CELLS
  local minLevel = 0
  while minLevel < MAX_LEVEL_LIMIT do
    local size = faceEdge / 2 ^ minLevel
    local skirt = size / cells * TerrainLOD.SKIRT_FACTOR
    if size * EXTENT_FACTOR + 2 * skirt + reliefHeight * EXTENT_RELIEF <= MeshBuilder.MAX_EXTENT then
      break
    end
    minLevel += 1
  end
  local finest = math.round(math.log(faceEdge / (cells * TerrainLOD.TARGET_CELL), 2))
  return minLevel, math.clamp(finest, minLevel, MAX_LEVEL_LIMIT)
end

local function nodeKey(address: Address, cells: number): string
  return if cells == TerrainLOD.CELLS then address.key else address.key .. "#" .. cells
end

local function newNode(self: TerrainLOD, address: Address, parent: Node?, cells: number): Node
  local full = TerrainLOD.CELLS
  local half = ChunkAddress.chunksPerSide(address.level) * full / 2
  local face = CubeSphere.FACES[address.face]
  local x, y, z = CubeSphere.latticePoint(face, address.x * full + full / 2, address.y * full + full / 2, half)
  local dx, dy, dz = CubeSphere.direction(x, y, z, CubeSphere.warpTable(half))
  local radius = self.definition.radius
  local size = self.faceEdge / 2 ^ address.level
  local node: Node = {
    key = nodeKey(address, cells),
    address = address,
    level = address.level,
    cells = cells,
    size = size,
    detailSize = size * full / cells,
    cx = dx * radius,
    cy = dy * radius,
    cz = dz * radius,
    parent = parent,
    children = nil,
    part = nil,
    request = nil,
    shown = false,
    triangles = 0,
    tooLarge = false,
    failed = nil,
    split = false,
    visible = false,
    touched = 0,
    distance = math.huge,
    urgency = math.huge,
    maxHeight = if parent and parent.maxHeight
      then (parent.maxHeight :: number) + self.definition.reliefHeight * CHILD_MARGIN
      else nil,
    materialSurface = 0,
    materialSlot = 1,
    overlayCount = 0,
    overlayTriangles = {},
    overlays = nil,
    keptTriangles = 0,
    contactData = nil,
    contactPreparing = false,
  }
  self.nodes[node.key] = node
  self.nodeCount += 1
  return node
end

local function childrenOf(self: TerrainLOD, node: Node): { Node }
  local children = node.children
  if children then
    return children
  end
  local address = node.address
  local list: { Node } = table.create(4)
  if node.cells < TerrainLOD.CELLS then
    -- one child: the same chunk with twice the cells
    local cells = node.cells * 2
    table.insert(list, self.nodes[nodeKey(address, cells)] or newNode(self, address, node, cells))
  else
    for j = 0, 1 do
      for i = 0, 1 do
        local childAddress = ChunkAddress.new(address.face, address.level + 1, address.x * 2 + i, address.y * 2 + j)
        local cells = TerrainLOD.CELLS
        table.insert(list, self.nodes[nodeKey(childAddress, cells)] or newNode(self, childAddress, node, cells))
      end
    end
  end
  node.children = list
  return list
end

function TerrainLOD.new(
  definition: Definition,
  scheduler: Scheduler,
  parent: Instance,
  mode: ColorMode,
  getFocus: FocusFn,
  splitFactor: number?,
  options: Options?
): TerrainLOD
  assert(definition.cellsPerChunk == TerrainLOD.CELLS, "TerrainLOD: the definition must use TerrainLOD.CELLS cells")
  local minLevel, maxLevel = TerrainLOD.levelsFor(definition.radius, definition.reliefHeight)
  local folder = Instance.new("Folder")
  folder.Name = string.format("Quadtree %d (R %d)", definition.seed, definition.radius)
  folder.Parent = parent
  local definitions: { [number]: Definition } = {}
  local cells = TerrainLOD.COARSE_CELLS
  while cells <= TerrainLOD.CELLS do
    definitions[cells] = PlanetDefinition.withCells(definition, cells)
    cells *= 2
  end
  local fields: Fields = {
    definition = definition,
    definitions = definitions,
    scheduler = scheduler,
    mode = mode,
    folder = folder,
    getFocus = getFocus,
    minLevel = minLevel,
    maxLevel = maxLevel,
    faceEdge = math.pi / 2 * definition.radius,
    splitFactor = splitFactor or TerrainLOD.DEFAULT_SPLIT_FACTOR,
    roots = {},
    groups = {},
    nodes = {},
    nodeCount = 0,
    withRequest = {},
    withPart = {},
    contactPinned = {},
    contactPending = 0,
    targets = {},
    inner = {},
    wanted = {},
    splitCandidates = {},
    heldBack = 0,
    maxHeldBack = 0,
    cut = 0,
    cutDistance = math.huge,
    maxCut = 0,
    minGround = -definition.reliefHeight,
    maxGround = definition.reliefHeight,
    cameraTerm = math.huge,
    occluder2 = 0,
    running = true,
    updateId = 0,
    swaps = 0,
    swapTimes = {},
    built = 0,
    baked = 0,
    ringWrites = 0,
    builtByKey = {},
    kept = {},
    keptCount = 0,
    keptTriangles = 0,
    maxKept = 0,
    reuses = 0,
    letGo = 0,
    failed = 0,
    cancelled = 0,
    holes = 0,
    maxShown = 0,
    maxTriangles = 0,
    focusAltitude = 0,
    horizon = 0,
    updateMs = 0,
    maxUpdateMs = 0,
    lastFocus = nil,
    lastFocusAt = 0,
    velocity = Vector3.zero,
    predicted = Vector3.zero,
    startedAt = os.clock(),
    loadSeconds = nil,
    watch = PlanetRuntime.watchFrames("load"),
    startMemory = PlanetRuntime.memorySnapshot(),
    orbitalOpacity = 0,
    orbitalDormant = false,
    orbitalEpoch = 0,
    materialsOn = not (options and options.materials == false),
    overlaysOn = not (options and options.overlays == false),
    overlayBaked = 0,
    overlayRing = 0,
    overlayFailed = 0,
    maxOverlaysShown = 0,
    overlaysLetGo = 0,
  }
  local self = setmetatable(fields, TerrainLOD)

  -- lowest and highest ground of the planet: heights in evenly spread directions, plus a margin
  do
    local low, high = math.huge, -math.huge
    local golden = math.pi * (3 - math.sqrt(5))
    for i = 0, GROUND_SAMPLES - 1 do
      local y = 1 - (i + 0.5) / GROUND_SAMPLES * 2
      local ring = math.sqrt(1 - y * y)
      local angle = golden * i
      local h = PlanetField.heightAt(definition, math.cos(angle) * ring, y, math.sin(angle) * ring)
      low = math.min(low, h)
      high = math.max(high, h)
    end
    local margin = definition.reliefHeight * GROUND_MARGIN
    self.minGround = math.max(-definition.reliefHeight, low - margin)
    self.maxGround = math.min(definition.reliefHeight, high + margin)
  end

  local groupSide = math.min(ROOT_GROUP_SIDE, ChunkAddress.chunksPerSide(minLevel))
  local groupsByKey: { [number]: RootGroup } = {}
  for _, address in ChunkAddress.all(minLevel) do
    local root = newNode(self, address, nil, TerrainLOD.COARSE_CELLS)
    table.insert(self.roots, root)
    local key = (address.face * 4096 + address.x // groupSide) * 4096 + address.y // groupSide
    local group = groupsByKey[key]
    if group == nil then
      local created: RootGroup = { roots = {}, cx = 0, cy = 0, cz = 0, bound = 0, far = false, skipped = false }
      groupsByKey[key] = created
      table.insert(self.groups, created)
      group = created
    end
    table.insert((group :: RootGroup).roots, root)
  end
  -- centre: mean direction of its chunks on the base sphere; bound: farthest chunk plus relief
  for _, group in self.groups do
    local sx, sy, sz = 0, 0, 0
    for _, root in group.roots do
      sx += root.cx
      sy += root.cy
      sz += root.cz
    end
    local length = math.sqrt(sx * sx + sy * sy + sz * sz)
    group.cx = sx / length * definition.radius
    group.cy = sy / length * definition.radius
    group.cz = sz / length * definition.radius
    local bound = 0
    for _, root in group.roots do
      local dx, dy, dz = root.cx - group.cx, root.cy - group.cy, root.cz - group.cz
      bound = math.max(bound, math.sqrt(dx * dx + dy * dy + dz * dz) + root.size * BOUND_FACTOR)
    end
    group.bound = bound + self.maxGround
  end
  task.spawn(function()
    while self.running do
      local started = os.clock()
      debug.profilebegin("TerrainLOD.update")
      local ok, problem = pcall(self.update, self)
      debug.profileend()
      local ms = (os.clock() - started) * 1000
      self.updateMs = ms
      self.maxUpdateMs = math.max(self.maxUpdateMs, ms)
      if not ok then
        warn("[Planets][TerrainLOD] update failed: " .. tostring(problem))
      end
      task.wait(TerrainLOD.UPDATE_INTERVAL)
    end
  end)
  return self
end

function TerrainLOD.setSplitFactor(self: TerrainLOD, factor: number)
  self.splitFactor = factor
end

-- ── Selection: which chunks should be on screen ──

local function nearestDistance(node: Node, fx: number, fy: number, fz: number): number
  local dx, dy, dz = fx - node.cx, fy - node.cy, fz - node.cz
  return math.max(0, math.sqrt(dx * dx + dy * dy + dz * dz) - node.size * BOUND_FACTOR)
end

-- Farthest distance at which the chunk can still show over the horizon: the focus sees the
-- occluding sphere (lowest ground) up to its tangent, and the chunk's highest point rises over it.
local function horizonOf(self: TerrainLOD, node: Node): number
  local top = self.definition.radius + (node.maxHeight or self.maxGround)
  local rise = top * top - self.occluder2
  return self.cameraTerm + (if rise > 0 then math.sqrt(rise) else 0)
end

-- Finer nodes still kept under a wanted chunk (their parts may be on screen until the join) are
-- measured too, so the join knows which of them are in front of the horizon.
local function touchBelow(self: TerrainLOD, node: Node, fx: number, fy: number, fz: number, horizon: number)
  local children = node.children
  if children == nil then
    return
  end
  for _, child in children do
    local distance = nearestDistance(child, fx, fy, fz)
    child.distance = distance
    child.touched = self.updateId
    child.visible = distance <= horizonOf(self, child)
    child.split = false
    touchBelow(self, child, fx, fy, fz, horizon)
  end
end

local function select(self: TerrainLOD, node: Node, fx: number, fy: number, fz: number, horizon: number)
  local distance = nearestDistance(node, fx, fy, fz)
  node.distance = distance
  node.touched = self.updateId
  if distance > horizonOf(self, node) then
    node.visible = false
    node.split = false
    return
  end
  node.visible = true
  local predicted = self.predicted
  node.urgency = nearestDistance(node, predicted.X, predicted.Y, predicted.Z)
  local wantSplit = false
  if node.level < self.maxLevel or node.cells < TerrainLOD.CELLS then
    if node.tooLarge then
      wantSplit = true
    else
      local factor = if node.split then self.splitFactor * TerrainLOD.MERGE_RATIO else self.splitFactor
      wantSplit = distance < factor * node.detailSize
    end
  end
  node.split = wantSplit
  if wantSplit then
    self.inner[node] = true
    for _, child in childrenOf(self, node) do
      select(self, child, fx, fy, fz, horizon)
    end
  else
    self.targets[node] = true
    touchBelow(self, node, fx, fy, fz, horizon)
  end
end

local function isActive(self: TerrainLOD, node: Node): boolean
  return node.touched == self.updateId and node.visible
end

-- ── Swapping: what is on screen ──

local function show(self: TerrainLOD, node: Node)
  local part = node.part
  if node.shown or part == nil then
    return
  end
  local started = os.clock()
  part.LocalTransparencyModifier = self.orbitalOpacity
  local overlays = node.overlays
  if overlays then
    for _, overlay in overlays do
      local layerPart = overlay.part
      if layerPart then
        layerPart.LocalTransparencyModifier = self.orbitalOpacity
      end
    end
  end
  PlanetRuntime.noteCall("show " .. node.key, os.clock() - started)
  node.shown = true
  self.swaps += 1
  table.insert(self.swapTimes, os.clock())
end

local function hide(node: Node)
  if not node.shown then
    return
  end
  node.shown = false
  local part = node.part
  if part then
    local started = os.clock()
    part.LocalTransparencyModifier = 1
    PlanetRuntime.noteCall("hide " .. node.key, os.clock() - started)
  end
  local overlays = node.overlays
  if overlays then
    for _, overlay in overlays do
      local layerPart = overlay.part
      if layerPart then
        layerPart.LocalTransparencyModifier = 1
      end
    end
  end
end

local function hideSubtree(node: Node)
  hide(node)
  local children = node.children
  if children then
    for _, child in children do
      hideSubtree(child)
    end
  end
end

local function hasShownDescendant(node: Node): boolean
  local children = node.children
  if children == nil then
    return false
  end
  for _, child in children do
    if child.shown or hasShownDescendant(child) then
      return true
    end
  end
  return false
end

-- ── Requests and releases ──

local function unkeep(self: TerrainLOD, node: Node)
  if self.kept[node] then
    self.kept[node] = nil
    self.keptCount -= 1
    self.keptTriangles -= node.keptTriangles
    node.keptTriangles = 0
  end
end

-- Lets go of a chunk's second layers (Phase 4c.3): requests cancelled, parts released. onlyRing:
-- only the layers in the sealed ring go (a kept chunk keeps its baked layers, never ring slots).
local function dropOverlays(self: TerrainLOD, node: Node, onlyRing: boolean?)
  local overlays = node.overlays
  if overlays == nil then
    return
  end
  local kept = self.kept[node] ~= nil
  for _, overlay in overlays do
    local part = overlay.part
    local inRing = part ~= nil and SealedRing.owns(part)
    if not onlyRing then
      local request = overlay.request
      if request then
        self.scheduler:cancel(request)
        overlay.request = nil
      end
    end
    if part and (inRing or not onlyRing) then
      overlay.part = nil
      part.LocalTransparencyModifier = 1
      if kept and not inRing then
        node.keptTriangles -= overlay.triangles
        self.keptTriangles -= overlay.triangles
      end
      PlanetRuntime.releasePart(part, overlay.triangles)
    end
  end
  if not onlyRing then
    node.overlays = nil
  end
end

local function releasePart(self: TerrainLOD, node: Node)
  local part = node.part
  unkeep(self, node)
  dropOverlays(self, node)
  self.withPart[node] = nil
  node.contactData = nil
  if part then
    node.part = nil
    node.shown = false
    part.LocalTransparencyModifier = 1
    PlanetRuntime.releasePart(part, node.triangles)
  end
end

local function cancelRequest(self: TerrainLOD, node: Node)
  local request = node.request
  self.withRequest[node] = nil
  if request then
    self.scheduler:cancel(request)
    node.request = nil
    self.cancelled += 1
  end
end

-- ── Second layers (Phase 4c.3) ──

-- Chunks of the OVERLAY_LEVELS finest levels get second layers.
local function overlayLevel(self: TerrainLOD, node: Node): boolean
  return node.cells == TerrainLOD.CELLS and node.level > self.maxLevel - TerrainLOD.OVERLAY_LEVELS
end

-- Layer entries for a built chunk whose data has layers; syncOverlays asks for their parts.
local function prepareOverlays(self: TerrainLOD, node: Node)
  if node.overlays ~= nil or node.part == nil or node.overlayCount == 0 then
    return
  end
  if not (self.overlaysOn and self.materialsOn) then
    return
  end
  local list: { Overlay } = table.create(node.overlayCount)
  for index = 1, node.overlayCount do
    list[index] = {
      index = index,
      triangles = node.overlayTriangles[index] or node.triangles,
      part = nil,
      request = nil,
      failed = false,
    }
  end
  node.overlays = list
end

local function onOverlayBuilt(
  self: TerrainLOD,
  node: Node,
  overlays: { Overlay },
  overlay: Overlay,
  part: MeshPart?,
  _reason: string?
)
  overlay.request = nil
  if part == nil then
    if self.orbitalDormant or not self.running then return end
    overlay.failed = true
    self.overlayFailed += 1
    return
  end
  -- its chunk let go of its layers (released, kept, or layers switched off) while it was built
  if not self.running or self.orbitalDormant or node.overlays ~= overlays or node.part == nil or self.kept[node] ~= nil then
    part.LocalTransparencyModifier = 1
    PlanetRuntime.releasePart(part, overlay.triangles)
    return
  end
  part.LocalTransparencyModifier = if node.shown then self.orbitalOpacity else 1
  if SealedRing.owns(part) then
    self.overlayRing += 1
    self.ringWrites += 1
  else
    self.overlayBaked += 1
    self.baked += 1
    local started = os.clock()
    part.Parent = self.folder
    PlanetRuntime.noteCall("parent layer " .. node.key, os.clock() - started)
  end
  overlay.part = part
end

local function requestOverlay(self: TerrainLOD, node: Node, overlays: { Overlay }, overlay: Overlay, priority: number)
  local cells = node.cells
  local skirt = node.size / cells * TerrainLOD.SKIRT_FACTOR
  local preferRing = TerrainLOD.USE_SEALED_RING and node.level == self.maxLevel
  overlay.request = self.scheduler:request(
    self.definitions[cells],
    node.address,
    self.mode,
    priority,
    function(part: MeshPart?, reason: string?)
      onOverlayBuilt(self, node, overlays, overlay, part, reason)
    end,
    skirt,
    TerrainLOD.OVERLAY_SHARE,
    preferRing,
    { overlay = overlay.index, triangles = overlay.triangles }
  )
end

-- A chunk on screen or wanted asks for its missing layers, as urgent as a split at its distance
-- (the chunk itself never waits for them); one that is not cancels them (built layers stay).
local function syncOverlays(self: TerrainLOD, node: Node, active: boolean)
  local overlays = node.overlays
  if overlays == nil then
    return
  end
  for _, overlay in overlays do
    local request = overlay.request
    if active then
      if overlay.part == nil and not overlay.failed then
        if request then
          request.priority = node.urgency
        else
          requestOverlay(self, node, overlays, overlay, node.urgency)
        end
      end
    elseif request then
      self.scheduler:cancel(request)
      overlay.request = nil
    end
  end
end

local function onBuilt(self: TerrainLOD, node: Node, part: MeshPart?, reason: string?)
  node.request = nil
  self.withRequest[node] = nil
  if part == nil then
    if self.orbitalDormant or not self.running then return end
    if reason == "too large" then
      node.tooLarge = true
    else
      node.failed = reason or "unknown"
      self.failed += 1
    end
    return
  end
  if not self.running or self.orbitalDormant then
    PlanetRuntime.releasePart(part, node.triangles)
    return
  end
  self.built += 1
  local ring = SealedRing.owns(part)
  local key = node.level * 1000 + node.cells
  local counts = self.builtByKey[key]
  if counts == nil then
    counts = { baked = 0, ring = 0 }
    self.builtByKey[key] = counts
  end
  if ring then
    self.ringWrites += 1;
    (counts :: { baked: number, ring: number }).ring += 1
  else
    self.baked += 1;
    (counts :: { baked: number, ring: number }).baked += 1
  end
  -- hidden now; shown at the next update together with the rest of its group
  part.LocalTransparencyModifier = 1
  if not ring then
    -- a ring part stays in the ring's folder
    local started = os.clock()
    part.Parent = self.folder
    PlanetRuntime.noteCall("parent " .. node.key, os.clock() - started)
  end
  node.part = part
  self.withPart[node] = true
  -- its real highest point, for the horizon (the data was just computed: it is in the cache)
  local data = PlanetRuntime.cache:getOrGenerate(self.definitions[node.cells], node.address)
  node.maxHeight = data.maxHeight
  -- its material (for setMaterials) and how many second layers it can have (Phase 4c.3)
  node.materialSurface, node.materialSlot = data.materialSurface, data.materialSlot
  node.overlayCount = if overlayLevel(self, node) then #data.overlays else 0
  local overlayTriangles: { number } = table.create(node.overlayCount)
  for index = 1, node.overlayCount do
    overlayTriangles[index] = MeshBuilder.overlayTriangleCount(data, index, true)
  end
  node.overlayTriangles = overlayTriangles
  if not self.materialsOn then
    MeshBuilder.applyMaterial(self.definitions[node.cells], part, data.materialSurface, data.materialSlot, false)
  end
end

local function requestNode(self: TerrainLOD, node: Node, priority: number, share: number)
  local cells = node.cells
  local skirt = node.size / cells * TerrainLOD.SKIRT_FACTOR
  node.triangles = MeshBuilder.triangleCount(cells, true)
  local preferRing = TerrainLOD.USE_SEALED_RING and node.level == self.maxLevel and cells == TerrainLOD.CELLS
  node.request = self.scheduler:request(self.definitions[cells], node.address, self.mode, priority, function(part: MeshPart?, reason: string?)
    onBuilt(self, node, part, reason)
  end, skirt, share, preferRing)
  self.withRequest[node] = true
end

-- Marks a node as needed for the next step: requests it when it is not built yet. share: the part
-- of the mesh budget it may fill up to (splits leave SPLIT_RESERVE free).
local function want(self: TerrainLOD, node: Node, priority: number, share: number?)
  self.wanted[node] = true
  if node.part or node.failed or node.tooLarge then
    return
  end
  local request = node.request
  if request then
    request.priority = priority
    request.budgetShare = share or 1
  else
    requestNode(self, node, priority, share or 1)
  end
end

local function activeChildren(self: TerrainLOD, node: Node): { Node }
  local list: { Node } = {}
  for _, child in childrenOf(self, node) do
    if isActive(self, child) then
      table.insert(list, child)
    end
  end
  return list
end

-- Moves what is on screen under this node one step towards what is wanted. belowTarget is true
-- when an ancestor is wanted as a whole (its finer parts have to join back into it).
local function process(self: TerrainLOD, node: Node, belowTarget: boolean)
  if not isActive(self, node) then
    hideSubtree(node) -- behind the horizon
    return
  end

  if node.shown then
    if self.inner[node] then
      -- split one step: its children replace it once they are all built (asked for in
      -- grantSplits, nearest first)
      local kids = activeChildren(self, node)
      local allBuilt = #kids > 0
      for _, kid in kids do
        if kid.part == nil or not SeaRenderer.ready(kid.part) then
          allBuilt = false
        end
      end
      if allBuilt then
        for _, kid in kids do
          show(self, kid)
        end
        hide(node)
      elseif #kids > 0 then
        table.insert(self.splitCandidates, node)
      end
    end
    -- a wanted chunk simply stays; one below a wanted chunk waits for the join above it
    return
  end

  local children = node.children
  if children and hasShownDescendant(node) then
    if self.targets[node] or belowTarget then
      -- join one step: once its children are all on screen, this node replaces them
      for _, kid in children do
        if not isActive(self, kid) then
          hideSubtree(kid) -- behind the horizon
        end
      end
      local kids = activeChildren(self, node)
      local allShown = #kids > 0
      for _, kid in kids do
        if not kid.shown then
          allShown = false
          break
        end
      end
      if allShown and not node.tooLarge then
        want(self, node, JOIN_PRIORITY + node.distance)
        if node.part and SeaRenderer.ready(node.part, true) then
          show(self, node)
          for _, kid in children do
            hideSubtree(kid)
          end
        end
        return
      end
      for _, kid in children do
        process(self, kid, true)
      end
      return
    end
    for _, kid in children do
      process(self, kid, false)
    end
    return
  end

  -- nothing on screen for this area: this node first (coarse), the finer steps come after. A far
  -- chunk with fewer cells that should already have more is skipped: its denser copy covers the
  -- same area for the same building time.
  if node.tooLarge or (node.cells < TerrainLOD.CELLS and self.inner[node]) then
    for _, kid in activeChildren(self, node) do
      process(self, kid, belowTarget)
    end
    return
  end
  self.holes += 1
  want(self, node, HOLE_PRIORITY + node.level * 1e7 + node.urgency)
  if node.part then
    show(self, node)
  end
end

-- Asks for the children of the nearest splits, up to SPLIT_QUEUE chunks. They may only fill the
-- budget up to SPLIT_RESERVE before its end. Farther splits wait (what they already have built
-- is kept); a far request left over from an earlier update is cancelled by the cleanup.
local function grantSplits(self: TerrainLOD)
  local splits = self.splitCandidates
  table.sort(splits, function(a: Node, b: Node): boolean
    return a.urgency < b.urgency
  end)
  local share = 1 - TerrainLOD.SPLIT_RESERVE
  local asked = 0
  for _, node in splits do
    local kids = activeChildren(self, node)
    local missing = 0
    for _, kid in kids do
      if kid.part == nil and kid.failed == nil and not kid.tooLarge then
        missing += 1
      end
    end
    if asked + missing <= TerrainLOD.SPLIT_QUEUE then
      asked += missing
      for _, kid in kids do
        want(self, kid, node.urgency, share)
      end
    else
      for _, kid in kids do
        if kid.part then
          self.wanted[kid] = true
        end
      end
    end
  end
end

-- Splits still waiting while the budget is at their limit: held back, not just in the queue.
local function measureHeldBack(self: TerrainLOD)
  self.heldBack = 0
  local waiting = #self.splitCandidates
  if waiting == 0 then
    return
  end
  local budget = MeshBudget.stats()
  local limit = budget.maxBakedTriangles * (1 - TerrainLOD.SPLIT_RESERVE)
  if budget.bakedTriangles + MeshBuilder.triangleCount(TerrainLOD.CELLS, true) > limit then
    self.heldBack = waiting
    self.maxHeldBack = math.max(self.maxHeldBack, waiting)
  end
end

-- Drops nodes nobody needs any more. Returns true when the node itself holds nothing.
local function prune(self: TerrainLOD, node: Node): boolean
  local children = node.children
  if children then
    local empty = true
    for _, child in children do
      if not prune(self, child) then
        empty = false
      end
    end
    if empty and not self.inner[node] then
      for _, child in children do
        self.nodes[child.key] = nil
        self.nodeCount -= 1
      end
      node.children = nil
    end
  end
  return node.children == nil
    and node.part == nil
    and node.request == nil
    and not node.shown
    and not self.targets[node]
    and not self.inner[node]
    and not self.wanted[node]
end

-- Keeps hidden the built parts nobody wants now (reused without baking if wanted again), and lets
-- the oldest go when they pass KEEP_SHARE of the budget or when splits or holes wait for room.
local function keepOrRelease(self: TerrainLOD)
  local now = os.clock()
  for node in self.withPart do
    local part = node.part
    if self.wanted[node] or node.shown then
      if self.kept[node] then
        unkeep(self, node)
        self.reuses += 1
      end
      prepareOverlays(self, node)
      syncOverlays(self, node, true)
    elseif not TerrainLOD.KEEP_HIDDEN or (part and SealedRing.owns(part)) then
      releasePart(self, node)
    elseif not self.kept[node] then
      -- kept with its baked layers: the ones waiting are cancelled, ring layers go back
      syncOverlays(self, node, false)
      dropOverlays(self, node, true)
      local triangles = node.triangles
      local overlays = node.overlays
      if overlays then
        for _, overlay in overlays do
          if overlay.part then
            triangles += overlay.triangles
          end
        end
      end
      node.keptTriangles = triangles
      self.kept[node] = now
      self.keptCount += 1
      self.keptTriangles += triangles
    end
  end
  self.maxKept = math.max(self.maxKept, self.keptCount)

  local budget = MeshBudget.stats()
  local cap = budget.maxBakedTriangles * TerrainLOD.KEEP_SHARE
  local needRoom = self.heldBack > 0 or self.scheduler.waitingForBudget
  local roomLimit = budget.maxBakedTriangles * (1 - TerrainLOD.SPLIT_RESERVE)
  local chunk = MeshBuilder.triangleCount(TerrainLOD.CELLS, true)
  local baked = budget.bakedTriangles
  local function satisfied(): boolean
    return self.keptTriangles <= cap and (not needRoom or baked + chunk <= roomLimit)
  end
  if self.keptCount > 0 and not satisfied() then
    local oldest: { Node } = table.create(self.keptCount)
    for node in self.kept do
      table.insert(oldest, node)
    end
    local kept = self.kept
    table.sort(oldest, function(a: Node, b: Node): boolean
      return kept[a] < kept[b]
    end)
    for _, node in oldest do
      if satisfied() then
        break
      end
      -- the budget gets its room back when the release queue destroys the part (a few frames)
      baked -= node.keptTriangles
      self.letGo += 1
      releasePart(self, node)
    end
  end

  -- layers give way to chunks (Phase 4c.3): still no room, so the baked layers of the farthest
  -- chunks go (asked for again later, when the budget is under OVERLAY_SHARE)
  if not needRoom or baked + chunk <= roomLimit then
    return
  end
  local layered: { Node } = {}
  for node in self.withPart do
    if node.overlays ~= nil and self.kept[node] == nil then
      table.insert(layered, node)
    end
  end
  table.sort(layered, function(a: Node, b: Node): boolean
    return a.distance > b.distance
  end)
  for _, node in layered do
    if baked + chunk <= roomLimit then
      break
    end
    for _, overlay in node.overlays :: { Overlay } do
      local part = overlay.part
      if part and not SealedRing.owns(part) then
        overlay.part = nil
        part.LocalTransparencyModifier = 1
        PlanetRuntime.releasePart(part, overlay.triangles)
        baked -= overlay.triangles
        self.overlaysLetGo += 1
      end
    end
  end
end

-- Materials on or off while it runs (the panel's switch, Phase 4c.3): every built chunk changes at
-- once; with materials off there are no second layers.
function TerrainLOD.setMaterials(self: TerrainLOD, on: boolean)
  if self.materialsOn == on then
    return
  end
  self.materialsOn = on
  for node in self.withPart do
    local part = node.part
    if part then
      MeshBuilder.applyMaterial(self.definitions[node.cells], part, node.materialSurface, node.materialSlot, on)
    end
    if not on then
      dropOverlays(self, node)
    end
  end
end

-- The orbital image can replace the near meshes while the quadtree keeps its logical nodes.
function TerrainLOD.setOrbitalDormant(self: TerrainLOD, dormant: boolean)
  if not self.running or self.orbitalDormant == dormant then return end
  self.orbitalDormant = dormant
  self.orbitalEpoch += 1
  self.holes = if dormant then 0 else 1
  if not dormant then
    self.lastFocus = nil
    self.velocity = Vector3.zero
    return
  end
  for node in self.withRequest do cancelRequest(self, node) end
  local pending: { Node } = {}
  for node in self.withPart do table.insert(pending, node) end
  local epoch = self.orbitalEpoch
  task.spawn(function()
    local count = 0
    for _, node in pending do
      if not self.running or not self.orbitalDormant or self.orbitalEpoch ~= epoch then return end
      if self.withPart[node] then releasePart(self, node) end
      count += 1
      if count % 24 == 0 then task.wait() end
    end
    if self.running and self.orbitalDormant and self.orbitalEpoch == epoch then
      for _, node in self.contactPinned do node.contactData = nil end
      table.clear(self.contactPinned)
    end
  end)
end

-- The orbital image and the near quadtree fade together. Contact and LOD selection
-- continue during this first handoff, so approaching needs no terrain rebuild.
function TerrainLOD.setOrbitalOpacity(self: TerrainLOD, opacity: number)
  local value = math.clamp(opacity, 0, 1)
  if math.abs(self.orbitalOpacity - value) < 0.002 then return end
  self.orbitalOpacity = value
  for node in self.withPart do
    local visible = if node.shown then value else 1
    if node.part then node.part.LocalTransparencyModifier = visible end
    if node.overlays then
      for _, overlay in node.overlays do
        if overlay.part then overlay.part.LocalTransparencyModifier = visible end
      end
    end
  end
end

-- Wait for the near sea to return before lowering the orbital image opacity.
function TerrainLOD.orbitalSurfaceReady(self: TerrainLOD): boolean
  if not self.running or self.orbitalDormant or self.holes > 0 then return false end
  for _ in self.withRequest do return false end
  local shown = 0
  for node in self.withPart do
    if node.shown and node.part then
      shown += 1
      if not SeaRenderer.ready(node.part) then return false end
    end
  end
  return shown > 0
end

-- Second layers on or off while it runs: off lets every layer go at once; on gives the built
-- chunks their layers over the next updates.
function TerrainLOD.setOverlays(self: TerrainLOD, on: boolean)
  if self.overlaysOn == on then
    return
  end
  self.overlaysOn = on
  if not on then
    for node in self.withPart do
      dropOverlays(self, node)
    end
  end
end

function TerrainLOD.update(self: TerrainLOD)
  if not self.running or self.orbitalDormant then
    return
  end
  self.updateId += 1
  local definition = self.definition
  local focus = self.getFocus()
  local fx, fy, fz = focus.X - definition.centerX, focus.Y - definition.centerY, focus.Z - definition.centerZ
  local distanceToCentre = math.sqrt(fx * fx + fy * fy + fz * fz)

  -- where the focus will be in LOOKAHEAD seconds (smoothed speed; jumps are not followed)
  local now = os.clock()
  local lastFocus = self.lastFocus
  if lastFocus and now > self.lastFocusAt then
    local step = (focus - lastFocus) / (now - self.lastFocusAt)
    if step.Magnitude > MAX_PREDICTED_SPEED then
      self.velocity = Vector3.zero
    else
      self.velocity = self.velocity:Lerp(step, 0.5)
    end
  end
  self.lastFocus = focus
  self.lastFocusAt = now
  self.predicted = Vector3.new(fx, fy, fz) + self.velocity * LOOKAHEAD

  -- altitude over the ground under the focus
  if distanceToCentre > 0 then
    local ground = definition.radius
      + PlanetField.heightAt(definition, fx / distanceToCentre, fy / distanceToCentre, fz / distanceToCentre)
    self.focusAltitude = distanceToCentre - ground
  end

  -- horizon: the lowest ground of the planet is the occluding sphere; each chunk rises over it
  -- by its own highest point (horizonOf). This one is for the highest ground of the planet.
  local occluder = definition.radius + self.minGround
  self.occluder2 = occluder * occluder
  self.cameraTerm = if distanceToCentre > occluder
    then math.sqrt(distanceToCentre * distanceToCentre - occluder * occluder)
    else math.huge
  local top = definition.radius + self.maxGround
  local horizon = self.cameraTerm + math.sqrt(math.max(0, top * top - occluder * occluder))
  self.horizon = horizon

  table.clear(self.targets)
  table.clear(self.inner)
  table.clear(self.wanted)
  table.clear(self.splitCandidates)
  self.holes = 0
  local t0 = os.clock()
  for _, group in self.groups do
    local dx, dy, dz = fx - group.cx, fy - group.cy, fz - group.cz
    local far = math.sqrt(dx * dx + dy * dy + dz * dz) - group.bound > horizon
    -- behind the horizon now and at the last update: everything in it was already let go then
    group.skipped = far and group.far
    group.far = far
    if not group.skipped then
      for _, root in group.roots do
        select(self, root, fx, fy, fz, horizon)
      end
    end
  end
  -- cap: at most MAX_ALIVE wanted chunks; the farthest beyond are not drawn
  local wantedList: { Node } = {}
  for node in self.targets do
    table.insert(wantedList, node)
  end
  self.cut = 0
  self.cutDistance = math.huge
  if #wantedList > TerrainLOD.MAX_ALIVE then
    table.sort(wantedList, function(a: Node, b: Node): boolean
      return a.distance < b.distance
    end)
    self.cutDistance = wantedList[TerrainLOD.MAX_ALIVE].distance
    for index = TerrainLOD.MAX_ALIVE + 1, #wantedList do
      local node = wantedList[index]
      node.visible = false
      self.targets[node] = nil
    end
    self.cut = #wantedList - TerrainLOD.MAX_ALIVE
    self.maxCut = math.max(self.maxCut, self.cut)
  end

  local t1 = os.clock()
  for _, group in self.groups do
    if not group.skipped then
      for _, root in group.roots do
        process(self, root, false)
      end
    end
  end
  grantSplits(self)
  measureHeldBack(self)
  local t2 = os.clock()

  -- cancel what the next step no longer needs; built parts that are neither needed nor shown are
  -- kept hidden for reuse (or released, see keepOrRelease)
  for node in self.withRequest do
    if not self.wanted[node] then
      cancelRequest(self, node)
    end
  end
  keepOrRelease(self)
  local holes = self.holes
  local t3 = os.clock()
  if self.updateId % PRUNE_EVERY == 0 then
    for _, root in self.roots do
      prune(self, root)
    end
  end
  local t4 = os.clock()

  -- running totals (second layers count in the triangles)
  local shown, triangles, loading, overlaysShown = 0, 0, 0, 0
  for node in self.withPart do
    if node.shown then
      shown += 1
      triangles += node.triangles
      local overlays = node.overlays
      if overlays then
        for _, overlay in overlays do
          local layerPart = overlay.part
          if layerPart then
            overlaysShown += 1
            -- a ring layer draws the whole template, a baked one its trimmed triangles
            triangles += if SealedRing.owns(layerPart) then node.triangles else overlay.triangles
          end
        end
      end
    end
  end
  for _ in self.withRequest do
    loading += 1
  end
  self.maxShown = math.max(self.maxShown, shown)
  self.maxTriangles = math.max(self.maxTriangles, triangles)
  self.maxOverlaysShown = math.max(self.maxOverlaysShown, overlaysShown)
  local t5 = os.clock()
  if t5 - now > SLOW_UPDATE then
    warn(
      string.format(
        "[Planets][TerrainLOD] slow update %.1f ms: start %.1f · select %.1f · process %.1f · release %.1f · prune %.1f · totals %.1f · nodes %d · requests %d · parts %d · queue %d",
        (t5 - now) * 1000,
        (t0 - now) * 1000,
        (t1 - t0) * 1000,
        (t2 - t1) * 1000,
        (t3 - t2) * 1000,
        (t4 - t3) * 1000,
        (t5 - t4) * 1000,
        self.nodeCount,
        loading,
        shown,
        #self.scheduler.queue
      )
    )
  end
  if self.loadSeconds == nil and holes == 0 and loading == 0 and shown > 0 then
    self.loadSeconds = os.clock() - self.startedAt
    self.watch:setPhase("running")
  end
end

function TerrainLOD.stats(self: TerrainLOD): Stats
  -- one entry per level, and before the coarsest one an entry per smaller cell count
  local levels: { LevelStats } = {}
  local byKey: { [number]: LevelStats } = {}
  local function addEntry(level: number, cells: number)
    local counts = self.builtByKey[level * 1000 + cells]
    local entry: LevelStats = {
      level = level,
      cells = cells,
      shown = 0,
      targets = 0,
      baked = if counts then counts.baked else 0,
      ring = if counts then counts.ring else 0,
    }
    table.insert(levels, entry)
    byKey[level * 1000 + cells] = entry
  end
  local coarse = TerrainLOD.COARSE_CELLS
  while coarse < TerrainLOD.CELLS do
    addEntry(self.minLevel, coarse)
    coarse *= 2
  end
  for level = self.minLevel, self.maxLevel do
    addEntry(level, TerrainLOD.CELLS)
  end
  local shown, triangles, loading, waiting = 0, 0, 0, 0
  local nearShown, layeredShown, overlaysShown, overlayTriangles, overlayLoading = 0, 0, 0, 0, 0
  for node in self.withPart do
    if node.shown then
      shown += 1
      triangles += node.triangles
      local entry = byKey[node.level * 1000 + node.cells]
      if entry then
        entry.shown += 1
      end
      if overlayLevel(self, node) then
        nearShown += 1
        if node.overlayCount > 0 then
          layeredShown += 1
        end
      end
    elseif not self.kept[node] then
      waiting += 1
    end
    local overlays = node.overlays
    if overlays then
      for _, overlay in overlays do
        local layerPart = overlay.part
        if layerPart and node.shown then
          overlaysShown += 1
          overlayTriangles += if SealedRing.owns(layerPart) then node.triangles else overlay.triangles
        end
        if overlay.request then
          overlayLoading += 1
        end
      end
    end
  end
  triangles += overlayTriangles
  for _ in self.withRequest do
    loading += 1
  end
  local targets = 0
  for node in self.targets do
    targets += 1
    local entry = byKey[node.level * 1000 + node.cells]
    if entry then
      entry.targets += 1
    end
  end
  local now = os.clock()
  local recent = 0
  local kept: { number } = {}
  for _, at in self.swapTimes do
    if now - at <= RATE_WINDOW then
      recent += 1
      table.insert(kept, at)
    end
  end
  self.swapTimes = kept
  local ring = SealedRing.stats()
  local elapsed = now - self.startedAt
  return {
    minLevel = self.minLevel,
    maxLevel = self.maxLevel,
    splitFactor = self.splitFactor,
    shown = shown,
    targets = targets,
    loading = loading,
    waiting = waiting,
    heldBack = self.heldBack,
    maxHeldBack = self.maxHeldBack,
    cut = self.cut,
    cutDistance = self.cutDistance,
    maxCut = self.maxCut,
    minGround = self.minGround,
    maxGround = self.maxGround,
    holes = self.holes,
    triangles = triangles,
    maxShown = self.maxShown,
    maxTriangles = self.maxTriangles,
    levels = levels,
    swaps = self.swaps,
    swapsPerSecond = recent / RATE_WINDOW,
    built = self.built,
    baked = self.baked,
    bakedPerMinute = if elapsed > 0 then self.baked / elapsed * 60 else 0,
    ringWrites = self.ringWrites,
    ringReady = ring.ready,
    ringSlots = ring.slots,
    ringInUse = ring.inUse,
    ringMaxInUse = ring.maxInUse,
    ringFailure = ring.failure,
    kept = self.keptCount,
    keptTriangles = self.keptTriangles,
    maxKept = self.maxKept,
    reuses = self.reuses,
    letGo = self.letGo,
    failed = self.failed,
    cancelled = self.cancelled,
    focusAltitude = self.focusAltitude,
    horizon = self.horizon,
    nodes = self.nodeCount,
    updateMs = self.updateMs,
    maxUpdateMs = self.maxUpdateMs,
    seconds = now - self.startedAt,
    loaded = self.loadSeconds ~= nil,
    loadSeconds = self.loadSeconds,
    frames = self.watch:peek(),
    materialsOn = self.materialsOn,
    overlaysOn = self.overlaysOn,
    nearShown = nearShown,
    layeredShown = layeredShown,
    overlaysShown = overlaysShown,
    maxOverlaysShown = self.maxOverlaysShown,
    overlayTriangles = overlayTriangles,
    overlayLoading = overlayLoading,
    overlayBaked = self.overlayBaked,
    overlayRing = self.overlayRing,
    overlayFailed = self.overlayFailed,
    overlaysLetGo = self.overlaysLetGo,
  }
end

-- ── Check ──

-- Skirt a chunk gets: as deep as its own relief needs (MeshBuilder.skirtFor), shortened like the
-- scheduler does when the mesh would pass Roblox's size limit.
local function skirtOf(node: Node, data: any): number
  local skirt = MeshBuilder.skirtFor(data, node.size / node.cells * TerrainLOD.SKIRT_FACTOR)
  if data.extent + 2 * skirt > MeshBuilder.MAX_EXTENT then
    skirt = math.max(0, (MeshBuilder.MAX_EXTENT - data.extent) / 2)
  end
  return skirt
end

-- Checks that what is on screen covers every area in front of the horizon exactly once, and how
-- large the steps between levels are compared with the skirts.
function TerrainLOD.check(self: TerrainLOD): CheckReport
  local started = os.clock()
  local report: CheckReport = {
    shown = 0,
    holes = 0,
    holeNotes = {},
    overlaps = 0,
    gapOneLevel = 0,
    gapTwoLevels = 0,
    skirtsShort = 0,
    minSkirt = math.huge,
    maxSkirt = 0,
    seconds = 0,
  }
  local shownNodes: { Node } = {}
  local function walk(node: Node, coveredAbove: boolean)
    if not isActive(self, node) then
      return
    end
    local covered = coveredAbove
    if node.shown then
      report.shown += 1
      table.insert(shownNodes, node)
      if coveredAbove then
        report.overlaps += 1
      end
      covered = true
    end
    local children = node.children
    local anyActive = false
    if children then
      for _, child in children do
        if isActive(self, child) then
          anyActive = true
          break
        end
      end
    end
    if anyActive then
      for _, child in children :: { Node } do
        walk(child, covered)
      end
    elseif not covered then
      report.holes += 1
      if #report.holeNotes < 3 then
        local role = if self.targets[node]
          then "pedido"
          elseif self.inner[node] then "partido, hijos tras el horizonte"
          else "bajo un pedido"
        local state = if node.failed
          then "falló: " .. node.failed
          elseif node.request then "cargando"
          elseif node.part then "con pieza oculta"
          else "sin pieza"
        table.insert(
          report.holeNotes,
          string.format("%s (%d celdas) · %s · %s · a %d studs", node.key, node.cells, role, state, math.round(node.distance))
        )
      end
    end
  end
  for _, root in self.roots do
    walk(root, false)
  end

  local sliceStart = os.clock()
  for _, node in shownNodes do
    -- chunks not in the cache are generated again (about 6 ms each): yield every few ms
    if os.clock() - sliceStart > CHECK_SLICE then
      RunService.Heartbeat:Wait()
      sliceStart = os.clock()
    end
    local data = PlanetRuntime.cache:getOrGenerate(self.definitions[node.cells], node.address)
    local one, two = data.stepOne, data.stepTwo
    local skirt = skirtOf(node, data)
    report.gapOneLevel = math.max(report.gapOneLevel, one)
    report.gapTwoLevels = math.max(report.gapTwoLevels, two)
    report.minSkirt = math.min(report.minSkirt, skirt)
    report.maxSkirt = math.max(report.maxSkirt, skirt)
    if two > skirt then
      report.skirtsShort += 1
    end
  end
  if report.minSkirt == math.huge then
    report.minSkirt = 0
  end
  report.seconds = os.clock() - started
  return report
end

-- A small contact pin survives cache eviction while the player stays nearby.
local function pinContact(self: TerrainLOD, node: Node, data: any)
 local pinned=self.contactPinned
 for i=#pinned,1,-1 do
  if pinned[i]==node then table.remove(pinned,i) end
 end
 node.contactData=data
 table.insert(pinned,node)
 while #pinned>8 do
  local retired=table.remove(pinned,1)
  if retired then retired.contactData=nil end
 end
end

-- Only shown chunks count. Missing data is prepared off the movement call.
function TerrainLOD.contact(self: TerrainLOD, position: Vector3): PlanetContact.Hit?
 if not self.running or self.orbitalDormant then return nil end
 return PlanetContact.fromVisible(self.definition,position,self.minLevel,self.maxLevel,function(address: Address,cells: number)
  local node=self.nodes[nodeKey(address,cells)]
  if not node or not node.shown then return nil end
  if node.contactData then return node.contactData end
  local definition=self.definitions[cells]
  local data=self.scheduler.cache:get(string.format("%s#%d|%s",self.definition.identity,cells,address.key))
  if data then
   pinContact(self,node,data)
   return data
  end
  if not node.contactPreparing and self.contactPending<2 then
   node.contactPreparing=true
   self.contactPending+=1
   task.defer(function()
    local ok,result=pcall(function() return self.scheduler.cache:getOrGenerate(definition,address) end)
    node.contactPreparing=false
    self.contactPending-=1
    if ok and result and self.running and node.shown then
     pinContact(self,node,result)
    elseif not ok then
     warn("[Planets][TerrainLOD] contact data: "..tostring(result))
    end
   end)
  end
  return nil
 end)
end

-- ── Stop ──

-- Cancels every request and hands every part to the release queue (hidden first).
local function releaseAll(self: TerrainLOD)
  for node in self.withRequest do
    cancelRequest(self, node)
  end
  for node in self.withPart do
    releasePart(self, node)
  end
  PlanetRuntime.releaseFolder(self.folder)
end

-- Stops at once.
function TerrainLOD.destroy(self: TerrainLOD)
  if not self.running then
    return
  end
  self.running = false
  releaseAll(self)
  self.watch:stop()
end

-- Stops, waits for the parts to be destroyed and memory to settle, and returns the summary.
function TerrainLOD.stop(self: TerrainLOD): Summary
  local final = self:stats()
  local watch = self.watch
  watch:setPhase("clear")
  -- destroy() stops the watch; keep measuring with it until the end
  self.running = false
  releaseAll(self)
  while PlanetRuntime.pendingReleases() > 0 do
    RunService.Heartbeat:Wait()
  end
  watch:setPhase("settle")
  task.wait(TerrainLOD.SETTLE_SECONDS)
  local frames = watch:stop()
  return {
    definition = self.definition,
    final = final,
    startMemory = self.startMemory,
    endMemory = PlanetRuntime.memorySnapshot(),
    frames = frames,
  }
end

function TerrainLOD.budget(): MeshBudget.Stats
  return MeshBudget.stats()
end

return TerrainLOD
