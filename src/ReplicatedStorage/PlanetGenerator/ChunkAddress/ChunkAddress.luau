--!strict
--[[
  ChunkAddress · Planet Generator
  Etapa 1 - Nucleo matematico (shared)

  Stable identity of a chunk: cube face (1-6), quadtree level and column/row on that face.
  The key never depends on the camera, the detail being shown or where the planet is drawn.
]]

local ChunkAddress = {}

export type Address = {
  face: number,
  level: number,
  x: number, -- column along the face's u axis, from 0
  y: number, -- row along the face's v axis, from 0
  key: string,
}

function ChunkAddress.chunksPerSide(level: number): number
  return bit32.lshift(1, level)
end

function ChunkAddress.new(face: number, level: number, x: number, y: number): Address
  local side = ChunkAddress.chunksPerSide(level)
  assert(face >= 1 and face <= 6 and math.floor(face) == face, "ChunkAddress: face from 1 to 6")
  assert(math.floor(x) == x and math.floor(y) == y, "ChunkAddress: whole column and row")
  assert(x >= 0 and x < side and y >= 0 and y < side, "ChunkAddress: column or row off the face")
  local address: Address = {
    face = face,
    level = level,
    x = x,
    y = y,
    key = string.format("%d/%d/%d/%d", face, level, x, y),
  }
  return table.freeze(address)
end

-- Every chunk of one level, always in the same order: face, then row, then column.
function ChunkAddress.all(level: number): { Address }
  local side = ChunkAddress.chunksPerSide(level)
  local list: { Address } = table.create(6 * side * side)
  for face = 1, 6 do
    for y = 0, side - 1 do
      for x = 0, side - 1 do
        table.insert(list, ChunkAddress.new(face, level, x, y))
      end
    end
  end
  return list
end

function ChunkAddress.fromKey(key: string): Address?
  local face, level, x, y = string.match(key, "^(%d+)/(%d+)/(%d+)/(%d+)$")
  if face == nil then
    return nil
  end
  local ok, address = pcall(ChunkAddress.new, tonumber(face) :: number, tonumber(level) :: number, tonumber(x) :: number, tonumber(y) :: number)
  return if ok then address else nil
end

return table.freeze(ChunkAddress)
