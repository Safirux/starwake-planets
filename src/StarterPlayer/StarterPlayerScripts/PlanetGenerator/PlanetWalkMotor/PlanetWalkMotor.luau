--!strict
--[[
  PlanetWalkMotor - Planet Generator
  Etapa 10 - Caminar y nadar (player)
]]

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator"):WaitForChild("Config"))
-- Phase 5c: opt-in radial character motor. The caller owns input and camera integration.
-- Only start() changes the character; stop() restores every state it changed.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local PlanetKinematics = require(game.ReplicatedStorage.PlanetGenerator.PlanetKinematics)
local PlanetSwim = require(game.ReplicatedStorage.PlanetGenerator.PlanetSwim)

local PlanetWalkMotor = {}
PlanetWalkMotor.__index = PlanetWalkMotor

local function orientation(up: Vector3, preferred: Vector3, previous: Vector3): CFrame
	local forward = preferred - up * preferred:Dot(up)
	if forward.Magnitude < 1e-4 then
		forward = previous - up * previous:Dot(up)
	end
	if forward.Magnitude < 1e-4 then
		local axis = if math.abs(up.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		forward = axis - up * axis:Dot(up)
	end
	return CFrame.lookAt(Vector3.zero, forward.Unit, up)
end

-- contact(position) -> PlanetContact.Hit?; readInput() -> (world movement, jump).
-- Explicit input injection keeps the motor independent of ship and camera bindings.
function PlanetWalkMotor.new(
	definition: any,
	contact: (Vector3) -> any?,
	character: Model,
	readInput: () -> (Vector3, boolean, boolean),
	options: any?
)
	assert(
		typeof(contact) == "function" and typeof(readInput) == "function",
		"PlanetWalkMotor needs contact and input providers"
	)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	assert(humanoid and root and root:IsA("BasePart"), "PlanetWalkMotor needs a character with HumanoidRootPart")
	local self = setmetatable({
		definition = definition,
		contact = contact,
		character = character,
		humanoid = humanoid,
		root = root,
		readInput = readInput,
		options = options or {},
		running = false,
		connection = nil,
		attachment = nil,
		force = nil,
		align = nil,
		waiting = false,
		lastGrounded = false,
		swimming = false,
		lastJump = false,
		lastSafePose = nil,
		lastContactKey = nil,
		waveOffset = 0,
		saved = nil,
	}, PlanetWalkMotor)
	return self
end

function PlanetWalkMotor:start(): boolean
	assert(RunService:IsClient(), "PlanetWalkMotor runs only on the owning client")
	if self.running then
		return true
	end
	if self.humanoid.Health <= 0 or self.root.Parent ~= self.character then
		return false
	end
	local player = game.Players.LocalPlayer
	if
		player:GetAttribute(Config.Attributes.FlightActive) == true
		or player:GetAttribute(Config.Attributes.FreecamActive) == true
	then
		return false
	end
	if not self.contact(self.root.Position) then
		return false
	end
	local root = self.root
	local humanoid = self.humanoid
	self.saved = {
		autoRotate = humanoid.AutoRotate,
		evaluate = humanoid.EvaluateStateMachine,
		pose = root.CFrame,
		velocity = root.AssemblyLinearVelocity,
	}
	local attachment = Instance.new("Attachment")
	attachment.Name = "PlanetGenWalkAttachment"
	attachment.Parent = root
	local force = Instance.new("VectorForce")
	force.Name = "PlanetGenGravity"
	force.Attachment0 = attachment
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.ApplyAtCenterOfMass = true
	force.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = "PlanetGenUp"
	align.Attachment0 = attachment
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.RigidityEnabled = true
	align.Parent = root
	self.attachment, self.force, self.align = attachment, force, align
	humanoid.AutoRotate = false
	humanoid.EvaluateStateMachine = false
	self.running = true
	self.connection = RunService.PreSimulation:Connect(function(dt: number)
		self:step(dt)
	end)
	return true
end

function PlanetWalkMotor:step(dt: number)
	if not self.running then
		return
	end
	local player = game.Players.LocalPlayer
	local root = self.root
	if
		self.humanoid.Health <= 0
		or root.Parent ~= self.character
		or player:GetAttribute(Config.Attributes.FlightActive) == true
		or player:GetAttribute(Config.Attributes.FreecamActive) == true
	then
		self:stop()
		return
	end
	if dt <= 0 then
		return
	end
	local definition = self.definition
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local radial = root.Position - center
	if radial.Magnitude < 1 then
		self:stop()
		return
	end
	local up = radial.Unit
	local mass = root.AssemblyMass
	local gravity = self.options.gravity or Workspace.Gravity
	local ground = self.contact(root.Position)
	-- No geometry means no trustworthy fall target: hold in place while data is prepared.
	if not ground then
		self.waiting = true
		self.force.Force = Vector3.yAxis * Workspace.Gravity * mass
		root.AssemblyLinearVelocity = Vector3.zero
		if self.lastSafePose then
			root.CFrame = self.lastSafePose
		end
		return
	end
	self.waiting = false
	local rawMove, jump, dive = self.readInput()
	local move = if typeof(rawMove) == "Vector3" then rawMove else Vector3.zero
	local pressed = jump == true
	local firstJump = pressed and not self.lastJump
	self.lastJump = pressed
	local footOffset = self.options.footOffset or (self.humanoid.HipHeight + root.Size.Y / 2)
	local speed = self.options.speed or self.humanoid.WalkSpeed
	local velocity = root.AssemblyLinearVelocity
	local targetWave = if self.options.surfaceOffset and definition.sea.seaLiquidType == 1
		then self.options.surfaceOffset(root.Position, ground)
		else 0
	self.waveOffset += (targetWave - self.waveOffset) * (1 - math.exp(-math.min(dt, 0.1) * 6))
	local inWater = PlanetSwim.canSwim(definition, ground, root.Position, self.swimming, footOffset, self.waveOffset)
	if inWater then
		local result = PlanetSwim.step(definition, self.contact, { position = root.Position, velocity = velocity }, {
			move = move,
			ascend = pressed,
			dive = dive == true,
			dt = math.min(dt, 0.1),
			speed = self.options.swimSpeed or 7,
			acceleration = self.options.swimAcceleration or 20,
			footOffset = footOffset,
			seaRadius = definition.radius + self.waveOffset,
		})
		self.waiting = result.waiting
		self.lastGrounded = false
		self.lastContactKey = nil
		self.force.Force = Vector3.yAxis * Workspace.Gravity * mass
		self.align.CFrame = orientation(up, move, root.CFrame.LookVector)
		root.AssemblyLinearVelocity = result.velocity
		root.CFrame = CFrame.new(result.position) * root.CFrame.Rotation
		self.lastSafePose = root.CFrame
		if self.swimming ~= result.swimming then
			self.swimming = result.swimming
			player:SetAttribute(Config.Attributes.Swimming, result.swimming)
		end
		return
	end
	if self.swimming then
		self.swimming = false
		player:SetAttribute(Config.Attributes.Swimming, false)
	end
	local jumpSpeed = if self.options.jumpSpeed
		then self.options.jumpSpeed
		elseif self.humanoid.UseJumpPower then self.humanoid.JumpPower
		else math.sqrt(2 * gravity * self.humanoid.JumpHeight)
	local stepDown = self.options.stepDown or math.min(0.4, footOffset / 5)
	local transitionStepDown = self.options.transitionStepDown or 1.5
	local changedChunk = self.lastContactKey ~= nil and ground.key ~= self.lastContactKey
	local state = { position = root.Position, velocity = velocity, grounded = self.lastGrounded }
	local predictedGround = nil
	local calls = 0
	local function trackedContact(position: Vector3)
		calls += 1
		if calls == 1 then
			return ground
		end
		predictedGround = self.contact(position)
		return predictedGround
	end
	local nextState = PlanetKinematics.step(definition, trackedContact, state, {
		move = move,
		jump = firstJump,
		dt = math.min(dt, 0.1),
		gravity = gravity,
		speed = speed,
		acceleration = self.options.acceleration or speed * 8,
		jumpSpeed = jumpSpeed,
		footOffset = footOffset,
		stepDown = stepDown,
		transitionStepDown = transitionStepDown,
		previousContactKey = self.lastContactKey,
		maxWalkableSlopeDegrees = self.options.maxWalkableSlopeDegrees,
		slideSpeed = self.options.slideSpeed,
		slideAcceleration = self.options.slideAcceleration,
		slideSteer = self.options.slideSteer,
	})
	local wasSupported = ground.clearance
		<= footOffset
			+ (if self.lastGrounded
				then (if changedChunk then math.max(stepDown, transitionStepDown) else math.max(0.15, stepDown))
				else 0.15)
	if wasSupported and not firstJump and not predictedGround then
		-- The next chunk is not ready: hold the current surface until its contact data arrives.
		self.waiting = true
		self.force.Force = Vector3.yAxis * Workspace.Gravity * mass
		local safe = ground.point + up * footOffset
		root.CFrame = CFrame.new(safe) * root.CFrame.Rotation
		root.AssemblyLinearVelocity = Vector3.zero
		self.lastSafePose = root.CFrame
		self.lastGrounded = true
		self.lastContactKey = ground.key
		return
	end
	self.lastGrounded = nextState.grounded
	local facing = orientation(up, move, root.CFrame.LookVector)
	self.align.CFrame = facing
	self.force.Force = (Vector3.yAxis * Workspace.Gravity - (if nextState.grounded then Vector3.zero else up * gravity))
		* mass
	root.AssemblyLinearVelocity = nextState.velocity
	if nextState.grounded then
		-- Contact is authoritative even when a visible LOD switch shifts the surface by >1 stud.
		root.CFrame = CFrame.new(nextState.position) * root.CFrame.Rotation
		self.lastSafePose = root.CFrame
		self.lastContactKey = (predictedGround or ground).key
	end
end

function PlanetWalkMotor:stop()
	if not self.running then
		return
	end
	self.running = false
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end
	if self.align then
		self.align:Destroy()
		self.align = nil
	end
	if self.force then
		self.force:Destroy()
		self.force = nil
	end
	if self.attachment then
		self.attachment:Destroy()
		self.attachment = nil
	end
	local saved = self.saved
	self.saved = nil
	if saved and self.humanoid.Parent and self.root.Parent then
		self.humanoid.EvaluateStateMachine = saved.evaluate
		self.humanoid.AutoRotate = saved.autoRotate
		if self.options.restorePose then
			self.root.CFrame = saved.pose
			self.root.AssemblyLinearVelocity = saved.velocity
		end
	end
	self.waiting = false
	self.lastGrounded = false
	self.lastJump = false
	self.lastSafePose = nil
	self.lastContactKey = nil
	self.waveOffset = 0
	self.swimming = false
	game.Players.LocalPlayer:SetAttribute(Config.Attributes.Swimming, false)
end

return PlanetWalkMotor
