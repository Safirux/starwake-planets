--!strict
--[[
  WalkInput · Planet Generator
  Etapa 10 - Caminar y nadar (player)

  Entrada de la caminata planetaria. Si existe ReplicatedStorage.Inputs con un
  InputContext llamado como Config.WalkInputContext, usa sus acciones Move, Jump,
  Dive y Look. Si no existe, usa el teclado y el raton con las teclas de Config.Keys.

  Devuelve valores listos para PlanetWalkSession:
    move()  -> Vector2  (X = derecha, Y = adelante)
    jump()  -> boolean
    dive()  -> boolean
    look()  -> Vector2  (pixeles por segundo)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("PlanetGenerator"):WaitForChild("Config"))

local WalkInput = {}
WalkInput.__index = WalkInput

export type WalkInput = typeof(setmetatable(
	{} :: {
		enabled: boolean,
		context: any,
		moveAction: any,
		jumpAction: any,
		diveAction: any,
		lookAction: any,
		lookRate: Vector2,
		savedMouse: { behavior: Enum.MouseBehavior, icon: boolean }?,
		connection: RBXScriptConnection?,
	},
	WalkInput
))

local function findContext(): any
	local inputs = ReplicatedStorage:FindFirstChild("Inputs")
	if not inputs then
		return nil
	end
	local context = inputs:FindFirstChild(Config.WalkInputContext)
	if not context or not context:IsA("InputContext") then
		return nil
	end
	for _, actionName in ipairs({ "Move", "Jump", "Dive", "Look" }) do
		if not context:FindFirstChild(actionName) then
			return nil
		end
	end
	return context
end

function WalkInput.new(): WalkInput
	local self = setmetatable({
		enabled = false,
		context = nil,
		moveAction = nil,
		jumpAction = nil,
		diveAction = nil,
		lookAction = nil,
		lookRate = Vector2.zero,
		savedMouse = nil,
		connection = nil,
	}, WalkInput)

	local context = findContext()
	if context then
		self.context = context
		self.moveAction = context:WaitForChild("Move")
		self.jumpAction = context:WaitForChild("Jump")
		self.diveAction = context:WaitForChild("Dive")
		self.lookAction = context:WaitForChild("Look")
		context.Enabled = false
	else
		self.connection = RunService.RenderStepped:Connect(function(dt: number)
			if not self.enabled then
				self.lookRate = Vector2.zero
				return
			end
			local delta = UserInputService:GetMouseDelta()
			self.lookRate = delta / math.max(dt, 1 / 240)
		end)
	end

	return self
end

function WalkInput:setEnabled(enabled: boolean)
	if self.context then
		self.context.Enabled = enabled
		return
	end
	self.enabled = enabled
	self.lookRate = Vector2.zero
	if enabled then
		if self.savedMouse == nil then
			self.savedMouse = {
				behavior = UserInputService.MouseBehavior,
				icon = UserInputService.MouseIconEnabled,
			}
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	elseif self.savedMouse then
		UserInputService.MouseBehavior = self.savedMouse.behavior
		UserInputService.MouseIconEnabled = self.savedMouse.icon
		self.savedMouse = nil
	end
end

function WalkInput:move(): Vector2
	if self.context then
		local raw = self.moveAction:GetState()
		return if typeof(raw) == "Vector2" then raw else Vector2.zero
	end
	if not self.enabled then
		return Vector2.zero
	end
	local x = 0
	local y = 0
	if UserInputService:IsKeyDown(Config.Keys.Right) then
		x += 1
	end
	if UserInputService:IsKeyDown(Config.Keys.Left) then
		x -= 1
	end
	if UserInputService:IsKeyDown(Config.Keys.Forward) then
		y += 1
	end
	if UserInputService:IsKeyDown(Config.Keys.Back) then
		y -= 1
	end
	local result = Vector2.new(x, y)
	return if result.Magnitude > 1 then result.Unit else result
end

function WalkInput:jump(): boolean
	if self.context then
		return self.jumpAction:GetState() == true
	end
	return self.enabled and UserInputService:IsKeyDown(Config.Keys.Jump)
end

function WalkInput:dive(): boolean
	if self.context then
		return self.diveAction:GetState() == true
	end
	return self.enabled and UserInputService:IsKeyDown(Config.Keys.Dive)
end

function WalkInput:look(): Vector2
	if self.context then
		local raw = self.lookAction:GetState()
		return if typeof(raw) == "Vector2" then raw else Vector2.zero
	end
	if not self.enabled then
		return Vector2.zero
	end
	return self.lookRate
end

return WalkInput
