--!strict
-- Cooperação: no escuro do Abismo, mostra sobre cada companheiro um marcador com
-- nome, distância e vida, visível através das paredes (só no cliente).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local World = require(ReplicatedStorage.Shared.Config.World)
local Ui = require(ReplicatedStorage.Shared.Util.Ui)

local TeamController = { Name = "TeamController" }

local P = World.Palette
local REFRESH = 0.2
local MAX_DISTANCE = 400

type Marker = { gui: BillboardGui, label: TextLabel, bar: Frame }
local markers: { [Player]: Marker } = {}

local function makeMarker(player: Player): Marker
	local gui = Instance.new("BillboardGui")
	gui.Name = "TeamMarker_" .. player.Name
	gui.AlwaysOnTop = true
	gui.Size = UDim2.fromOffset(140, 34)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0
	local label = Ui.Label(gui, player.DisplayName, 12, P.Foundation, Enum.Font.GothamBold)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextStrokeTransparency = 0.4
	label.Size = UDim2.new(1, 0, 0, 16)
	local back = Instance.new("Frame")
	back.AnchorPoint = Vector2.new(0.5, 0)
	back.Position = UDim2.new(0.5, 0, 0, 20)
	back.Size = UDim2.fromOffset(70, 5)
	back.BackgroundColor3 = P.RockDark
	back.BorderSizePixel = 0
	Ui.Corner(back, 2)
	back.Parent = gui
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = P.Fungus
	bar.BorderSizePixel = 0
	Ui.Corner(bar, 2)
	bar.Parent = back
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return { gui = gui, label = label, bar = bar }
end

local function removeMarker(player: Player)
	local marker = markers[player]
	if marker then
		marker.gui:Destroy()
		markers[player] = nil
	end
end

function TeamController:Start()
	local me = Players.LocalPlayer
	Players.PlayerRemoving:Connect(removeMarker)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < REFRESH then
			return
		end
		accumulator = 0
		local myCharacter = me.Character
		local myRoot = myCharacter and myCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
		local inAbyss = myRoot ~= nil and myRoot.Position.Y < World.ABYSS_THRESHOLD_Y
		for _, player in Players:GetPlayers() do
			if player ~= me then
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local head = character and character:FindFirstChild("Head") :: BasePart?
				if inAbyss and myRoot and humanoid and head and humanoid.Health > 0 and head.Position.Y < World.ABYSS_THRESHOLD_Y then
					local marker = markers[player] or makeMarker(player)
					markers[player] = marker
					marker.gui.Adornee = head
					marker.label.Text = string.format("%s  ·  %dm", player.DisplayName, math.floor((head.Position - myRoot.Position).Magnitude / 3.57))
					local ratio = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
					marker.bar.Size = UDim2.fromScale(ratio, 1)
					marker.bar.BackgroundColor3 = if ratio < 0.35 then P.Danger else P.Fungus
				else
					removeMarker(player)
				end
			end
		end
	end)
end

return TeamController
