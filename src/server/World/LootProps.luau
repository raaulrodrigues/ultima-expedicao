--!strict
-- Modelos (greybox) das coisas para achar. A lógica de abrir/usar fica no
-- LootService, que procura as tags ao começar a expedição.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)
local PartKit = require(script.Parent.PartKit)

local P = World.Palette
local WOOD = Color3.fromRGB(110, 76, 46)
local WOOD_DARK = Color3.fromRGB(78, 54, 34)

type Rng = { float: () -> number, range: (number, number) -> number, int: (number, number) -> number }

local LootProps = {}

local function finish(model: Model, primary: BasePart, tag: string, parent: Instance)
	model.PrimaryPart = primary
	model:SetAttribute("Settle", true)
	CollectionService:AddTag(model, tag)
	model.Parent = parent
end

-- Baú de madeira com cintas de metal e a faixa laranja da Fundação.
function LootProps.SupplyChest(parent: Instance, base: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "SupplyChest"
	local body = PartKit.Part({ Name = "Body", Size = Vector3.new(4.4, 2.4, 2.8), CFrame = base * CFrame.new(0, 1.2, 0), Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = model })
	PartKit.Part({ Name = "Lid", Size = Vector3.new(4.6, 0.7, 3), CFrame = base * CFrame.new(0, 2.75, 0), Color = WOOD_DARK, Material = Enum.Material.WoodPlanks, Parent = model })
	for _, x in { -1.6, 1.6 } do
		PartKit.Part({ Name = "Band", Size = Vector3.new(0.35, 3.2, 3.1), CFrame = base * CFrame.new(x, 1.6, 0), Color = P.Metal, Material = Enum.Material.Metal, CastShadow = false, Parent = model })
	end
	local stripe = PartKit.Part({ Name = "Stripe", Size = Vector3.new(2.2, 0.4, 0.1), CFrame = base * CFrame.new(0, 1.6, -1.45), Color = P.Foundation, Material = Enum.Material.Neon, CastShadow = false, Parent = model })
	PartKit.Light(stripe, P.Foundation, 8, 0.5)
	model:SetAttribute("LootTier", "supply")
	finish(model, body, "LootChest", parent)
	return model
end

-- Cofre blindado da Fundação: só nas salas fundas, demora para abrir e faz barulho.
function LootProps.Vault(parent: Instance, base: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "FoundationVault"
	local body = PartKit.Part({ Name = "Body", Size = Vector3.new(4.6, 4.4, 3.6), CFrame = base * CFrame.new(0, 2.2, 0), Color = P.Metal, Material = Enum.Material.DiamondPlate, Parent = model })
	PartKit.Part({ Name = "Door", Size = Vector3.new(3.6, 3.4, 0.3), CFrame = base * CFrame.new(0, 2.3, -1.9), Color = Color3.fromRGB(58, 64, 76), Material = Enum.Material.Metal, Parent = model })
	PartKit.Part({ Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.6, 1.6), CFrame = base * CFrame.new(0.6, 2.3, -2.15) * CFrame.Angles(0, math.pi / 2, 0), Color = P.Concrete, Material = Enum.Material.Metal, CastShadow = false, Parent = model })
	local panel = PartKit.Part({ Name = "Panel", Size = Vector3.new(0.8, 0.6, 0.1), CFrame = base * CFrame.new(-1.1, 3.3, -2.08), Color = P.Danger, Material = Enum.Material.Neon, CastShadow = false, Parent = model })
	PartKit.Light(panel, P.Danger, 8, 0.8)
	local plate = PartKit.Part({ Name = "Plate", Size = Vector3.new(3.4, 0.6, 0.1), CFrame = base * CFrame.new(0, 4.0, -1.85), Color = P.Foundation, Material = Enum.Material.SmoothPlastic, CastShadow = false, Parent = model })
	PartKit.Sign(plate, Enum.NormalId.Front, "FUNDAÇÃO HORIZONTE", Color3.fromRGB(30, 30, 30))
	model:SetAttribute("LootTier", "vault")
	finish(model, body, "LootChest", parent)
	return model
end

-- Kit médico de parede/chão.
function LootProps.Medkit(parent: Instance, base: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Medkit"
	local box = PartKit.Part({ Name = "Box", Size = Vector3.new(2, 1.2, 1.4), CFrame = base * CFrame.new(0, 0.6, 0), Color = Color3.fromRGB(235, 235, 230), Material = Enum.Material.SmoothPlastic, Parent = model })
	local cross = PartKit.Part({ Name = "CrossH", Size = Vector3.new(0.9, 0.1, 0.3), CFrame = base * CFrame.new(0, 1.22, 0), Color = Color3.fromRGB(220, 40, 40), Material = Enum.Material.Neon, CastShadow = false, CanCollide = false, Parent = model })
	PartKit.Part({ Name = "CrossV", Size = Vector3.new(0.3, 0.1, 0.9), CFrame = base * CFrame.new(0, 1.22, 0), Color = Color3.fromRGB(220, 40, 40), Material = Enum.Material.Neon, CastShadow = false, CanCollide = false, Parent = model })
	PartKit.Light(cross, Color3.fromRGB(255, 90, 90), 7, 0.6)
	finish(model, box, "Medkit", parent)
	return model
end

-- Caderno da Expedição Aurora largado no chão, com uma luz fraca de lanterna.
function LootProps.LoreNote(parent: Instance, base: CFrame, rng: Rng): Model
	local model = Instance.new("Model")
	model.Name = "LoreNote"
	local spin = base * CFrame.Angles(0, rng.range(0, math.pi * 2), 0)
	local book = PartKit.Part({ Name = "Book", Size = Vector3.new(1.4, 0.3, 1.9), CFrame = spin * CFrame.new(0, 0.15, 0), Color = Color3.fromRGB(96, 52, 36), Material = Enum.Material.Fabric, Parent = model })
	PartKit.Part({ Name = "Pages", Size = Vector3.new(1.25, 0.31, 1.75), CFrame = spin * CFrame.new(0.06, 0.16, 0), Color = Color3.fromRGB(230, 220, 190), Material = Enum.Material.SmoothPlastic, CastShadow = false, Parent = model })
	local lamp = PartKit.Part({ Name = "Lantern", Size = Vector3.new(0.6, 1, 0.6), CFrame = spin * CFrame.new(1.6, 0.5, 0.4), Color = P.Foundation, Material = Enum.Material.Neon, Parent = model })
	PartKit.Light(lamp, P.Foundation, 10, 0.9)
	finish(model, book, "LoreNote", parent)
	return model
end

return LootProps
