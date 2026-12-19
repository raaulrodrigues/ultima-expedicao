--!strict
-- Veios mineráveis além dos cristais: Ferro Abissal e Âmbar fóssil (greybox).
-- Usam a mesma tag/atributos dos cristais ("Crystal" + CrystalKind), então a
-- mineração, o ruído e os efeitos funcionam sem código novo.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Resources = require(ReplicatedStorage.Shared.Config.Resources)
local PartKit = require(script.Parent.PartKit)

type Rng = { float: () -> number, range: (number, number) -> number, int: (number, number) -> number }

local IRON_ROCK = Color3.fromRGB(64, 54, 50)
local AMBER_ROCK = Color3.fromRGB(70, 62, 52)

local OreNodes = {}

local function finish(node: Model, core: BasePart, kind: string, parent: Instance)
	node.PrimaryPart = core
	node:SetAttribute("CrystalKind", kind)
	node:SetAttribute("Settle", true)
	CollectionService:AddTag(node, "Crystal")
	node.Parent = parent
end

-- Rocha escura com veios de ferro enferrujado aflorando.
function OreNodes.Iron(parent: Instance, base: CFrame, rng: Rng): Model
	local node = Instance.new("Model")
	node.Name = "IronOre"
	local color = Resources.ById.iron.color
	local spin = base * CFrame.Angles(0, rng.range(0, math.pi * 2), 0)
	local core: BasePart? = nil
	for i = 1, rng.int(3, 4) do
		local s = if i == 1 then rng.range(4.5, 5.5) else rng.range(2.4, 3.6)
		local offset = if i == 1 then Vector3.zero else Vector3.new(rng.range(-2.6, 2.6), 0, rng.range(-2.6, 2.6))
		local chunk = PartKit.Part({
			Name = "OreRock",
			Size = Vector3.new(s, s * rng.range(0.7, 1), s * rng.range(0.8, 1.1)),
			CFrame = spin * CFrame.new(offset + Vector3.new(0, s * 0.35, 0)) * CFrame.Angles(rng.range(-0.3, 0.3), rng.range(0, math.pi), rng.range(-0.3, 0.3)),
			Color = IRON_ROCK,
			Material = Enum.Material.Slate,
			Parent = node,
		})
		if i == 1 then
			core = chunk
		end
		-- Veios: placas finas de metal corroído saindo da rocha.
		for _ = 1, 2 do
			PartKit.Part({
				Name = "IronVein",
				Size = Vector3.new(s * rng.range(0.5, 0.8), s * 0.18, s * 1.02),
				CFrame = chunk.CFrame * CFrame.new(0, rng.range(-s * 0.2, s * 0.25), 0) * CFrame.Angles(rng.range(-0.5, 0.5), 0, rng.range(-0.6, 0.6)),
				Color = color,
				Material = Enum.Material.CorrodedMetal,
				CastShadow = false,
				Parent = node,
			})
		end
	end
	local ember = PartKit.Part({ Name = "IronGlow", Size = Vector3.new(0.6, 0.6, 0.6), CFrame = spin * CFrame.new(0, 3.2, 0), Color = color, Material = Enum.Material.Neon, Transparency = 1, CanCollide = false, CastShadow = false, Parent = node })
	ember.CanQuery = false
	PartKit.Light(ember, color, 12, 0.6)
	finish(node, core :: BasePart, "iron", parent)
	return node
end

-- Pedras de âmbar translúcido com um fóssil escuro dentro, presas na rocha.
function OreNodes.Amber(parent: Instance, base: CFrame, rng: Rng): Model
	local node = Instance.new("Model")
	node.Name = "AmberOre"
	local color = Resources.ById.amber.color
	local spin = base * CFrame.Angles(0, rng.range(0, math.pi * 2), 0)
	local bed = PartKit.Part({
		Name = "AmberBed",
		Size = Vector3.new(rng.range(5, 6.5), 1.8, rng.range(4.5, 6)),
		CFrame = spin * CFrame.new(0, 0.5, 0) * CFrame.Angles(rng.range(-0.15, 0.15), 0, rng.range(-0.15, 0.15)),
		Color = AMBER_ROCK,
		Material = Enum.Material.Sandstone,
		Parent = node,
	})
	local core: BasePart = bed
	for i = 1, rng.int(2, 4) do
		local d = if i == 1 then rng.range(3, 3.8) else rng.range(1.6, 2.6)
		local pos = if i == 1 then Vector3.new(0, 1.4 + d * 0.3, 0) else Vector3.new(rng.range(-2, 2), 1.2 + d * 0.25, rng.range(-1.8, 1.8))
		local gem = PartKit.Part({
			Name = "Amber",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(d, d, d),
			CFrame = spin * CFrame.new(pos),
			Color = color,
			Material = Enum.Material.Glass,
			Transparency = 0.25,
			Parent = node,
		})
		gem.Reflectance = 0.1
		if i == 1 then
			core = gem
			local fossil = PartKit.Part({ Name = "Fossil", Size = Vector3.new(d * 0.45, d * 0.12, d * 0.25), CFrame = gem.CFrame * CFrame.Angles(0, rng.range(0, math.pi), 0.3), Color = Color3.fromRGB(60, 30, 10), Material = Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false, Parent = node })
			fossil.CanQuery = false
		end
	end
	PartKit.Light(core, color, 14, 0.9)
	finish(node, core, "amber", parent)
	return node
end

return OreNodes
