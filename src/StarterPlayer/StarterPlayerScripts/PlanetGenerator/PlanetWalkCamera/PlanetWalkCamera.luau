--!strict
--[[
  PlanetWalkCamera - Planet Generator
  Etapa 10 - Caminar y nadar (player)
]]

-- Optional planet-up camera. The caller enables it only while the shoulder camera yields.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local PlanetWalkCamera = {}
PlanetWalkCamera.__index = PlanetWalkCamera

local function tangent(vector: Vector3, up: Vector3): Vector3
	local flat = vector - up * vector:Dot(up)
	if flat.Magnitude < 1e-4 then
		local other = if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		flat = other - up * other:Dot(up)
	end
	return flat.Unit
end

-- readLook() returns cursor velocity in pixels/second from the Input Action System;
-- it may return zero while a menu is open.
function PlanetWalkCamera.new(definition: any, root: BasePart, readLook: () -> Vector2, options: any?)
	assert(typeof(readLook) == "function", "PlanetWalkCamera needs a look provider")
	return setmetatable({
		definition = definition,
		root = root,
		readLook = readLook,
		options = options or {},
		running = false,
		forward = Vector3.zAxis,
		pitch = 0,
		camera = nil,
		saved = nil,
		connection = nil,
	}, PlanetWalkCamera)
end

function PlanetWalkCamera:start(): boolean
	if self.running or not RunService:IsClient() or not self.root.Parent then
		return false
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return false
	end
	local def = self.definition
	local up = (self.root.Position - Vector3.new(def.centerX, def.centerY, def.centerZ)).Unit
	self.saved =
		{ type = camera.CameraType, subject = camera.CameraSubject, cframe = camera.CFrame, fov = camera.FieldOfView }
	self.forward = tangent(camera.CFrame.LookVector, up)
	self.pitch = math.asin(math.clamp(camera.CFrame.LookVector:Dot(up), -0.9, 0.9))
	self.camera = camera
	camera.CameraType = Enum.CameraType.Scriptable
	self.running = true
	self.connection = RunService.RenderStepped:Connect(function(dt)
		self:step(dt)
	end)
	return true
end

function PlanetWalkCamera:step(dt: number)
	if not self.running then
		return
	end
	local camera = self.camera
	if not camera or not self.root.Parent then
		self:stop()
		return
	end
	local def = self.definition
	local radial = self.root.Position - Vector3.new(def.centerX, def.centerY, def.centerZ)
	if radial.Magnitude < 1 then
		return
	end
	local up = radial.Unit
	local delta = self.readLook()
	if typeof(delta) ~= "Vector2" then
		delta = Vector2.zero
	end
	delta *= math.clamp(dt, 0, 0.1)
	local sensitivity = self.options.sensitivity or 0.0025
	self.forward = tangent(CFrame.fromAxisAngle(up, -delta.X * sensitivity):VectorToWorldSpace(self.forward), up)
	self.pitch = math.clamp(self.pitch - delta.Y * sensitivity, -math.rad(75), math.rad(75))
	local look = (self.forward * math.cos(self.pitch) + up * math.sin(self.pitch)).Unit
	local height = self.options.height or 1.5
	local distance = self.options.distance or 9
	local target = self.root.Position + up * height
	local cameraPosition = target - look * distance
	-- The camera may move across a hill while following a walking character.
	local hit = self.options.contact and self.options.contact(cameraPosition)
	if hit then
		local center = Vector3.new(def.centerX, def.centerY, def.centerZ)
		local radius = (cameraPosition - center).Magnitude
		if radius < hit.radius + 1.5 then
			cameraPosition = center + (cameraPosition - center).Unit * (hit.radius + 1.5)
		end
	end
	camera.CFrame = CFrame.lookAt(cameraPosition, target, up)
end

function PlanetWalkCamera:stop()
	if not self.running then
		return
	end
	self.running = false
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
	local camera = self.camera
	local saved = self.saved
	self.camera = nil
	self.saved = nil
	if camera and saved and camera.Parent then
		camera.CameraType = saved.type
		camera.CameraSubject = saved.subject
		camera.FieldOfView = saved.fov
	end
end

return PlanetWalkCamera
