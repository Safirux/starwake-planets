--!strict
--[[
  SceneRebase - Planet Generator
  Etapa 12 - Marcos y varios cuerpos (shared)
]]

-- Phase 7b: prepare a complete change of local representation before moving any
-- physical Instances. Flight and camera owners will apply the result in one step.
local Frames = require(script.Parent.CoordinateFrames)
local Rebase = {}
export type Snapshot = {
	camera: CFrame,
	focus: CFrame,
	entities: { [string]: Frames.State },
	histories: { [string]: { Frames.State } },
}
export type Prepared = {
	from: Frames.Frame,
	to: Frames.Frame,
	delta: Vector3,
	camera: CFrame,
	focus: CFrame,
	entities: { [string]: Frames.State },
	histories: { [string]: { Frames.State } },
}

local function pose(from: Frames.Frame, to: Frames.Frame, value: CFrame): CFrame
	assert(typeof(value) == "CFrame", "Invalid camera pose")
	local logical = Frames.toLogical(from, value.Position)
	return CFrame.new(Frames.toLocal(to, logical)) * (to.rotation:Inverse() * from.rotation * value.Rotation)
end

function Rebase.at(from: Frames.Frame, localAnchor: Vector3): Frames.Frame
	local logical = Frames.toLogical(from, localAnchor)
	return Frames.frame(from.id, logical, from.rotation, from.velocity, from.angularVelocity)
end

-- The result is all-or-nothing: no caller should move a ship until every
-- dependent state (including interpolation history) has transformed.
function Rebase.prepare(from: Frames.Frame, to: Frames.Frame, scene: Snapshot): Prepared
	assert(
		type(scene) == "table" and type(scene.entities) == "table" and type(scene.histories) == "table",
		"Incomplete scene snapshot"
	)
	local delta = Frames.toLocal(to, from.origin)
	local entities: { [string]: Frames.State } = {}
	for key, state in scene.entities do
		assert(type(key) == "string" and state.entityId == key, "Entity key mismatch")
		entities[key] = Frames.transform(state, from, to)
	end
	local histories: { [string]: { Frames.State } } = {}
	for key, entries in scene.histories do
		assert(type(key) == "string" and type(entries) == "table", "Invalid history")
		local transformed: { Frames.State } = table.create(#entries)
		for i, state in entries do
			assert(state.entityId == key, "History key mismatch")
			transformed[i] = Frames.transform(state, from, to)
		end
		histories[key] = transformed
	end
	return table.freeze({
		from = from,
		to = to,
		delta = delta,
		camera = pose(from, to, scene.camera),
		focus = pose(from, to, scene.focus),
		entities = entities,
		histories = histories,
	})
end

return table.freeze(Rebase)
