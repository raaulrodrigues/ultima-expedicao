--!strict
-- Cria, atualiza e remove as criaturas da expedição.
-- Decisões a 10 Hz (Think), movimento a cada frame (Move). As criaturas ficam dentro
-- do modelo Expedition, então somem junto com o mapa.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local CreaturesConfig = require(ReplicatedStorage.Shared.Config.Creatures)
local Net = require(ReplicatedStorage.Shared.Net)
local CreaturesFolder = ServerStorage:WaitForChild("World"):WaitForChild("Creatures")
local Common = require(CreaturesFolder:WaitForChild("Common"))
local Rastejante = require(CreaturesFolder:WaitForChild("Rastejante"))
local Observador = require(CreaturesFolder:WaitForChild("Observador"))

type Behaviour = {
	new: (position: Vector3) -> Common.Creature,
	Think: (creature: Common.Creature, ctx: Common.Context) -> (),
	Move: (creature: Common.Creature, dt: number) -> (),
}

local BEHAVIOURS: { [string]: Behaviour } = {
	Rastejante = Rastejante :: any,
	Observador = Observador :: any,
}

local THINK_INTERVAL = 0.1
local LOOK_STALE = 1 -- segundos até ignorar a direção informada pelo cliente
local NOISE_MEMORY = 3 -- segundos que um barulho continua "audível"
local MIN_SPAWN_DISTANCE = 30 -- não nasce colado em jogador

local CreatureService = { Name = "CreatureService" }

local services: any
local creatures: { Common.Creature } = {}
local ctx: Common.Context? = nil
local spawnPoints: { { position: Vector3, depth: number } } = {}
local expeditionModel: Model? = nil
local looks: { [Player]: { dir: Vector3, at: number } } = {}
local noises: { Common.Noise } = {}

local function lookOf(info: Common.PlayerInfo): Vector3
	local entry = looks[info.player]
	-- A direção da câmera é só uma dica: só vale se for recente; senão usa a cabeça.
	if entry and os.clock() - entry.at <= LOOK_STALE then
		return entry.dir
	end
	return info.head.CFrame.LookVector
end

local function flashlightOn(info: Common.PlayerInfo): boolean
	local light = info.head:FindFirstChild("Flashlight")
	return light ~= nil and light:IsA("SpotLight") and light.Enabled
end

local function farFromPlayers(position: Vector3): boolean
	for _, info in Common.AlivePlayersInAbyss() do
		if Common.FlatDistance(info.root.Position, position) < MIN_SPAWN_DISTANCE then
			return false
		end
	end
	return true
end

local function aliveCount(): number
	local n = 0
	for _, creature in creatures do
		if creature.humanoid.Health > 0 then
			n += 1
		end
	end
	return n
end

local function spawnAt(kind: string, position: Vector3): Common.Creature?
	if not expeditionModel or not ctx or aliveCount() >= CreaturesConfig.MAX_ALIVE then
		return nil
	end
	local creature = BEHAVIOURS[kind].new(position)
	creature.model.Parent = expeditionModel
	table.insert(creatures, creature)
	creature.humanoid.Died:Connect(function()
		creature.state = "Dead"
		creature.path = {}
		for _, d in creature.model:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				d.Color = d.Color:Lerp(Color3.new(0, 0, 0), 0.6)
				d.Material = Enum.Material.Slate
			end
		end
		task.delay(1.5, function()
			local index = table.find(creatures, creature)
			if index then
				table.remove(creatures, index)
			end
			creature.model:Destroy()
		end)
	end)
	return creature
end

-- Escolhe um ponto de nascimento (profundidade mínima, longe dos jogadores).
local function pickSpawn(minDepth: number, used: { [number]: boolean }, near: Vector3?): Vector3?
	local candidates = {}
	for index, point in spawnPoints do
		if point.depth >= minDepth and not used[index] and farFromPlayers(point.position) then
			table.insert(candidates, index)
		end
	end
	if #candidates == 0 then
		return nil
	end
	local chosen: number
	if near then
		table.sort(candidates, function(a, b)
			return (spawnPoints[a].position - near).Magnitude < (spawnPoints[b].position - near).Magnitude
		end)
		chosen = candidates[1]
	else
		chosen = candidates[Random.new():NextInteger(1, #candidates)]
	end
	used[chosen] = true
	return spawnPoints[chosen].position
end

local function clear()
	creatures = {}
	ctx = nil
	spawnPoints = {}
	expeditionModel = nil
	noises = {}
end

local function onStarted(expedition: any)
	clear()
	expeditionModel = expedition.model
	local rooms: { [string]: Common.RoomInfo } = {}
	for _, room in expedition.model:GetChildren() do
		local x, z, depth = room:GetAttribute("GridX"), room:GetAttribute("GridZ"), room:GetAttribute("Depth")
		local floor = room:FindFirstChild("Floor")
		if typeof(x) == "number" and typeof(z) == "number" and typeof(depth) == "number" and floor and floor:IsA("BasePart") then
			rooms[`{x},{z}`] = { center = Common.CellCenter(x, z), hx = floor.Size.X / 2 - 2, hz = floor.Size.Z / 2 - 2, depth = depth }
			for _, marker in room:GetChildren() do
				if CollectionService:HasTag(marker, "CreatureSpawn") and marker:IsA("BasePart") then
					table.insert(spawnPoints, { position = marker.Position, depth = depth })
				end
			end
		end
	end
	ctx = {
		layout = expedition.layout,
		rooms = rooms,
		now = os.clock(),
		players = {},
		noises = noises,
		lookOf = lookOf,
		flashlightOn = flashlightOn,
	}

	local playerCount = math.clamp(#Players:GetPlayers(), 1, 4)
	local used = {}
	local rastejantes = CreaturesConfig.RASTEJANTES_BASE + CreaturesConfig.RASTEJANTES_PER_PLAYER * playerCount
	local spawned = { Rastejante = 0, Observador = 0 }
	for _ = 1, CreaturesConfig.OBSERVADORES do
		local position = pickSpawn(3, used, nil) or pickSpawn(2, used, nil)
		if position and spawnAt("Observador", position) then
			spawned.Observador += 1
		end
	end
	for _ = 1, rastejantes do
		local position = pickSpawn(2, used, nil)
		if position and spawnAt("Rastejante", position) then
			spawned.Rastejante += 1
		end
	end
	print(`[Creatures] {spawned.Rastejante} Rastejante(s) e {spawned.Observador} Observador(es) em {#spawnPoints} pontos`)
end

-- Barulho posicional: as criaturas por perto vão investigar.
function CreatureService:EmitNoise(position: Vector3, loudness: number)
	table.insert(noises, { position = position, loudness = loudness, time = os.clock() })
end

-- Faz surgir uma criatura perto de uma posição (usado quando o Abismo se agita).
function CreatureService:SpawnNear(kind: string, position: Vector3): boolean
	if not ctx then
		return false
	end
	local spot = pickSpawn(1, {}, position)
	return spot ~= nil and spawnAt(kind, spot) ~= nil
end

function CreatureService:Count(): number
	return aliveCount()
end

function CreatureService:Init(allServices)
	services = allServices
	Net.Server.On("ReportLook", function(player: Player, direction: Vector3)
		if direction.Magnitude < 0.5 then
			return
		end
		looks[player] = { dir = direction.Unit, at = os.clock() }
	end)
end

function CreatureService:Start()
	services.ExpeditionService.Started:Connect(onStarted)
	services.ExpeditionService.Ended:Connect(clear)
	Players.PlayerRemoving:Connect(function(player)
		looks[player] = nil
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		local context = ctx
		if not context or #creatures == 0 then
			return
		end
		accumulator += dt
		if accumulator >= THINK_INTERVAL then
			accumulator = 0
			local now = os.clock()
			context.now = now
			context.players = Common.AlivePlayersInAbyss()
			for i = #noises, 1, -1 do
				if now - noises[i].time > NOISE_MEMORY then
					table.remove(noises, i)
				end
			end
			for _, creature in creatures do
				if creature.state ~= "Dead" and creature.model.Parent then
					local ok, err = pcall(BEHAVIOURS[creature.kind].Think, creature, context)
					if not ok then
						warn(`[Creatures] Erro em {creature.kind}: {err}`)
					end
				end
			end
		end
		for _, creature in creatures do
			if creature.state ~= "Dead" and creature.model.Parent then
				BEHAVIOURS[creature.kind].Move(creature, dt)
			end
		end
	end)
end

return CreatureService
