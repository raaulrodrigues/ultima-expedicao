--!strict
-- Painel de leitura dos diários da Expedição Aurora (o servidor decide qual
-- trecho o jogador recebe e salva no perfil; aqui só exibimos).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local World = require(ReplicatedStorage.Shared.Config.World)
local Ui = require(ReplicatedStorage.Shared.Util.Ui)

local LoreController = { Name = "LoreController" }

local P = World.Palette
local PAPER = Color3.fromRGB(232, 222, 196)
local INK = Color3.fromRGB(52, 40, 30)

local panel: Frame
local titleLabel: TextLabel
local authorLabel: TextLabel
local bodyLabel: TextLabel
local footer: TextLabel

local function hide()
	panel.Visible = false
end

function LoreController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Lore"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 7

	panel = Ui.Panel(gui, "LorePanel", UDim2.fromOffset(460, 340))
	panel.BackgroundColor3 = PAPER
	panel.Visible = false
	Ui.Padding(panel, 22)
	local header = Ui.Label(panel, "DIÁRIO · EXPEDIÇÃO AURORA", 12, P.Danger, Enum.Font.GothamBold)
	header.Size = UDim2.new(1, -40, 0, 16)
	titleLabel = Ui.Label(panel, "", 22, INK, Enum.Font.Merriweather)
	titleLabel.Position = UDim2.fromOffset(0, 22)
	titleLabel.Size = UDim2.new(1, 0, 0, 30)
	authorLabel = Ui.Label(panel, "", 13, Color3.fromRGB(110, 90, 70), Enum.Font.GothamMedium)
	authorLabel.Position = UDim2.fromOffset(0, 54)
	bodyLabel = Ui.Label(panel, "", 15, INK, Enum.Font.Merriweather)
	bodyLabel.Position = UDim2.fromOffset(0, 84)
	bodyLabel.Size = UDim2.new(1, 0, 1, -110)
	bodyLabel.TextYAlignment = Enum.TextYAlignment.Top
	bodyLabel.LineHeight = 1.15
	footer = Ui.Label(panel, "", 12, Color3.fromRGB(110, 90, 70), Enum.Font.GothamBold)
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.fromScale(0, 1)
	Ui.CloseButton(panel, hide)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function LoreController:Start()
	Net.Client.On("LoreEntry", function(payload: any)
		if type(payload) ~= "table" or type(payload.text) ~= "string" then
			return
		end
		titleLabel.Text = tostring(payload.title)
		authorLabel.Text = tostring(payload.author)
		bodyLabel.Text = payload.text
		local progress = `Diários encontrados: {tonumber(payload.found) or 0}/{tonumber(payload.total) or 0}`
		footer.Text = if payload.isNew then "NOVO  ·  " .. progress else "Você já conhecia este  ·  " .. progress
		panel.Visible = true
	end)
end

return LoreController
