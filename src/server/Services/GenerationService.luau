--!strict
-- Gera e destrói o mapa da expedição a partir de uma seed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local GenerationConfig: any = require(ReplicatedStorage.Shared.Config.Generation)
local World = require(ReplicatedStorage.Shared.Config.World)
local WorldFolder = ServerStorage:WaitForChild("World")
local Layout = require(WorldFolder:WaitForChild("Layout"))
local RoomBuilder = require(WorldFolder:WaitForChild("RoomBuilder"))
local CaveSkin = require(WorldFolder:WaitForChild("CaveSkin"))

export type Expedition = {
	seed: number,
	layout: Layout.Layout,
	model: Model,
	spawnCFrame: CFrame,
	startRoom: Model,
	extractionRoom: Model,
}

local GenerationService = { Name = "GenerationService" }

local current: Model? = nil
local currentLayout: Layout.Layout? = nil

function GenerationService:Init()
	CaveSkin.SetupMaterials()
end

function GenerationService:Clear()
	if currentLayout then
		CaveSkin.Clear(currentLayout, World.ABYSS_ORIGIN)
		currentLayout = nil
	end
	if current then
		current:Destroy()
		current = nil
	end
	local leftover = workspace:FindFirstChild("Expedition")
	if leftover then
		leftover:Destroy()
	end
end

-- Gera o mapa. Se a seed produzir um layout inválido (não deveria), tenta as
-- próximas seeds e avisa no Output.
function GenerationService:Generate(seed: number): Expedition
	self:Clear()

	local layout: Layout.Layout
	local finalSeed = seed
	for attempt = 0, 9 do
		finalSeed = seed + attempt
		layout = Layout.Generate(finalSeed, GenerationConfig)
		local ok, reason = Layout.Validate(layout, GenerationConfig)
		if ok then
			break
		end
		warn(`[Generation] Seed {finalSeed} inválida ({reason}), tentando a próxima`)
	end

	local started = os.clock()
	local model = Instance.new("Model")
	model.Name = "Expedition"
	model:SetAttribute("Seed", finalSeed)

	local startRoom: Model? = nil
	local extractionRoom: Model? = nil
	for _, roomKey in layout.order do
		local room = layout.rooms[roomKey]
		local built = RoomBuilder.Build(model, room, World.ABYSS_ORIGIN)
		if roomKey == layout.startKey then
			startRoom = built
		elseif roomKey == layout.extractionKey then
			extractionRoom = built
		end
	end
	model.Parent = workspace
	current = model
	currentLayout = layout

	assert(startRoom and extractionRoom, "sala inicial ou de extração ausente")
	local spawnMarker = startRoom:FindFirstChild("PlayerSpawn") :: BasePart
	local partCount = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			partCount += 1
		end
	end
	print(string.format("[Generation] Seed %d: %d salas, profundidade %d, %d peças, %.0f ms", finalSeed, #layout.order, layout.maxDepth, partCount, (os.clock() - started) * 1000))

	return {
		seed = finalSeed,
		layout = layout,
		model = model,
		spawnCFrame = spawnMarker.CFrame,
		startRoom = startRoom,
		extractionRoom = extractionRoom,
	}
end

return GenerationService
