--!strict
--[[
  OrbitalPlanet - Planet Generator
  Etapa 11 - Orbita y cuerpos lejanos (player)
]]

-- OrbitalPlanet · Phase 9. The near terrain and the orbital image share the same
-- ChunkGenerator samples; the sea is clipped by SeaMesh at the same coastline.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local Shared = ReplicatedStorage:WaitForChild("PlanetGenerator")
local Geometry = require(Shared:WaitForChild("OrbitalGeometry"))
local MeshBuilder = require(Shared:WaitForChild("MeshBuilder"))
local SeaMesh = require(Shared:WaitForChild("SeaMesh"))
local DistantBodyGeometry = require(script.Parent:WaitForChild("DistantBodyGeometry"))
local World = require(Shared:WaitForChild("PlanetWorld"))
local Frames = require(Shared:WaitForChild("CoordinateFrames"))
local WorldClient = require(script.Parent:WaitForChild("PlanetWorldClient"))
local Projection = require(script.Parent:WaitForChild("DistantBodyProjection"))

local OrbitalPlanet = {}
OrbitalPlanet.__index = OrbitalPlanet

local function buildSea(definition, original, scale)
  local seaOk, result = pcall(SeaMesh.build, definition, original, true)
  if not seaOk then return nil, tostring(result) end
  if not result then return nil, nil end
  local mesh = result.mesh
  local ok, part, reason = pcall(function()
    for _, vertex in mesh:GetVertices() do
      mesh:SetPosition(vertex, mesh:GetPosition(vertex) * scale)
    end
    for _, bone in mesh:GetBones() do
      local bind = mesh:GetBoneCFrame(bone)
      mesh:SetBoneCFrame(bone, CFrame.new(bind.Position * scale) * bind.Rotation)
    end
    local content, bakeError = MeshBuilder.bake(mesh)
    if not content then return nil, bakeError end
    local made, makeError = MeshBuilder.makePart(content)
    if not made then return nil, makeError end
    made.Name = "OrbitalSea_" .. original.address.key
    made.CFrame = CFrame.new((result.origin - Vector3.new(
      definition.centerX, definition.centerY, definition.centerZ
    )) * scale)
    made.Anchored = true
    made.CanCollide = false
    made.CanQuery = false
    made.CanTouch = false
    made.CastShadow = false
    made.DoubleSided = true
    made.Material = if definition.sea.seaLiquidType == 2 then Enum.Material.Neon else Enum.Material.SmoothPlastic
    made.Color = Color3.new(1, 1, 1)
    made.Transparency = 0.02
    made.Reflectance = if definition.sea.seaLiquidType == 2 then 0 else definition.sea.seaReflectance
    return made, nil
  end)
  mesh:Destroy()
  if not ok then return nil, tostring(part) end
  return part, reason
end

function OrbitalPlanet.new(definition, playerGui, mode, skyOnly)
  local gui = Instance.new("ScreenGui")
  gui.Name = if skyOnly then "PlanetGenDistantSky" else "PlanetGenOrbitalPlanet"
  gui.IgnoreGuiInset = true
  gui.ResetOnSpawn = false
  gui.DisplayOrder = 0
  gui.Enabled = false

  local frame = Instance.new("ViewportFrame")
  frame.Name = "Planet"
  frame.Size = UDim2.fromScale(1, 1)
  frame.BackgroundTransparency = 1
  frame.ImageTransparency = 1
  frame.BorderSizePixel = 0
  frame.Active = false
  frame.Parent = gui

  local camera = Instance.new("Camera")
  camera.Name = "OrbitalCamera"
  camera.Parent = frame
  frame.CurrentCamera = camera

  local world = Instance.new("WorldModel")
  world.Name = "OrbitalGeometry"
  world.Parent = frame
  gui.Parent = playerGui

  return setmetatable({
    definition = definition,
    mode = mode or "biomes",
    skyOnly = skyOnly == true,
    gui = gui,
    frame = frame,
    camera = camera,
    world = world,
    parts = {},
    foreground = {},
    destinations = {},
    destinationPositions = {},
    destinationRadii = {},
    destinationSnapshot = nil,
    destinationGeneration = 0,
    scale = Geometry.scaleOf(definition),
    ready = false,
    building = false,
    destroyed = false,
    error = nil,
  }, OrbitalPlanet)
end

function OrbitalPlanet:build()
  if self.destroyed then return false, "destroyed" end
  if self.ready then return true, nil end
  if self.building then return false, "already building" end
  self.building = true
  if self.skyOnly then
    self.building = false
    self.ready = true
    return true, nil
  end
  for face = 1, Geometry.FACE_COUNT do
    local ok, terrain, water, reason = pcall(function()
      local data, original, scale = Geometry.face(self.definition, face)
      local ground, groundError = MeshBuilder.buildPart(self.definition, data, self.mode)
      if not ground then return nil, nil, groundError end
      ground.CFrame = CFrame.new(data.originX, data.originY, data.originZ)
      ground.Material = Enum.Material.SmoothPlastic
      ground.CastShadow = false
      local sea, seaError = buildSea(self.definition, original, scale)
      if seaError then ground:Destroy(); return nil, nil, seaError end
      return ground, sea, nil
    end)
    if not ok or not terrain or self.destroyed then
      if terrain then terrain:Destroy() end
      if water then water:Destroy() end
      self.error = if not ok then tostring(terrain) else reason or "cancelled"
      self.building = false
      for _, existing in self.parts do existing:Destroy() end
      table.clear(self.parts)
      return false, self.error
    end
    terrain.Parent = self.world
    table.insert(self.parts, terrain)
    if water then
      water.Parent = self.world
      table.insert(self.parts, water)
    end
    task.wait()
  end
  self.building = false
  self.ready = true
  return true, nil
end

-- The viewport is drawn above Workspace. Mirror nearby scene models into the same
-- scaled 3D space so foreground ships and tagged structures occlude the globe.
local function copyVisual(source, scale)
  local clone = nil
  local ok, reason = pcall(function()
    clone = source:Clone()
    if not clone then error("Model is not archivable") end
    for _, tag in clone:GetTags() do clone:RemoveTag(tag) end
    for _, item in clone:GetDescendants() do
      for _, tag in item:GetTags() do item:RemoveTag(tag) end
      if item:IsA("LuaSourceContainer") or item:IsA("Constraint") or item:IsA("JointInstance")
        or item:IsA("BodyMover") or item:IsA("Attachment") then
        item:Destroy()
      elseif item:IsA("BasePart") then
        item.Anchored = true
        item.CanCollide = false
        item.CanQuery = false
        item.CanTouch = false
        item.CastShadow = false
      end
    end
    clone:ScaleTo(source:GetScale() * scale)
  end)
  if ok then return clone end
  if clone then clone:Destroy() end
  warn("[Planets][OrbitalPlanet] foreground: " .. tostring(reason))
  return nil
end

function OrbitalPlanet:setForeground(sources, worldCenter)
  local wanted = {}
  for _, source in sources do wanted[source] = true end
  for source, entry in self.foreground do
    if not wanted[source] or not source.Parent then
      entry.visual:Destroy()
      self.foreground[source] = nil
    end
  end
  for _, source in sources do
    if not source.Parent then return false end
    local entry = self.foreground[source]
    if not entry then
      local visual = copyVisual(source, self.scale)
      if not visual then return false end
      visual.Name = "Foreground_" .. source.Name
      visual.Parent = self.world
      entry = { visual = visual }
      self.foreground[source] = entry
    end
    local pivot = source:GetPivot()
    entry.visual:PivotTo(CFrame.new((pivot.Position - worldCenter) * self.scale) * pivot.Rotation)
  end
  return true
end

-- The distant geometry lives in the orbital WorldModel, alongside the primary
-- and copied foreground. Its coordinates use the same scale and camera origin.
function OrbitalPlanet:setDestinations(snapshot)
 if self.destroyed or self.destinationSnapshot == snapshot then return end
 self.destinationGeneration += 1
 local generation = self.destinationGeneration
 for index, model in self.destinations do
  model:Destroy()
  self.gui:SetAttribute("DistantBody_" .. index, nil)
 end
 table.clear(self.destinations)
 table.clear(self.destinationPositions)
 table.clear(self.destinationRadii)
 self.destinationSnapshot = snapshot
 if not snapshot then return end
 local sceneFrame = World.sceneFrame(snapshot)
 local catalog = WorldClient.catalog()
 if not sceneFrame or not catalog then return end
 task.spawn(function()
  for index = 2, #catalog do
   if self.destroyed or generation ~= self.destinationGeneration then return end
   local _, definition = WorldClient.read(index)
   if definition then
    local body = catalog[index]
    local origin = body.origin
    local logical = Frames.position(origin.sx, origin.sy, origin.sz, origin.x, origin.y, origin.z)
    local scenePosition = Frames.toLocal(sceneFrame, logical)
    local model, reason = DistantBodyGeometry.build(definition, Vector3.zero, 0.01)
    if model then
     if self.destroyed or generation ~= self.destinationGeneration then model:Destroy(); return end
     local ok, scaleReason = pcall(function()
      model.WorldPivot = CFrame.identity
      model:ScaleTo(self.scale / 0.01)
      model:PivotTo(CFrame.new((scenePosition - Vector3.new(
       self.definition.centerX, self.definition.centerY, self.definition.centerZ
      )) * self.scale))
      model.Name = "DistantBody_" .. index
      if not self.skyOnly then model.Parent = self.world end
     end)
     if ok then
      self.destinations[index] = model
      self.destinationPositions[index] = scenePosition
      self.destinationRadii[index] = definition.radius + definition.reliefHeight
      if not self.skyOnly then self.gui:SetAttribute("DistantBody_" .. index, true) end
     else
      model:Destroy()
      warn("[Planets][DistantBody] orbital placement: " .. tostring(scaleReason))
     end
    else
     warn("[Planets][DistantBody] " .. tostring(reason))
    end
   end
  end
 end)
end

-- Near the primary, the same viewport carries only sky bodies and foreground.
-- A conservative sphere test prevents it from painting distant geometry over terrain.
function OrbitalPlanet:setDistantVisibility(sourceCamera)
 if not self.skyOnly then return end
 local center = Vector3.new(self.definition.centerX,self.definition.centerY,self.definition.centerZ)
 local envelope = self.definition.radius + self.definition.reliefHeight
 for index, model in self.destinations do
  local projected = Projection.project(sourceCamera,self.destinationPositions[index],
   self.destinationRadii[index],center,envelope)
  local visible = projected ~= nil and projected.occlusion == "none"
  if visible and model.Parent ~= self.world then model.Parent = self.world end
  if not visible and model.Parent then model.Parent = nil end
  self.gui:SetAttribute("DistantBody_" .. index,visible)
 end
end

-- Preserve angular size: scale camera-to-centre and every mesh coordinate equally.
function OrbitalPlanet:update(sourceCamera, worldCenter, opacity)
  if not self.ready or self.destroyed then return end
  local shown = math.clamp(opacity, 0, 1)
  self.gui.Enabled = shown > 0
  self.frame.ImageTransparency = 1 - shown
  if shown == 0 then return end
  self.frame.Ambient = Lighting.OutdoorAmbient
  self.frame.LightDirection = Lighting:GetSunDirection()
  local scaledPosition = (sourceCamera.CFrame.Position - worldCenter) * self.scale
  self.camera.CFrame = CFrame.new(scaledPosition) * sourceCamera.CFrame.Rotation
  self.camera.FieldOfView = sourceCamera.FieldOfView
end

function OrbitalPlanet:destroy()
  if self.destroyed then return end
  self.destroyed = true
  self.destinationGeneration += 1
  self.gui:Destroy()
  table.clear(self.foreground)
  table.clear(self.parts)
end

return OrbitalPlanet
