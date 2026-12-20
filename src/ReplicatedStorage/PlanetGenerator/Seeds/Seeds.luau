--!strict
--[[
  Seeds · Planet Generator
  Etapa 1 - Nucleo matematico (shared)

  Turns what the player types into a 32-bit seed and derives every other seed from it.
  Only exact integer math is used (bit32 plus a 32-bit multiply that never leaves the exact
  range of a double), so the server and every player get the same numbers.
]]

local Seeds = {}

local TWO_POW_32 = 4294967296
local MAX_SEED = TWO_POW_32 - 1

Seeds.MAX = MAX_SEED

-- (a * b) mod 2^32 for 32-bit integers. A plain a * b can reach 2^64, past the 2^53 a double
-- holds exactly, so a is split into 16-bit halves (the high-by-high part vanishes mod 2^32).
local function mul32(a: number, b: number): number
  local aLow = a % 65536
  local aHigh = (a - aLow) / 65536
  local bLow = b % 65536
  return (aLow * b + ((aHigh * bLow) % 65536) * 65536) % TWO_POW_32
end

-- murmur3 finalizer: spreads every input bit over the whole 32-bit result.
function Seeds.mix(value: number): number
  local h = math.floor(value) % TWO_POW_32
  h = bit32.bxor(h, bit32.rshift(h, 16))
  h = mul32(h, 0x85EBCA6B)
  h = bit32.bxor(h, bit32.rshift(h, 13))
  h = mul32(h, 0xC2B2AE35)
  h = bit32.bxor(h, bit32.rshift(h, 16))
  return h
end

-- FNV-1a over the bytes of a text.
function Seeds.hashText(text: string): number
  local h = 2166136261
  for i = 1, #text do
    h = bit32.bxor(h, string.byte(text, i))
    h = mul32(h, 16777619)
  end
  return h
end

function Seeds.isValid(seed: number): boolean
  return math.floor(seed) == seed and seed >= 0 and seed <= MAX_SEED
end

-- Seed from what the player typed. A whole number from 0 to 4,294,967,295 is used as it is;
-- any other text is hashed, so words work as seeds too. Empty text gives nil.
function Seeds.fromText(text: string): (number?, boolean)
  local trimmed = string.match(text, "^%s*(.-)%s*$") or ""
  if trimmed == "" then
    return nil, false
  end
  if string.match(trimmed, "^%d+$") and #trimmed <= 10 then
    local n = tonumber(trimmed)
    if n and n <= MAX_SEED then
      return n, false
    end
  end
  return Seeds.hashText(trimmed), true
end

-- Sub-seed for one purpose ("height", "octave/3", ...). Different labels give unrelated seeds.
function Seeds.derive(seed: number, label: string): number
  return Seeds.mix(bit32.bxor(Seeds.mix(seed + 0x9E3779B9), Seeds.hashText(label)))
end

-- Number in [0, 1) from a 32-bit seed.
function Seeds.unit(seed: number): number
  return (seed % TWO_POW_32) / TWO_POW_32
end

-- Fresh seed for the "random" button (not deterministic on purpose).
function Seeds.random(): number
  return Random.new():NextInteger(0, MAX_SEED)
end

function Seeds.format(seed: number): string
  return string.format("%d", seed)
end

-- Eight hex digits, for fingerprints.
function Seeds.hex(value: number): string
  return string.format("%08X", value % TWO_POW_32)
end

return table.freeze(Seeds)
