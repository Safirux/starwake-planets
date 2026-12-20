--!strict
--[[
  CoordinateFrames - Planet Generator
  Etapa 12 - Marcos y varios cuerpos (shared)
]]

-- Phase 7a: logical sectors, body frames and nearby Roblox coordinates.
-- Reframing changes representation; it does not move an entity in the universe.
local Frames = {}
Frames.SECTOR_SIZE = 65536
Frames.MAX_LOCAL_DISTANCE = 10000000
local SIZE = Frames.SECTOR_SIZE
local HALF = SIZE / 2

export type Position = { sx: number, sy: number, sz: number, x: number, y: number, z: number }
export type Frame = { id: string, origin: Position, rotation: CFrame, velocity: Vector3, angularVelocity: Vector3 }
export type State = {
	entityId: string,
	frameId: string,
	position: Vector3,
	rotation: CFrame,
	velocity: Vector3,
	time: number,
}

local function finite(n: number): boolean
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end
local function vector(v: any): boolean
	return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z)
end
local function axis(sector: number, offset: number): (number, number)
	assert(finite(sector) and sector % 1 == 0 and math.abs(sector) <= 1e9, "Invalid sector")
	assert(finite(offset) and math.abs(offset) <= 1e9, "Invalid offset")
	local shift = math.floor((offset + HALF) / SIZE)
	local result = sector + shift
	assert(math.abs(result) <= 1e9, "Sector out of range")
	return result, offset - shift * SIZE
end

function Frames.position(sx: number, sy: number, sz: number, x: number, y: number, z: number): Position
	local ax, ox = axis(sx, x)
	local ay, oy = axis(sy, y)
	local az, oz = axis(sz, z)
	return table.freeze({ sx = ax, sy = ay, sz = az, x = ox, y = oy, z = oz })
end

function Frames.add(position: Position, delta: Vector3): Position
	assert(vector(delta), "Invalid displacement")
	return Frames.position(
		position.sx,
		position.sy,
		position.sz,
		position.x + delta.X,
		position.y + delta.Y,
		position.z + delta.Z
	)
end

-- The subtraction happens in numeric components before building a nearby Vector3.
function Frames.difference(a: Position, b: Position): Vector3
	local x = (a.sx - b.sx) * SIZE + (a.x - b.x)
	local y = (a.sy - b.sy) * SIZE + (a.y - b.y)
	local z = (a.sz - b.sz) * SIZE + (a.z - b.z)
	assert(
		math.max(math.abs(x), math.abs(y), math.abs(z)) <= Frames.MAX_LOCAL_DISTANCE,
		"Frames are too far apart for a local Vector3"
	)
	return Vector3.new(x, y, z)
end

function Frames.frame(
	id: string,
	origin: Position,
	rotation: CFrame?,
	velocity: Vector3?,
	angularVelocity: Vector3?
): Frame
	assert(type(id) == "string" and id ~= "", "Invalid frame id")
	local q = rotation or CFrame.identity
	assert(
		typeof(q) == "CFrame" and vector(q.Position) and q.Position.Magnitude < 1e-4,
		"Frame rotation must have no translation"
	)
	local v = velocity or Vector3.zero
	local omega = angularVelocity or Vector3.zero
	assert(vector(v) and vector(omega), "Invalid frame motion")
	return table.freeze({ id = id, origin = origin, rotation = q.Rotation, velocity = v, angularVelocity = omega })
end

function Frames.toLocal(frame: Frame, logical: Position): Vector3
	return frame.rotation:VectorToObjectSpace(Frames.difference(logical, frame.origin))
end

function Frames.toLogical(frame: Frame, localPosition: Vector3): Position
	assert(vector(localPosition), "Invalid local position")
	return Frames.add(frame.origin, frame.rotation:VectorToWorldSpace(localPosition))
end

-- Carries both linear frame motion and the omega × r term for rotating frames.
function Frames.transform(state: State, from: Frame, to: Frame): State
	assert(state.frameId == from.id, "Entity belongs to another frame")
	assert(
		vector(state.position) and vector(state.velocity) and typeof(state.rotation) == "CFrame" and finite(state.time),
		"Invalid entity state"
	)
	local logical = Frames.toLogical(from, state.position)
	local newPosition = Frames.toLocal(to, logical)
	local fromOffset = from.rotation:VectorToWorldSpace(state.position)
	local toOffset = to.rotation:VectorToWorldSpace(newPosition)
	local worldVelocity = from.velocity
		+ from.rotation:VectorToWorldSpace(state.velocity)
		+ from.angularVelocity:Cross(fromOffset)
	local newVelocity =
		to.rotation:VectorToObjectSpace(worldVelocity - to.velocity - to.angularVelocity:Cross(toOffset))
	local worldRotation = from.rotation * state.rotation.Rotation
	return {
		entityId = state.entityId,
		frameId = to.id,
		position = newPosition,
		rotation = to.rotation:Inverse() * worldRotation,
		velocity = newVelocity,
		time = state.time,
	}
end

-- Both states must be transformed to the receiver's current frame before interpolation.
-- No Roblox parts, camera or physics are teleported by this module.
return table.freeze(Frames)
