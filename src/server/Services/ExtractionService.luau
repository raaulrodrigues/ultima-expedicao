--!strict
-- Extração: na sala de extração, um jogador chama o elevador de carga. Depois da
-- contagem, quem estiver vivo na plataforma volta à base e a carga da mochila vira
-- cristais salvos. O sinal do elevador faz barulho e atrai criaturas.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Extraction = require(ReplicatedStorage.Shared.Config.Extraction)
local Net = require(ReplicatedStorage.Shared.Net)
local Resources = require(ReplicatedStorage.Shared.Config.Resources)
local World = require(ReplicatedStorage.Shared.Config.World)
local PartKit = require(ServerStorage:WaitForChild("World"):WaitForChild("PartKit"))
local Common = require(ServerStorage:WaitForChild("World"):WaitForChild("Creatures"):WaitForChild("Common"))

local ExtractionService = { Name = "ExtractionService" }

local services: any
local zone: BasePart? = nil
local countdownId = 0
local counting = false
local lastPrompt: { [Player]: number } = {}
local deepest: { [Player]: number } = {}

local function insideZone(player: Player): boolean
	local part = zone
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not part or not humanoid or humanoid.Health <= 0 or not root then
		return false
	end
	local localPoint = part.CFrame:PointToObjectSpace(root.Position)
	local half = part.Size / 2 + Vector3.one * Extraction.ZONE_PADDING
	return math.abs(localPoint.X) <= half.X and math.abs(localPoint.Y) <= half.Y and math.abs(localPoint.Z) <= half.Z
end

local function broadcast(payload: { [string]: any })
	Net.Server.FireAll("ExtractionState", payload)
end

local function extract(player: Player)
	local cargo = services.InventoryService:Clear(player)
	local depth = deepest[player] or 0
	services.DataService:Update(player, function(data: any)
		for _, kind in Resources.KINDS do
			data.crystals[kind] += (cargo :: any)[kind]
		end
		data.stats.extractions += 1
		data.stats.deepestRoom = math.max(data.stats.deepestRoom, depth)
	end)
	services.RelicService:Clear(player)
	services.ExpeditionService:ReturnToBase(player)
	deepest[player] = nil
	local parts = {}
	for _, resource in Resources.List do
		local amount = (cargo :: any)[resource.id]
		if amount > 0 then
			table.insert(parts, `{amount} {resource.short}`)
		end
	end
	Net.Server.Fire("Notify", player, {
		text = if #parts > 0 then `Extração concluída: +{table.concat(parts, ", ")} no armazém` else "Extração concluída (mochila vazia)",
		kind = "rare",
	})
	print(`[Extraction] {player.Name} extraiu {table.concat(parts, ", ")} (profundidade {depth})`)
end

local function finish(id: number)
	if id ~= countdownId or not counting then
		return
	end
	counting = false
	local extracted = 0
	for _, player in Players:GetPlayers() do
		if insideZone(player) then
			extract(player)
			extracted += 1
		end
	end
	broadcast({ state = "Done", extracted = extracted })
	if extracted == 0 then
		Net.Server.FireAll("Notify", { text = "O elevador de carga partiu vazio", kind = "warning" })
	end
end

local function startCountdown(player: Player)
	if counting or not zone then
		return
	end
	local now = os.clock()
	if lastPrompt[player] and now - lastPrompt[player] < Extraction.PROMPT_COOLDOWN then
		return
	end
	lastPrompt[player] = now
	if not insideZone(player) then
		Net.Server.Fire("Notify", player, { text = "Suba na plataforma de extração", kind = "warning" })
		return
	end
	counting = true
	countdownId += 1
	local id = countdownId
	local endsAt = workspace:GetServerTimeNow() + Extraction.COUNTDOWN
	local position = (zone :: BasePart).Position
	broadcast({ state = "Countdown", endsAt = endsAt, duration = Extraction.COUNTDOWN, position = position })
	print(`[Extraction] {player.Name} chamou o elevador de carga ({Extraction.COUNTDOWN} s)`)
	task.spawn(function()
		for _ = 1, Extraction.COUNTDOWN do
			task.wait(1)
			if id ~= countdownId or not counting then
				return
			end
			services.NoiseService:Emit(position, Extraction.NOISE_PER_SECOND)
		end
		finish(id)
	end)
end

local function onStarted(expedition: any)
	countdownId += 1
	counting = false
	deepest = {}
	zone = nil
	for _, d in expedition.extractionRoom:GetDescendants() do
		if d:IsA("BasePart") and CollectionService:HasTag(d, "ExtractionZone") then
			zone = d
			break
		end
	end
	local part = zone
	if not part then
		warn("[Extraction] Sala de extração sem ExtractionZone")
		return
	end
	local P = World.Palette
	local base = CFrame.new(Vector3.new(part.Position.X, World.ABYSS_ORIGIN.Y, part.Position.Z))
	local console = PartKit.Part({ Name = "ExtractionConsole", Size = Vector3.new(3, 4, 2), CFrame = base * CFrame.new(0, 2.6, 10), Color = P.RockDark, Material = Enum.Material.Metal, Parent = expedition.extractionRoom })
	PartKit.Part({ Name = "ExtractionScreen", Size = Vector3.new(2.6, 1.4, 0.2), CFrame = base * CFrame.new(0, 3.9, 8.9), Color = P.Foundation, Material = Enum.Material.Neon, Parent = expedition.extractionRoom })
	local prompt = PartKit.Prompt(console, "Chamar elevador de carga", "Extração", 1.5)
	prompt.Triggered:Connect(startCountdown)
	broadcast({ state = "Idle" })
end

function ExtractionService:IsCounting(): boolean
	return counting
end

function ExtractionService:Init(allServices)
	services = allServices
end

function ExtractionService:Start()
	services.ExpeditionService.Started:Connect(onStarted)
	services.ExpeditionService.Ended:Connect(function()
		countdownId += 1
		counting = false
		zone = nil
		broadcast({ state = "Idle" })
	end)
	services.ExpeditionService.PlayerDescended:Connect(function(player: Player)
		deepest[player] = deepest[player] or 0
		services.DataService:Update(player, function(data: any)
			data.stats.expeditions += 1
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastPrompt[player] = nil
		deepest[player] = nil
	end)

	-- Profundidade máxima alcançada por cada jogador (vai para as estatísticas).
	task.spawn(function()
		while true do
			task.wait(1)
			local expedition = services.ExpeditionService:Current()
			if expedition then
				for _, info in Common.AlivePlayersInAbyss() do
					local room = expedition.layout.rooms[Common.RoomKeyOf(info.root.Position)]
					if room then
						deepest[info.player] = math.max(deepest[info.player] or 0, room.depth)
					end
				end
			end
		end
	end)
end

return ExtractionService
