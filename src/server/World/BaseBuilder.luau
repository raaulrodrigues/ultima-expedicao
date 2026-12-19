--!strict
-- Base de operações da Fundação Horizonte em greybox. Só é construída se o
-- place ainda não tiver um Model "Base" em Workspace (assim um modelo de arte
-- final pode substituir esta versão sem mudar código).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)
local PartKit = require(script.Parent.PartKit)
local BaseLandscape = require(script.Parent.BaseLandscape)

local P = World.Palette
local BaseBuilder = {}

export type BaseRefs = {
	Model: Model,
	ElevatorPrompt: ProximityPrompt,
	ElevatorCenter: Vector3,
	SpawnCFrame: CFrame,
	UpgradePrompt: ProximityPrompt,
	StoragePrompt: ProximityPrompt,
	UpgradeStation: BasePart,
	StorageStation: BasePart,
}

function BaseBuilder.Build(): BaseRefs
	local o = World.BASE_ORIGIN
	local model = Instance.new("Model")
	model.Name = "Base"

	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(o + Vector3.new(x, y, z))
	end

	-- Pátio
	PartKit.Part({ Name = "Ground", Size = Vector3.new(180, 4, 180), CFrame = at(0, -2, 0), Color = P.Concrete, Material = Enum.Material.Concrete, Parent = model })
	for _, data in { { 0, -90, 180, 2 }, { 0, 90, 180, 2 }, { -90, 0, 2, 180 }, { 90, 0, 2, 180 } } do
		PartKit.Part({ Name = "Fence", Size = Vector3.new(data[3], 6, data[4]), CFrame = at(data[1], 3, data[2]), Color = P.Metal, Material = Enum.Material.DiamondPlate, Parent = model })
	end

	-- Prédio da Fundação
	PartKit.Part({ Name = "Headquarters", Size = Vector3.new(56, 22, 26), CFrame = at(0, 11, -66), Color = P.Metal, Material = Enum.Material.Metal, Parent = model })
	PartKit.Part({ Name = "HqStripe", Size = Vector3.new(56.2, 1.2, 26.2), CFrame = at(0, 16, -66), Color = P.Foundation, Material = Enum.Material.Neon, Parent = model })
	local hqSign = PartKit.Part({ Name = "HqSign", Size = Vector3.new(34, 5, 0.6), CFrame = at(0, 19.5, -52.6), Color = P.RockDark, Parent = model })
	PartKit.Sign(hqSign, Enum.NormalId.Front, "FUNDAÇÃO HORIZONTE")
	hqSign.CFrame = hqSign.CFrame * CFrame.Angles(0, math.pi, 0)

	-- Estações de melhorias e armazém
	local function station(name: string, title: string, x: number, action: string): (BasePart, ProximityPrompt)
		local body = PartKit.Part({ Name = name, Size = Vector3.new(16, 10, 10), CFrame = at(x, 5, -30), Color = P.Metal, Material = Enum.Material.Metal, Parent = model })
		local sign = PartKit.Part({ Name = name .. "Sign", Size = Vector3.new(14, 3, 0.5), CFrame = at(x, 12, -24.8) * CFrame.Angles(0, math.pi, 0), Color = P.RockDark, Parent = model })
		PartKit.Sign(sign, Enum.NormalId.Front, title)
		local lamp = PartKit.Part({ Name = name .. "Lamp", Size = Vector3.new(16.2, 0.6, 10.2), CFrame = at(x, 10.3, -30), Color = P.Foundation, Material = Enum.Material.Neon, Parent = model })
		PartKit.Light(lamp, P.Foundation, 22, 1.4)
		local counter = PartKit.Part({ Name = name .. "Counter", Size = Vector3.new(10, 3.5, 2), CFrame = at(x, 1.75, -23.5), Color = P.RockDark, Material = Enum.Material.Metal, Parent = model })
		PartKit.Part({ Name = name .. "Screen", Size = Vector3.new(8, 0.2, 1.4), CFrame = at(x, 3.6, -23.5), Color = P.Foundation, Material = Enum.Material.Neon, Parent = model })
		local stationPrompt = PartKit.Prompt(counter, action, title, 0)
		stationPrompt.Name = name .. "Prompt"
		stationPrompt.MaxActivationDistance = 12
		return body, stationPrompt
	end
	local upgradeStation, upgradePrompt = station("UpgradeStation", "MELHORIAS", -48, "Ver melhorias")
	local storageStation, storagePrompt = station("StorageStation", "ARMAZÉM", 48, "Ver armazém")

	-- Elevador para o Abismo
	local center = o + Vector3.new(0, 0, 48)
	PartKit.Part({ Name = "ElevatorPit", Size = Vector3.new(30, 1, 30), CFrame = CFrame.new(center + Vector3.new(0, 0.5, 0)), Color = P.RockDark, Material = Enum.Material.DiamondPlate, Parent = model })
	PartKit.Part({ Name = "ElevatorPlatform", Size = Vector3.new(22, 1.2, 22), CFrame = CFrame.new(center + Vector3.new(0, 1.1, 0)), Color = P.Metal, Material = Enum.Material.DiamondPlate, Parent = model })
	for _, offset in { Vector3.new(-13, 0, -13), Vector3.new(13, 0, -13), Vector3.new(-13, 0, 13), Vector3.new(13, 0, 13) } do
		PartKit.Part({ Name = "ElevatorPillar", Size = Vector3.new(2, 26, 2), CFrame = CFrame.new(center + offset + Vector3.new(0, 13, 0)), Color = P.Metal, Material = Enum.Material.Metal, Parent = model })
		local light = PartKit.Part({ Name = "ElevatorLight", Size = Vector3.new(2.2, 1, 2.2), CFrame = CFrame.new(center + offset + Vector3.new(0, 24, 0)), Color = P.Foundation, Material = Enum.Material.Neon, Parent = model })
		PartKit.Light(light, P.Foundation, 18, 1.2)
	end
	PartKit.Part({ Name = "ElevatorBeam", Size = Vector3.new(28, 2, 2), CFrame = CFrame.new(center + Vector3.new(0, 26, -13)), Color = P.Metal, Material = Enum.Material.Metal, Parent = model })
	local elevatorSign = PartKit.Part({ Name = "ElevatorSign", Size = Vector3.new(20, 4, 0.5), CFrame = CFrame.new(center + Vector3.new(0, 22, -13.5)) * CFrame.Angles(0, math.pi, 0), Color = P.RockDark, Parent = model })
	PartKit.Sign(elevatorSign, Enum.NormalId.Front, "ELEVADOR · ABISMO")

	local console = PartKit.Part({ Name = "ElevatorConsole", Size = Vector3.new(3, 4, 2), CFrame = CFrame.new(center + Vector3.new(0, 3.7, -9)), Color = P.RockDark, Material = Enum.Material.Metal, Parent = model })
	PartKit.Part({ Name = "ElevatorScreen", Size = Vector3.new(2.6, 1.4, 0.2), CFrame = CFrame.new(center + Vector3.new(0, 5, -7.9)), Color = P.Foundation, Material = Enum.Material.Neon, Parent = model })
	local prompt = PartKit.Prompt(console, "Descer ao Abismo", "Elevador", 1)
	prompt.Name = "ElevatorPrompt"

	-- Ponto de nascimento
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "BaseSpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = at(0, 0.5, 0)
	spawn.Color = P.Foundation
	spawn.Material = Enum.Material.Metal
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = model

	BaseLandscape.Build(model)
	model.Parent = workspace
	return {
		Model = model,
		ElevatorPrompt = prompt,
		ElevatorCenter = center,
		SpawnCFrame = spawn.CFrame + Vector3.new(0, 3, 0),
		UpgradePrompt = upgradePrompt,
		StoragePrompt = storagePrompt,
		UpgradeStation = upgradeStation,
		StorageStation = storageStation,
	}
end

return BaseBuilder
