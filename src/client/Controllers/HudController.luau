--!strict
-- HUD principal: barra de stamina, local atual e dicas de controle.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local World = require(ReplicatedStorage.Shared.Config.World)

local HudController = { Name = "HudController" }

local P = World.Palette
local QUIET = Color3.fromRGB(150, 162, 178)

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: number, color: Color3, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextSize = size
	l.TextColor3 = color
	l.Text = text
	l.AutomaticSize = Enum.AutomaticSize.XY
	l.Parent = parent
	return l
end

function HudController:Init(controllers)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	-- Local atual (topo)
	local zone = label(gui, "BASE DE OPERAÇÕES", 15, P.Foundation, Enum.Font.GothamBold)
	zone.AnchorPoint = Vector2.new(0.5, 0)
	zone.Position = UDim2.new(0.5, 0, 0, 14)
	local zoneSub = label(gui, "Fundação Horizonte", 12, QUIET, Enum.Font.Gotham)
	zoneSub.AnchorPoint = Vector2.new(0.5, 0)
	zoneSub.Position = UDim2.new(0.5, 0, 0, 34)

	-- Stamina (base)
	local bar = Instance.new("Frame")
	bar.Name = "Stamina"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -28)
	bar.Size = UDim2.fromOffset(240, 8)
	bar.BackgroundColor3 = P.RockDark
	bar.BackgroundTransparency = 0.2
	bar.BorderSizePixel = 0
	corner(bar, 4)
	local stroke = Instance.new("UIStroke")
	stroke.Color = P.RockLit
	stroke.Thickness = 1
	stroke.Parent = bar
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = P.CrystalCommon
	fill.BorderSizePixel = 0
	corner(fill, 4)
	fill.Parent = bar
	bar.Parent = gui

	-- Dicas (canto superior esquerdo), só para teclado
	local hints = label(gui, "Shift correr  ·  F lanterna  ·  E interagir", 12, QUIET, Enum.Font.Gotham)
	hints.Position = UDim2.fromOffset(16, 16)
	hints.Visible = UserInputService.KeyboardEnabled

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local visible = true
	local function setBarVisible(show: boolean)
		if show == visible then
			return
		end
		visible = show
		local info = TweenInfo.new(0.3)
		TweenService:Create(bar, info, { BackgroundTransparency = if show then 0.2 else 1 }):Play()
		TweenService:Create(fill, info, { BackgroundTransparency = if show then 0 else 1 }):Play()
		TweenService:Create(stroke, info, { Transparency = if show then 0 else 1 }):Play()
	end
	setBarVisible(false)

	controllers.MovementController.Changed:Connect(function(stamina: number, max: number, sprinting: boolean)
		local ratio = stamina / max
		fill.Size = UDim2.fromScale(ratio, 1)
		fill.BackgroundColor3 = if ratio < 0.2 then P.Danger else P.CrystalCommon
		setBarVisible(sprinting or ratio < 0.999)
	end)

	local function refreshZone()
		local expedition = controllers.ExpeditionController
		if expedition.InAbyss then
			zone.Text = "ABISMO  ·  FLORESTA MINERAL"
			zone.TextColor3 = P.CrystalCommon
			zoneSub.Text = if expedition.Seed > 0 then `Expedição #{expedition.Seed}` else ""
		else
			zone.Text = "BASE DE OPERAÇÕES"
			zone.TextColor3 = P.Foundation
			zoneSub.Text = if expedition.State == "Active" then "Expedição em andamento: use o elevador para entrar" else "Fundação Horizonte"
		end
	end
	controllers.ExpeditionController.ZoneChanged:Connect(refreshZone)
	controllers.ExpeditionController.StateChanged:Connect(refreshZone)
end

return HudController
