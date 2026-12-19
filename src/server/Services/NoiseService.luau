--!strict
-- "O Abismo reage": barulho de mineração e tiros enche um medidor da expedição.
-- Cada barulho também é ouvido pelas criaturas próximas. Acima do limiar de agitação
-- surge um Rastejante extra perto da fonte; no máximo, desaba o teto na sala da fonte.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CreaturesConfig = require(ReplicatedStorage.Shared.Config.Creatures)
local Net = require(ReplicatedStorage.Shared.Net)
local World = require(ReplicatedStorage.Shared.Config.World)
local Common = require(game:GetService("ServerStorage"):WaitForChild("World"):WaitForChild("Creatures"):WaitForChild("Common"))

local CFG = CreaturesConfig.Noise
local BROADCAST_INTERVAL = 0.5
local AGITATION_COOLDOWN = 20
local AFTER_COLLAPSE_LEVEL = 40
local ROCKS = 9
local ROCK_SPREAD = 14
local ROCK_HIT_RADIUS = 6
local CEILING = 26

local NoiseService = { Name = "NoiseService", Level = 0 }

local services: any
local active = false
local startedAt = 0
local lastAgitation = -math.huge
local collapsing = false
local lastSent = -1

local function send()
	local rounded = math.floor(NoiseService.Level + 0.5)
	if rounded ~= lastSent then
		lastSent = rounded
		Net.Server.FireAll("NoiseLevel", { level = rounded, agitated = CFG.agitatedThreshold, max = CFG.collapseThreshold })
	end
end

local function reset()
	NoiseService.Level = 0
	lastAgitation = -math.huge
	collapsing = false
	send()
end

local function rock(parent: Instance, landing: Vector3, delay: number, alreadyHit: { [Player]: boolean })
	local size = Random.new():NextNumber(2.5, 4.5)
	local part = Instance.new("Part")
	part.Name = "FallingRock"
	part.Size = Vector3.new(size, size * 0.8, size)
	part.Color = World.Palette.RockLit
	part.Material = Enum.Material.Slate
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CFrame = CFrame.new(landing + Vector3.new(0, CEILING, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	part.Parent = parent
	task.delay(delay, function()
		if not part.Parent then
			return
		end
		local start = part.Position
		local target = landing + Vector3.new(0, size * 0.4, 0)
		local elapsed = 0
		local duration = 0.45
		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			local alpha = math.min(elapsed / duration, 1)
			part.Position = start:Lerp(target, alpha * alpha)
			if alpha >= 1 then
				connection:Disconnect()
				part.CanCollide = true
				for _, info in Common.AlivePlayersInAbyss() do
					-- Um desabamento fere cada jogador no máximo uma vez, mesmo com várias pedras perto.
					if not alreadyHit[info.player] and Common.FlatDistance(info.root.Position, landing) <= ROCK_HIT_RADIUS then
						alreadyHit[info.player] = true
						info.humanoid:TakeDamage(CFG.collapseDamage)
					end
				end
				task.delay(10, function()
					part:Destroy()
				end)
			end
		end)
	end)
end

local function collapse(source: Vector3)
	if collapsing then
		return
	end
	local expedition = services.ExpeditionService:Current()
	if not expedition then
		return
	end
	collapsing = true
	local center = Vector3.new(source.X, World.ABYSS_ORIGIN.Y, source.Z)
	Net.Server.FireAll("AbyssEvent", { kind = "Collapse", position = center, warning = CFG.collapseWarning })
	print(string.format("[Noise] Desabamento em (%.0f, %.0f)", center.X, center.Z))
	task.delay(CFG.collapseWarning, function()
		if services.ExpeditionService:Current() ~= expedition then
			collapsing = false
			return
		end
		local rng = Random.new()
		local alreadyHit: { [Player]: boolean } = {}
		rock(expedition.model, center, 0, alreadyHit) -- uma pedra sempre cai bem na fonte
		for i = 2, ROCKS do
			local angle = rng:NextNumber(0, math.pi * 2)
			local radius = rng:NextNumber(3, ROCK_SPREAD)
			rock(expedition.model, center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), (i - 1) * 0.12, alreadyHit)
		end
		NoiseService.Level = AFTER_COLLAPSE_LEVEL
		collapsing = false
		send()
	end)
end

-- Registra um barulho na posição dada.
function NoiseService:Emit(position: Vector3, loudness: number)
	if not active then
		return
	end
	services.CreatureService:EmitNoise(position, loudness)
	NoiseService.Level += loudness
	local now = os.clock()
	if NoiseService.Level >= CFG.collapseThreshold then
		collapse(position)
	elseif NoiseService.Level >= CFG.agitatedThreshold and now - lastAgitation >= AGITATION_COOLDOWN then
		lastAgitation = now
		if services.CreatureService:SpawnNear("Rastejante", position) then
			Net.Server.FireAll("AbyssEvent", { kind = "Agitated", position = position })
			print("[Noise] O Abismo se agita: Rastejante extra")
		end
	end
	send()
end

function NoiseService:Init(allServices)
	services = allServices
end

function NoiseService:Start()
	services.ExpeditionService.Started:Connect(function()
		reset()
		startedAt = os.clock()
		active = true
	end)
	services.ExpeditionService.Ended:Connect(function()
		active = false
		reset()
	end)
	-- Barulho de um jogador: relíquia e amortecimento por grupo (4 jogadores não podem
	-- encher o medidor 4× mais rápido, senão o desabamento vira rotina).
	local function playerLoudness(player: Player, base: number): number
		local count = math.clamp(#Common.AlivePlayersInAbyss(), 1, 4)
		return base * services.RelicService:Modifier(player, "noiseMult") / (1 + CFG.groupDamping * (count - 1))
	end
	services.MiningService.Hit:Connect(function(player: Player, crystal: Model)
		NoiseService:Emit(crystal:GetPivot().Position, playerLoudness(player, CFG.mineHit))
	end)
	services.CombatService.Shot:Connect(function(player: Player, origin: Vector3)
		if origin.Y < World.ABYSS_THRESHOLD_Y then
			NoiseService:Emit(origin, playerLoudness(player, CFG.gunShot))
		end
	end)

	local sinceBroadcast = 0
	RunService.Heartbeat:Connect(function(dt)
		if not active then
			return
		end
		-- O silêncio acalma, mas com o tempo o Abismo fica inquieto: o piso do medidor
		-- sobe devagar (sem passar do limiar de agitação sozinho).
		local floor = math.min((os.clock() - startedAt) * CFG.timePerSecond, CFG.agitatedThreshold - 5)
		NoiseService.Level = math.clamp(NoiseService.Level - CFG.decayPerSecond * dt, floor, CFG.collapseThreshold)
		sinceBroadcast += dt
		if sinceBroadcast >= BROADCAST_INTERVAL then
			sinceBroadcast = 0
			send()
		end
	end)
end

return NoiseService
