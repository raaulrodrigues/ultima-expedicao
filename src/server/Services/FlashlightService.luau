--!strict
-- Lanterna de cada explorador. O servidor cria a luz no personagem e só ele a
-- liga ou desliga, para todos os jogadores verem a mesma coisa.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Movement = require(ReplicatedStorage.Shared.Config.Movement)
local Net = require(ReplicatedStorage.Shared.Net)

local FlashlightService = { Name = "FlashlightService" }

local function getLight(player: Player): SpotLight?
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	return if head then head:FindFirstChild("Flashlight") :: SpotLight? else nil
end

local function onCharacter(character: Model)
	local head = character:WaitForChild("Head", 10) :: BasePart?
	if not head then
		return
	end
	local light = Instance.new("SpotLight")
	light.Name = "Flashlight"
	light.Face = Enum.NormalId.Front
	light.Range = Movement.FLASHLIGHT_RANGE
	light.Angle = Movement.FLASHLIGHT_ANGLE
	light.Brightness = Movement.FLASHLIGHT_BRIGHTNESS
	light.Color = Movement.FLASHLIGHT_COLOR
	light.Shadows = true
	light.Enabled = false
	light.Parent = head
end

function FlashlightService:Init()
	Net.Server.On("ToggleFlashlight", function(player: Player, on: boolean)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		local light = getLight(player)
		if light then
			light.Enabled = on
		end
	end)
end

function FlashlightService:Start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			task.spawn(onCharacter, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
end

return FlashlightService
