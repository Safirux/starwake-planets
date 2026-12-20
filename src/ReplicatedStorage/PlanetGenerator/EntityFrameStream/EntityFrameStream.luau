--!strict
--[[
  EntityFrameStream - Planet Generator
  Etapa 12 - Marcos y varios cuerpos (shared)
]]

-- Phase 7: receiver-side logical state stream. Transport is owned by the game.
-- It turns server states into the viewer's frame before interpolation.
local Frames = require(script.Parent.CoordinateFrames)
local World = require(script.Parent.PlanetWorld)
local Stream = {}
Stream.SCHEMA = 1
export type Packet = {
	schema: number,
	revision: number,
	identity: string,
	entityId: string,
	frameId: string,
	position: Vector3,
	rotation: CFrame,
	velocity: Vector3,
	time: number,
}
type Entry = { previous: any?, current: any }
type Instance = { snapshot: any, viewer: any, entries: { [string]: Entry } }

local function finite(n: any): boolean
	return type(n) == "number" and n == n and math.abs(n) < math.huge
end
local function validVector(v: any): boolean
	return typeof(v) == "Vector3" and finite(v.X) and finite(v.Y) and finite(v.Z)
end
local function sourceFrame(snapshot: any, id: string): any?
	if id == "system" then
		return Frames.frame("system", Frames.position(0, 0, 0, 0, 0, 0))
	end
	if id == "scene" then
		return (World.sceneFrame(snapshot))
	end
	if id == snapshot.planets[1].id then
		local origin = snapshot.planets[1].origin
		return Frames.frame(id, Frames.position(origin.sx, origin.sy, origin.sz, origin.x, origin.y, origin.z))
	end
	return nil
end
local function validate(snapshot: any, packet: any): (any?, string?)
	local record = snapshot.planets[1]
	if
		type(packet) ~= "table"
		or packet.schema ~= Stream.SCHEMA
		or packet.revision ~= snapshot.revision
		or packet.identity ~= record.identity
	then
		return nil, "Ficha o formato de entidad desactualizado"
	end
	if
		type(packet.entityId) ~= "string"
		or packet.entityId == ""
		or #packet.entityId > 128
		or type(packet.frameId) ~= "string"
		or not validVector(packet.position)
		or not validVector(packet.velocity)
		or typeof(packet.rotation) ~= "CFrame"
		or not validVector(packet.rotation.LookVector)
		or not validVector(packet.rotation.Position)
		or not finite(packet.time)
	then
		return nil, "Estado de entidad inválido"
	end
	local source = sourceFrame(snapshot, packet.frameId)
	if not source then
		return nil, "Marco de origen desconocido"
	end
	return source, nil
end

function Stream.packet(snapshot: any, state: any): Packet
	local source, err = validate(snapshot, {
		schema = Stream.SCHEMA,
		revision = snapshot.revision,
		identity = snapshot.planets[1].identity,
		entityId = state.entityId,
		frameId = state.frameId,
		position = state.position,
		rotation = state.rotation,
		velocity = state.velocity,
		time = state.time,
	})
	assert(source, err or "Invalid state")
	return {
		schema = Stream.SCHEMA,
		revision = snapshot.revision,
		identity = snapshot.planets[1].identity,
		entityId = state.entityId,
		frameId = state.frameId,
		position = state.position,
		rotation = state.rotation.Rotation,
		velocity = state.velocity,
		time = state.time,
	}
end

function Stream.new(snapshot: any, viewer: any): Instance
	local definition, err = World.resolve(snapshot)
	assert(definition, err or "Invalid planet snapshot")
	assert(type(viewer) == "table" and type(viewer.id) == "string", "Invalid viewer frame")
	return { snapshot = snapshot, viewer = viewer, entries = {} }
end

function Stream.receive(self: Instance, packet: any): (boolean, string?)
	local source, err = validate(self.snapshot, packet)
	if not source then
		return false, err
	end
	local state = {
		entityId = packet.entityId,
		frameId = packet.frameId,
		position = packet.position,
		rotation = packet.rotation.Rotation,
		velocity = packet.velocity,
		time = packet.time,
	}
	local ok, converted = pcall(Frames.transform, state, source, self.viewer)
	if not ok then
		return false, "Estado fuera del marco local"
	end
	local entry = self.entries[packet.entityId]
	if entry and packet.time <= entry.current.time then
		return false, "Estado anterior o duplicado"
	end
	self.entries[packet.entityId] = { previous = entry and entry.current or nil, current = converted }
	return true, nil
end

function Stream.setViewer(self: Instance, viewer: any)
	local transformed: { [string]: Entry } = {}
	for id, entry in self.entries do
		transformed[id] = {
			previous = entry.previous and Frames.transform(entry.previous, self.viewer, viewer) or nil,
			current = Frames.transform(entry.current, self.viewer, viewer),
		}
	end
	self.entries = transformed
	self.viewer = viewer
end

function Stream.setSnapshot(self: Instance, snapshot: any)
	local definition, err = World.resolve(snapshot)
	assert(definition, err or "Invalid planet snapshot")
	if
		snapshot.revision ~= self.snapshot.revision
		or snapshot.planets[1].identity ~= self.snapshot.planets[1].identity
	then
		self.entries = {}
	end
	self.snapshot = snapshot
end

function Stream.sample(self: Instance, id: string, time: number): any?
	local entry = self.entries[id]
	if not entry then
		return nil
	end
	local next = entry.current
	local previous = entry.previous
	if not previous then
		return next
	end
	local span = next.time - previous.time
	local alpha = if span > 0 then math.clamp((time - previous.time) / span, 0, 1) else 1
	return {
		entityId = id,
		frameId = self.viewer.id,
		time = time,
		position = previous.position:Lerp(next.position, alpha),
		rotation = previous.rotation:Lerp(next.rotation, alpha),
		velocity = previous.velocity:Lerp(next.velocity, alpha),
	}
end

return table.freeze(Stream)
