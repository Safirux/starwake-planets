--!strict
--[[
  PlanetKinematics - Planet Generator
  Etapa 10 - Caminar y nadar (shared)
]]

-- Pure Phase 5a radial motion step. The caller supplies movement and constants; this does
-- not take ownership of a Humanoid, camera, ship, or physics assembly.
local PlanetContact = require(script.Parent.PlanetContact)
local PlanetKinematics = {}
export type State = { position: Vector3, velocity: Vector3, grounded: boolean }
export type Input = {
	move: Vector3,
	jump: boolean,
	dt: number,
	gravity: number,
	speed: number,
	acceleration: number,
	jumpSpeed: number,
	footOffset: number,
	stepDown: number?,
	transitionStepDown: number?,
	previousContactKey: string?,
	maxWalkableSlopeDegrees: number?,
	slideSpeed: number?,
	slideAcceleration: number?,
	slideSteer: number?,
}
-- chunk may be one cached chunk or a position -> Hit? resolver from TerrainLOD.
function PlanetKinematics.step(definition: any, chunk: any, state: State, input: Input): State
	assert(input.dt > 0 and input.dt <= 0.1, "Step must be between 0 and 0.1 seconds")
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local radial = state.position - center
	if radial.Magnitude < 1 then
		return state
	end
	local up = radial.Unit
	local contact = if type(chunk) == "function"
		then chunk
		else function(position: Vector3)
			return PlanetContact.onChunk(definition, chunk, position)
		end
	local ground = contact(state.position)
	local stepDown = math.max(0, input.stepDown or 0)
	local transitionStepDown = math.max(stepDown, input.transitionStepDown or stepDown)
	local changedChunk = ground ~= nil and input.previousContactKey ~= nil and ground.key ~= input.previousContactKey
	local normalDot = if ground then math.clamp(ground.normal:Dot(up), 0.15, 1) else 1
	local steep = ground ~= nil
		and input.maxWalkableSlopeDegrees ~= nil
		and normalDot < math.cos(math.rad(input.maxWalkableSlopeDegrees))
	local slopeStep = if steep
		then math.min(
			2,
			input.dt * (input.slideSpeed or input.speed * 1.5) * math.sqrt(1 - normalDot * normalDot) / normalDot + 0.15
		)
		else stepDown
	local groundStep = math.max(stepDown, slopeStep)
	local supportRange = if state.grounded
		then (if changedChunk then math.max(transitionStepDown, groundStep) else math.max(0.15, groundStep))
		else 0.15
	local supported = ground ~= nil and ground.clearance <= input.footOffset + supportRange
	local tangential = state.velocity - up * state.velocity:Dot(up)
	local desired = input.move - up * input.move:Dot(up)
	if desired.Magnitude > 1 then
		desired = desired.Unit
	end
	local acceleration = input.acceleration
	if supported and steep then
		local slide = -up + ground.normal * normalDot
		slide -= up * slide:Dot(up)
		if slide.Magnitude > 1e-4 then
			slide = slide.Unit
			local steer = desired - slide * desired:Dot(slide)
			desired = slide * (input.slideSpeed or input.speed * 1.5) + steer * input.speed * (input.slideSteer or 0.35)
			acceleration = input.slideAcceleration or input.speed * 3
		else
			desired *= input.speed
		end
	else
		desired *= input.speed
	end
	local delta = desired - tangential
	local limit = math.max(0, acceleration) * input.dt
	if delta.Magnitude > limit then
		delta = delta.Unit * limit
	end
	tangential += delta
	local vertical = state.velocity:Dot(up)
	if supported then
		vertical = 0
	end
	if supported and input.jump then
		vertical = input.jumpSpeed
		supported = false
	end
	if not supported then
		vertical -= input.gravity * input.dt
	end
	local velocity = tangential + up * vertical
	local position = state.position + velocity * input.dt
	local nextGround = contact(position)
	local crossing = ground ~= nil and nextGround ~= nil and ground.key ~= nextGround.key
	local landingRange = if supported and crossing then math.max(transitionStepDown, groundStep) else groundStep
	if
		nextGround
		and nextGround.clearance < input.footOffset + (if supported then landingRange else 0)
		and vertical <= 0
	then
		local newUp = (nextGround.point - center).Unit
		position = nextGround.point + newUp * input.footOffset
		velocity = velocity - newUp * math.min(0, velocity:Dot(newUp))
		supported = true
	end
	return { position = position, velocity = velocity, grounded = supported }
end
return table.freeze(PlanetKinematics)
