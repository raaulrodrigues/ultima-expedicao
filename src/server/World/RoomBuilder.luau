--!strict
-- Constrói uma sala da Floresta Mineral em greybox a partir de um Room do Layout.
-- Cada sala ocupa uma célula da grade; portas ficam no meio de cada lado e são
-- ligadas à célula vizinha por um túnel curto, então salas nunca se sobrepõem.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GenerationConfig = require(ReplicatedStorage.Shared.Config.Generation)
local World = require(ReplicatedStorage.Shared.Config.World)
local Layout = require(script.Parent.Layout)
local PartKit = require(script.Parent.PartKit)
local CaveSkin = require(script.Parent.CaveSkin)
local CaveProps = require(script.Parent.CaveProps)
local Assets = require(script.Parent.Assets)
local OreNodes = require(script.Parent.OreNodes)
local LootProps = require(script.Parent.LootProps)
local RoomThemes = require(script.Parent.RoomThemes)
local Loot = require(ReplicatedStorage.Shared.Config.Loot)

local P = World.Palette
local CELL = GenerationConfig.CELL_SIZE
local DOOR_W = GenerationConfig.DOOR_WIDTH
local DOOR_H = GenerationConfig.DOOR_HEIGHT
local T = 2 -- espessura das paredes

local ROTATION: { [string]: CFrame } = {
	N = CFrame.Angles(0, 0, 0),
	E = CFrame.Angles(0, -math.pi / 2, 0),
	S = CFrame.Angles(0, math.pi, 0),
	W = CFrame.Angles(0, math.pi / 2, 0),
}

local RoomBuilder = {}

-- Gerador local da sala (determinístico a partir de variant + posição).
local function roomRng(room: Layout.Room): any
	local state = (room.variant * 7349 + (room.x + 64) * 131 + (room.z + 64) * 977) % 2147483647
	if state == 0 then
		state = 1
	end
	local rng = {}
	function rng.float(): number
		state = (state * 48271) % 2147483647
		return (state - 1) / 2147483646
	end
	function rng.range(a: number, b: number): number
		return a + (b - a) * rng.float()
	end
	function rng.int(a: number, b: number): number
		return a + math.floor(rng.float() * (b - a + 1)) % (b - a + 1)
	end
	return rng
end

type Dims = { hx: number, hz: number, height: number }

local function dimensionsFor(room: Layout.Room, rng: any): Dims
	local kind = room.kind
	if kind == "Corridor" then
		local across = (DOOR_W + 10) / 2
		local along = CELL / 2 - 2
		if room.doors.N then
			return { hx = across, hz = along, height = 18 }
		end
		return { hx = along, hz = across, height = 18 }
	elseif kind == "Start" then
		return { hx = 30, hz = 30, height = 24 }
	elseif kind == "Extraction" then
		return { hx = 32, hz = 32, height = 30 }
	elseif kind == "DeepVein" then
		local h = 40 - rng.int(0, 2) * 4
		return { hx = h, hz = h, height = 36 + rng.int(0, 2) * 4 }
	end
	local hx = 42 - rng.int(0, 3) * 4
	local hz = 42 - rng.int(0, 3) * 4
	return { hx = hx, hz = hz, height = 30 + rng.int(0, 3) * 4 }
end

local function buildShell(model: Model, center: CFrame, room: Layout.Room, dims: Dims)
	local hx, hz, height = dims.hx, dims.hz, dims.height

	PartKit.Part({ Name = "Floor", Size = Vector3.new(2 * hx + 2 * T, 2, 2 * hz + 2 * T), CFrame = center * CFrame.new(0, -1, 0), Color = P.RockLit, Material = Enum.Material.Slate, Parent = model })
	PartKit.Part({ Name = "Ceiling", Size = Vector3.new(2 * hx + 2 * T, 2, 2 * hz + 2 * T), CFrame = center * CFrame.new(0, height + 1, 0), Color = P.RockDark, Material = Enum.Material.Basalt, CastShadow = false, Parent = model })

	for dir, rotation in ROTATION do
		local frame = center * rotation
		-- Em N/S a parede cobre a largura em X; em E/W, a largura em Z.
		local halfAlong = if dir == "N" or dir == "S" then hx else hz
		local halfDepth = if dir == "N" or dir == "S" then hz else hx
		local wallLength = 2 * halfAlong + 2 * T
		local wallZ = -(halfDepth + T / 2)
		local hasDoor = (room.doors :: any)[dir] == true

		if not hasDoor then
			PartKit.Part({ Name = `Wall{dir}`, Size = Vector3.new(wallLength, height, T), CFrame = frame * CFrame.new(0, height / 2, wallZ), Color = P.RockDark, Material = Enum.Material.Basalt, Parent = model })
		else
			local segment = (wallLength - DOOR_W) / 2
			local segX = DOOR_W / 2 + segment / 2
			PartKit.Part({ Name = `Wall{dir}L`, Size = Vector3.new(segment, height, T), CFrame = frame * CFrame.new(-segX, height / 2, wallZ), Color = P.RockDark, Material = Enum.Material.Basalt, Parent = model })
			PartKit.Part({ Name = `Wall{dir}R`, Size = Vector3.new(segment, height, T), CFrame = frame * CFrame.new(segX, height / 2, wallZ), Color = P.RockDark, Material = Enum.Material.Basalt, Parent = model })
			if height > DOOR_H then
				PartKit.Part({ Name = `Lintel{dir}`, Size = Vector3.new(DOOR_W, height - DOOR_H, T), CFrame = frame * CFrame.new(0, DOOR_H + (height - DOOR_H) / 2, wallZ), Color = P.RockDark, Material = Enum.Material.Basalt, Parent = model })
			end

			-- Túnel até a borda da célula.
			local tunnelLength = CELL / 2 - halfDepth
			if tunnelLength > 0.05 then
				local tz = -(halfDepth + tunnelLength / 2)
				PartKit.Part({ Name = `TunnelFloor{dir}`, Size = Vector3.new(DOOR_W + 2 * T, 2, tunnelLength), CFrame = frame * CFrame.new(0, -1, tz), Color = P.RockLit, Material = Enum.Material.Slate, Parent = model })
				PartKit.Part({ Name = `TunnelCeiling{dir}`, Size = Vector3.new(DOOR_W + 2 * T, 2, tunnelLength), CFrame = frame * CFrame.new(0, DOOR_H + 1, tz), Color = P.RockDark, Material = Enum.Material.Basalt, CastShadow = false, Parent = model })
				for _, side in { -1, 1 } do
					PartKit.Part({ Name = `TunnelWall{dir}`, Size = Vector3.new(T, DOOR_H, tunnelLength), CFrame = frame * CFrame.new(side * (DOOR_W / 2 + T / 2), DOOR_H / 2, tz), Color = P.RockDark, Material = Enum.Material.Basalt, Parent = model })
				end
			end
		end
	end
end

-- Posição aleatória junto às paredes, longe das portas (que ficam no meio de cada lado).
local function wallSpot(rng: any, dims: Dims, inset: number): Vector3
	local side = rng.int(1, 4)
	local alongHalf = if side <= 2 then dims.hx else dims.hz
	local depthHalf = if side <= 2 then dims.hz else dims.hx
	local minAlong = DOOR_W / 2 + 5
	local maxAlong = alongHalf - inset
	local along = if maxAlong > minAlong then rng.range(minAlong, maxAlong) else maxAlong
	if rng.float() < 0.5 then
		along = -along
	end
	local depth = depthHalf - inset
	if side == 1 then
		return Vector3.new(along, 0, -depth)
	elseif side == 2 then
		return Vector3.new(along, 0, depth)
	elseif side == 3 then
		return Vector3.new(depth, 0, along)
	end
	return Vector3.new(-depth, 0, along)
end

local function glintEmitter(parent: BasePart, color: Color3)
	local glint = Instance.new("ParticleEmitter")
	glint.Name = "Glint"
	glint.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	glint.LightEmission = 1
	glint.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0) })
	glint.Lifetime = NumberRange.new(0.8, 1.4)
	glint.Rate = 4
	glint.Speed = NumberRange.new(0.5, 1.5)
	glint.SpreadAngle = Vector2.new(180, 180)
	glint.Shape = Enum.ParticleEmitterShape.Box
	glint.Parent = parent
end

-- Cristal com modelo de arte importado (ServerStorage.Assets.Crystals), se houver.
local function artCrystal(model: Model, base: CFrame, rng: any, kind: "common" | "rare"): boolean
	local variants = Assets.CrystalVariants(if kind == "rare" then "Rare" else "Common")
	if #variants == 0 then
		return false
	end
	local cluster = Assets.Prepare(variants[rng.int(1, #variants)]:Clone(), true)
	cluster.Name = if kind == "rare" then "RareCrystal" else "CommonCrystal"
	local scale = rng.range(0.85, 1.15)
	if math.abs(scale - 1) > 0.01 then
		cluster:ScaleTo(cluster:GetScale() * scale)
	end
	Assets.PlaceOnFloor(cluster, base * CFrame.Angles(0, rng.range(0, math.pi * 2), 0))
	local color = if kind == "rare" then P.CrystalRare else P.CrystalCommon
	local core = Assets.LargestPart(cluster)
	if core then
		PartKit.Light(core, color, if kind == "rare" then 18 else 14, if kind == "rare" then 1.6 else 1.1)
		cluster.PrimaryPart = core
		if kind == "rare" then
			glintEmitter(core, color)
		end
	end
	cluster:SetAttribute("CrystalKind", kind)
	CollectionService:AddTag(cluster, "Crystal")
	cluster.Parent = model
	return true
end

local function crystalCluster(model: Model, base: CFrame, rng: any, kind: string)
	if kind == "iron" then
		OreNodes.Iron(model, base, rng)
		return
	elseif kind == "amber" then
		OreNodes.Amber(model, base, rng)
		return
	end
	if artCrystal(model, base, rng, kind :: any) then
		return
	end
	local cluster = Instance.new("Model")
	cluster.Name = if kind == "rare" then "RareCrystal" else "CommonCrystal"
	local color = if kind == "rare" then P.CrystalRare else P.CrystalCommon
	local count = rng.int(3, 5)
	local core: Part? = nil
	for i = 1, count do
		local h = if i == 1 then rng.range(7, 11) else rng.range(3.5, 7)
		local w = if i == 1 then rng.range(2.2, 3) else rng.range(1.2, 2.2)
		local tilt = CFrame.Angles(math.rad(rng.range(-25, 25)), math.rad(rng.range(0, 360)), math.rad(rng.range(-25, 25)))
		local offset = if i == 1 then Vector3.zero else Vector3.new(rng.range(-2, 2), 0, rng.range(-2, 2))
		local shardFrame = base * CFrame.new(offset) * tilt
		local part = PartKit.Part({
			Name = "Shard",
			Size = Vector3.new(w, h, w),
			CFrame = shardFrame * CFrame.new(0, h / 2 - 0.5, 0),
			Color = color,
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			Parent = cluster,
		})
		part.Reflectance = 0.15
		-- Ponta facetada (bloco girado 45° que afina) e núcleo luminoso visto através do vidro.
		local tipH = w * 1.3
		PartKit.Part({
			Name = "ShardTip",
			Size = Vector3.new(w * 0.72, tipH, w * 0.72),
			CFrame = shardFrame * CFrame.new(0, h - 0.5 + tipH / 2 - 0.3, 0) * CFrame.Angles(0, math.pi / 4, 0),
			Color = color,
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			CastShadow = false,
			Parent = cluster,
		})
		PartKit.Part({
			Name = "ShardCore",
			Size = Vector3.new(w * 0.35, h * 0.8, w * 0.35),
			CFrame = shardFrame * CFrame.new(0, h / 2 - 0.5, 0),
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 0.25,
			CanCollide = false,
			CastShadow = false,
			Parent = cluster,
		})
		if i == 1 then
			core = part
		end
	end
	-- Base de rocha onde o cristal brota.
	PartKit.Part({
		Name = "CrystalBed",
		Size = Vector3.new(rng.range(4, 5.5), 1.4, rng.range(4, 5.5)),
		CFrame = base * CFrame.new(0, 0.3, 0) * CFrame.Angles(rng.range(-0.15, 0.15), rng.range(0, math.pi), rng.range(-0.15, 0.15)),
		Color = Color3.fromRGB(46, 52, 64),
		Material = Enum.Material.Basalt,
		Parent = cluster,
	})
	if core then
		PartKit.Light(core, color, if kind == "rare" then 18 else 14, if kind == "rare" then 1.6 else 1.1)
		cluster.PrimaryPart = core
		if kind == "rare" then
			-- Passe visual: cristais raros cintilam para se destacar de longe.
			glintEmitter(core, color)
		end
	end
	cluster:SetAttribute("CrystalKind", kind)
	CollectionService:AddTag(cluster, "Crystal")
	cluster.Parent = model
end

-- Passe visual: poeira mineral flutuando no ar (barata: uma fonte por sala).
local function ambientDust(model: Model, center: CFrame, room: Layout.Room, dims: Dims)
	local volume = PartKit.Part({ Name = "DustVolume", Size = Vector3.new(dims.hx * 2 - 4, 1, dims.hz * 2 - 4), CFrame = center * CFrame.new(0, dims.height * 0.6, 0), Transparency = 1, CanCollide = false, CastShadow = false, Parent = model })
	volume.CanQuery = false
	volume.CanTouch = false
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "Dust"
	local tint = if room.kind == "DeepVein" then P.CrystalRare else P.CrystalCommon
	dust.Color = ColorSequence.new(tint)
	dust.LightEmission = 0.8
	dust.LightInfluence = 0
	dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) })
	dust.Size = NumberSequence.new(0.18)
	dust.Lifetime = NumberRange.new(6, 10)
	dust.Rate = if room.kind == "Corridor" then 2 else 5
	dust.Speed = NumberRange.new(0.3, 0.8)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Acceleration = Vector3.new(0, -0.15, 0)
	dust.Shape = Enum.ParticleEmitterShape.Box
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	dust.Parent = volume
end

local function fungus(model: Model, base: CFrame, rng: any)
	local scale = rng.range(0.8, 1.4)
	local stemHeight = 5 * scale
	PartKit.Part({ Name = "FungusStem", Size = Vector3.new(1.2 * scale, stemHeight, 1.2 * scale), CFrame = base * CFrame.new(0, stemHeight / 2, 0), Color = Color3.fromRGB(79, 143, 71), Material = Enum.Material.SmoothPlastic, Parent = model })
	local cap = PartKit.Part({
		Name = "FungusCap",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.4 * scale, 7 * scale, 7 * scale),
		CFrame = base * CFrame.new(0, stemHeight + 0.4, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color = P.Fungus,
		Material = Enum.Material.Neon,
		Parent = model,
	})
	PartKit.Light(cap, P.Fungus, 12, 0.8)
end

local function pillar(model: Model, base: CFrame, rng: any, height: number)
	local w = rng.range(5, 8)
	PartKit.Part({ Name = "RockPillar", Size = Vector3.new(w, height, w * rng.range(0.8, 1.2)), CFrame = base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, math.rad(rng.range(0, 90)), 0), Color = P.RockDark, Material = Enum.Material.Basalt, Parent = model })
end

local function marker(model: Model, name: string, tag: string, position: CFrame)
	local part = PartKit.Part({ Name = name, Size = Vector3.new(1, 1, 1), CFrame = position, Transparency = 1, CanCollide = false, CastShadow = false, Parent = model })
	part.CanQuery = false
	part.CanTouch = false
	CollectionService:AddTag(part, tag)
	return part
end

local function decorate(model: Model, center: CFrame, room: Layout.Room, dims: Dims, rng: any)
	local kind = room.kind
	if kind == "Start" then
		PartKit.Part({ Name = "LandingPlatform", Size = Vector3.new(22, 0.6, 22), CFrame = center * CFrame.new(0, 0.3, 0), Color = P.Metal, Material = Enum.Material.DiamondPlate, Parent = model })
		for _, offset in { Vector3.new(-12, 0, -12), Vector3.new(12, 0, -12), Vector3.new(-12, 0, 12), Vector3.new(12, 0, 12) } do
			PartKit.Part({ Name = "LampPost", Size = Vector3.new(1, 10, 1), CFrame = center * CFrame.new(offset + Vector3.new(0, 5, 0)), Color = P.Metal, Material = Enum.Material.Metal, Parent = model })
			local lamp = PartKit.Part({ Name = "Lamp", Size = Vector3.new(1.6, 1, 1.6), CFrame = center * CFrame.new(offset + Vector3.new(0, 10.4, 0)), Color = P.Foundation, Material = Enum.Material.Neon, Parent = model })
			PartKit.Light(lamp, P.Foundation, 22, 1.3)
		end
		PartKit.Part({ Name = "ReturnConsole", Size = Vector3.new(3, 4, 2), CFrame = center * CFrame.new(10, 2.6, 7) * CFrame.Angles(0, math.rad(-35), 0), Color = P.RockDark, Material = Enum.Material.Metal, Parent = model })
		PartKit.Part({ Name = "ReturnScreen", Size = Vector3.new(2.6, 1.4, 0.2), CFrame = center * CFrame.new(10, 2.6, 7) * CFrame.Angles(0, math.rad(-35), 0) * CFrame.new(0, 1.3, -1.1), Color = P.Foundation, Material = Enum.Material.Neon, Parent = model })
		marker(model, "PlayerSpawn", "PlayerSpawn", center * CFrame.new(0, 3, -4))
		crystalCluster(model, center * CFrame.new(wallSpot(rng, dims, 4)), rng, "common")
		return
	end

	if kind == "Extraction" then
		local beacon = PartKit.Part({ Name = "ExtractionBeacon", Shape = Enum.PartType.Cylinder, Size = Vector3.new(dims.height - 2, 2.5, 2.5), CFrame = center * CFrame.new(0, (dims.height - 2) / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = P.Foundation, Material = Enum.Material.Neon, CastShadow = false, Parent = model })
		PartKit.Light(beacon, P.Foundation, 40, 2)
		PartKit.Part({ Name = "ExtractionPad", Size = Vector3.new(26, 0.6, 26), CFrame = center * CFrame.new(0, 0.3, 0), Color = P.Metal, Material = Enum.Material.DiamondPlate, Parent = model })
		local zone = marker(model, "ExtractionZone", "ExtractionZone", center * CFrame.new(0, 6, 0))
		zone.Size = Vector3.new(26, 12, 26)
		for _ = 1, 2 do
			crystalCluster(model, center * CFrame.new(wallSpot(rng, dims, 4)), rng, "common")
		end
		return
	end

	if kind == "Corridor" then
		for _ = 1, rng.int(0, 2) do
			local alongZ = room.doors.N
			local along = rng.range(-CELL / 2 + 10, CELL / 2 - 10)
			local across = (if rng.float() < 0.5 then -1 else 1) * (dims.hx - 2)
			local pos = if alongZ then Vector3.new(across, 0, along) else Vector3.new(along, 0, (if rng.float() < 0.5 then -1 else 1) * (dims.hz - 2))
			crystalCluster(model, center * CFrame.new(pos), rng, "common")
		end
		local alongZ = room.doors.N
		local function corridorSpot(): CFrame
			local along = rng.range(-CELL / 2 + 14, CELL / 2 - 14)
			local side = (if rng.float() < 0.5 then -1 else 1)
			local pos = if alongZ then Vector3.new(side * (dims.hx - 3), 0, along) else Vector3.new(along, 0, side * (dims.hz - 3))
			return center * CFrame.new(pos) * CFrame.Angles(0, if alongZ then side * math.pi / 2 else (if side > 0 then 0 else math.pi), 0)
		end
		if rng.float() < Loot.CHEST_CHANCE_CORRIDOR then
			LootProps.SupplyChest(model, corridorSpot())
		end
		if rng.float() < Loot.MEDKIT_CHANCE_CORRIDOR then
			LootProps.Medkit(model, corridorSpot())
		end
		return
	end

	-- Chamber e DeepVein
	local isDeep = kind == "DeepVein"
	if dims.hx >= 30 and dims.hz >= 30 then
		for _ = 1, rng.int(0, 2) do
			local qx = (if rng.float() < 0.5 then -1 else 1) * dims.hx * rng.range(0.35, 0.55)
			local qz = (if rng.float() < 0.5 then -1 else 1) * dims.hz * rng.range(0.35, 0.55)
			pillar(model, center * CFrame.new(qx, 0, qz), rng, dims.height)
		end
	end
	local commons = if isDeep then rng.int(1, 2) else rng.int(3, 5)
	for _ = 1, commons do
		crystalCluster(model, center * CFrame.new(wallSpot(rng, dims, 4)), rng, "common")
	end
	if isDeep then
		for _ = 1, rng.int(2, 3) do
			crystalCluster(model, center * CFrame.new(wallSpot(rng, dims, 5)), rng, "rare")
		end
	end
	for _ = 1, rng.int(0, 2) do
		fungus(model, center * CFrame.new(wallSpot(rng, dims, 6)), rng)
	end
	-- Tema da sala, minérios extras e coisas para achar.
	local theme = RoomThemes.Pick(kind, room.depth, rng)
	model:SetAttribute("Theme", theme)
	local themeProps = Instance.new("Folder")
	themeProps.Name = "ThemeProps"
	themeProps.Parent = model
	local function facingIn(pos: Vector3): CFrame
		return CFrame.lookAt(center.Position + pos, center.Position + Vector3.new(0, pos.Y, 0))
	end
	RoomThemes.Apply(theme, {
		model = model,
		props = themeProps,
		center = center,
		dims = dims,
		rng = rng,
		doors = room.doors :: any,
		wallSpot = function(inset: number): Vector3
			return wallSpot(rng, dims, inset)
		end,
		floorSpot = function(margin: number): Vector3
			return Vector3.new(rng.range(-dims.hx + margin, dims.hx - margin), 0, rng.range(-dims.hz + margin, dims.hz - margin))
		end,
		ore = function(cf: CFrame, oreKind: string)
			crystalCluster(model, cf, rng, oreKind)
		end,
		crystal = function(cf: CFrame, crystalKind: string)
			crystalCluster(model, cf, rng, crystalKind)
		end,
	})
	if theme == "Plain" and not isDeep and rng.float() < 0.4 then
		crystalCluster(model, center * CFrame.new(wallSpot(rng, dims, 5)), rng, "iron")
	end
	if isDeep and rng.float() < 0.35 then
		crystalCluster(model, center * CFrame.new(wallSpot(rng, dims, 5)), rng, "amber")
	end
	if isDeep and room.depth >= Loot.VAULT_MIN_DEPTH and rng.float() < Loot.VAULT_CHANCE_DEEP then
		LootProps.Vault(model, facingIn(wallSpot(rng, dims, 5)))
	elseif theme == "AbandonedMine" or rng.float() < Loot.CHEST_CHANCE_CHAMBER then
		LootProps.SupplyChest(model, facingIn(wallSpot(rng, dims, 4)))
	end
	if not isDeep and rng.float() < Loot.MEDKIT_CHANCE_CHAMBER then
		LootProps.Medkit(model, facingIn(wallSpot(rng, dims, 4)))
	end
	local loreChance = if theme == "AbandonedMine" then Loot.LORE_CHANCE_MINE else Loot.LORE_CHANCE_CHAMBER
	if rng.float() < loreChance then
		LootProps.LoreNote(model, center * CFrame.new(wallSpot(rng, dims, 8)), rng)
	end

	for i = 1, rng.int(1, 2) do
		local sx: number = rng.range(-dims.hx + 8, dims.hx - 8)
		local sz: number = rng.range(-dims.hz + 8, dims.hz - 8)
		marker(model, `CreatureSpawn{i}`, "CreatureSpawn", center * CFrame.new(sx, 3, sz))
	end
end

-- Passe de arte: detalhes de cenário (estalactites, pedras, acampamentos).
local function dress(model: Model, center: CFrame, room: Layout.Room, dims: Dims, rng: any)
	local kind = room.kind
	local props = Instance.new("Folder")
	props.Name = "Props"
	local area = dims.hx * dims.hz
	CaveProps.Stalactites(props, center, dims.hx, dims.hz, dims.height, rng, math.floor(area / (if kind == "Corridor" then 220 else 140)))
	local boulders = if kind == "Start" or kind == "Extraction" then rng.int(1, 2) elseif kind == "Corridor" then rng.int(1, 3) else rng.int(3, 6)
	for _ = 1, boulders do
		CaveProps.Boulder(props, center * CFrame.new(wallSpot(rng, dims, 3)), rng)
	end
	if kind == "Chamber" or kind == "DeepVein" then
		for _ = 1, rng.int(1, 3) do
			CaveProps.Stalagmite(props, center * CFrame.new(wallSpot(rng, dims, 7)), rng)
		end
		if kind == "Chamber" and rng.float() < 0.25 then
			local campSpot = wallSpot(rng, dims, 9)
			CaveProps.Camp(props, center * CFrame.new(campSpot), rng)
			if rng.float() < Loot.LORE_CHANCE_CAMP then
				LootProps.LoreNote(model, center * CFrame.new(campSpot * 0.8), rng)
			end
		end
	elseif kind == "Start" or kind == "Extraction" then
		-- Num canto (cantos nunca têm porta), com a fileira encostada na parede.
		local sx = if rng.float() < 0.5 then -1 else 1
		local sz = if rng.float() < 0.5 then -1 else 1
		CaveProps.Supplies(props, center * CFrame.new(sx * (dims.hx - 10), 0, sz * (dims.hz - 3)), rng)
	end
	props.Parent = model
end

-- O terreno do piso fica ~2 studs acima do chão da sala (grade de voxels de 4 studs).
-- Depois do CaveSkin, assenta os cristais de arte na superfície real do terreno.
local SETTLE_MAX_LIFT = 5
local function settleArtCrystals(model: Model)
	if not model.Parent then
		return -- expedição já foi limpa
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	for _, child in model:GetChildren() do
		local settles = child:GetAttribute("Settle") == true or (child:HasTag("Crystal") and child:FindFirstChild("Crystal") ~= nil)
		if child:IsA("Model") and settles then
			local cf, size = child:GetBoundingBox()
			local bottom = cf.Position.Y - size.Y / 2
			local hit = workspace:Raycast(Vector3.new(cf.Position.X, bottom + SETTLE_MAX_LIFT + 1, cf.Position.Z), Vector3.new(0, -(SETTLE_MAX_LIFT + 2), 0), params)
			if hit then
				local lift = hit.Position.Y - bottom - 0.3 -- base levemente enterrada
				if lift > 0 and lift <= SETTLE_MAX_LIFT then
					child:PivotTo(child:GetPivot() + Vector3.new(0, lift, 0))
				end
			end
		end
	end
end

function RoomBuilder.Build(parent: Instance, room: Layout.Room, origin: Vector3): Model
	local rng = roomRng(room)
	local dims = dimensionsFor(room, rng)
	local center = CFrame.new(origin + Vector3.new(room.x * CELL, 0, room.z * CELL))

	local model = Instance.new("Model")
	model.Name = `Room_{room.x}_{room.z}_{room.kind}`
	model:SetAttribute("Kind", room.kind)
	model:SetAttribute("Depth", room.depth)
	model:SetAttribute("GridX", room.x)
	model:SetAttribute("GridZ", room.z)

	buildShell(model, center, room, dims)
	decorate(model, center, room, dims, rng)
	ambientDust(model, center, room, dims)
	CaveSkin.Room(model, center, room.kind, room.doors, dims, rng)
	-- Raycast só enxerga o terreno recém-escrito depois do próximo passo da física.
	task.delay(0.1, settleArtCrystals, model)
	dress(model, center, room, dims, rng)
	model.PrimaryPart = model:FindFirstChild("Floor") :: BasePart
	model.Parent = parent
	return model
end

return RoomBuilder
