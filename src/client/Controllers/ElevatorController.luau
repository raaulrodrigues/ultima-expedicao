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
local HALF = 17 -- distância das paredes do poço ao centro (cabine: 8)
local GUIDE_X = 10.2 -- trilhos-guia logo fora da cabine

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

-- Um anel do poço. Regra de construção: nada entra no "volume livre" da cabine
-- (|x|, |z| < CLEAR); rochas e cristais ficam embutidos na parede e só afloram
-- até ~1,5 stud, então nunca atravessam a cabine.
local function buildSegment(parent: Instance, index: number, rng: Random): Model
	local seg = Instance.new("Model")
	seg.Name = "ShaftSegment"
	local base = CFrame.new()
	local landing = index % 4 == 0
	local landingSide = rng:NextInteger(0, 3)
	for side = 0, 3 do
		local rot = CFrame.Angles(0, side * math.pi / 2, 0)
		if landing and side == landingSide then
			-- Acesso a uma galeria antiga: moldura de aço, recesso escuro e lâmpada.
			for _, x in { -HALF + 2, HALF - 2 } do
				local wall = part(seg, Vector3.new(4 + 2, SEGMENT_H, 3), base * rot * CFrame.new(x + (if x < 0 then -1 else 1), 0, -HALF - 1.5), STRATA[1], Enum.Material.Slate)
				wall.Name = "Wall"
			end
			local lintel = part(seg, Vector3.new(HALF * 2 - 8, SEGMENT_H - 12, 3), base * rot * CFrame.new(0, 6, -HALF - 1.5), STRATA[1], Enum.Material.Slate)
			lintel.Name = "Wall"
			part(seg, Vector3.new(HALF * 2 - 8, 12, 1), base * rot * CFrame.new(0, -6, -HALF - 10), Color3.fromRGB(8, 9, 12), Enum.Material.Slate)
			part(seg, Vector3.new(HALF * 2 - 8, 1, 10), base * rot * CFrame.new(0, -12.5, -HALF - 5), P.Metal, Enum.Material.DiamondPlate)
			for _, x in { -(HALF - 4.5), HALF - 4.5 } do
				part(seg, Vector3.new(1, 12, 1), base * rot * CFrame.new(x, -6, -HALF + 0.2), P.Foundation, Enum.Material.Metal)
			end
			part(seg, Vector3.new(HALF * 2 - 8, 1, 1), base * rot * CFrame.new(0, 0.5, -HALF + 0.2), P.Foundation, Enum.Material.Metal)
			local lamp = part(seg, Vector3.new(1.4, 0.8, 1.4), base * rot * CFrame.new(0, -0.6, -HALF - 3), P.Foundation, Enum.Material.Neon)
			local light = Instance.new("PointLight")
			light.Color = P.Foundation
			light.Range = 16
			light.Brightness = 1.2
			light.Parent = lamp
		else
			local wall = part(seg, Vector3.new(HALF * 2 + 6, SEGMENT_H, 3), base * rot * CFrame.new(0, 0, -HALF - 1.5), STRATA[1], Enum.Material.Slate)
			wall.Name = "Wall"
			for _ = 1, 3 do
				local size = rng:NextNumber(3, 6)
				-- Centro atrás da face da parede: aflora no máximo 1,2 stud.
				local depth = HALF + size * 0.5 - rng:NextNumber(0.4, 1.2)
				local rock = part(seg, Vector3.new(size * 1.3, size, size), base * rot * CFrame.new(rng:NextNumber(-HALF + 3, HALF - 3), rng:NextNumber(-SEGMENT_H / 2 + 3, SEGMENT_H / 2 - 3), -depth) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.3, 0.3)), STRATA[1], Enum.Material.Rock)
				rock.Name = "Wall"
			end
		end
	end
	-- Trilhos-guia da cabine (contínuos, fora do volume livre) com suportes na parede.
	for _, x in { -GUIDE_X, GUIDE_X } do
		part(seg, Vector3.new(0.8, SEGMENT_H + 0.05, 1.8), base * CFrame.new(x, 0, 0), P.Metal, Enum.Material.Metal)
		local bracketLen = HALF - GUIDE_X
		part(seg, Vector3.new(bracketLen, 0.6, 0.6), base * CFrame.new(x + (if x < 0 then -1 else 1) * bracketLen / 2, SEGMENT_H / 2 - 2, 0), P.Metal, Enum.Material.Metal)
	end
	-- Anel de aço da Fundação encostado nas paredes (em 2 de cada 3 anéis).
	if index % 3 ~= 1 then
		for side = 0, 3 do
			local rot = CFrame.Angles(0, side * math.pi / 2, 0)
			part(seg, Vector3.new(HALF * 2, 1, 0.8), base * rot * CFrame.new(0, SEGMENT_H / 2 - 1, -HALF + 0.4), P.Foundation:Lerp(P.Metal, 0.6), Enum.Material.Metal)
		end
	end
	-- Lâmpada de serviço gradeada na parede.
	if index % 2 == 0 then
		local lamp = part(seg, Vector3.new(1.2, 1.6, 0.6), base * CFrame.new(HALF - 0.4, 0, 6) * CFrame.Angles(0, math.pi / 2, 0), P.Foundation, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color = P.Foundation
		light.Range = 20
		light.Brightness = 1.4
		light.Parent = lamp
	end
	-- Veio de cristal embutido na parede (aflora até ~2 studs).
	if rng:NextNumber() < 0.4 then
		local rot = CFrame.Angles(0, rng:NextInteger(0, 3) * math.pi / 2, 0)
		local color = if rng:NextNumber() < 0.3 then P.CrystalRare else P.CrystalCommon
		for _ = 1, rng:NextInteger(2, 4) do
			local len = rng:NextNumber(2.5, 4)
			local crystal = part(seg, Vector3.new(0.9, 0.9, len), base * rot * CFrame.new(rng:NextNumber(-HALF + 4, HALF - 4), rng:NextNumber(-7, 7), -HALF - len / 2 + 1.8) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(-0.4, 0.4), math.pi / 4), color, Enum.Material.Neon)
			crystal.Name = "Crystal"
		end
		local glow = part(seg, Vector3.new(0.5, 0.5, 0.5), base * rot * CFrame.new(0, 0, -HALF + 1), color, Enum.Material.Neon)
		glow.Transparency = 1
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 12
		light.Brightness = 1
		light.Parent = glow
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
