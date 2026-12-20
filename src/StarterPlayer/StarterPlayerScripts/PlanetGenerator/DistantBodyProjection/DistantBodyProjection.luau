--!strict
--[[
  DistantBodyProjection - Planet Generator
  Etapa 11 - Orbita y cuerpos lejanos (player)
]]

-- Phase 10b.3a: camera projection and spherical visibility for distant bodies.
-- Returns geometry data; the navigation marker remains a small UI cue.
local Projection = {}

function Projection.project(
	camera: Camera,
	center: Vector3,
	radius: number,
	foregroundCenter: Vector3?,
	foregroundRadius: number?
)
	if radius <= 0 then
		return nil
	end
	local eye = camera.CFrame.Position
	local delta = center - eye
	local distance = delta.Magnitude
	if distance <= radius then
		return nil
	end
	local direction = delta / distance
	local depth = delta:Dot(camera.CFrame.LookVector)
	if depth <= 0 then
		return nil
	end
	local point = camera:WorldToViewportPoint(center)
	local viewport = camera.ViewportSize
	local halfAngle = math.asin(math.clamp(radius / distance, 0, 1))
	local focal = viewport.Y / (2 * math.tan(math.rad(camera.FieldOfView) * 0.5))
	local apparentRadius = focal * math.tan(halfAngle)
	if
		point.X + apparentRadius < 0
		or point.X - apparentRadius > viewport.X
		or point.Y + apparentRadius < 0
		or point.Y - apparentRadius > viewport.Y
	then
		return nil
	end
	local occlusion = "none"
	if foregroundCenter and foregroundRadius and foregroundRadius > 0 then
		local other = foregroundCenter - eye
		local otherDistance = other.Magnitude
		-- The camera may be inside the conservative relief envelope near the surface.
		-- Without a terrain ray, fail closed rather than draw a body through the ground.
		if otherDistance <= foregroundRadius then
			occlusion = "unknown"
		elseif otherDistance - foregroundRadius < distance - radius then
			local otherDirection = other / otherDistance
			local separation = math.acos(math.clamp(direction:Dot(otherDirection), -1, 1))
			local otherAngle = math.asin(math.clamp(foregroundRadius / otherDistance, 0, 1))
			if separation + halfAngle <= otherAngle then
				occlusion = "full"
			elseif separation < otherAngle + halfAngle then
				occlusion = "partial"
			end
		end
	end
	return {
		pixel = Vector2.new(point.X, point.Y),
		distance = distance,
		angularRadius = halfAngle,
		radiusPixels = apparentRadius,
		occlusion = occlusion,
	}
end

return table.freeze(Projection)
