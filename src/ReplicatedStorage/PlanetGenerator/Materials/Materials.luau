--!strict
--[[
  Materials · Planet Generator
  Etapa 6 - Mallas, materiales y mar (shared)

  Phase 4c.2: the PBR material (a MaterialVariant of the place) of
  every chunk. The colour still comes from the vertices; the material gives the fine relief only.

  - Fourteen surfaces: the nine biomes (same ids as Biomes.LIST), rock, snow, beach and the sea
    floor's sand and mud. Each has a list of materials: their names in one text, separated by
    commas. The first has the most weight; the rest are its fallback.
  - Every planet picks with its seed a main material from each list (weights n, n - 1, ..., 1 by
    position) and a second one for patches (another of the same list, picked the same way), and a
    tile size for each of them: 5, 10 or 20 studs (weights 1, 2, 1). The 5 and 20 stud tiles are
    copies of the place's MaterialVariants named "<name>_T5" and "<name>_T20"
    (MaterialService.PlanetMaterials); 10 is the original.
  - Patches of the second material: a noise "patchSize" studs across that covers "patchShare" %
    of every surface (the cut is measured on 4,096 directions when the record is made).
  - A chunk takes the material of what covers most of it, counting surfaces and main or patch
    (ChunkGenerator). Its edges with the rest come with the second layer of 4c.3.
  - When a material is not in the place, the same material with its 10-stud tile is tried, then
    the next ones of the list, and in the end SmoothPlastic (resolve).

  Second layers (Phase 4c.3): surfaces and slots whose picked material is the same
  (the same name with the same tile) form one group, so a chunk counts what it shows: the chunk's
  material is the heaviest group, and up to MAX_OVERLAYS other groups that weigh OVERLAY_MIN_PEAK
  or more at some vertex become second layers (ChunkGenerator). Only chunks with cells of up to
  OVERLAY_MAX_CELL studs keep the weights they need (the two finest levels of the quadtree have
  cells of about 1.4 to 5.7 studs).

  The settings and the picks are plain data (the same on the server, every player and every
  worker thread); only resolve looks at the place.
]]

local Relief = require(script.Parent.Relief)
local Seeds = require(script.Parent.Seeds)

type Descriptor = Relief.Descriptor
type NoiseLayer = Relief.NoiseLayer

local Materials = {}

export type Surface = {
  key: string, -- settings key of its list is key .. "Materials"
  name: string,
  default: string, -- default list
}

local function surface(key: string, name: string, default: string): Surface
  return table.freeze({ key = key, name = name, default = default })
end

-- The fourteen surfaces, in id order (1 to 9 are the biome ids of Biomes.LIST). Default lists
-- approved by Miguel on 23 nov.
Materials.SURFACES = table.freeze({
  surface("ice", "Hielo", "03_078_Ice003, 03_079_Ice004, 03_165_Snow006"),
  surface("tundra", "Tundra", "03_058_Ground009, 03_113_Moss004, 03_054_Gravel020"),
  surface("taiga", "Taiga", "03_113_Moss004, 03_112_Moss003, 03_049_Grass003"),
  surface("coldSteppe", "Estepa fría", "03_059_Ground047, 03_058_Ground009, 03_055_Gravel024"),
  surface("grassland", "Pradera", "03_048_Grass001, 03_051_Grass005, 03_050_Grass004"),
  surface("temperateForest", "Bosque templado", "03_112_Moss003, 03_052_Grass008, 03_113_Moss004"),
  surface("desert", "Desierto", "03_064_Ground080, 03_070_Ground096B, 03_076_Ground110"),
  surface("savanna", "Sabana", "03_060_Ground048, 03_049_Grass003, 03_071_Ground097"),
  surface("jungle", "Selva", "03_052_Grass008, 03_112_Moss003, 03_051_Grass005"),
  surface("rock", "Roca", "03_131_Rock002, 03_140_Rock020, 03_142_Rock027, 03_148_Rock043S"),
  surface("snow", "Nieve", "03_163_Snow003, 03_168_Snow009A, 03_170_Snow010A"),
  surface("beach", "Playa", "03_070_Ground096B, 03_064_Ground080, 03_057_Ground003"),
  surface("sand", "Arena del fondo", "03_057_Ground003, 03_053_Gravel009, 03_072_Ground098"),
  surface("mud", "Lodo del fondo", "03_061_Ground054, 03_062_Ground068, 03_077_Ground112"),
} :: { Surface })

Materials.ROCK = 10
Materials.SNOW = 11
Materials.BEACH = 12
Materials.SAND = 13
Materials.MUD = 14
Materials.COUNT = 14

Materials.MAX_LIST = 6 -- names kept per list
local Config = require(script.Parent.Config)
Materials.COPY_FOLDER = Config.MaterialFolder -- MaterialService folder with the 5 and 20 stud copies

-- Second layers (Phase 4c.3)
Materials.MAX_OVERLAYS = 2 -- layers per chunk at most, besides its own material
Materials.OVERLAY_MIN_PEAK = 0.5 -- a material gets a layer when it weighs this much at some vertex
Materials.OVERLAY_MAX_CELL = 6 -- studs: chunks with cells this small or smaller keep layer data

export type Settings = {
  patchSize: number, -- studs across a patch of the second material
  patchShare: number, -- %: part of every surface covered by patches
  lists: { [string]: string }, -- by surface key: names separated by ", "
}

local function descriptor(key: string, min: number, max: number, default: number, step: number, decimals: number): Descriptor
  return table.freeze({ key = key, min = min, max = max, default = default, step = step, decimals = decimals })
end

-- Numeric settings (Miguel, 23 nov).
Materials.SETTINGS = table.freeze({
  descriptor("patchSize", 50, 5000, 300, 50, 0),
  descriptor("patchShare", 0, 100, 30, 5, 0),
})

-- Settings key of a surface's list.
function Materials.listKey(entry: Surface): string
  return entry.key .. "Materials"
end

-- ── Lists ──

-- The names of a list text, in order (no empty ones, at most MAX_LIST).
function Materials.names(text: string): { string }
  local out: { string } = {}
  for piece in string.gmatch(text, "[^,]+") do
    local name = string.match(piece, "^%s*(.-)%s*$")
    if name and name ~= "" and #out < Materials.MAX_LIST then
      table.insert(out, name)
    end
  end
  return out
end

-- The list text in its clean form ("a, b, c").
function Materials.clean(text: string): string
  return table.concat(Materials.names(text), ", ")
end

-- Name without the pack's number prefix ("03_052_Grass008" -> "Grass008"), for the sheet.
function Materials.shortName(name: string): string
  return (string.gsub(name, "^%d+_%d+_", ""))
end

-- ── Settings ──
local function roundTo(value: number, decimals: number): number
  local factor = 10 ^ decimals
  return math.round(value * factor) / factor
end

-- Full, valid settings: missing or broken values take their defaults.
function Materials.sanitize(values: { [string]: any }?): Settings
  local function number(entry: Descriptor): number
    local value = if values then values[entry.key] else nil
    if type(value) ~= "number" or value ~= value then
      value = entry.default
    end
    return math.clamp(roundTo(value :: number, entry.decimals), entry.min, entry.max)
  end
  local lists: { [string]: string } = {}
  for _, entry in Materials.SURFACES do
    local value = if values then values[Materials.listKey(entry)] else nil
    lists[entry.key] = if type(value) == "string" then Materials.clean(value) else entry.default
  end
  local settings: Settings = {
    patchSize = number(Materials.SETTINGS[1]),
    patchShare = number(Materials.SETTINGS[2]),
    lists = table.freeze(lists),
  }
  return table.freeze(settings)
end

function Materials.defaults(): Settings
  return Materials.sanitize(nil)
end

-- Plain copy, as editable values (numbers by key, lists by their list key).
function Materials.toValues(settings: Settings): { [string]: any }
  local out: { [string]: any } = {
    patchSize = settings.patchSize,
    patchShare = settings.patchShare,
  }
  for _, entry in Materials.SURFACES do
    out[Materials.listKey(entry)] = settings.lists[entry.key]
  end
  return out
end

-- Text that is the same for the same settings (part of the planet's identity).
function Materials.key(settings: Settings): string
  local parts: { string } = { string.format("%.4f,%.4f", settings.patchSize, settings.patchShare) }
  for _, entry in Materials.SURFACES do
    table.insert(parts, settings.lists[entry.key])
  end
  return table.concat(parts, "|")
end

-- ── Picks and patches ──
export type Pick = {
  main: string, -- picked material with its tile ("" when the list is empty)
  patch: string,
  mainCandidates: { string }, -- what resolve tries for the main material, in order
  patchCandidates: { string },
}

export type Layers = {
  picks: { Pick }, -- by surface id
  patches: { { NoiseLayer } }, -- by surface id (empty: no patches)
  threshold: number, -- noise value above which a point is in a patch
  -- material groups (Phase 4c.3): surface-and-slot index ((id - 1) * 2 + slot) -> group; the
  -- same picked name is the same group
  groupOf: { number },
  groupFirst: { number }, -- first surface-and-slot index of each group
  groupCount: number,
}

local NOISE_PERIOD = 256
local PATCH_OCTAVES = 2
local PATCH_LACUNARITY = 2.3
local PATCH_BLEND = 0.05 -- noise units: width of the soft edge of a patch (for the chunk's choice)
local CALIBRATION_DIRECTIONS = 4096
local TILE_SUFFIX = { [5] = "_T5", [20] = "_T20" }

local noise = math.noise

local function octaves(seed: number, frequency: number): { NoiseLayer }
  local layers: { NoiseLayer } = table.create(PATCH_OCTAVES)
  local amplitude, total = 1, 0
  for _ = 1, PATCH_OCTAVES do
    total += amplitude
    amplitude *= 0.5
  end
  amplitude = 1
  for octave = 1, PATCH_OCTAVES do
    local octaveSeed = Seeds.derive(seed, "octave/" .. octave)
    layers[octave] = table.freeze({
      frequency = frequency,
      amplitude = amplitude / total,
      offsetX = Seeds.unit(Seeds.derive(octaveSeed, "x")) * NOISE_PERIOD,
      offsetY = Seeds.unit(Seeds.derive(octaveSeed, "y")) * NOISE_PERIOD,
      offsetZ = Seeds.unit(Seeds.derive(octaveSeed, "z")) * NOISE_PERIOD,
    })
    frequency *= PATCH_LACUNARITY
    amplitude *= 0.5
  end
  return table.freeze(layers)
end

local function fbm(layers: { NoiseLayer }, x: number, y: number, z: number): number
  local value = 0
  for _, layer in layers do
    local f = layer.frequency
    value += noise(x * f + layer.offsetX, y * f + layer.offsetY, z * f + layer.offsetZ) * layer.amplitude
  end
  return value
end

local function smooth(x: number): number
  if x <= 0 then
    return 0
  elseif x >= 1 then
    return 1
  end
  return x * x * (3 - 2 * x)
end

-- Index (1 to count) picked by a [0, 1) number with weights count, count - 1, ..., 1 by position,
-- leaving out one index (0: none).
local function pickIndex(u: number, count: number, leaveOut: number): number
  local total = 0
  for i = 1, count do
    if i ~= leaveOut then
      total += count - i + 1
    end
  end
  local target = u * total
  local last = 0
  for i = 1, count do
    if i ~= leaveOut then
      last = i
      target -= count - i + 1
      if target < 0 then
        return i
      end
    end
  end
  return last
end

-- Tile size picked by a [0, 1) number: 5 (25 %), 10 (50 %) or 20 studs (25 %).
local function pickTile(u: number): number
  if u < 0.25 then
    return 5
  elseif u < 0.75 then
    return 10
  end
  return 20
end

local function withTile(name: string, tile: number): string
  local suffix = TILE_SUFFIX[tile]
  return if suffix then name .. suffix else name
end

-- What resolve tries for the material at index of a list with a tile: that tile, the original,
-- then the next names of the list (in list order, after it and round to the start).
local function candidates(names: { string }, index: number, tile: number): { string }
  local out: { string } = {}
  local name = names[index]
  if TILE_SUFFIX[tile] then
    table.insert(out, withTile(name, tile))
  end
  table.insert(out, name)
  for step = 1, #names - 1 do
    table.insert(out, names[(index - 1 + step) % #names + 1])
  end
  return table.freeze(out)
end

-- Picks (with the planet's seed) and patch layers. radius: studs, for patches measured in studs.
function Materials.build(seed: number, settings: Settings, radius: number): Layers
  local picks: { Pick } = table.create(Materials.COUNT)
  local patches: { { NoiseLayer } } = table.create(Materials.COUNT)
  local patchesOn = settings.patchShare > 0 and settings.patchSize > 0
  for id, entry in Materials.SURFACES do
    local names = Materials.names(settings.lists[entry.key])
    local pickSeed = Seeds.derive(seed, "materials/" .. entry.key)
    if #names == 0 then
      picks[id] = table.freeze({ main = "", patch = "", mainCandidates = {}, patchCandidates = {} })
    else
      local mainIndex = pickIndex(Seeds.unit(Seeds.derive(pickSeed, "main")), #names, 0)
      local patchIndex = if #names > 1
        then pickIndex(Seeds.unit(Seeds.derive(pickSeed, "patch")), #names, mainIndex)
        else mainIndex
      local mainTile = pickTile(Seeds.unit(Seeds.derive(pickSeed, "main/tile")))
      local patchTile = pickTile(Seeds.unit(Seeds.derive(pickSeed, "patch/tile")))
      picks[id] = table.freeze({
        main = withTile(names[mainIndex], mainTile),
        patch = withTile(names[patchIndex], patchTile),
        mainCandidates = candidates(names, mainIndex, mainTile),
        patchCandidates = candidates(names, patchIndex, patchTile),
      })
    end
    patches[id] = if patchesOn
      then octaves(Seeds.derive(seed, "materials/patches/" .. entry.key), radius / settings.patchSize)
      else table.freeze({} :: { NoiseLayer })
  end

  -- the cut that leaves patchShare % of the directions in patches (one surface's noise is enough:
  -- they only differ in their offsets)
  local threshold = math.huge
  if patchesOn then
    if settings.patchShare >= 100 then
      threshold = -math.huge
    else
      local values: { number } = table.create(CALIBRATION_DIRECTIONS)
      local golden = math.pi * (3 - math.sqrt(5))
      for k = 0, CALIBRATION_DIRECTIONS - 1 do
        local y = 1 - (k + 0.5) / CALIBRATION_DIRECTIONS * 2
        local r = math.sqrt(1 - y * y)
        local a = golden * k
        values[k + 1] = fbm(patches[1], math.cos(a) * r, y, math.sin(a) * r)
      end
      table.sort(values)
      local index = math.clamp(math.floor((1 - settings.patchShare / 100) * CALIBRATION_DIRECTIONS) + 1, 1, CALIBRATION_DIRECTIONS)
      threshold = values[index]
    end
  end

  -- groups: surfaces and slots that show the same picked material count as one
  local groupOf: { number } = table.create(Materials.COUNT * 2, 0)
  local groupFirst: { number } = {}
  local groupByName: { [string]: number } = {}
  for id = 1, Materials.COUNT do
    local pick = picks[id]
    for slot = 1, 2 do
      local name = if slot == 1 then pick.main else pick.patch
      local index = (id - 1) * 2 + slot
      local group = groupByName[name]
      if group == nil then
        table.insert(groupFirst, index)
        group = #groupFirst
        groupByName[name] = group
      end
      groupOf[index] = group :: number
    end
  end

  return table.freeze({
    picks = table.freeze(picks),
    patches = table.freeze(patches),
    threshold = threshold,
    groupOf = table.freeze(groupOf),
    groupFirst = table.freeze(groupFirst),
    groupCount = #groupFirst,
  })
end

-- Surface id and slot (1: main, 2: patch) of a surface-and-slot index ((id - 1) * 2 + slot).
function Materials.surfaceSlot(index: number): (number, number)
  return (index + 1) // 2, if index % 2 == 0 then 2 else 1
end

-- How much a point of a surface belongs to its patches (0: main material, 1: patch material).
function Materials.patchWeight(layers: Layers, id: number, dx: number, dy: number, dz: number): number
  local octaveLayers = layers.patches[id]
  if #octaveLayers == 0 then
    return 0
  end
  local threshold = layers.threshold
  if threshold == -math.huge then
    return 1
  end
  return smooth((fbm(octaveLayers, dx, dy, dz) - threshold) / PATCH_BLEND + 0.5)
end

-- ── In the place ──
local found: { [string]: MaterialVariant | false } = {}

local function variantNamed(name: string): MaterialVariant?
  local known = found[name]
  if known ~= nil then
    return if known then known else nil
  end
  local instance = game:GetService("MaterialService"):FindFirstChild(name, true)
  local variant: MaterialVariant? = if instance and instance:IsA("MaterialVariant") then instance else nil
  found[name] = variant or false
  return variant
end

-- Base material and MaterialVariant name for a list of candidates: the first one in the place,
-- or SmoothPlastic with no variant.
function Materials.resolve(list: { string }): (Enum.Material, string)
  for _, name in list do
    local variant = variantNamed(name)
    if variant then
      return variant.BaseMaterial, variant.Name
    end
  end
  return Enum.Material.SmoothPlastic, ""
end

-- Material of a chunk part: surface id and slot (1: main, 2: patch). Surface 0: SmoothPlastic.
function Materials.forChunk(layers: Layers, surfaceId: number, slot: number): (Enum.Material, string)
  local pick = layers.picks[surfaceId]
  if pick == nil then
    return Enum.Material.SmoothPlastic, ""
  end
  return Materials.resolve(if slot == 2 then pick.patchCandidates else pick.mainCandidates)
end

-- Full name of a material typed in the sheet (full or short, with or without _T5 / _T20), or nil
-- when the place has none with that name.
function Materials.lookup(text: string): string?
  local wanted = string.match(text, "^%s*(.-)%s*$") or ""
  if wanted == "" then
    return nil
  end
  if variantNamed(wanted) then
    return wanted
  end
  local lower = string.lower(wanted)
  for _, instance in game:GetService("MaterialService"):GetDescendants() do
    if instance:IsA("MaterialVariant") and string.lower(Materials.shortName(instance.Name)) == lower then
      return instance.Name
    end
  end
  return nil
end

-- Forget what resolve found (after MaterialVariants are added or removed).
function Materials.clearCache()
  table.clear(found)
end

return table.freeze(Materials)
