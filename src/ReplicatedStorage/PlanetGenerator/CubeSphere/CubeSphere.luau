--!strict
--[[
  CubeSphere · Planet Generator
  Etapa 1 - Nucleo matematico (shared)

  Maps the six faces of a cube onto the sphere (equi-angular Cube Sphere).

  Every grid point is an integer point on the surface of a cube with half-size H (the lattice).
  A point on a shared edge or corner has the same integers whichever face computes it, and the
  equi-angular warp is a per-component table lookup, so neighbouring faces produce bit-identical
  directions and the planet closes without gaps. The warp's tangent is computed with + - * /
  only (no library tan), so every machine builds the same table.
]]

local CubeSphere = {}

export type Face = {
  id: number,
  name: string,
  -- outward normal and the two in-face axes, with u x v = normal (triangles wind outwards)
  nx: number,
  ny: number,
  nz: number,
  ux: number,
  uy: number,
  uz: number,
  vx: number,
  vy: number,
  vz: number,
  normalAxis: number, -- 1 = X, 2 = Y, 3 = Z
}

local QUARTER_PI = math.pi / 4

local function makeFace(id: number, name: string, n: { number }, u: { number }, v: { number }): Face
  local axis = if n[1] ~= 0 then 1 elseif n[2] ~= 0 then 2 else 3
  local face: Face = {
    id = id,
    name = name,
    nx = n[1],
    ny = n[2],
    nz = n[3],
    ux = u[1],
    uy = u[2],
    uz = u[3],
    vx = v[1],
    vy = v[2],
    vz = v[3],
    normalAxis = axis,
  }
  return table.freeze(face)
end

CubeSphere.FACES = table.freeze({
  makeFace(1, "+X", { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 }),
  makeFace(2, "-X", { -1, 0, 0 }, { 0, 0, 1 }, { 0, 1, 0 }),
  makeFace(3, "+Y", { 0, 1, 0 }, { 0, 0, 1 }, { 1, 0, 0 }),
  makeFace(4, "-Y", { 0, -1, 0 }, { 1, 0, 0 }, { 0, 0, 1 }),
  makeFace(5, "+Z", { 0, 0, 1 }, { 1, 0, 0 }, { 0, 1, 0 }),
  makeFace(6, "-Z", { 0, 0, -1 }, { 0, 1, 0 }, { 1, 0, 0 }),
})

-- tan(x) for 0 <= x <= pi/4 from the sine and cosine series; terms past x^27 are below 1e-20.
-- Same operations in the same order on every machine, so the same bits everywhere.
local function tanSeries(x: number): number
  local x2 = x * x
  local sinTerm, cosTerm = x, 1
  local sinSum, cosSum = 0, 0
  for k = 0, 13 do
    if k % 2 == 0 then
      sinSum += sinTerm
      cosSum += cosTerm
    else
      sinSum -= sinTerm
      cosSum -= cosTerm
    end
    sinTerm = sinTerm * x2 / ((2 * k + 2) * (2 * k + 3))
    cosTerm = cosTerm * x2 / ((2 * k + 1) * (2 * k + 2))
  end
  return sinSum / cosSum
end

local warpCache: { [number]: { number } } = {}

-- warp[k + 1] = tan(k / half * pi/4) for k = 0..half; exactly 0 at the centre and 1 at the edge.
function CubeSphere.warpTable(half: number): { number }
  local cached = warpCache[half]
  if cached then
    return cached
  end
  assert(math.floor(half) == half and half >= 1, "CubeSphere: lattice half-size must be a whole number")
  local warp: { number } = table.create(half + 1)
  warp[1] = 0
  for k = 1, half - 1 do
    warp[k + 1] = tanSeries(k / half * QUARTER_PI)
  end
  warp[half + 1] = 1
  table.freeze(warp)
  warpCache[half] = warp
  return warp
end

-- Lattice point of grid point (s, t) of a face, with s and t from 0 to 2 * half.
function CubeSphere.latticePoint(face: Face, s: number, t: number, half: number): (number, number, number)
  local a, b = s - half, t - half
  return face.nx * half + face.ux * a + face.vx * b,
    face.ny * half + face.uy * a + face.vy * b,
    face.nz * half + face.uz * a + face.vz * b
end

-- A step off the edge of a face lands one unit outside the cube. This folds it onto the
-- neighbouring face: the overflowing component goes back to +/-half and the point moves one unit
-- in from the face it left. Only steps along u or v are folded (the normal component never overflows).
function CubeSphere.wrap(face: Face, x: number, y: number, z: number, half: number): (number, number, number)
  local over = false
  if x > half then
    x, over = half, true
  elseif x < -half then
    x, over = -half, true
  end
  if y > half then
    y, over = half, true
  elseif y < -half then
    y, over = -half, true
  end
  if z > half then
    z, over = half, true
  elseif z < -half then
    z, over = -half, true
  end
  if over then
    if face.normalAxis == 1 then
      x -= face.nx
    elseif face.normalAxis == 2 then
      y -= face.ny
    else
      z -= face.nz
    end
  end
  return x, y, z
end

-- Unit direction of a lattice point (integers from -half to half, at least one of them +/-half).
function CubeSphere.direction(x: number, y: number, z: number, warp: { number }): (number, number, number)
  local wx = if x < 0 then -warp[1 - x] else warp[1 + x]
  local wy = if y < 0 then -warp[1 - y] else warp[1 + y]
  local wz = if z < 0 then -warp[1 - z] else warp[1 + z]
  local length = math.sqrt(wx * wx + wy * wy + wz * wz)
  return wx / length, wy / length, wz / length
end

-- Integer key of a lattice point, the same whichever face it is reached from.
function CubeSphere.latticeKey(x: number, y: number, z: number, half: number): number
  local span = 2 * half + 1
  return ((x + half) * span + (y + half)) * span + (z + half)
end

return table.freeze(CubeSphere)
