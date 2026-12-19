--!strict
-- Acompanha o estado da expedição enviado pelo servidor.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local World = require(ReplicatedStorage.Shared.Config.World)

local ExpeditionController = {
	Name = "ExpeditionController",
	State = "Idle",
	Seed = 0,
	InAbyss = false,
	StateChanged = Signal.new() :: Signal.Signal<string, number>,
	-- Disparado quando o jogador entra (true) ou sai (false) do Abismo.
	ZoneChanged = Signal.new() :: Signal.Signal<boolean>,
}

local function apply(payload: any)
	if type(payload) ~= "table" then
		return
	end
	ExpeditionController.State = tostring(payload.state)
	ExpeditionController.Seed = tonumber(payload.seed) or 0
	ExpeditionController.StateChanged:Fire(ExpeditionController.State, ExpeditionController.Seed)
end

function ExpeditionController:Start()
	Net.Client.On("ExpeditionState", apply)
	task.spawn(function()
		apply(Net.Client.Invoke("RequestExpeditionState"))
	end)

	local player = Players.LocalPlayer
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.25 then
			return
		end
		accumulator = 0
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local inAbyss = root.Position.Y < World.ABYSS_THRESHOLD_Y
		if inAbyss ~= ExpeditionController.InAbyss then
			ExpeditionController.InAbyss = inAbyss
			ExpeditionController.ZoneChanged:Fire(inAbyss)
		end
	end)
end

return ExpeditionController
