--!strict
-- Passe de arte da superfície: a base fica num vale cercado por paredões de rocha.
-- Relevo por mapa de altura (math.noise) em colunas de terreno, chão com manchas de
-- grama seca e areia, pedras, nuvens e o pátio vestido como acampamento da Fundação.
-- Determinístico e refeito a cada boot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)
local CaveProps = require(script.Parent.CaveProps)
local PartKit = require(script.Parent.PartKit)

local M = Enum.Material
local P = World.Palette
local BaseLandscape = {}

local EXTENT = 660 -- metade do lado da área de terreno
local COLUMN = 12 -- largura das colunas do relevo
local VALLEY = 200 -- raio plano em volta da base
local RIDGE_START = 300 -- onde os paredões já estão na altura cheia
local SEED = 19.07

local function ridgeHeight(x: number, z: number): number
	local d = math.sqrt(x * x + z * z)
	if d < VALLEY then
		return 0
	end
	local ramp = math.clamp((d - VALLEY) / (RIDGE_START - VALLEY), 0, 1)
	ramp = ramp * ramp * (3 - 2 * ramp) -- suaviza a subida
	local broad = math.noise(x / 260, z / 260, SEED) * 0.5 + 0.5
	local detail = math.noise(x / 70, z / 70, SEED + 3) * 0.5 + 0.5
	local h = ramp * (40 + broad * 130 + detail * 30)
	-- Cortes que lembram uma pedreira: degraus de 6 studs nas encostas.
	return math.floor(h / 6) * 6
end

local function heightMaterial(h: number, x: number, z: number): Enum.Material
	if h > 150 then
		return M.Slate
	elseif h > 30 then
		return if math.noise(x / 40, z / 40, SEED + 7) > 0.15 then M.Limestone else M.Rock
	end
	return M.Ground
end

local function terrainRelief(o: Vector3)
	local terrain = workspace.Terrain
	-- Chão do planalto
	terrain:FillBlock(CFrame.new(o + Vector3.new(0, -8, 0)), Vector3.new(EXTENT * 2, 16, EXTENT * 2), M.Ground)
	-- Manchas de grama seca e areia no vale: discos achatados sobrepostos (bordas
	-- orgânicas em vez de quadrados).
	local rng = Random.new(77)
	for _ = 1, 90 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local distance = rng:NextNumber(105, VALLEY + 60)
		local center = o + Vector3.new(math.cos(angle) * distance, -2, math.sin(angle) * distance)
		local material = if rng:NextNumber() < 0.65 then M.Grass else M.Sand
		for _ = 1, rng:NextInteger(2, 4) do
			local offset = Vector3.new(rng:NextNumber(-14, 14), 0, rng:NextNumber(-14, 14))
			terrain:FillCylinder(CFrame.new(center + offset), 4, rng:NextNumber(7, 16), material)
		end
	end
	-- Paredões
	for x = -EXTENT, EXTENT - COLUMN, COLUMN do
		for z = -EXTENT, EXTENT - COLUMN, COLUMN do
			local cx, cz = x + COLUMN / 2, z + COLUMN / 2
			local h = ridgeHeight(cx, cz)
			if h > 0 then
				terrain:FillBlock(CFrame.new(o + Vector3.new(cx, h / 2, cz)), Vector3.new(COLUMN, h, COLUMN), heightMaterial(h, cx, cz))
			end
		end
	end
end

local function lampPost(parent: Instance, cframe: CFrame)
	PartKit.Part({ Name = "LampPost", Size = Vector3.new(0.8, 12, 0.8), CFrame = cframe * CFrame.new(0, 6, 0), Color = P.Metal, Material = Enum.Material.Metal, Parent = parent })
	PartKit.Part({ Name = "LampArm", Size = Vector3.new(3, 0.5, 0.5), CFrame = cframe * CFrame.new(1.2, 11.8, 0), Color = P.Metal, Material = Enum.Material.Metal, Parent = parent })
	local lamp = PartKit.Part({ Name = "Lamp", Size = Vector3.new(1.4, 0.6, 1.4), CFrame = cframe * CFrame.new(2.4, 11.4, 0), Color = P.Foundation, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = parent })
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 80
	light.Range = 34
	light.Brightness = 2.2
	light.Color = P.Foundation
	light.Shadows = true
	light.Parent = lamp
end

-- Barraca de lona da Fundação (estrutura de metal + lona inclinada).
local function tent(parent: Instance, cframe: CFrame)
	local canvas = Color3.fromRGB(196, 150, 92)
	for _, x in { -5, 5 } do
		for _, z in { -4, 4 } do
			PartKit.Part({ Name = "TentPole", Size = Vector3.new(0.4, 7, 0.4), CFrame = cframe * CFrame.new(x, 3.5, z), Color = P.Metal, Material = Enum.Material.Metal, Parent = parent })
		end
	end
	for _, side in { -1, 1 } do
		PartKit.Part({ Name = "TentCanvas", Size = Vector3.new(11, 0.3, 5.6), CFrame = cframe * CFrame.new(0, 8.3, side * 2.4) * CFrame.Angles(side * math.rad(25), 0, 0), Color = canvas, Material = Enum.Material.Fabric, Parent = parent })
	end
	PartKit.Part({ Name = "TentTable", Size = Vector3.new(5, 0.4, 2.5), CFrame = cframe * CFrame.new(0, 3, 0), Color = Color3.fromRGB(90, 70, 50), Material = Enum.Material.WoodPlanks, Parent = parent })
	local screen = PartKit.Part({ Name = "TentMonitor", Size = Vector3.new(1.6, 1, 0.2), CFrame = cframe * CFrame.new(0.8, 3.7, 0), Color = P.CrystalCommon, Material = Enum.Material.Neon, CanCollide = false, Parent = parent })
	PartKit.Light(screen, P.CrystalCommon, 8, 0.8)
end

-- Antena de rádio com luz piscante no topo.
local function antenna(parent: Instance, cframe: CFrame)
	for i = 0, 5 do
		PartKit.Part({ Name = "AntennaSegment", Size = Vector3.new(1.6 - i * 0.2, 6, 1.6 - i * 0.2), CFrame = cframe * CFrame.new(0, 3 + i * 6, 0), Color = if i % 2 == 0 then P.Metal else P.Danger, Material = Enum.Material.Metal, Parent = parent })
	end
	local beacon = PartKit.Part({ Name = "AntennaBeacon", Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), CFrame = cframe * CFrame.new(0, 37, 0), Color = P.Danger, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = parent })
	PartKit.Light(beacon, P.Danger, 20, 1.5)
end

local function dressYard(parent: Instance, o: Vector3, r: any)
	local folder = Instance.new("Folder")
	folder.Name = "YardProps"
	local function at(x: number, z: number, yaw: number?): CFrame
		return CFrame.new(o + Vector3.new(x, 0, z)) * CFrame.Angles(0, yaw or 0, 0)
	end
	-- Postes de luz ao longo do pátio
	for _, spot in { { -60, -10 }, { 60, -10 }, { -60, 40 }, { 60, 40 }, { -30, 75 }, { 30, 75 } } do
		lampPost(folder, at(spot[1], spot[2], if spot[1] > 0 then math.pi else 0))
	end
	-- Acampamento: barracas, caixotes e antena
	tent(folder, at(-62, 14, math.pi / 2))
	tent(folder, at(62, 14, -math.pi / 2))
	CaveProps.Supplies(folder, at(-70, 60, math.pi / 2), r)
	CaveProps.Supplies(folder, at(70, 60, -math.pi / 2), r)
	CaveProps.Camp(folder, at(-40, 62), r)
	antenna(folder, at(72, -72))
	-- Faixas de piso marcando o caminho até o elevador
	for i = 0, 5 do
		PartKit.Part({ Name = "WalkwayStripe", Size = Vector3.new(6, 0.08, 2), CFrame = at(0, 8 + i * 5) * CFrame.new(0, 0.04, 0), Color = P.Foundation, Material = Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false, Parent = folder })
	end
	folder.Parent = parent
end

function BaseLandscape.Build(parent: Instance)
	local terrain = workspace.Terrain
	local o = World.BASE_ORIGIN
	local rng = Random.new(1907)
	local r = {
		float = function(): number
			return rng:NextNumber()
		end,
		range = function(a: number, b: number): number
			return rng:NextNumber(a, b)
		end,
		int = function(a: number, b: number): number
			return rng:NextInteger(a, b)
		end,
	}

	local started = os.clock()
	terrainRelief(o)

	-- Pátio de concreto: tira o terreno debaixo para não atravessar a laje.
	terrain:FillBlock(CFrame.new(o + Vector3.new(0, -6, 0)), Vector3.new(184, 12, 184), M.Air)

	-- Pedras espalhadas no vale.
	local props = Instance.new("Folder")
	props.Name = "Landscape"
	for _ = 1, 45 do
		local angle = r.range(0, math.pi * 2)
		local distance = r.range(110, VALLEY + 40)
		CaveProps.Boulder(props, CFrame.new(o + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)), r)
	end
	props.Parent = parent
	dressYard(parent, o, r)

	-- Céu com nuvens.
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.6
	clouds.Color = Color3.fromRGB(255, 226, 200)
	clouds.Parent = terrain
	print(string.format("[Base] Paisagem pronta em %.0f ms", (os.clock() - started) * 1000))
end

return BaseLandscape
