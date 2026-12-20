--!strict
--[[
  DistantBodyGeometry - Planet Generator
  Etapa 11 - Orbita y cuerpos lejanos (player)
]]

-- Phase 10b.2c: low-detail ground and clipped sea from the same deterministic samples.
-- The model is unparented; the caller chooses when to display and release it.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator")
local Geometry = require(Shared:WaitForChild("OrbitalGeometry"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local SeaMesh = require(Shared:WaitForChild("SeaMesh"))

local DistantBodyGeometry = {}
DistantBodyGeometry.CELLS = 8
DistantBodyGeometry.TRIANGLES = 6 * DistantBodyGeometry.CELLS ^ 2 * 2

local function buildSea(definition, original, center: Vector3, sceneScale: number)
	local seaOk, result = pcall(SeaMesh.build, definition, original, true)
	if not seaOk then
		return nil, tostring(result)
	end
	if not result then
		return nil, nil
	end
	local mesh = result.mesh
	local made = nil
	local ok, reason = pcall(function()
		for _, vertex in mesh:GetVertices() do
			mesh:SetPosition(vertex, mesh:GetPosition(vertex) * sceneScale)
		end
		for _, bone in mesh:GetBones() do
			local bind = mesh:GetBoneCFrame(bone)
			mesh:SetBoneCFrame(bone, CFrame.new(bind.Position * sceneScale) * bind.Rotation)
		end
		local content, bakeError = MeshBuilder.bake(mesh)
		if not content then
			error(bakeError or "Sea bake failed")
		end
		local part, makeError = MeshBuilder.makePart(content)
		if not part then
			error(makeError or "Sea part failed")
		end
		made = part
		part.Name = "Sea_" .. original.address.key
		part.CFrame = CFrame.new(
			center * sceneScale
				+ (result.origin - Vector3.new(definition.centerX, definition.centerY, definition.centerZ))
					* sceneScale
		)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.DoubleSided = true
		part.Material = if definition.sea.seaLiquidType == 2 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = Color3.new(1, 1, 1)
		part.Transparency = 0.02
		part.Reflectance = if definition.sea.seaLiquidType == 2 then 0 else definition.sea.seaReflectance
	end)
	mesh:Destroy()
	if not ok then
		if made then
			made:Destroy()
		end
		return nil, tostring(reason)
	end
	return made, nil
end

function DistantBodyGeometry.build(definition, center: Vector3, sceneScale: number)
	assert(sceneScale > 0 and sceneScale < 1, "Invalid distant scene scale")
	local model = Instance.new("Model")
	model.Name = "DistantBody"
	local relativeScale = sceneScale / Geometry.scaleOf(definition)
	for face = 1, Geometry.FACE_COUNT do
		local ok, ground, water, reason = pcall(function()
			local data, original = Geometry.face(definition, face, DistantBodyGeometry.CELLS)
			local part, err = MeshBuilder.buildPart(definition, data, "biomes")
			if not part then
				return nil, nil, err
			end
			part.Name = "Face_" .. face
			part.Size *= relativeScale
			part.CFrame =
				CFrame.new(center * sceneScale + Vector3.new(data.originX, data.originY, data.originZ) * relativeScale)
			part.Material = Enum.Material.SmoothPlastic
			part.CastShadow = false
			local sea, seaError = buildSea(definition, original, center, sceneScale)
			if seaError then
				part:Destroy()
				return nil, nil, seaError
			end
			return part, sea, nil
		end)
		if not ok or not ground then
			model:Destroy()
			return nil, if ok then reason or "No distant face" else tostring(ground)
		end
		ground.Parent = model
		if water then
			water.Parent = model
		end
		task.wait()
	end
	return model, nil
end

return table.freeze(DistantBodyGeometry)
