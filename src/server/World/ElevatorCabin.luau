--!strict
-- Cabine do elevador de carga. Fica parada num ponto isolado; os jogadores ficam
-- ancorados dentro dela durante a viagem e o cliente anima o poço passando.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Elevator = require(ReplicatedStorage.Shared.Config.Elevator)
local World = require(ReplicatedStorage.Shared.Config.World)
local PartKit = require(script.Parent.PartKit)

local P = World.Palette
local ElevatorCabin = {}

export type Cabin = { model: Model, slots: { CFrame }, center: Vector3 }

function ElevatorCabin.Build(): Cabin
	local o = Elevator.CABIN_ORIGIN
	local model = Instance.new("Model")
	model.Name = "ElevatorCabin"
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(o + Vector3.new(x, y, z))
	end
	local W, H = 16, 13
	PartKit.Part({ Name = "CabinFloor", Size = Vector3.new(W, 1, W), CFrame = at(0, -0.5, 0), Color = P.Metal, Material = Enum.Material.DiamondPlate, Parent = model })
	PartKit.Part({ Name = "CabinRoof", Size = Vector3.new(W, 1, W), CFrame = at(0, H + 0.5, 0), Color = P.Metal, Material = Enum.Material.Metal, Parent = model })
	-- Grades: colunas e travessas (dá para ver o poço passar).
	for _, x in { -W / 2, W / 2 } do
		for _, z in { -W / 2, W / 2 } do
			PartKit.Part({ Name = "CabinPost", Size = Vector3.new(1.2, H, 1.2), CFrame = at(x, H / 2, z), Color = P.Foundation, Material = Enum.Material.Metal, Parent = model })
		end
	end
	for _, y in { 1.2, 4.2, H - 0.6 } do
		for _, side in { { 0, -W / 2, W, 0.4 }, { 0, W / 2, W, 0.4 }, { -W / 2, 0, 0.4, W }, { W / 2, 0, 0.4, W } } do
			PartKit.Part({ Name = "CabinRail", Size = Vector3.new(side[3], 0.4, side[4]), CFrame = at(side[1], y, side[2]), Color = P.Metal, Material = Enum.Material.Metal, Parent = model })
		end
	end
	-- Paredes de grade (invisíveis para colisão, para ninguém cair).
	for _, side in { { 0, -W / 2, W, 0.5 }, { 0, W / 2, W, 0.5 }, { -W / 2, 0, 0.5, W }, { W / 2, 0, 0.5, W } } do
		PartKit.Part({ Name = "CabinBarrier", Size = Vector3.new(side[3], H, side[4]), CFrame = at(side[1], H / 2, side[2]), Transparency = 1, CastShadow = false, Parent = model })
	end
	-- Sapatas que correm nos trilhos-guia do poço e cabos de aço subindo do teto.
	for _, x in { -1, 1 } do
		for _, y in { 1, H - 1 } do
			PartKit.Part({ Name = "GuideShoe", Size = Vector3.new(1.4, 1.6, 2.6), CFrame = at(x * (W / 2 + 0.9), y, 0), Color = P.Metal, Material = Enum.Material.Metal, CastShadow = false, Parent = model })
		end
	end
	PartKit.Part({ Name = "Crosshead", Size = Vector3.new(W + 3, 1.4, 2), CFrame = at(0, H + 1.7, 0), Color = P.Foundation, Material = Enum.Material.Metal, Parent = model })
	for _, x in { -1.2, 1.2 } do
		local cable = PartKit.Part({ Name = "Cable", Shape = Enum.PartType.Cylinder, Size = Vector3.new(160, 0.35, 0.35), CFrame = at(x, H + 2.4 + 80, 0) * CFrame.Angles(0, 0, math.pi / 2), Color = Color3.fromRGB(40, 40, 44), Material = Enum.Material.Metal, CastShadow = false, CanCollide = false, Parent = model })
		cable.CanQuery = false
	end
	local lamp = PartKit.Part({ Name = "CabinLamp", Size = Vector3.new(3, 0.4, 3), CFrame = at(0, H - 0.1, 0), Color = P.Foundation, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = model })
	PartKit.Light(lamp, P.Foundation, 22, 1.6)
	local console = PartKit.Part({ Name = "CabinConsole", Size = Vector3.new(3, 4, 1.5), CFrame = at(0, 2, -W / 2 + 1.2), Color = P.RockDark, Material = Enum.Material.Metal, Parent = model })
	PartKit.Part({ Name = "CabinScreen", Size = Vector3.new(2.4, 1.2, 0.2), CFrame = at(0, 3.2, -W / 2 + 2), Color = P.CrystalCommon, Material = Enum.Material.Neon, CanCollide = false, Parent = model })
	console.CanQuery = false
	model.Parent = workspace

	local slots = {}
	for _, offset in { Vector3.new(-3, 3, -1), Vector3.new(3, 3, -1), Vector3.new(-3, 3, 4), Vector3.new(3, 3, 4), Vector3.new(0, 3, 1.5), Vector3.new(0, 3, 5.5) } do
		table.insert(slots, CFrame.lookAt(o + offset, o + offset + Vector3.new(0, 0, -1)))
	end
	return { model = model, slots = slots, center = o }
end

return ElevatorCabin
