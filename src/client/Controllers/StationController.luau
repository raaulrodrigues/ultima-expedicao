--!strict
-- Painéis das estações da base: MELHORIAS (comprar com cristais) e ARMAZÉM
-- (cristais guardados, estatísticas e relíquias descobertas). Só exibe dados;
-- a compra é decidida no servidor.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local Lore = require(ReplicatedStorage.Shared.Config.Lore)
local Resources = require(ReplicatedStorage.Shared.Config.Resources)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local World = require(ReplicatedStorage.Shared.Config.World)
local Ui = require(ReplicatedStorage.Shared.Util.Ui)

local StationController = { Name = "StationController", Open = nil :: string? }

local P = World.Palette
local CLOSE_DISTANCE = 26

local controllers: any
local gui: ScreenGui
local panel: Frame
local body: Frame
local title: TextLabel
local balance: TextLabel
local openedAt: Vector3? = nil

local function costText(cost: Upgrades.Cost): string
	local parts = {}
	for _, resource in Resources.List do
		local amount = ((cost :: any)[resource.id] or 0) :: number
		if amount > 0 then
			table.insert(parts, `{amount} {resource.short}`)
		end
	end
	return table.concat(parts, " + ")
end

local function clearBody()
	for _, child in body:GetChildren() do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function card(order: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.BackgroundColor3 = P.RockLit
	frame.BackgroundTransparency = 0.55
	frame.BorderSizePixel = 0
	Ui.Corner(frame, 8)
	Ui.Padding(frame, 10)
	frame.Parent = body
	return frame
end

local function renderUpgrades(snapshot: any)
	for order, id in Upgrades.ORDER do
		local def = Upgrades.List[id]
		local level = snapshot.upgrades[id] or 0
		local max = Upgrades.MaxLevel(id)
		local cost = Upgrades.CostFor(id, level)
		local frame = card(order, 86)
		local name = Ui.Label(frame, `{def.name}  ·  nível {level}/{max}`, 15, P.Foundation, Enum.Font.GothamBold)
		name.Size = UDim2.new(1, -150, 0, 20)
		local desc = Ui.Label(frame, def.description, 13, Ui.TEXT)
		desc.Position = UDim2.fromOffset(0, 24)
		desc.Size = UDim2.new(1, -150, 0, 18)
		local price = Ui.Label(frame, if cost then costText(cost) else "Nível máximo", 12, Ui.QUIET)
		price.Position = UDim2.fromOffset(0, 46)
		price.Size = UDim2.new(1, -150, 0, 16)
		local affordable = cost ~= nil and Upgrades.Affordable(snapshot.crystals, cost)
		local button = Ui.Button(frame, if not cost then "MÁXIMO" elseif affordable then "COMPRAR" else "FALTAM RECURSOS", if affordable then P.Foundation else P.RockLit)
		button.Name = "Buy_" .. id
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.fromScale(1, 0.5)
		button.Size = UDim2.fromOffset(136, 36)
		button.AutoButtonColor = affordable
		if not affordable then
			button.TextColor3 = Ui.QUIET
		end
		button.Activated:Connect(function()
			if affordable then
				Net.Client.Fire("PurchaseUpgrade", id)
			end
		end)
	end
end

local function renderStorage(snapshot: any)
	local stats = snapshot.stats
	local frame = card(1, 70)
	Ui.Label(frame, "Estatísticas", 15, P.Foundation, Enum.Font.GothamBold)
	local line = Ui.Label(frame, `Expedições {stats.expeditions}  ·  Extrações {stats.extractions}  ·  Quedas {stats.deaths}  ·  Sala mais funda {stats.deepestRoom}`, 13, Ui.TEXT)
	line.Position = UDim2.fromOffset(0, 26)
	line.Size = UDim2.new(1, 0, 0, 30)

	local found = snapshot.relicsDiscovered or {}
	local count = 0
	for _ in found do
		count += 1
	end
	local relicFrame = card(2, 40 + #Relics.List * 20)
	Ui.Label(relicFrame, `Relíquias descobertas  {count}/{#Relics.List}`, 15, P.Foundation, Enum.Font.GothamBold)
	for i, relic in Relics.List do
		local known = found[relic.id] == true
		local l = Ui.Label(relicFrame, if known then `• {relic.name}: {relic.description}` else "• ???", 12, if known then relic.color else Ui.QUIET)
		l.Position = UDim2.fromOffset(0, 6 + i * 20)
		l.Size = UDim2.new(1, 0, 0, 18)
	end

	local lore = snapshot.loreFound or {}
	local loreCount = 0
	for _ in lore do
		loreCount += 1
	end
	local loreFrame = card(3, 40 + math.ceil(#Lore.List / 2) * 20)
	Ui.Label(loreFrame, `Diários da Expedição Aurora  {loreCount}/{#Lore.List}`, 15, P.Foundation, Enum.Font.GothamBold)
	for i, entry in Lore.List do
		local known = lore[entry.id] == true
		local l = Ui.Label(loreFrame, if known then `• {entry.title}` else "• ???", 12, if known then Ui.TEXT else Ui.QUIET)
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		l.Position = UDim2.new(col * 0.5, 0, 0, 26 + row * 20)
		l.Size = UDim2.new(0.5, -6, 0, 18)
	end
end

local function render()
	local snapshot = controllers.DataController.Snapshot
	if not StationController.Open or not snapshot then
		return
	end
	local parts = {}
	for _, resource in Resources.List do
		table.insert(parts, `{((snapshot.crystals :: any)[resource.id] or 0) :: number} {resource.short}`)
	end
	balance.Text = "Armazém: " .. table.concat(parts, "  ·  ")
	clearBody()
	if StationController.Open == "Upgrades" then
		title.Text = "MELHORIAS"
		renderUpgrades(snapshot)
	else
		title.Text = "ARMAZÉM"
		renderStorage(snapshot)
	end
end

local function close()
	StationController.Open = nil
	panel.Visible = false
	openedAt = nil
end

local function open(station: string)
	StationController.Open = station
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	openedAt = if root then root.Position else nil
	panel.Visible = true
	render()
end

function StationController:Init(allControllers: any)
	controllers = allControllers
	gui = Instance.new("ScreenGui")
	gui.Name = "Stations"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	panel = Ui.Panel(gui, "StationPanel", UDim2.fromOffset(540, 560))
	panel.Visible = false
	Ui.Padding(panel, 18)
	title = Ui.Label(panel, "MELHORIAS", 22, P.Foundation, Enum.Font.GothamBlack)
	title.Size = UDim2.new(1, -40, 0, 28)
	local subtitle = Ui.Label(panel, "Fundação Horizonte · Base de operações", 12, Ui.QUIET)
	subtitle.Position = UDim2.fromOffset(0, 30)
	balance = Ui.Label(panel, "", 14, P.CrystalCommon, Enum.Font.GothamBold)
	balance.Position = UDim2.fromOffset(0, 54)
	body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, 86)
	body.Size = UDim2.new(1, 0, 1, -86)
	body.Parent = panel
	Ui.List(body, 8)
	Ui.CloseButton(panel, close)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function StationController:Start()
	Net.Client.On("OpenStation", function(payload: any)
		if type(payload) == "table" and (payload.station == "Upgrades" or payload.station == "Storage") then
			open(payload.station)
		end
	end)
	controllers.DataController.Changed:Connect(render)
	-- Fecha o painel ao se afastar da estação.
	RunService.Heartbeat:Connect(function()
		local origin = openedAt
		if not StationController.Open or not origin then
			return
		end
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root or (root.Position - origin).Magnitude > CLOSE_DISTANCE then
			close()
		end
	end)
end

return StationController
