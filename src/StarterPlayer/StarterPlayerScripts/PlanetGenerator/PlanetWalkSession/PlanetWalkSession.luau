--!strict
--[[
  PlanetWalkSession - Planet Generator
  Etapa 10 - Caminar y nadar (player)
]]

-- Opt-in Phase 5c walk test. Owns input, motor, camera, and the return to the
-- previous position. PlanetLab owns the button and the quadtree lifecycle.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local PlanetField = require(ReplicatedStorage.PlanetGenerator.PlanetField)
local PlanetWalkMotor = require(script.Parent.PlanetWalkMotor)
local PlanetWalkCamera = require(script.Parent.PlanetWalkCamera)
local SeaRenderer = require(script.Parent.SeaRenderer)
local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("PlanetGenerator"):WaitForChild("Config"))
local WalkInput = require(script.Parent:WaitForChild("WalkInput"))
local input = WalkInput.new()
local WALK_ATTRIBUTE = Config.Attributes.PlanetWalkActive
local PlanetWalkSession = {}
PlanetWalkSession.__index = PlanetWalkSession

function PlanetWalkSession.new(lod: any, menuOpen: () -> boolean, report: (string) -> ())
	return setmetatable({
		lod = lod,
		menuOpen = menuOpen,
		report = report,
		focus = nil,
		running = false,
		active = false,
		motor = nil,
		camera = nil,
		original = nil,
		character = nil,
		root = nil,
		watch = nil,
	}, PlanetWalkSession)
end

local function tangent(vector: Vector3, up: Vector3): Vector3
	local projected = vector - up * vector:Dot(up)
	if projected.Magnitude < 1e-4 then
		return Vector3.zero
	end
	return projected.Unit
end

function PlanetWalkSession:stop(reason: string?)
	if not self.running then
		return
	end
	self.running = false
	self.active = false
	self.focus = nil
	if self.watch then
		self.watch:Disconnect()
		self.watch = nil
	end
	input:setEnabled(false)
	if self.camera then
		self.camera:stop()
		self.camera = nil
	end
	if self.motor then
		self.motor:stop()
		self.motor = nil
	end
	player:SetAttribute(WALK_ATTRIBUTE, false)
	local root = self.root
	local original = self.original
	self.root = nil
	self.original = nil
	if
		root
		and original
		and root.Parent == self.character
		and player:GetAttribute(Config.Attributes.FlightActive) ~= true
		and player:GetAttribute(Config.Attributes.FreecamActive) ~= true
	then
		root.CFrame = original.pose
		root.AssemblyLinearVelocity = original.velocity
	end
	self.character = nil
	if reason then
		self.report(reason)
	end
end

function PlanetWalkSession:start(): boolean
	if self.running or not self.lod.running then
		return false
	end
	if
		player:GetAttribute(Config.Attributes.FlightActive) == true
		or player:GetAttribute(Config.Attributes.FreecamActive) == true
	then
		self.report("Sal de la nave o de la cámara libre antes de caminar.")
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or humanoid.SeatPart then
		self.report("Necesitas un personaje de pie para caminar.")
		return false
	end
	self.character, self.root = character, root
	self.running = true
	local definition = self.lod.definition
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local height = PlanetField.heightAt(definition, 0, 1, 0)
	local target = center + Vector3.yAxis * (definition.radius + height + 10)
	self.focus = target
	self.report("Preparando el suelo bajo el punto de descenso… Pulsa el botón otra vez para cancelar.")
	task.spawn(function()
		local started = os.clock()
		while self.running and self.lod.running and root.Parent == character and humanoid.Health > 0 do
			local hit = self.lod:contact(target)
			if hit then
				local foot = humanoid.HipHeight + root.Size.Y / 2
				self.original = { pose = root.CFrame, velocity = root.AssemblyLinearVelocity }
				root.CFrame = CFrame.new(hit.point + Vector3.yAxis * (foot + 0.05)) * root.CFrame.Rotation
				root.AssemblyLinearVelocity = Vector3.zero
				local function contact(position: Vector3)
					return self.lod:contact(position)
				end
				local function readInput(): (Vector3, boolean, boolean)
					if self.menuOpen() then
						return Vector3.zero, false, false
					end
					local raw = input:move()
					if typeof(raw) ~= "Vector2" then
						raw = Vector2.zero
					end
					local radial = (root.Position - center).Unit
					local view = Workspace.CurrentCamera.CFrame
					local right = tangent(view.RightVector, radial)
					local forward = tangent(view.LookVector, radial)
					return right * raw.X + forward * raw.Y, input:jump(), input:dive()
				end
				local motor = PlanetWalkMotor.new(definition, contact, character, readInput, {
					restorePose = false,
					maxWalkableSlopeDegrees = 50,
					slideSpeed = 20,
					slideAcceleration = 25,
					slideSteer = 0.35,
					surfaceOffset = function(position: Vector3, hit: any): number
						return SeaRenderer.surfaceOffset(definition, hit, position)
					end,
				})
				if not motor:start() then
					self:stop("No se pudo iniciar el motor sobre el suelo preparado.")
					return
				end
				self.motor = motor
				player:SetAttribute(WALK_ATTRIBUTE, true)
				local camera = PlanetWalkCamera.new(definition, root, function(): Vector2
					if self.menuOpen() then
						return Vector2.zero
					end
					local look = input:look()
					return if typeof(look) == "Vector2" then look else Vector2.zero
				end, { contact = contact })
				if not camera:start() then
					self:stop("No se pudo iniciar la cámara planetaria.")
					return
				end
				self.camera = camera
				input:setEnabled(true)
				self.focus = nil
				self.active = true
				self.watch = RunService.Heartbeat:Connect(function()
					if
						not self.lod.running
						or not motor.running
						or not camera.running
						or player:GetAttribute(Config.Attributes.FlightActive) == true
						or player:GetAttribute(Config.Attributes.FreecamActive) == true
						or player.Character ~= character
						or humanoid.Health <= 0
					then
						self:stop("Caminata planetaria detenida.")
					end
				end)
				self.report(
					"Recorrido activo: WASD para moverte, Espacio para saltar/subir en agua y Ctrl para bajar. F6 permite salir."
				)
				return
			end
			if os.clock() - started > 45 then
				self:stop("No hubo suelo listo en 45 s. Revisa la carga del quadtree.")
				return
			end
			task.wait(0.1)
		end
		if self.running then
			self:stop("Caminata cancelada al parar el planeta o cambiar de personaje.")
		end
	end)
	return true
end

return PlanetWalkSession
