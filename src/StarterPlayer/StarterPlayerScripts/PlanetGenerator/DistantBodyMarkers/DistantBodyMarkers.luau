--!strict
--[[
  DistantBodyMarkers - Planet Generator
  Etapa 11 - Orbita y cuerpos lejanos (player)
]]

-- Phase 10b: distant body navigation cues from the canonical catalogue.
-- No terrain or physics is created for inactive destinations.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("PlanetGenerator"):WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local Frames = require(Shared:WaitForChild("CoordinateFrames"))
local World = require(Shared:WaitForChild("PlanetWorld"))
local WorldClient = require(script.Parent:WaitForChild("PlanetWorldClient"))
local DistantBodyGeometry = require(script.Parent:WaitForChild("DistantBodyGeometry"))
local Projection = require(script.Parent:WaitForChild("DistantBodyProjection"))

local Markers = {}
local started = false

function Markers.init()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "PlanetGenBodyMarkers"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local items = {}
	local targets = {}
	local catalogRadius = {}
	local worlds = {}
	local viewports = {}
	local generation = 0
	local primaryCenter = Vector3.zero
	local primaryRadius = 0
	local currentSnapshot = nil
	local elapsed = 1

	local function clear()
		generation += 1
		for _, item in items do
			item:Destroy()
		end
		table.clear(items)
		table.clear(targets)
		table.clear(catalogRadius)
		table.clear(worlds)
		table.clear(viewports)
		gui.Enabled = false
	end

	local function rebuild()
		local snapshot, definition = WorldClient.read()
		if not snapshot or not definition then
			clear()
			currentSnapshot = nil
			return
		end
		if snapshot == currentSnapshot then
			return
		end
		clear()
		local catalog = WorldClient.catalog()
		local sceneFrame = World.sceneFrame(snapshot)
		if not catalog or not sceneFrame then
			return
		end
		currentSnapshot = snapshot
		primaryCenter = Vector3.new(definition.centerX, definition.centerY, definition.centerZ)
		primaryRadius = definition.radius + definition.reliefHeight
		for index = 2, #catalog do
			local body = catalog[index]
			local origin = body.origin
			local logical = Frames.position(origin.sx, origin.sy, origin.sz, origin.x, origin.y, origin.z)
			local position = Frames.toLocal(sceneFrame, logical)
			local marker = Instance.new("Frame")
			marker.Name = "Body_" .. body.id
			marker.Size = UDim2.fromOffset(10, 10)
			marker.AnchorPoint = Vector2.new(0.5, 0.5)
			marker.BackgroundTransparency = 1
			marker.BorderSizePixel = 0
			marker.Visible = false
			marker.Parent = gui
			local viewport = Instance.new("ViewportFrame")
			viewport.Name = "Geography"
			viewport.Size = UDim2.fromOffset(32, 32)
			viewport.Position = UDim2.fromOffset(-11, -11)
			viewport.BackgroundTransparency = 1
			viewport.BorderSizePixel = 0
			viewport.Ambient = Lighting.OutdoorAmbient
			viewport.LightDirection = Lighting:GetSunDirection()
			viewport.Parent = marker
			local viewCamera = Instance.new("Camera")
			viewCamera.FieldOfView = 65
			viewCamera.CFrame = CFrame.new(0, 0, body.radius * 0.01 * 2.8)
			viewCamera.Parent = viewport
			viewport.CurrentCamera = viewCamera
			local worldModel = Instance.new("WorldModel")
			worldModel.Parent = viewport
			local text = Instance.new("TextLabel")
			text.Name = "Label"
			text.BackgroundTransparency = 1
			text.Position = UDim2.fromOffset(14, -8)
			text.Size = UDim2.fromOffset(160, 26)
			text.TextXAlignment = Enum.TextXAlignment.Left
			text.TextColor3 = Color3.fromRGB(210, 230, 236)
			text.TextStrokeTransparency = 0.35
			text.TextSize = 13
			text.Font = Enum.Font.Code
			text.Text = body.name
			text.Parent = marker
			table.insert(items, marker)
			table.insert(targets, position)
			table.insert(catalogRadius, body.radius)
			table.insert(worlds, worldModel)
			table.insert(viewports, viewport)
		end
		local mine = generation
		task.spawn(function()
			for index = 2, #catalog do
				if mine ~= generation then
					return
				end
				local _, bodyDefinition = WorldClient.read(index)
				if bodyDefinition then
					local model, reason = DistantBodyGeometry.build(bodyDefinition, Vector3.zero, 0.01)
					if model then
						if mine == generation and worlds[index - 1] then
							model.Name = "Body_" .. index
							model.Parent = worlds[index - 1]
						else
							model:Destroy()
							return
						end
					elseif mine == generation then
						warn("[Planets][DistantBody] " .. tostring(reason))
					end
				end
			end
		end)
	end

	RunService:BindToRenderStep("PlanetGenBodyMarkers", Enum.RenderPriority.Camera.Value + 3, function(dt)
		elapsed += dt
		if elapsed >= 1 then
			elapsed = 0
			rebuild()
		end
		local camera = Workspace.CurrentCamera
		if
			not camera
			or player:GetAttribute(Config.Attributes.FlightActive) ~= true
			or player:GetAttribute(Config.Attributes.FreecamActive) == true
		then
			gui.Enabled = false
			return
		end
		gui.Enabled = #items > 0
		local orbitalGui = player.PlayerGui:FindFirstChild("PlanetGenOrbitalPlanet")
			or player.PlayerGui:FindFirstChild("PlanetGenDistantSky")
		local orbitalFrame = if orbitalGui then orbitalGui:FindFirstChild("Planet") else nil
		for index, position in targets do
			local marker = items[index]
			local projected =
				Projection.project(camera, position, catalogRadius[index] or 1, primaryCenter, primaryRadius)
			-- A small marker at the center would appear through the primary even during a partial eclipse.
			local visible = projected ~= nil and projected.occlusion == "none"
			marker.Visible = visible
			if visible then
				marker.Position = UDim2.fromOffset(projected.pixel.X, projected.pixel.Y)
				-- The full-screen visor now supplies the geography when its 3D body is ready.
				viewports[index].Visible = not (
					orbitalGui
					and orbitalGui.Enabled
					and orbitalFrame
					and orbitalFrame:IsA("ViewportFrame")
					and orbitalFrame.ImageTransparency <= 0.5
					and orbitalGui:GetAttribute("DistantBody_" .. (index + 1)) == true
				)
			end
		end
	end)
end

return Markers
