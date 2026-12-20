--!strict
--[[
  PlanetSurfaceAuthority - Planet Generator
  Etapa 9 - Servidor y autoridad (server)
]]

-- Server-only gate for future mining, placement and surface interactions.
-- A client never supplies terrain height or authorizes its own action.
local Players = game:GetService("Players")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator")
local World = require(shared:WaitForChild("PlanetWorld"))
local Field = require(shared:WaitForChild("PlanetField"))
local Frames = require(shared:WaitForChild("CoordinateFrames"))
local Service = require(script.Parent:WaitForChild("PlanetWorldService"))
local Authority = {}
local cachedRevision = 0
local cachedDefinition: any = nil
local cachedFrame: any = nil

local function finite(v: number): boolean
	return v == v and math.abs(v) < math.huge
end

local function finiteVector(v: any): boolean
	return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z)
end

local function currentDefinition(): (any?, any?, string?)
	local snapshot = Service.snapshot()
	if not snapshot then
		return nil, nil, "El planeta aún no está publicado"
	end
	if snapshot.revision ~= cachedRevision then
		local definition, err = World.resolve(snapshot)
		if not definition then
			return nil, nil, err
		end
		local frame, frameError = World.frame(snapshot)
		if not frame then
			return nil, nil, frameError
		end
		cachedRevision = snapshot.revision
		cachedDefinition = definition
		cachedFrame = frame
	end
	return snapshot, cachedDefinition, nil
end

-- Uses the same continuous field as the clients. The visual mesh triangulation
-- can differ slightly; this is a gameplay plausibility check, not pixel contact.
function Authority.sample(planetId: string, worldPosition: Vector3): (any?, string?)
	if not finiteVector(worldPosition) then
		return nil, "Posición inválida"
	end
	local snapshot, definition, err = currentDefinition()
	if not snapshot then
		return nil, err
	end
	local record = snapshot.planets[1]
	if planetId ~= record.id then
		return nil, "Planeta desconocido"
	end
	local center = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
	local relative = worldPosition - center
	local radius = relative.Magnitude
	if radius < 1 or not finite(radius) then
		return nil, "Dirección radial inválida"
	end
	local direction = relative / radius
	local height = Field.heightAt(definition, direction.X, direction.Y, direction.Z)
	local surfaceRadius = definition.radius + height
	return {
		planetId = record.id,
		revision = snapshot.revision,
		identity = record.identity,
		frameId = cachedFrame.id,
		logicalPosition = Frames.toLogical(cachedFrame, relative),
		point = center + direction * surfaceRadius,
		normal = direction,
		groundRadius = surfaceRadius,
		altitude = radius - surfaceRadius,
	},
		nil
end

-- The caller sets its own interaction distance and allowed height above/below
-- ground. It must also check item ownership, cooldown and action-specific rules.
function Authority.authorize(
	player: Player,
	planetId: string,
	revision: number,
	identity: string,
	target: Vector3,
	maxRange: number,
	maxGroundDistance: number
): (any?, string?)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or player.Parent ~= Players then
		return nil, "Jugador inválido"
	end
	if
		type(maxRange) ~= "number"
		or not finite(maxRange)
		or maxRange <= 0
		or type(maxGroundDistance) ~= "number"
		or not finite(maxGroundDistance)
		or maxGroundDistance < 0
	then
		return nil, "Límites de interacción inválidos"
	end
	local snapshot, _, err = currentDefinition()
	if not snapshot then
		return nil, err
	end
	if revision ~= snapshot.revision or identity ~= snapshot.planets[1].identity then
		return nil, "Ficha del planeta desactualizada"
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not finiteVector(root.Position) or not finiteVector(target) then
		return nil, "Personaje o destino inválido"
	end
	if (target - root.Position).Magnitude > maxRange then
		return nil, "Destino fuera de alcance"
	end
	local sample, reason = Authority.sample(planetId, target)
	if not sample then
		return nil, reason
	end
	if math.abs(sample.altitude) > maxGroundDistance then
		return nil, "Destino fuera de la superficie"
	end
	return sample, nil
end

return table.freeze(Authority)
