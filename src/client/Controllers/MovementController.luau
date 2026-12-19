--!strict
-- Corrida com stamina. A física do personagem já é controlada pelo cliente no
-- Roblox, então a stamina roda aqui para resposta imediata; uma checagem de
-- velocidade no servidor contra speed hacks fica registrada como pendência.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Movement = require(ReplicatedStorage.Shared.Config.Movement)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local MovementController = {
	Name = "MovementController",
	Stamina = Movement.STAMINA_MAX,
	Sprinting = false,
	-- (stamina, máximo, correndo)
	Changed = Signal.new() :: Signal.Signal<number, number, boolean>,
}

local player = Players.LocalPlayer
local wantsSprint = false
local exhausted = false
local lastSprintTime = 0
local fovTween: Tween? = nil

-- Stamina máxima (a relíquia Pulmões de Basalto aumenta via atributo do jogador).
local function maxStamina(): number
	local mult = player:GetAttribute("StaminaMult")
	return Movement.STAMINA_MAX * (if typeof(mult) == "number" then math.clamp(mult, 1, 3) else 1)
end

local function setFov(target: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if fovTween then
		fovTween:Cancel()
	end
	fovTween = TweenService:Create(camera, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { FieldOfView = target })
	;(fovTween :: Tween):Play()
end

local function onSprintAction(_, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin then
		wantsSprint = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		wantsSprint = false
	end
	return Enum.ContextActionResult.Pass
end

local function step(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local moving = humanoid.MoveDirection.Magnitude > 0.1
	if exhausted and MovementController.Stamina >= Movement.STAMINA_MIN_TO_START then
		exhausted = false
	end
	local sprinting = wantsSprint and moving and not exhausted and MovementController.Stamina > 0

	local stamina = MovementController.Stamina
	if sprinting then
		stamina = math.max(0, stamina - Movement.STAMINA_DRAIN_PER_SECOND * dt)
		lastSprintTime = os.clock()
		if stamina <= 0 then
			exhausted = true
		end
	elseif os.clock() - lastSprintTime >= Movement.STAMINA_REGEN_DELAY then
		stamina = math.min(maxStamina(), stamina + Movement.STAMINA_REGEN_PER_SECOND * dt)
	end

	humanoid.WalkSpeed = if sprinting then Movement.SPRINT_SPEED else Movement.WALK_SPEED
	if sprinting ~= MovementController.Sprinting then
		setFov(if sprinting then Movement.SPRINT_FOV else Movement.NORMAL_FOV)
	end
	if stamina ~= MovementController.Stamina or sprinting ~= MovementController.Sprinting then
		MovementController.Stamina = stamina
		MovementController.Sprinting = sprinting
		MovementController.Changed:Fire(stamina, maxStamina(), sprinting)
	end
end

function MovementController:Start()
	ContextActionService:BindAction("Sprint", onSprintAction, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("Sprint", "Correr")
	ContextActionService:SetPosition("Sprint", UDim2.new(1, -150, 1, -150))

	player.CharacterAdded:Connect(function()
		MovementController.Stamina = maxStamina()
		exhausted = false
		wantsSprint = false
	end)
	RunService.Heartbeat:Connect(step)
end

return MovementController
