--!strict
-- Liga e desliga a lanterna (F, botão Y do controle ou botão na tela).
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local FlashlightController = {
	Name = "FlashlightController",
	On = false,
	Changed = Signal.new() :: Signal.Signal<boolean>,
}

local function set(on: boolean)
	FlashlightController.On = on
	Net.Client.Fire("ToggleFlashlight", on)
	FlashlightController.Changed:Fire(on)
end

function FlashlightController:Start()
	ContextActionService:BindAction("Flashlight", function(_, state)
		if state == Enum.UserInputState.Begin then
			set(not FlashlightController.On)
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)
	ContextActionService:SetTitle("Flashlight", "Luz")
	ContextActionService:SetPosition("Flashlight", UDim2.new(1, -220, 1, -110))

	Players.LocalPlayer.CharacterAdded:Connect(function()
		FlashlightController.On = false
		FlashlightController.Changed:Fire(false)
	end)
end

return FlashlightController
