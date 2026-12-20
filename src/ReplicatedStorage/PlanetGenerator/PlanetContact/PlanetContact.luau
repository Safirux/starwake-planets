--!strict
--[[
  PlanetContact - Planet Generator
  Etapa 10 - Caminar y nadar (shared)
]]

-- Phase 5a: radial contact with the same two triangles MeshBuilder draws for a chunk.
-- This module only reads cached chunk data; it does not move characters or alter cameras.
local CubeSphere = require(script.Parent.CubeSphere)
local PlanetContact = {}
export type Hit = { point: Vector3, normal: Vector3, radius: number, clearance: number, key: string }
local QUARTER = math.pi / 4

local function vertex(data: any, index: number): Vector3
	local off = index * 24
	return Vector3.new(
		data.originX + buffer.readf64(data.positions, off),
		data.originY + buffer.readf64(data.positions, off + 8),
		data.originZ + buffer.readf64(data.positions, off + 16)
	)
end

local function triangle(direction: Vector3, a: Vector3, b: Vector3, c: Vector3): (number?, Vector3?)
	local ab, ac = b - a, c - a
	local normal = ab:Cross(ac)
	local divisor = normal:Dot(direction)
	if divisor <= 1e-9 then
		return nil, nil
	end
	local distance = normal:Dot(a) / divisor
	if distance <= 0 then
		return nil, nil
	end
	local p = direction * distance
	local ap = p - a
	local d00, d01, d11 = ab:Dot(ab), ab:Dot(ac), ac:Dot(ac)
	local d20, d21 = ap:Dot(ab), ap:Dot(ac)
	local det = d00 * d11 - d01 * d01
	if det <= 1e-9 then
		return nil, nil
	end
	local v = (d11 * d20 - d01 * d21) / det
	local w = (d00 * d21 - d01 * d20) / det
	if v < -1e-4 or w < -1e-4 or v + w > 1 + 1e-4 then
		return nil, nil
	end
	return distance, normal.Unit
end

-- position is in world studs. Nil means this chunk does not cover its direction.
function PlanetContact.onChunk(definition: any, data: any, position: Vector3): Hit?
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local relative = position - center
	local length = relative.Magnitude
	if length <= 0 then
		return nil
	end
	local direction = relative / length
	local address = data.address
	local face = CubeSphere.FACES[address.face]
	local forward = direction.X * face.nx + direction.Y * face.ny + direction.Z * face.nz
	if forward <= 0 then
		return nil
	end
	local u = (direction.X * face.ux + direction.Y * face.uy + direction.Z * face.uz) / forward
	local v = (direction.X * face.vx + direction.Y * face.vy + direction.Z * face.vz) / forward
	local half = 2 ^ address.level * data.cells / 2
	local gx = (math.atan(u) / QUARTER + 1) * half - address.x * data.cells
	local gy = (math.atan(v) / QUARTER + 1) * half - address.y * data.cells
	local cells = data.cells
	if gx < -1e-4 or gy < -1e-4 or gx > cells + 1e-4 or gy > cells + 1e-4 then
		return nil
	end
	local ix = math.clamp(math.floor(gx), 0, cells - 1)
	local iy = math.clamp(math.floor(gy), 0, cells - 1)
	local closest: number? = nil
	local bestNormal: Vector3? = nil
	local side = cells + 1
	-- Neighbour cells account for rounding at boundaries and curved triangle edges.
	for row = math.max(0, iy - 1), math.min(cells - 1, iy + 1) do
		for column = math.max(0, ix - 1), math.min(cells - 1, ix + 1) do
			local a = row * side + column
			local pa, pb, pc, pd =
				vertex(data, a), vertex(data, a + 1), vertex(data, a + side + 1), vertex(data, a + side)
			for _, pair in { { pa, pb, pc }, { pa, pc, pd } } do
				local radius, normal = triangle(direction, pair[1], pair[2], pair[3])
				if radius and (not closest or radius > closest) then
					closest, bestNormal = radius, normal
				end
			end
		end
	end
	if not closest or not bestNormal then
		return nil
	end
	return {
		point = center + direction * closest,
		normal = bestNormal,
		radius = closest,
		clearance = length - closest,
		key = address.key,
	}
end
-- Finds the finest visible surface containing the radial direction. A missing cache entry
-- is skipped: this query never generates terrain on the movement frame.
function PlanetContact.fromVisible(
	definition: any,
	position: Vector3,
	minLevel: number,
	maxLevel: number,
	getData: (any, number) -> any?
): Hit?
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local relative = position - center
	if relative.Magnitude <= 0 then
		return nil
	end
	local direction = relative.Unit
	local dominant = math.max(math.abs(direction.X), math.abs(direction.Y), math.abs(direction.Z))
	for level = maxLevel, minLevel, -1 do
		local side = 2 ^ level
		for _, face in CubeSphere.FACES do
			local forward = direction.X * face.nx + direction.Y * face.ny + direction.Z * face.nz
			-- Check both faces at a cube edge; the projection of either can exceed 1 slightly.
			if forward > 0 and forward >= dominant * 0.998 then
				local u = (direction.X * face.ux + direction.Y * face.uy + direction.Z * face.uz) / forward
				local v = (direction.X * face.vx + direction.Y * face.vy + direction.Z * face.vz) / forward
				if math.abs(u) <= 1.002 and math.abs(v) <= 1.002 then
					local sx = (math.atan(u) / QUARTER + 1) * side / 2
					local sy = (math.atan(v) / QUARTER + 1) * side / 2
					local x = math.clamp(math.floor(sx), 0, side - 1)
					local y = math.clamp(math.floor(sy), 0, side - 1)
					-- Adjacent chunks are considered at an exact edge and at triangle rounding margins.
					local xs = { x }
					local ys = { y }
					local margin = 1 / 4 -- fraction of one cell at 32 cells per side
					if sx - x < margin / 32 and x > 0 then
						table.insert(xs, x - 1)
					end
					if x + 1 - sx < margin / 32 and x + 1 < side then
						table.insert(xs, x + 1)
					end
					if sy - y < margin / 32 and y > 0 then
						table.insert(ys, y - 1)
					end
					if y + 1 - sy < margin / 32 and y + 1 < side then
						table.insert(ys, y + 1)
					end
					for _, cy in ys do
						for _, cx in xs do
							local address = {
								face = face.id,
								level = level,
								x = cx,
								y = cy,
								key = string.format("%d/%d/%d/%d", face.id, level, cx, cy),
							}
							local cells = 32
							while cells >= 4 do
								if level ~= minLevel and cells < 32 then
									break
								end
								local data = getData(address, cells)
								if data then
									local hit = PlanetContact.onChunk(definition, data, position)
									if hit then
										return hit
									end
								end
								cells /= 2
							end
						end
					end
				end
			end
		end
	end
	return nil
end
return table.freeze(PlanetContact)
