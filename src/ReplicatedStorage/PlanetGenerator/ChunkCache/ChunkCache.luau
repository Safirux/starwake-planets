--!strict
--[[
  ChunkCache · Planet Generator
  Etapa 5 - Datos de trozo (shared)

  Keeps computed chunk data for reuse, up to a memory cap. When a chunk is asked for again (the
  player comes back to it, or a build is repeated) its data comes from here instead of being
  computed again. The least recently used entries are retired first. The key carries the
  planet's identity and detail, so different planets never mix.
]]

local ChunkAddress = require(script.Parent.ChunkAddress)
local ChunkGenerator = require(script.Parent.ChunkGenerator)
local PlanetDefinition = require(script.Parent.PlanetDefinition)

type Address = ChunkAddress.Address
type ChunkData = ChunkGenerator.ChunkData
type Definition = PlanetDefinition.Definition

type Node = {
  key: string,
  data: ChunkData,
  bytes: number,
  newer: Node?,
  older: Node?,
}

export type Stats = {
  entries: number,
  bytes: number,
  maxBytes: number,
  hits: number,
  misses: number,
  retired: number,
  computeSeconds: number,
}

type Fields = {
  maxBytes: number,
  bytes: number,
  entries: number,
  nodes: { [string]: Node },
  newest: Node?,
  oldest: Node?,
  hits: number,
  misses: number,
  retired: number,
  computeSeconds: number,
}

local ChunkCache = {}
ChunkCache.__index = ChunkCache

export type ChunkCache = typeof(setmetatable({} :: Fields, ChunkCache))

ChunkCache.DEFAULT_MAX_BYTES = 32 * 1024 * 1024

local TABLE_SLOT_BYTES = 16 -- one Luau array slot
local ENTRY_OVERHEAD_BYTES = 512

-- Approximate memory held by one chunk's data.
function ChunkCache.estimateBytes(data: ChunkData): number
  local overlayBytes = 0
  for _, overlay in data.overlays do
    overlayBytes += buffer.len(overlay.alpha) + 4 * TABLE_SLOT_BYTES
  end
  return overlayBytes
    + buffer.len(data.positions)
    + buffer.len(data.normals)
    + buffer.len(data.heights)
    + buffer.len(data.temperatures)
    + buffer.len(data.humidities)
    + buffer.len(data.colors)
    + buffer.len(data.biomes)
    + (#data.borderVertices + #data.borderKeys + #data.borderPoints) * TABLE_SLOT_BYTES
    + ENTRY_OVERHEAD_BYTES
end

-- Cache key: the planet's identity (generator version, seed, radius, relief, climate and biomes),
-- cells per chunk, then the chunk address. Changing any setting gives new keys, so old data is
-- never reused for a different surface or climate.
function ChunkCache.keyFor(definition: Definition, address: Address): string
  return string.format("%s#%d|%s", definition.identity, definition.cellsPerChunk, address.key)
end

function ChunkCache.new(maxBytes: number?): ChunkCache
  local fields: Fields = {
    maxBytes = maxBytes or ChunkCache.DEFAULT_MAX_BYTES,
    bytes = 0,
    entries = 0,
    nodes = {},
    newest = nil,
    oldest = nil,
    hits = 0,
    misses = 0,
    retired = 0,
    computeSeconds = 0,
  }
  return setmetatable(fields, ChunkCache)
end

-- The list runs from newest to oldest: node.older points one step towards the oldest.
local function unlink(self: ChunkCache, node: Node)
  local newer, older = node.newer, node.older
  if newer then
    newer.older = older
  else
    self.newest = older
  end
  if older then
    older.newer = newer
  else
    self.oldest = newer
  end
  node.newer, node.older = nil, nil
end

local function pushNewest(self: ChunkCache, node: Node)
  local previous = self.newest
  node.older = previous
  node.newer = nil
  if previous then
    previous.newer = node
  end
  self.newest = node
  if self.oldest == nil then
    self.oldest = node
  end
end

-- Whether the data of this key is kept, without counting it as used.
function ChunkCache.has(self: ChunkCache, key: string): boolean
  return self.nodes[key] ~= nil
end

function ChunkCache.get(self: ChunkCache, key: string): ChunkData?
  local node = self.nodes[key]
  if node == nil then
    return nil
  end
  if self.newest ~= node then
    unlink(self, node)
    pushNewest(self, node)
  end
  return node.data
end

-- Retires the oldest entries until the cache fits its cap (the newest one always stays).
function ChunkCache.trim(self: ChunkCache)
  while self.bytes > self.maxBytes do
    local oldest = self.oldest
    if oldest == nil or oldest == self.newest then
      break
    end
    unlink(self, oldest)
    self.nodes[oldest.key] = nil
    self.bytes -= oldest.bytes
    self.entries -= 1
    self.retired += 1
  end
end

function ChunkCache.put(self: ChunkCache, key: string, data: ChunkData)
  local existing = self.nodes[key]
  if existing then
    unlink(self, existing)
    self.nodes[key] = nil
    self.bytes -= existing.bytes
    self.entries -= 1
  end
  local bytes = ChunkCache.estimateBytes(data)
  local node: Node = { key = key, data = data, bytes = bytes, newer = nil, older = nil }
  self.nodes[key] = node
  pushNewest(self, node)
  self.bytes += bytes
  self.entries += 1
  self:trim()
end

-- Data of one chunk: from the cache when it is there, computed (and kept) when it is not.
-- The second value says whether it came from the cache.
function ChunkCache.getOrGenerate(self: ChunkCache, definition: Definition, address: Address): (ChunkData, boolean)
  local key = ChunkCache.keyFor(definition, address)
  local cached = self:get(key)
  if cached then
    self.hits += 1
    return cached, true
  end
  self.misses += 1
  local started = os.clock()
  local data = ChunkGenerator.generate(definition, address)
  self.computeSeconds += os.clock() - started
  self:put(key, data)
  return data, false
end

function ChunkCache.setMaxBytes(self: ChunkCache, maxBytes: number)
  self.maxBytes = maxBytes
  self:trim()
end

function ChunkCache.clear(self: ChunkCache)
  table.clear(self.nodes)
  self.newest = nil
  self.oldest = nil
  self.bytes = 0
  self.entries = 0
end

function ChunkCache.stats(self: ChunkCache): Stats
  return {
    entries = self.entries,
    bytes = self.bytes,
    maxBytes = self.maxBytes,
    hits = self.hits,
    misses = self.misses,
    retired = self.retired,
    computeSeconds = self.computeSeconds,
  }
end

return ChunkCache
