--!strict
--[[
  SeaMesh - Planet Generator
  Etapa 6 - Mallas, materiales y mar (shared)
]]

-- A clipped sea surface over the triangles of a terrain chunk. Bone motion fades at
-- shores and tile borders, keeping the shoreline and shared edges fixed.
local AssetService = game:GetService("AssetService")
local Sea = require(script.Parent.Sea)
local SeaMesh = {}
local BONE_CELLS = 8
export type BoneInfo = { name: string, bind: CFrame, point: Vector3, up: Vector3, weight: number }
export type Result = { mesh: EditableMesh, origin: Vector3, triangles: number, bones: { BoneInfo } }
-- For the coarse orbital mesh only, place clipped shore vertices on the rendered
-- terrain edge rather than the ideal sphere. Near tiles keep their original coast.
function SeaMesh.build(definition: any, data: any, shoreOnGround: boolean?): Result?
	if definition.sea.seaEnabled == 0 or definition.sea.seaLiquidType == 0 or data.minHeight >= 0 then
		return nil
	end
	local mesh = AssetService:CreateEditableMesh()
	if not mesh then
		error("Roblox no concedió memoria para la malla del mar")
	end
	local ok, result = pcall(function()
		local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
		local origin = Vector3.new(data.originX, data.originY, data.originZ)
		local settings = definition.sea
		local side = data.side
		local stride = if data.maxHeight < -math.max(5, data.cellSize * data.cellSize / definition.radius * 8)
			then math.max(1, data.cells / 8)
			else 1
		local cells = data.cells / stride
		local n = math.min(BONE_CELLS, cells)
		local boneIds = {}
		local boneInfo = {}
		local samples = {}
		local function read(i: number): any
			if samples[i] then
				return samples[i]
			end
			local original = math.floor(i / (cells + 1)) * stride * side + (i % (cells + 1)) * stride
			local p = original * 24
			local raw = origin
				+ Vector3.new(
					buffer.readf64(data.positions, p),
					buffer.readf64(data.positions, p + 8),
					buffer.readf64(data.positions, p + 16)
				)
			local sample = {
				point = raw.Unit * definition.radius,
				ground = raw,
				depth = -buffer.readf64(data.heights, original * 8),
				u = i % (cells + 1),
				v = math.floor(i / (cells + 1)),
				key = tostring(i),
			}
			samples[i] = sample
			return sample
		end
		for j = 0, n do
			for i = 0, n do
				local u, v = i * cells / n, j * cells / n
				local sample = read(math.round(v) * (cells + 1) + math.round(u))
				local localPoint = sample.point - origin
				local name = string.format("Sea_%d_%d", i, j)
				local edge = if i == 0 or j == 0 or i == n or j == n then 0 else 1
				local id = mesh:AddBone({ Name = name, CFrame = CFrame.new(localPoint), Virtual = false })
				table.insert(boneIds, id)
				table.insert(boneInfo, {
					name = name,
					bind = CFrame.new(localPoint),
					point = sample.point,
					up = sample.point.Unit,
					weight = edge * math.clamp(sample.depth / 8, 0, 1),
				})
			end
		end
		local verts, normals, colors = {}, {}, {}
		local count = 0
		local function ensure(v: any): (number, number, number)
			local key = v.key
			if verts[key] then
				return verts[key], normals[key], colors[key]
			end
			local id = mesh:AddVertex(v.point - origin)
			local color, alpha = Sea.appearance(settings, math.max(0, v.depth))
			local normal = mesh:AddNormal(v.point.Unit)
			local cid = mesh:AddColor(color, alpha)
			local x, y = math.clamp(v.u / cells * n, 0, n), math.clamp(v.v / cells * n, 0, n)
			local ix, iy = math.min(math.floor(x), n - 1), math.min(math.floor(y), n - 1)
			local tx, ty = x - ix, y - iy
			local a = iy * (n + 1) + ix + 1
			if v.depth <= 0 then
				-- Clipped shoreline vertices must stay fixed even when neighbouring bones
				-- sample deeper water. The first corner bone is stationary (edge weight 0).
				mesh:SetVertexBones(id, { boneIds[1] })
				mesh:SetVertexBoneWeights(id, { 1 })
			else
				mesh:SetVertexBones(id, { boneIds[a], boneIds[a + 1], boneIds[a + n + 1], boneIds[a + n + 2] })
				mesh:SetVertexBoneWeights(id, { (1 - tx) * (1 - ty), tx * (1 - ty), (1 - tx) * ty, tx * ty })
			end
			verts[key], normals[key], colors[key] = id, normal, cid
			return id, normal, cid
		end
		local function crossing(a: any, b: any): any
			if a.key > b.key then
				a, b = b, a
			end
			local t = a.depth / (a.depth - b.depth)
			local point = if shoreOnGround
				then a.ground:Lerp(b.ground, t)
				else a.point:Lerp(b.point, t).Unit * definition.radius
			return {
				point = point,
				depth = 0,
				u = a.u + (b.u - a.u) * t,
				v = a.v + (b.v - a.v) * t,
				key = a.key .. ":" .. b.key,
			}
		end
		local function triangle(a: any, b: any, c: any)
			local polygon = {}
			local input = { a, b, c }
			local previous = c
			for _, current in input do
				local inside, was = current.depth > 0, previous.depth > 0
				if inside ~= was then
					table.insert(polygon, crossing(previous, current))
				end
				if inside then
					table.insert(polygon, current)
				end
				previous = current
			end
			for k = 2, #polygon - 1 do
				local p, q, r = polygon[1], polygon[k], polygon[k + 1]
				if (q.point - p.point):Cross(r.point - p.point).Magnitude < 1e-8 then
					continue
				end
				local vi, ni, ci = ensure(p)
				local vj, nj, cj = ensure(q)
				local vk, nk, ck = ensure(r)
				local face = mesh:AddTriangle(vi, vj, vk)
				mesh:SetFaceNormals(face, { ni, nj, nk })
				mesh:SetFaceColors(face, { ci, cj, ck })
				count += 1
			end
		end
		-- Merge submerged interiors only. Keep EVERY boundary sample so neighbouring
		-- patches share edges, including at the coast. A fan preserves the bone grid.
		local function patch(x: number, y: number, size: number)
			local canMerge = size >= 4
			local minDepth = math.huge
			local minAlpha, maxAlpha = 1, 0
			local minColor, maxColor = Vector3.new(1, 1, 1), Vector3.zero
			if canMerge then
				for j = y, y + size do
					for i = x, x + size do
						local v = read(j * (cells + 1) + i)
						minDepth = math.min(minDepth, v.depth)
						local color, alpha = Sea.appearance(settings, math.max(0, v.depth))
						minAlpha = math.min(minAlpha, alpha)
						maxAlpha = math.max(maxAlpha, alpha)
						local rgb = Vector3.new(color.R, color.G, color.B)
						minColor = minColor:Min(rgb)
						maxColor = maxColor:Max(rgb)
					end
				end
				local chordMargin = (data.cellSize * stride * size) ^ 2 / definition.radius
				canMerge = minDepth > chordMargin + settings.seaWaveHeight
					and maxAlpha - minAlpha <= 0.08
					and (maxColor - minColor).Magnitude <= 0.08
			end
			if canMerge then
				local middle = read((y + size / 2) * (cells + 1) + x + size / 2)
				for i = 0, size - 1 do
					triangle(middle, read(y * (cells + 1) + x + i), read(y * (cells + 1) + x + i + 1))
					triangle(middle, read((y + i) * (cells + 1) + x + size), read((y + i + 1) * (cells + 1) + x + size))
					triangle(
						middle,
						read((y + size) * (cells + 1) + x + size - i),
						read((y + size) * (cells + 1) + x + size - i - 1)
					)
					triangle(middle, read((y + size - i) * (cells + 1) + x), read((y + size - i - 1) * (cells + 1) + x))
				end
			elseif size > 1 then
				local half = size / 2
				patch(x, y, half)
				patch(x + half, y, half)
				patch(x, y + half, half)
				patch(x + half, y + half, half)
			else
				local a = y * (cells + 1) + x
				triangle(read(a), read(a + 1), read(a + cells + 2))
				triangle(read(a), read(a + cells + 2), read(a + cells + 1))
			end
		end
		-- Larger smooth patches reduce ocean cost; the depth and colour checks above
		-- recursively retain the original grid wherever a larger fan is unsuitable.
		local block = math.min(8, cells)
		for y = 0, cells - 1, block do
			for x = 0, cells - 1, block do
				patch(x, y, block)
			end
		end
		-- Radial edge skirts cover the chord gap where ocean tiles use different grids.
		local skirt = math.max(0.05, (data.cellSize * stride) ^ 2 / definition.radius)
		local function edge(a: any, b: any)
			if a.depth <= 0 and b.depth <= 0 then
				return
			end
			if a.depth <= 0 then
				a = crossing(a, b)
			elseif b.depth <= 0 then
				b = crossing(a, b)
			end
			local ai, an, ac = ensure(a)
			local bi, bn, bc = ensure(b)
			local av = mesh:AddVertex(a.point - origin - a.point.Unit * skirt)
			local bv = mesh:AddVertex(b.point - origin - b.point.Unit * skirt)
			for _, v in { av, bv } do
				mesh:SetVertexBones(v, { boneIds[1] })
				mesh:SetVertexBoneWeights(v, { 1 })
			end
			local f = mesh:AddTriangle(ai, av, bi)
			mesh:SetFaceNormals(f, { an, an, bn })
			mesh:SetFaceColors(f, { ac, ac, bc })
			f = mesh:AddTriangle(bi, av, bv)
			mesh:SetFaceNormals(f, { bn, an, bn })
			mesh:SetFaceColors(f, { bc, ac, bc })
			count += 2
		end
		for i = 0, cells - 1 do
			edge(read(i), read(i + 1))
			edge(read((i + 1) * (cells + 1) + cells), read(i * (cells + 1) + cells))
			edge(read(cells * (cells + 1) + i + 1), read(cells * (cells + 1) + i))
			edge(read(i * (cells + 1)), read((i + 1) * (cells + 1)))
		end
		if count == 0 then
			return nil
		end
		-- A clipped coast has different bounds from its terrain owner. Centre the sea's
		-- vertices and bind poses together so the MeshPart pivot cannot offset the shore.
		local ids = mesh:GetVertices()
		local low = Vector3.new(math.huge, math.huge, math.huge)
		local high = Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, id in ids do
			local p = mesh:GetPosition(id)
			low = low:Min(p)
			high = high:Max(p)
		end
		local offset = (low + high) * 0.5
		for _, id in ids do
			mesh:SetPosition(id, mesh:GetPosition(id) - offset)
		end
		for i, info in boneInfo do
			info.bind = CFrame.new(info.bind.Position - offset)
			mesh:SetBoneCFrame(boneIds[i], info.bind)
		end
		return { mesh = mesh, origin = center + origin + offset, triangles = count, bones = boneInfo }
	end)
	if not ok or result == nil then
		mesh:Destroy()
	end
	if not ok then
		error(result)
	end
	return result
end
return table.freeze(SeaMesh)
