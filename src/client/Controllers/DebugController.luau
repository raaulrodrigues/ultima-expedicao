--!strict
-- Painel de teste da Etapa 0. Só aparece no Roblox Studio.
--   K = pede +1 cristal comum ao servidor
--   L = pede +1 cristal raro ao servidor
--   J = dispara 100 pedidos seguidos (teste do limite de chamadas)
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local DebugController = { Name = "DebugController" }

local label: TextLabel? = nil

local function buildPanel()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DebugPanel"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false

	local frame = Instance.new("TextLabel")
	frame.Name = "Info"
	frame.AnchorPoint = Vector2.new(0, 1)
	frame.Position = UDim2.new(0, 12, 1, -70)
	frame.Size = UDim2.fromOffset(330, 92)
	frame.BackgroundColor3 = Color3.fromRGB(20, 26, 36)
	frame.BackgroundTransparency = 0.15
	frame.TextColor3 = Color3.fromRGB(236, 242, 250)
	frame.Font = Enum.Font.Code
	frame.TextSize = 14
	frame.TextXAlignment = Enum.TextXAlignment.Left
	frame.TextYAlignment = Enum.TextYAlignment.Top
	frame.Text = "Carregando perfil..."
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 8)
	padding.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(63, 224, 208)
	stroke.Transparency = 0.4
	stroke.Parent = frame
	frame.Parent = gui

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	label = frame
end

function DebugController:Init(controllers)
	if not RunService:IsStudio() then
		return
	end
	buildPanel()

	controllers.DataController.Changed:Connect(function(snapshot)
		if label then
			label.Text = string.format(
				"[DEBUG]\nComuns %d · Raros %d · Ferro %d · Âmbar %d\nK +1 comum | L +1 raro | J spam | H -25 vida",
				snapshot.crystals.common,
				snapshot.crystals.rare,
				snapshot.crystals.iron or 0,
				snapshot.crystals.amber or 0
			)
		end
	end)

	ContextActionService:BindAction("DebugCommon", function(_, state)
		if state == Enum.UserInputState.Begin then
			Net.Client.Fire("DebugAddCrystals", "common", 1)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.K)

	ContextActionService:BindAction("DebugRare", function(_, state)
		if state == Enum.UserInputState.Begin then
			Net.Client.Fire("DebugAddCrystals", "rare", 1)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.L)

	ContextActionService:BindAction("DebugDamage", function(_, state)
		if state == Enum.UserInputState.Begin then
			Net.Client.Fire("DebugDamageSelf", 25)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.H)

	ContextActionService:BindAction("DebugSpam", function(_, state)
		if state == Enum.UserInputState.Begin then
			for _ = 1, 100 do
				Net.Client.Fire("DebugAddCrystals", "common", 1)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.J)
end

return DebugController
