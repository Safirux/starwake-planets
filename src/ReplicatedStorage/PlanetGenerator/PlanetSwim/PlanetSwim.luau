--!strict
--[[
  PlanetSwim - Planet Generator
  Etapa 10 - Caminar y nadar (shared)
]]

-- Phase 5f: radial swimming over the same floor and visible wave field as the sea.
-- Pure movement step; the optional surface offset is supplied by the renderer.
local PlanetSwim = {}

function PlanetSwim.canSwim(
	definition: any,
	ground: any?,
	position: Vector3,
	wasSwimming: boolean,
	footOffset: number,
	surfaceOffset: number?
): boolean
	local sea = definition.sea
	if not sea or sea.seaEnabled ~= 1 or sea.seaLiquidType ~= 1 or not ground then
		return false
	end
	local seaRadius = definition.radius + (surfaceOffset or 0)
	if ground.radius + footOffset > seaRadius + 0.35 then
		return false
	end
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local surfaceMargin = if wasSwimming then 0.8 else 0.25
	return (position - center).Magnitude <= seaRadius + surfaceMargin
end

-- contact(position) returns the terrain hit at the predicted position, or nil while loading.
function PlanetSwim.step(definition: any, contact: (Vector3) -> any?, state: any, input: any): any
	assert(input.dt > 0 and input.dt <= 0.1, "Swim step must be between 0 and 0.1 seconds")
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local seaRadius = input.seaRadius or definition.radius
	local radial = state.position - center
	if radial.Magnitude < 1 then
		return state
	end
	local up = radial.Unit
	local horizontal = state.velocity - up * state.velocity:Dot(up)
	local desired = input.move - up * input.move:Dot(up)
	if desired.Magnitude > 1 then
		desired = desired.Unit
	end
	desired *= input.speed
	local change = desired - horizontal
	local limit = input.acceleration * input.dt
	if change.Magnitude > limit then
		change = change.Unit * limit
	end
	horizontal += change
	local vertical = math.clamp((seaRadius + 0.15 - radial.Magnitude) * 3, -3, 3)
	if input.ascend and not input.dive then
		vertical = 3.5
	elseif input.dive and not input.ascend then
		vertical = -3.5
	end
	local velocity = horizontal + up * vertical
	local predicted = state.position + velocity * input.dt
	local ground = contact(predicted)
	if not ground then
		return {
			position = state.position,
			velocity = Vector3.zero,
			swimming = true,
			waiting = true,
			depth = math.max(0, seaRadius - radial.Magnitude),
		}
	end
	local nextRadial = predicted - center
	local lower = ground.radius + input.footOffset
	local upper = seaRadius + 0.65
	local radius = math.max(lower, math.min(nextRadial.Magnitude, upper))
	local position = center + nextRadial.Unit * radius
	if math.abs(radius - nextRadial.Magnitude) > 1e-4 then
		velocity -= nextRadial.Unit * velocity:Dot(nextRadial.Unit)
	end
	return {
		position = position,
		velocity = velocity,
		swimming = lower < upper and ground.radius < seaRadius - 0.2,
		waiting = false,
		depth = math.max(0, seaRadius - radius),
	}
end

return table.freeze(PlanetSwim)
