--!strict
-- Escolha de relíquia (3 cartas) e indicador das relíquias ativas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local World = require(ReplicatedStorage.Shared.Config.World)
local Ui = require(ReplicatedStorage.Shared.Util.Ui)

local RelicController = { Name = "RelicController", Active = {} :: { string } }

local P = World.Palette

local offerFrame: Frame
local cards: Frame
local activeLabel: TextLabel

local function hideOffer()
	offerFrame.Visible = false
end

local function showOffer(ids: { string })
	for _, child in cards:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for index, id in ids do
		local relic = Relics.ById[id]
		if relic then
			local card = Instance.new("Frame")
			card.Name = "Relic_" .. id
			card.LayoutOrder = index
			card.Size = UDim2.fromOffset(190, 200)
			card.BackgroundColor3 = P.RockDark
			card.BorderSizePixel = 0
			Ui.Corner(card, 10)
			Ui.Stroke(card, relic.color, 2)
			Ui.Padding(card, 12)
			local gem = Instance.new("Frame")
			gem.Size = UDim2.fromOffset(28, 28)
			gem.BackgroundColor3 = relic.color
			gem.Rotation = 45
			gem.BorderSizePixel = 0
			gem.Position = UDim2.new(0.5, -14, 0, 6)
			gem.Parent = card
			local name = Ui.Label(card, relic.name, 16, relic.color, Enum.Font.GothamBold)
			name.TextXAlignment = Enum.TextXAlignment.Center
			name.Position = UDim2.fromOffset(0, 46)
			name.Size = UDim2.new(1, 0, 0, 40)
			local desc = Ui.Label(card, relic.description, 13, Ui.TEXT)
			desc.TextXAlignment = Enum.TextXAlignment.Center
			desc.Position = UDim2.fromOffset(0, 90)
			desc.Size = UDim2.new(1, 0, 0, 50)
			local pick = Ui.Button(card, "ESCOLHER", relic.color)
			pick.AnchorPoint = Vector2.new(0, 1)
			pick.Position = UDim2.fromScale(0, 1)
			pick.Activated:Connect(function()
				Net.Client.Fire("ChooseRelic", index)
				hideOffer()
			end)
			card.Parent = cards
		end
	end
	offerFrame.Visible = true
end

function RelicController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Relics"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6

	offerFrame = Ui.Panel(gui, "RelicOffer", UDim2.fromOffset(640, 300))
	offerFrame.Visible = false
	Ui.Padding(offerFrame, 16)
	local title = Ui.Label(offerFrame, "O ALTAR OFERECE", 20, P.Foundation, Enum.Font.GothamBlack)
	title.TextXAlignment = Enum.TextXAlignment.Center
	local sub = Ui.Label(offerFrame, "Escolha uma relíquia. O efeito dura até o fim da expedição.", 12, Ui.QUIET)
	sub.TextXAlignment = Enum.TextXAlignment.Center
	sub.Position = UDim2.fromOffset(0, 26)
	cards = Instance.new("Frame")
	cards.Name = "Cards"
	cards.BackgroundTransparency = 1
	cards.Position = UDim2.fromOffset(0, 54)
	cards.Size = UDim2.new(1, 0, 1, -54)
	cards.Parent = offerFrame
	Ui.List(cards, 12, true)
	Ui.CloseButton(offerFrame, hideOffer)

	activeLabel = Ui.Label(gui, "", 12, P.Foundation, Enum.Font.GothamBold)
	activeLabel.Name = "ActiveRelics"
	activeLabel.AnchorPoint = Vector2.new(1, 0)
	activeLabel.Position = UDim2.new(1, -16, 0, 16)
	activeLabel.Size = UDim2.fromOffset(300, 18)
	activeLabel.TextXAlignment = Enum.TextXAlignment.Right
	activeLabel.Visible = false

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function RelicController:Start()
	Net.Client.On("RelicOffer", function(payload: any)
		if type(payload) == "table" and type(payload.relics) == "table" then
			showOffer(payload.relics)
		end
	end)
	Net.Client.On("RelicState", function(payload: any)
		if type(payload) ~= "table" or type(payload.relics) ~= "table" then
			return
		end
		RelicController.Active = payload.relics
		local names = {}
		for _, id in payload.relics do
			local relic = Relics.ById[id]
			if relic then
				table.insert(names, relic.name)
			end
		end
		activeLabel.Text = if #names > 0 then "Relíquia: " .. table.concat(names, ", ") else ""
		activeLabel.Visible = #names > 0
		if #names == 0 then
			hideOffer()
		end
	end)
end

return RelicController
