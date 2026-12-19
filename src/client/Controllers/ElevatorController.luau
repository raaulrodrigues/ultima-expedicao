--!strict
-- Viagem de elevador no cliente: tela escurece, o jogador aparece na cabine e o poço
-- (camadas de rocha, vigas e luzes) passa em volta. Só visual: a cabine é parada no
-- servidor e o poço existe apenas neste cliente.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Elevator = require(ReplicatedStorage.Shared.Config.Elevator)
local Net = require(ReplicatedStorage.Shared.Net)
local World = require(ReplicatedStorage.Shared.Config.World)

local ElevatorController = { Name = "ElevatorController", Riding = false }

local P = World.Palette
local SEGMENT_H = 24
local SEGMENTS = 12
local HALF = 13 -- distância das paredes do poço ao centro

local controllers: any
local fade: Frame
local caption: TextLabel
local rideId = 0

local STRATA = {
	Color3.fromRGB(96, 86, 74), -- terra perto da superfície
	Color3.fromRGB(84, 82, 80),
	Color3.fromRGB(70, 76, 88),
	Color3.fromRGB(52, 60, 76),
	Color3.fromRGB(38, 46, 62), -- rocha do Abismo
}

local function part(parent: Instance, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Um anel do poço: 4 paredes de rocha irregulares, uma viga e às vezes uma lâmpada.
local function buildSegment(parent: Instance, index: number, rng: Random): Model
	local seg = Instance.new("Model")
	seg.Name = "ShaftSegment"
	local base = CFrame.new()
	for side = 0, 3 do
		local rot = CFrame.Angles(0, side * math.pi / 2, 0)
		local wall = part(seg, Vector3.new(HALF * 2 + 6, SEGMENT_H, 3), base * rot * CFrame.new(0, 0, -HALF - 1.5), STRATA[1], Enum.Material.Slate)
		wall.Name = "Wall"
		for _ = 1, 3 do
			local s = rng:NextNumber(3, 7)
			local rock = part(seg, Vector3.new(s * 1.4, s, s), base * rot * CFrame.new(rng:NextNumber(-HALF, HALF), rng:NextNumber(-SEGMENT_H / 2, SEGMENT_H / 2), -HALF + rng:NextNumber(-0.5, 1)) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), STRATA[1], Enum.Material.Rock)
			rock.Name = "Wall"
		end
	end
	-- Viga da Fundação atravessando o poço
	if index % 3 == 0 then
		part(seg, Vector3.new(HALF * 2 + 4, 1, 1), base * CFrame.new(0, SEGMENT_H / 2 - 1, -HALF + 0.8), P.Metal, Enum.Material.Metal)
		part(seg, Vector3.new(HALF * 2 + 4, 1, 1), base * CFrame.new(0, SEGMENT_H / 2 - 1, HALF - 0.8), P.Metal, Enum.Material.Metal)
	end
	-- Lâmpada de serviço
	if index % 2 == 0 then
		local lamp = part(seg, Vector3.new(1.2, 1.6, 0.6), base * CFrame.new(HALF - 0.6, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), P.Foundation, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = P.Foundation
		light.Range = 18
		light.Brightness = 1.4
		light.Parent = lamp
	end
	-- Veio de cristal de vez em quando
	if rng:NextNumber() < 0.35 then
		local crystal = part(seg, Vector3.new(1.2, rng:NextNumber(3, 6), 1.2), base * CFrame.new(-HALF + 0.8, rng:NextNumber(-6, 6), rng:NextNumber(-8, 8)) * CFrame.Angles(0, 0, rng:NextNumber(-0.8, 0.8)), if rng:NextNumber() < 0.3 then P.CrystalRare else P.CrystalCommon, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = crystal.Color
		light.Range = 10
		light.Brightness = 1
		light.Parent = crystal
	end
	seg.Parent = parent
	return seg
end

local function tint(seg: Model, color: Color3)
	for _, d in seg:GetChildren() do
		if d:IsA("BasePart") and d.Name == "Wall" then
			d.Color = color
		end
	end
end

local function strataColor(progress: number): Color3
	local f = math.clamp(progress, 0, 1) * (#STRATA - 1)
	local i = math.floor(f)
	local a = STRATA[i + 1]
	local b = STRATA[math.min(i + 2, #STRATA)]
	return a:Lerp(b, f - i)
end

local function setFade(target: number, duration: number)
	TweenService:Create(fade, TweenInfo.new(duration, Enum.EasingStyle.Sine), { BackgroundTransparency = target }):Play()
end

local function runRide(direction: string, duration: number, center: Vector3)
	rideId += 1
	local id = rideId
	ElevatorController.Riding = true
	local folder = Instance.new("Folder")
	folder.Name = "ElevatorShaft"
	local rng = Random.new()
	local segments: { Model } = {}
	for i = 1, SEGMENTS do
		table.insert(segments, buildSegment(folder, i, rng))
	end
	folder.Parent = workspace
	local down = direction == "down"
	local sign = if down then 1 else -1 -- descendo: paredes sobem
	local offset = 0
	local started = os.clock()
	caption.Text = if down then "DESCENDO AO ABISMO" else "SUBINDO PARA A BASE"
	caption.Visible = true
	fade.BackgroundTransparency = 0
	setFade(1, Elevator.FADE)
	local switchedLight = false
	if not down then
		controllers.LightingController:Apply("Abyss")
	end

	local camera = workspace.CurrentCamera
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		if id ~= rideId then
			connection:Disconnect()
			return
		end
		local elapsed = os.clock() - started
		local progress = elapsed / duration
		-- Acelera no começo e freia no fim.
		local speedFactor = math.clamp(math.min(elapsed / 1.2, (duration - elapsed) / 1.2), 0.15, 1)
		offset += Elevator.SHAFT_SPEED * speedFactor * dt * sign
		local depthProgress = if down then progress else 1 - progress
		local color = strataColor(depthProgress)
		local total = SEGMENT_H * SEGMENTS
		for i, seg in segments do
			local y = ((i - 1) * SEGMENT_H + offset) % total - total / 2
			seg:PivotTo(CFrame.new(center + Vector3.new(0, y + 6, 0)))
			tint(seg, color)
		end
		-- Tremor leve
		local shake = 0.08 * speedFactor
		camera.CFrame = camera.CFrame * CFrame.Angles(math.rad((math.random() - 0.5) * shake * 4), math.rad((math.random() - 0.5) * shake * 4), 0)
		if down and not switchedLight and progress > 0.55 then
			switchedLight = true
			controllers.LightingController:Apply("Abyss")
		end
		if not down and not switchedLight and progress > 0.6 then
			switchedLight = true
			controllers.LightingController:Apply("Base")
		end
	end)

	task.delay(duration - Elevator.FADE, function()
		if id ~= rideId then
			return
		end
		setFade(0, Elevator.FADE)
	end)
	task.delay(duration + 0.35, function()
		if id ~= rideId then
			return
		end
		connection:Disconnect()
		folder:Destroy()
		caption.Visible = false
		ElevatorController.Riding = false
		setFade(1, Elevator.FADE + 0.2)
	end)
end

function ElevatorController:Init(allControllers: any)
	controllers = allControllers
	local gui = Instance.new("ScreenGui")
	gui.Name = "ElevatorFade"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	fade = Instance.new("Frame")
	fade.Size = UDim2.fromScale(1, 1)
	fade.BackgroundColor3 = Color3.new(0, 0, 0)
	fade.BackgroundTransparency = 1
	fade.BorderSizePixel = 0
	fade.Parent = gui
	caption = Instance.new("TextLabel")
	caption.BackgroundTransparency = 1
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position = UDim2.new(0.5, 0, 1, -90)
	caption.Size = UDim2.fromOffset(500, 30)
	caption.Font = Enum.Font.GothamBold
	caption.TextSize = 18
	caption.TextColor3 = P.Foundation
	caption.TextStrokeTransparency = 0.5
	caption.Visible = false
	caption.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function ElevatorController:Start()
	Net.Client.On("ElevatorRide", function(payload: any)
		if type(payload) ~= "table" or typeof(payload.cabin) ~= "Vector3" or type(payload.duration) ~= "number" then
			return
		end
		runRide(if payload.direction == "up" then "up" else "down", math.clamp(payload.duration, 1, 20), payload.cabin)
	end)
	-- Se morrer durante a viagem, encerra o efeito.
	Players.LocalPlayer.CharacterAdded:Connect(function()
		if ElevatorController.Riding then
			rideId += 1
			ElevatorController.Riding = false
			caption.Visible = false
			setFade(1, 0.3)
			local shaft = workspace:FindFirstChild("ElevatorShaft")
			if shaft then
				shaft:Destroy()
			end
		end
	end)
end

return ElevatorController
