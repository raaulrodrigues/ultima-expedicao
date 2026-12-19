--!strict
-- Disparador de Pregos: tiro com clique (segurar = tiro contínuo no ritmo da
-- arma), recarga com R. O traçado aparece na hora para quem atira; o servidor
-- decide se acertou.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local CombatController = {
	Name = "CombatController",
	Ammo = Combat.NailGun.magazine,
	Magazine = Combat.NailGun.magazine,
	Reloading = false,
	-- (munição, pente, recarregando, equipada)
	AmmoChanged = Signal.new() :: Signal.Signal<number, number, boolean, boolean>,
	-- (origem, acerto) para o traçado local
	LocalShot = Signal.new() :: Signal.Signal<Vector3, Vector3>,
}

local player = Players.LocalPlayer
local GUN = Combat.NailGun
local lastShot = 0
local triggerHeld = false
local equipped = false

local function emit()
	CombatController.AmmoChanged:Fire(CombatController.Ammo, CombatController.Magazine, CombatController.Reloading, equipped)
end

local function aimDirection(origin: Vector3): Vector3?
	local camera = workspace.CurrentCamera
	local character = player.Character
	if not camera or not character then
		return nil
	end
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * GUN.range, params)
	local target = if result then result.Position else ray.Origin + ray.Direction * GUN.range
	local direction = target - origin
	return if direction.Magnitude > 0.01 then direction.Unit else nil
end

local function tryFire()
	if CombatController.Reloading then
		return
	end
	local now = os.clock()
	if now - lastShot < GUN.fireInterval then
		return
	end
	if CombatController.Ammo <= 0 then
		Net.Client.Fire("ReloadNailGun")
		return
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local direction = aimDirection(head.Position)
	if not direction then
		return
	end
	lastShot = now
	CombatController.Ammo -= 1 -- previsão; o servidor corrige em AmmoState
	emit()
	Net.Client.Fire("FireNailGun", direction)

	local tool = character and character:FindFirstChild("NailGun")
	local muzzle = tool and tool:FindFirstChild("Muzzle", true) :: Attachment?
	local start = if muzzle then muzzle.WorldPosition else head.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character :: Instance }
	local result = workspace:Raycast(head.Position, direction * GUN.range, params)
	CombatController.LocalShot:Fire(start, if result then result.Position else head.Position + direction * GUN.range)
end

local function hookTool(tool: Instance)
	if not tool:IsA("Tool") or tool.Name ~= "NailGun" or tool:GetAttribute("Hooked") then
		return
	end
	tool:SetAttribute("Hooked", true)
	tool.Activated:Connect(function()
		triggerHeld = true
		tryFire()
		task.spawn(function()
			while triggerHeld and equipped do
				task.wait(GUN.fireInterval)
				if triggerHeld and equipped then
					tryFire()
				end
			end
		end)
	end)
	tool.Deactivated:Connect(function()
		triggerHeld = false
	end)
	tool.Equipped:Connect(function()
		equipped = true
		emit()
	end)
	tool.Unequipped:Connect(function()
		equipped = false
		triggerHeld = false
		emit()
	end)
end

function CombatController:Start()
	Net.Client.On("AmmoState", function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		CombatController.Ammo = tonumber(payload.ammo) or 0
		CombatController.Magazine = tonumber(payload.magazine) or GUN.magazine
		CombatController.Reloading = payload.reloading == true
		emit()
	end)

	ContextActionService:BindAction("Reload", function(_, state)
		if state == Enum.UserInputState.Begin and equipped then
			Net.Client.Fire("ReloadNailGun")
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.R, Enum.KeyCode.ButtonX)

	local function watch(container: Instance)
		container.ChildAdded:Connect(hookTool)
		for _, child in container:GetChildren() do
			hookTool(child)
		end
	end
	watch(player:WaitForChild("Backpack"))
	if player.Character then
		watch(player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		equipped = false
		triggerHeld = false
		watch(character)
		watch(player:WaitForChild("Backpack"))
	end)
end

return CombatController
