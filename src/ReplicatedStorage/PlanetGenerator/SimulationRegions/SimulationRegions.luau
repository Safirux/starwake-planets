--!strict
--[[
  SimulationRegions - Planet Generator
  Etapa 12 - Marcos y varios cuerpos (shared)
]]

-- Phase 7/8: logical physical regions. Interacting entities use one frame.
-- This plans transfers; the owner of Roblox physics applies them together.
local Frames = require(script.Parent.CoordinateFrames)
local Regions = {}
export type Region = { id: string, frame: Frames.Frame, revision: number, members: { [string]: Frames.State } }

function Regions.new(id: string, frame: Frames.Frame): Region
	assert(type(id) == "string" and id ~= "" and type(frame) == "table", "Invalid region")
	return { id = id, frame = frame, revision = 1, members = {} }
end

local function copy(state: Frames.State, frame: Frames.Frame): Frames.State
	assert(
		type(state) == "table"
			and state.frameId == frame.id
			and type(state.entityId) == "string"
			and state.entityId ~= "",
		"Invalid region entity"
	)
	return {
		entityId = state.entityId,
		frameId = state.frameId,
		position = state.position,
		rotation = state.rotation,
		velocity = state.velocity,
		time = state.time,
	}
end

function Regions.join(region: Region, state: Frames.State)
	assert(region.members[state.entityId] == nil, "Entity already in region")
	-- A round-trip through its own frame validates finite local state.
	region.members[state.entityId] = Frames.transform(copy(state, region.frame), region.frame, region.frame)
	region.revision += 1
end

function Regions.update(region: Region, state: Frames.State)
	local previous = region.members[state.entityId]
	assert(previous ~= nil and state.time >= previous.time, "Unknown entity or older state")
	region.members[state.entityId] = Frames.transform(copy(state, region.frame), region.frame, region.frame)
	region.revision += 1
end

-- Prepare every member before changing either region. Caller moves physical
-- instances as one coordinated transfer; this module never teleports them.
function Regions.transfer(source: Region, destination: Region, ids: { string }): { [string]: Frames.State }
	assert(source ~= destination and #ids > 0, "Invalid transfer")
	local result: { [string]: Frames.State } = {}
	for _, id in ids do
		assert(result[id] == nil, "Duplicate member")
		local state = source.members[id]
		assert(state ~= nil and destination.members[id] == nil, "Member missing or already in destination")
		result[id] = Frames.transform(state, source.frame, destination.frame)
	end
	for id, state in result do
		source.members[id] = nil
		destination.members[id] = state
	end
	source.revision += 1
	destination.revision += 1
	return result
end

-- Rebase all members of a shared physical region, never one pilot in isolation.
function Regions.rebase(region: Region, newFrame: Frames.Frame): { [string]: Frames.State }
	assert(newFrame.id == region.frame.id, "Region frame id changed")
	local transformed: { [string]: Frames.State } = {}
	for id, state in region.members do
		transformed[id] = Frames.transform(state, region.frame, newFrame)
	end
	region.members = transformed
	region.frame = newFrame
	region.revision += 1
	return transformed
end

return table.freeze(Regions)
