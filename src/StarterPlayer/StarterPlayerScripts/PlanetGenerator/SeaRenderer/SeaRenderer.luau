--!strict
--[[
  SeaRenderer - Planet Generator
  Etapa 8 - Quadtree y anillo (player)
]]

-- Client sea lifecycle, shared by the lab's generators. Each tile follows its terrain
-- owner, including sealed-ring reassignment, visibility changes, cancellation and disposal.
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator")
local Sea = require(Shared.Sea)
local CubeSphere = require(Shared.CubeSphere)
local SeaMesh = require(Shared.SeaMesh)
local MeshBuilder = require(Shared.MeshBuilder)
local MeshBudget = require(script.Parent.MeshBudget)
local SeaRenderer = {}
local entries: { [MeshPart]: any } = {}
local byKey: { [string]: { [MeshPart]: any } } = {}
local QUARTER = math.pi / 4
local busy = false
local started = false
local elapsed = 0
local waterTriangles = 0
local baked = 0
local failed = 0
local lastProblem = ""
local animate = {}
local MAX_WATER_TRIANGLES = 180000
local function visible(e: any): boolean
	return e.source.Parent ~= nil
		and e.source:IsDescendantOf(workspace)
		and e.source.Transparency < 1
		and e.source.LocalTransparencyModifier < 1
end
local function joining(e: any): boolean
	return e.joining == true and not visible(e) and (e.prepareUntil or 0) > os.clock()
end
local function fits(e: any, triangles: number): boolean
	local coverage = visible(e) or joining(e)
	-- Refinements leave room for newly exposed ocean and coarsening transitions.
	return waterTriangles + triangles <= MAX_WATER_TRIANGLES * (if coverage then 1 else 0.85)
		and MeshBudget.canReserveBaked(triangles, nil, coverage)
end
local function release(e: any)
	if e.part then
		e.part:Destroy()
		e.part = nil
	end
	if e.triangles > 0 then
		waterTriangles -= e.triangles
		MeshBudget.releaseBaked(e.triangles)
		e.triangles = 0
	end
	e.bones = {}
end
local function remove(source: MeshPart)
	local e = entries[source]
	if not e then
		return
	end
	entries[source] = nil
	e.cancelled = true
	local group = byKey[e.data.address.key]
	if group then
		group[source] = nil
		if next(group) == nil then
			byKey[e.data.address.key] = nil
		end
	end
	release(e)
	for _, c in e.connections do
		c:Disconnect()
	end
end
local function build(e: any)
	local mesh: EditableMesh? = nil
	local reserved = 0
	local part: MeshPart? = nil
	local ok, problem = pcall(function()
		local result = SeaMesh.build(e.definition, e.data)
		if not result then
			e.empty = true
			return
		end
		mesh = result.mesh
		e.requiredTriangles = result.triangles
		if not fits(e, result.triangles) or not MeshBudget.reserveBaked(result.triangles, visible(e) or joining(e)) then
			return
		end
		reserved = result.triangles
		waterTriangles += reserved
		local content, err = MeshBuilder.bake(result.mesh)
		if not content then
			error(err or "No se pudo hornear el mar")
		end
		result.mesh:Destroy()
		mesh = nil
		if e.cancelled then
			return
		end
		local made, partError = MeshBuilder.makePart(content)
		if not made then
			error(partError or "No se pudo crear el mar")
		end
		part = made
		if e.cancelled or e.source.Parent == nil then
			return
		end
		made.Name = "Sea_" .. e.data.address.key
		made.Anchored = true
		made.CanCollide = false
		made.CanQuery = false
		made.CanTouch = false
		made.CastShadow = false
		made.DoubleSided = true
		made.Material = if e.definition.sea.seaLiquidType == 2 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		made.Color = Color3.new(1, 1, 1)
		made.Transparency = 0.02
		made.Reflectance = if e.definition.sea.seaLiquidType == 2 then 0 else e.definition.sea.seaReflectance
		made.CFrame = CFrame.new(result.origin)
		made:SetAttribute("SeaChunk", e.data.address.key)
		made.LocalTransparencyModifier = if visible(e) then e.source.LocalTransparencyModifier else 1
		made.Parent = e.source.Parent
		local bones = {}
		for _, info in result.bones do
			local b = made:FindFirstChild(info.name, true)
			if not b then
				local created = Instance.new("Bone")
				created.Name = info.name
				created.CFrame = info.bind
				created.Parent = made
				b = created
			end
			if b:IsA("Bone") then
				table.insert(bones, { bone = b, info = info })
			end
		end
		e.part = made
		e.triangles = reserved
		e.bones = bones
		reserved = 0
		part = nil
		baked += 1
	end)
	if mesh then
		mesh:Destroy()
	end
	if part then
		part:Destroy()
	end
	if reserved > 0 then
		waterTriangles -= reserved
		MeshBudget.releaseBaked(reserved)
	end
	MeshBudget.releaseLive()
	if not ok then
		failed += 1
		lastProblem = tostring(problem)
		if failed <= 3 then
			warn("[Planets][Sea] " .. lastProblem)
		end
	end
	e.retryAt = os.clock() + 1
	busy = false
end
local function update()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local pending = {}
	local nearby = {}
	for source, e in entries do
		if e.cancelled then
			continue
		end
		if visible(e) or (e.prepareUntil or 0) > os.clock() then
			e.hiddenAt = nil
			local distance = (source.Position - eye).Magnitude
			if e.part then
				e.part.LocalTransparencyModifier = if visible(e) then e.source.LocalTransparencyModifier else 1
				if distance < e.definition.sea.seaWaveDistance then
					table.insert(nearby, { entry = e, distance = distance })
				end
			elseif not e.empty and os.clock() >= e.retryAt then
				table.insert(pending, { entry = e, distance = distance, shown = visible(e), join = joining(e) })
			end
		else
			if e.part then
				e.part.LocalTransparencyModifier = 1
			end
			e.hiddenAt = e.hiddenAt or os.clock()
			if e.part and os.clock() - e.hiddenAt > 2 then
				release(e)
			end
		end
	end
	table.sort(nearby, function(a, b)
		return a.distance < b.distance
	end)
	local nextAnimate = {}
	for i = 1, math.min(16, #nearby) do
		nextAnimate[nearby[i].entry] = true
	end
	for e in animate do
		if not nextAnimate[e] then
			for _, pair in e.bones do
				pair.bone.Transform = CFrame.identity
			end
		end
	end
	animate = nextAnimate
	if busy or #pending == 0 then
		return
	end
	table.sort(pending, function(a, b)
		if a.join ~= b.join then
			return a.join
		end
		if a.shown ~= b.shown then
			return a.shown
		end
		return a.distance < b.distance
	end)
	local chosen = nil
	for _, candidate in pending do
		local required = candidate.entry.requiredTriangles
		if required == nil or fits(candidate.entry, required) then
			chosen = candidate.entry
			break
		end
	end
	if not chosen or waterTriangles >= MAX_WATER_TRIANGLES or not MeshBudget.acquireLive() then
		return
	end
	busy = true
	task.spawn(build, chosen)
end
local function start()
	if started then
		return
	end
	started = true
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 0.05 then
			elapsed = 0
			update()
		end
	end)
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local time = workspace:GetServerTimeNow()
		for e in animate do
			if e.cancelled or not e.part or not visible(e) then
				continue
			end
			local s = e.definition.sea
			local distance = (e.source.Position - camera.CFrame.Position).Magnitude
			local fade = math.clamp((s.seaWaveDistance - distance) / (s.seaWaveDistance * 0.3), 0, 1)
			for _, pair in e.bones do
				local info = pair.info
				local height = Sea.wave(s, info.point, time, e.definition.seed) * info.weight * fade
				pair.bone.Transform = CFrame.new(info.up * height)
			end
		end
	end)
end
function SeaRenderer.unregister(source: MeshPart)
	remove(source)
end
function SeaRenderer.register(source: MeshPart, definition: any, data: any)
	remove(source)
	if definition.sea.seaEnabled == 0 or definition.sea.seaLiquidType == 0 or data.minHeight >= 0 then
		return
	end
	start()
	-- Retain only the geometry needed for the water; material weights and colours remain in the terrain cache.
	local geometry = {
		address = data.address,
		side = data.side,
		cells = data.cells,
		minHeight = data.minHeight,
		maxHeight = data.maxHeight,
		cellSize = data.cellSize,
		positions = data.positions,
		heights = data.heights,
		originX = data.originX,
		originY = data.originY,
		originZ = data.originZ,
	}
	local e = {
		source = source,
		definition = definition,
		data = geometry,
		part = nil,
		triangles = 0,
		bones = {},
		connections = {},
		cancelled = false,
		empty = false,
		retryAt = 0,
	}
	entries[source] = e
	local key = data.address.key
	byKey[key] = byKey[key] or {}
	byKey[key][source] = e
	local function sync()
		if e.part then
			e.part.LocalTransparencyModifier = if visible(e) then e.source.LocalTransparencyModifier else 1
			if source.Parent then
				e.part.Parent = source.Parent
			end
		end
	end
	table.insert(e.connections, source:GetPropertyChangedSignal("Transparency"):Connect(sync))
	table.insert(e.connections, source:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(sync))
	table.insert(e.connections, source.AncestryChanged:Connect(sync))
	table.insert(
		e.connections,
		source.Destroying:Connect(function()
			remove(source)
		end)
	)
end
-- Radial displacement of the *animated visible* sea at one ground contact.
-- Uses the same bone samples and bilinear weights as SeaMesh. Missing/hidden
-- or unanimated water contributes zero (mean level), not a fabricated wave.
function SeaRenderer.surfaceOffset(definition: any, hit: any, position: Vector3): number
	if not hit or not hit.key or not workspace.CurrentCamera then
		return 0
	end
	local group = byKey[hit.key]
	if not group then
		return 0
	end
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local radial = position - center
	if radial.Magnitude < 1 then
		return 0
	end
	local direction = radial.Unit
	for _, e in group do
		if
			e.cancelled
			or not e.part
			or not visible(e)
			or not animate[e]
			or e.definition.identity ~= definition.identity
		then
			continue
		end
		local distance = (e.source.Position - workspace.CurrentCamera.CFrame.Position).Magnitude
		local s = definition.sea
		if distance >= s.seaWaveDistance then
			continue
		end
		local address = e.data.address
		local face = CubeSphere.FACES[address.face]
		local forward = direction.X * face.nx + direction.Y * face.ny + direction.Z * face.nz
		if forward <= 0 then
			continue
		end
		local u = (direction.X * face.ux + direction.Y * face.uy + direction.Z * face.uz) / forward
		local v = (direction.X * face.vx + direction.Y * face.vy + direction.Z * face.vz) / forward
		local half = 2 ^ address.level * e.data.cells / 2
		local gx = (math.atan(u) / QUARTER + 1) * half - address.x * e.data.cells
		local gy = (math.atan(v) / QUARTER + 1) * half - address.y * e.data.cells
		if gx < 0 or gy < 0 or gx > e.data.cells or gy > e.data.cells then
			continue
		end
		local n = math.round(math.sqrt(#e.bones)) - 1
		if n < 1 or (n + 1) ^ 2 ~= #e.bones then
			continue
		end
		local x, y = gx / e.data.cells * n, gy / e.data.cells * n
		local ix, iy = math.min(math.floor(x), n - 1), math.min(math.floor(y), n - 1)
		local tx, ty = x - ix, y - iy
		local a = iy * (n + 1) + ix + 1
		local fade = math.clamp((s.seaWaveDistance - distance) / (s.seaWaveDistance * 0.3), 0, 1)
		local time = workspace:GetServerTimeNow()
		local function height(index: number): number
			local info = e.bones[index].info
			return Sea.wave(s, info.point, time, definition.seed) * info.weight * fade
		end
		return (
			(1 - tx) * (1 - ty) * height(a)
			+ tx * (1 - ty) * height(a + 1)
			+ (1 - tx) * ty * height(a + n + 1)
			+ tx * ty * height(a + n + 2)
		)
	end
	return 0
end

-- Called while terrain still shows the previous LOD. Dry chunks are ready immediately.
function SeaRenderer.ready(source: MeshPart, isJoin: boolean?): boolean
	local e = entries[source]
	if not e then
		return true
	end
	e.prepareUntil = os.clock() + 1
	e.joining = isJoin == true
	return e.part ~= nil or e.empty
end
function SeaRenderer.stats(): any
	local shown, pending, bones, detailPending, budgetBlocked = 0, 0, 0, 0, 0
	for _, e in entries do
		local shownSource = visible(e)
		local wanted = shownSource or (e.prepareUntil or 0) > os.clock()
		if shownSource and e.part then
			shown += 1
			bones += #e.bones
		end
		if wanted and not e.part and not e.empty then
			if shownSource then
				pending += 1
			else
				detailPending += 1
			end
			local required = e.requiredTriangles
			if required and not fits(e, required) then
				budgetBlocked += 1
			end
		end
	end
	return {
		shown = shown,
		pending = pending,
		detailPending = detailPending,
		budgetBlocked = budgetBlocked,
		triangles = waterTriangles,
		baked = baked,
		failed = failed,
		bones = bones,
		lastProblem = lastProblem,
	}
end
return SeaRenderer
