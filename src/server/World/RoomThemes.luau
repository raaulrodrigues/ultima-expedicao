--!strict
-- Temas de sala: dão identidade às câmaras do Abismo além da sala "comum".
--   FungalGrove   – bosque de fungos gigantes luminosos e esporos no ar
--   AbandonedMine – trilhos, vagonete, escoras de madeira e lanternas de quem minerou antes
--   Geode         – paredes forradas de cristal e mais cristais raros (só no fundo)
--   Flooded       – poças rasas, goteiras e âmbar fóssil
-- O tema é sorteado pelo gerador da sala (determinístico pela seed).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)
local PartKit = require(script.Parent.PartKit)

local P = World.Palette
local WOOD = Color3.fromRGB(104, 72, 44)
local RAIL = Color3.fromRGB(88, 84, 80)
local WATER = Color3.fromRGB(40, 92, 120)
local FUNGUS_TINTS = { Color3.fromHex("7BE36A"), Color3.fromHex("4FD6FF"), Color3.fromHex("C77DFF") }

type Rng = { float: () -> number, range: (number, number) -> number, int: (number, number) -> number }
type Dims = { hx: number, hz: number, height: number }

export type Theme = "Plain" | "FungalGrove" | "AbandonedMine" | "Geode" | "Flooded"
export type Context = {
	model: Model,
	props: Instance,
	center: CFrame,
	dims: Dims,
	rng: Rng,
	doors: { [string]: boolean },
	wallSpot: (inset: number) -> Vector3,
	floorSpot: (margin: number) -> Vector3,
	ore: (cf: CFrame, kind: string) -> (),
	crystal: (cf: CFrame, kind: string) -> (),
}

local RoomThemes = {}

-- Altura aproximada da superfície do terreno do piso (o CaveSkin cobre o chão ~2 studs).
local FLOOR_TOP = 2

function RoomThemes.Pick(kind: string, depth: number, rng: Rng): Theme
	if kind == "DeepVein" then
		return if rng.float() < 0.5 then "Geode" else "Plain"
	end
	if kind ~= "Chamber" then
		return "Plain"
	end
	local options: { { Theme | number } } = {
		{ "Plain", 26 },
		{ "FungalGrove", 22 },
		{ "AbandonedMine", 22 },
		{ "Flooded", 18 },
		{ "Geode", if depth >= 3 then 12 else 0 },
	}
	local total = 0
	for _, o in options do
		total += o[2] :: number
	end
	local roll = rng.float() * total
	for _, o in options do
		roll -= o[2] :: number
		if roll <= 0 then
			return o[1] :: Theme
		end
	end
	return "Plain"
end

local function noQuery(part: BasePart)
	part.CanQuery = false
	part.CanTouch = false
end

-- Fungo gigante: talo grosso inclinado, chapéu largo luminoso e lamelas.
local function giantFungus(ctx: Context, base: CFrame, tint: Color3)
	local rng = ctx.rng
	local h = rng.range(10, 17)
	local w = rng.range(1.6, 2.6)
	local lean = CFrame.Angles(rng.range(-0.15, 0.15), rng.range(0, math.pi * 2), rng.range(-0.15, 0.15))
	local stemFrame = base * lean
	PartKit.Part({ Name = "GiantStem", Size = Vector3.new(w, h, w), CFrame = stemFrame * CFrame.new(0, h / 2, 0), Color = Color3.fromRGB(196, 202, 180), Material = Enum.Material.SmoothPlastic, Parent = ctx.props })
	local capD = rng.range(9, 14)
	local cap = PartKit.Part({ Name = "GiantCap", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, capD, capD), CFrame = stemFrame * CFrame.new(0, h + 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = tint, Material = Enum.Material.Neon, Parent = ctx.props })
	PartKit.Part({ Name = "GiantGills", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, capD * 0.9, capD * 0.9), CFrame = stemFrame * CFrame.new(0, h - 0.4, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = tint:Lerp(Color3.new(0, 0, 0), 0.55), Material = Enum.Material.SmoothPlastic, CastShadow = false, Parent = ctx.props })
	PartKit.Light(cap, tint, 22, 1.1)
end

local function smallMushrooms(ctx: Context, base: CFrame, tint: Color3)
	local rng = ctx.rng
	for _ = 1, rng.int(3, 6) do
		local offset = Vector3.new(rng.range(-3, 3), FLOOR_TOP - 0.3, rng.range(-3, 3))
		local h = rng.range(0.8, 2)
		local stem = PartKit.Part({ Name = "MushStem", Size = Vector3.new(0.3, h, 0.3), CFrame = base * CFrame.new(offset + Vector3.new(0, h / 2, 0)), Color = Color3.fromRGB(210, 210, 190), CanCollide = false, CastShadow = false, Parent = ctx.props })
		noQuery(stem)
		local cap = PartKit.Part({ Name = "MushCap", Shape = Enum.PartType.Ball, Size = Vector3.new(h * 0.9, h * 0.45, h * 0.9), CFrame = base * CFrame.new(offset + Vector3.new(0, h, 0)), Color = tint, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = ctx.props })
		noQuery(cap)
	end
end

local function spores(ctx: Context, tint: Color3)
	local dims = ctx.dims
	local volume = PartKit.Part({ Name = "SporeVolume", Size = Vector3.new(dims.hx * 1.6, 6, dims.hz * 1.6), CFrame = ctx.center * CFrame.new(0, 6, 0), Transparency = 1, CanCollide = false, CastShadow = false, Parent = ctx.props })
	noQuery(volume)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Spores"
	e.Color = ColorSequence.new(tint)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(5, 8)
	e.Rate = 10
	e.Speed = NumberRange.new(0.2, 0.6)
	e.Acceleration = Vector3.new(0, 0.4, 0)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = volume
end

local function fungalGrove(ctx: Context)
	local rng = ctx.rng
	local tint = FUNGUS_TINTS[rng.int(1, #FUNGUS_TINTS)]
	for _ = 1, rng.int(3, 5) do
		giantFungus(ctx, ctx.center * CFrame.new(ctx.wallSpot(rng.range(7, 12))), if rng.float() < 0.75 then tint else FUNGUS_TINTS[rng.int(1, #FUNGUS_TINTS)])
	end
	for _ = 1, rng.int(4, 7) do
		smallMushrooms(ctx, ctx.center * CFrame.new(ctx.floorSpot(8)), tint)
	end
	spores(ctx, tint)
end

-- Uma escora de madeira (dois postes e uma viga) encostada na parede.
local function supportFrame(ctx: Context, base: CFrame, height: number)
	for _, x in { -4, 4 } do
		PartKit.Part({ Name = "Post", Size = Vector3.new(1.2, height, 1.2), CFrame = base * CFrame.new(x, height / 2, 0), Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = ctx.props })
	end
	PartKit.Part({ Name = "Beam", Size = Vector3.new(10, 1.2, 1.4), CFrame = base * CFrame.new(0, height + 0.6, 0), Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = ctx.props })
	local lantern = PartKit.Part({ Name = "Lantern", Size = Vector3.new(0.8, 1.1, 0.8), CFrame = base * CFrame.new(0, height - 0.8, -0.9), Color = P.Foundation, Material = Enum.Material.Neon, CastShadow = false, Parent = ctx.props })
	noQuery(lantern)
	PartKit.Light(lantern, Color3.fromRGB(255, 170, 90), 28, 1.7)
end

local function minecart(ctx: Context, base: CFrame)
	local body = PartKit.Part({ Name = "Minecart", Size = Vector3.new(3.6, 2.4, 5), CFrame = base * CFrame.new(0, 2.2, 0), Color = Color3.fromRGB(70, 66, 62), Material = Enum.Material.CorrodedMetal, Parent = ctx.props })
	PartKit.Part({ Name = "CartLoad", Size = Vector3.new(3, 0.8, 4.4), CFrame = body.CFrame * CFrame.new(0, 1.2, 0), Color = Color3.fromRGB(60, 56, 54), Material = Enum.Material.Slate, Parent = ctx.props })
	for _, x in { -1.9, 1.9 } do
		for _, z in { -1.6, 1.6 } do
			PartKit.Part({ Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.4, 1.4), CFrame = base * CFrame.new(x, 0.9, z), Color = RAIL, Material = Enum.Material.Metal, CastShadow = false, Parent = ctx.props })
		end
	end
end

local function abandonedMine(ctx: Context)
	local rng = ctx.rng
	local dims = ctx.dims
	-- Trilho cruzando a sala no eixo com portas (ou X, se não houver).
	local alongZ = ctx.doors.N or ctx.doors.S
	local length = (if alongZ then dims.hz else dims.hx) * 2 - 2
	local turn = if alongZ then CFrame.new() else CFrame.Angles(0, math.pi / 2, 0)
	local offset = rng.range(-6, 6)
	local track = ctx.center * turn * CFrame.new(offset, FLOOR_TOP, 0)
	for _, x in { -1.7, 1.7 } do
		local rail = PartKit.Part({ Name = "Rail", Size = Vector3.new(0.35, 0.45, length), CFrame = track * CFrame.new(x, 0.55, 0), Color = RAIL, Material = Enum.Material.Metal, CastShadow = false, Parent = ctx.props })
		rail.CanCollide = false
	end
	local z = -length / 2 + 1.5
	while z < length / 2 - 1 do
		PartKit.Part({ Name = "Sleeper", Size = Vector3.new(5, 0.5, 1.1), CFrame = track * CFrame.new(0, 0.1, z) * CFrame.Angles(0, rng.range(-0.06, 0.06), 0), Color = WOOD, Material = Enum.Material.WoodPlanks, CastShadow = false, Parent = ctx.props }).CanCollide = false
		z += 3
	end
	minecart(ctx, track * CFrame.new(0, 0, rng.range(-length / 4, length / 4)))
	-- Fileira de lâmpadas penduradas sobre o trilho (a sala não fica no breu).
	local lampY = math.min(dims.height - 4, 18) - FLOOR_TOP
	for _, along in { -0.3, 0.05, 0.4 } do
		local hang = track * CFrame.new(0, lampY, along * length)
		local wire = PartKit.Part({ Name = "LampWire", Size = Vector3.new(0.15, dims.height - lampY, 0.15), CFrame = hang * CFrame.new(0, (dims.height - lampY - FLOOR_TOP) / 2, 0), Color = Color3.fromRGB(30, 30, 30), CanCollide = false, CastShadow = false, Parent = ctx.props })
		noQuery(wire)
		local bulb = PartKit.Part({ Name = "HangingLamp", Size = Vector3.new(1, 1.2, 1), CFrame = hang, Color = Color3.fromRGB(255, 190, 110), Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = ctx.props })
		noQuery(bulb)
		PartKit.Light(bulb, Color3.fromRGB(255, 176, 96), 30, 1.5)
	end
	-- Escoras encostadas nas paredes sem porta do outro eixo.
	local h = math.min(dims.height - 6, 16)
	local across = (if alongZ then dims.hx else dims.hz) - 3
	for _, side in { -1, 1 } do
		for _, along in { -0.45, 0.2 } do
			if rng.float() < 0.8 then
				local spot = ctx.center * turn * CFrame.new(side * across, FLOOR_TOP - 1, along * length) * CFrame.Angles(0, side * math.pi / 2, 0)
				supportFrame(ctx, spot, h)
			end
		end
	end
	for _ = 1, rng.int(2, 3) do
		ctx.ore(ctx.center * CFrame.new(ctx.wallSpot(5)), "iron")
	end
end

-- Paredes forradas de pontas de cristal (decorativas, não mineráveis).
local function geode(ctx: Context)
	local rng = ctx.rng
	local tints = { P.CrystalRare, P.CrystalCommon }
	local main = tints[rng.int(1, 2)]
	for _ = 1, rng.int(18, 26) do
		local wall = ctx.wallSpot(rng.range(1, 2.5))
		local y = rng.range(FLOOR_TOP, ctx.dims.height * 0.7)
		local len = rng.range(2.5, 6)
		local w = rng.range(0.8, 1.8)
		local inward = -Vector3.new(wall.X, 0, wall.Z).Unit
		local base = ctx.center * CFrame.new(wall.X, y, wall.Z)
		local look = CFrame.lookAt(base.Position, base.Position + (ctx.center:VectorToWorldSpace(inward) + Vector3.new(0, rng.range(-0.3, 0.6), 0)))
		local spike = PartKit.Part({ Name = "GeodeSpike", Size = Vector3.new(w, w, len), CFrame = look * CFrame.new(0, 0, -len / 2) * CFrame.Angles(0, 0, math.pi / 4), Color = if rng.float() < 0.8 then main else tints[rng.int(1, 2)], Material = Enum.Material.Glass, Transparency = 0.25, CastShadow = false, CanCollide = false, Parent = ctx.props })
		noQuery(spike)
		if rng.float() < 0.25 then
			PartKit.Light(spike, spike.Color, 14, 0.7)
		end
	end
	for _ = 1, rng.int(2, 3) do
		ctx.crystal(ctx.center * CFrame.new(ctx.wallSpot(6)), "rare")
	end
end

local function drips(ctx: Context)
	local dims = ctx.dims
	local volume = PartKit.Part({ Name = "DripVolume", Size = Vector3.new(dims.hx * 1.6, 1, dims.hz * 1.6), CFrame = ctx.center * CFrame.new(0, dims.height - 3, 0), Transparency = 1, CanCollide = false, CastShadow = false, Parent = ctx.props })
	noQuery(volume)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Drips"
	e.Color = ColorSequence.new(Color3.fromRGB(150, 200, 230))
	e.LightEmission = 0.4
	e.Size = NumberSequence.new(0.12)
	e.Lifetime = NumberRange.new(1.5, 2)
	e.Rate = 6
	e.Speed = NumberRange.new(0, 0)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = volume
end

local function flooded(ctx: Context)
	local rng = ctx.rng
	for _ = 1, rng.int(3, 5) do
		local spot = ctx.floorSpot(10)
		local d = rng.range(10, 20)
		local pool = PartKit.Part({ Name = "Puddle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, d, d * rng.range(0.7, 1)), CFrame = ctx.center * CFrame.new(spot + Vector3.new(0, FLOOR_TOP + 0.35, 0)) * CFrame.Angles(0, rng.range(0, math.pi), math.pi / 2), Color = WATER, Material = Enum.Material.Glass, Transparency = 0.35, CanCollide = false, CastShadow = false, Parent = ctx.props })
		pool.Reflectance = 0.35
		noQuery(pool)
	end
	drips(ctx)
	local mist = PartKit.Part({ Name = "DampLight", Size = Vector3.new(1, 1, 1), CFrame = ctx.center * CFrame.new(0, ctx.dims.height * 0.5, 0), Transparency = 1, CanCollide = false, CastShadow = false, Parent = ctx.props })
	noQuery(mist)
	PartKit.Light(mist, Color3.fromRGB(90, 150, 200), 40, 0.5)
	for _ = 1, rng.int(2, 3) do
		ctx.ore(ctx.center * CFrame.new(ctx.wallSpot(5)), "amber")
	end
end

local BUILDERS: { [string]: (Context) -> () } = {
	FungalGrove = fungalGrove,
	AbandonedMine = abandonedMine,
	Geode = geode,
	Flooded = flooded,
}

function RoomThemes.Apply(theme: Theme, ctx: Context)
	local builder = BUILDERS[theme]
	if builder then
		builder(ctx)
	end
end

return RoomThemes
