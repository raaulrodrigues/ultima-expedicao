--!strict
-- Contagem do elevador de carga na tela, com aviso se o jogador está fora da plataforma.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local World = require(ReplicatedStorage.Shared.Config.World)
local Ui = require(ReplicatedStorage.Shared.Util.Ui)

local ExtractionController = { Name = "ExtractionController" }

local P = World.Palette
local PAD_HALF = 15 -- metade da plataforma (26) mais folga, só para o aviso visual

local frame: Frame
local timer: TextLabel
local hint: TextLabel
local endsAt: number? = nil
local padPosition: Vector3? = nil

function ExtractionController:Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ExtractionHud"
	gui.ResetOnSpawn = false
	frame = Instance.new("Frame")
	frame.Name = "Countdown"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 96)
	frame.Size = UDim2.fromOffset(320, 58)
	frame.BackgroundColor3 = P.RockDark
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	frame.Visible = false
	Ui.Corner(frame, 8)
	Ui.Stroke(frame, P.Foundation, 1.5)
	Ui.Padding(frame, 8)
	timer = Ui.Label(frame, "", 18, P.Foundation, Enum.Font.GothamBlack)
	timer.TextXAlignment = Enum.TextXAlignment.Center
	hint = Ui.Label(frame, "", 12, Ui.TEXT)
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.Position = UDim2.fromOffset(0, 24)
	frame.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function ExtractionController:Start()
	Net.Client.On("ExtractionState", function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		if payload.state == "Countdown" and type(payload.endsAt) == "number" then
			endsAt = payload.endsAt
			padPosition = if typeof(payload.position) == "Vector3" then payload.position else nil
			frame.Visible = true
		else
			endsAt = nil
			frame.Visible = false
		end
	end)
	RunService.Heartbeat:Connect(function()
		local finish = endsAt
		if not finish then
			return
		end
		local remaining = math.max(0, finish - workspace:GetServerTimeNow())
		timer.Text = string.format("ELEVADOR DE CARGA  %d s", math.ceil(remaining))
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local onPad = false
		if root and padPosition then
			local d = root.Position - padPosition
			onPad = math.abs(d.X) <= PAD_HALF and math.abs(d.Z) <= PAD_HALF and math.abs(d.Y) <= 12
		end
		hint.Text = if onPad then "Fique na plataforma e segure as criaturas!" else "Corra para a plataforma de extração!"
		hint.TextColor3 = if onPad then Ui.TEXT else P.Danger
	end)
end

return ExtractionController
