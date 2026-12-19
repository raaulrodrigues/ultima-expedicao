--!strict
-- "O Abismo reage" no cliente: medidor de ruído, avisos de agitação/desabamento
-- (com tremor de câmera) e envio da direção da câmera para o servidor (usada pelo
-- Observador e pela lanterna contra o Rastejante; o servidor trata como dica).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local World = require(ReplicatedStorage.Shared.Config.World)

local AbyssController = { Name = "AbyssController", Level = 0 }

local P = World.Palette
local LOOK_INTERVAL = 0.2
local SHAKE_RADIUS = 60

local controllers: any
local meter: Frame
local fill: Frame
local caption: TextLabel
local banner: TextLabel
local shakeUntil = 0
local shakeStrength = 0

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function showBanner(text: string, color: Color3, duration: number)
	banner.Text = text
	banner.TextColor3 = color
	banner.TextTransparency = 0
	banner.Visible = true
	TweenService:Create(banner, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, duration), { TextTransparency = 1 }):Play()
end

local function setLevel(level: number, agitated: number, max: number)
	AbyssController.Level = level
	local alpha = math.clamp(level / max, 0, 1)
	TweenService:Create(fill, TweenInfo.new(0.3), { Size = UDim2.fromScale(alpha, 1) }):Play()
	fill.BackgroundColor3 = if level >= agitated then P.Danger elseif level >= agitated * 0.6 then P.Foundation else P.CrystalCommon
	caption.Text = if level >= agitated then "O ABISMO SE AGITA" else "RUÍDO"
	caption.TextColor3 = if level >= agitated then P.Danger else Color3.fromRGB(150, 162, 178)
end

local function distanceTo(position: Vector3): number
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if root then (root.Position - position).Magnitude else math.huge
end

function AbyssController:Init(allControllers: any)
	controllers = allControllers
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbyssHud"
	gui.ResetOnSpawn = false

	meter = Instance.new("Frame")
	meter.Name = "NoiseMeter"
	meter.AnchorPoint = Vector2.new(0.5, 0)
	meter.Position = UDim2.new(0.5, 0, 0, 74)
	meter.Size = UDim2.fromOffset(180, 6)
	meter.BackgroundColor3 = P.RockDark
	meter.BackgroundTransparency = 0.2
	meter.BorderSizePixel = 0
	meter.Visible = false
	corner(meter, 3)
	local stroke = Instance.new("UIStroke")
	stroke.Color = P.RockLit
	stroke.Parent = meter
	fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = P.CrystalCommon
	fill.BorderSizePixel = 0
	corner(fill, 3)
	fill.Parent = meter
	caption = Instance.new("TextLabel")
	caption.BackgroundTransparency = 1
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position = UDim2.new(0.5, 0, 0, -3)
	caption.Size = UDim2.fromOffset(180, 14)
	caption.Font = Enum.Font.GothamBold
	caption.TextSize = 10
	caption.Text = "RUÍDO"
	caption.TextColor3 = Color3.fromRGB(150, 162, 178)
	caption.Parent = meter
	meter.Parent = gui

	banner = Instance.new("TextLabel")
	banner.Name = "AbyssBanner"
	banner.BackgroundTransparency = 1
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.3)
	banner.Size = UDim2.fromOffset(600, 40)
	banner.Font = Enum.Font.GothamBlack
	banner.TextSize = 26
	banner.TextStrokeTransparency = 0.5
	banner.Visible = false
	banner.Parent = gui

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function AbyssController:Start()
	Net.Client.On("NoiseLevel", function(payload: any)
		if type(payload) == "table" and type(payload.level) == "number" then
			setLevel(payload.level, tonumber(payload.agitated) or 60, tonumber(payload.max) or 100)
		end
	end)
	Net.Client.On("AbyssEvent", function(payload: any)
		if type(payload) ~= "table" then
			return
		end
		local position = if typeof(payload.position) == "Vector3" then payload.position else nil
		local near = position ~= nil and distanceTo(position) <= SHAKE_RADIUS
		if payload.kind == "Collapse" then
			if near then
				showBanner("DESABAMENTO! SAIA DAÍ!", P.Danger, tonumber(payload.warning) or 2.5)
				shakeUntil = os.clock() + (tonumber(payload.warning) or 2.5) + 1
				shakeStrength = 0.35
			else
				showBanner("Você ouve pedras desabando ao longe…", P.Foundation, 2)
			end
		elseif payload.kind == "Agitated" then
			showBanner("O Abismo se agita…", P.Danger, 2)
			if near then
				shakeUntil = os.clock() + 0.8
				shakeStrength = 0.15
			end
		end
	end)

	local expedition = controllers.ExpeditionController
	expedition.ZoneChanged:Connect(function(inAbyss: boolean)
		meter.Visible = inAbyss
	end)
	meter.Visible = expedition.InAbyss

	-- Tremor de câmera (só visual, no cliente).
	RunService:BindToRenderStep("AbyssShake", Enum.RenderPriority.Camera.Value + 1, function()
		local remaining = shakeUntil - os.clock()
		if remaining > 0 then
			local camera = workspace.CurrentCamera
			local s = shakeStrength * math.min(remaining, 1)
			camera.CFrame = camera.CFrame * CFrame.Angles(math.rad((math.random() - 0.5) * s * 4), math.rad((math.random() - 0.5) * s * 4), 0)
		end
	end)

	-- Envia a direção da câmera enquanto está no Abismo.
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < LOOK_INTERVAL or not expedition.InAbyss then
			return
		end
		accumulator = 0
		Net.Client.Fire("ReportLook", workspace.CurrentCamera.CFrame.LookVector)
	end)
end

return AbyssController
