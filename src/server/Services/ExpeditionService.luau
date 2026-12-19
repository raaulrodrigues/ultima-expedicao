--!strict
-- Ciclo da expedição: Base → Explorando → (todos voltaram) → Base.
-- O elevador da base gera um mapa novo (seed aleatória) e leva os jogadores
-- próximos; quem chega depois entra na expedição em andamento.
-- A volta pelo console da sala inicial é provisória até a Etapa 6 (Extração).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local World = require(ReplicatedStorage.Shared.Config.World)
local PartKit = require(game:GetService("ServerStorage"):WaitForChild("World"):WaitForChild("PartKit"))

type State = "Idle" | "Active"

local ExpeditionService = {
	Name = "ExpeditionService",
	State = "Idle" :: State,
	Seed = 0,
	-- Disparado depois do mapa gerado (recebe o resultado de GenerationService:Generate).
	Started = Signal.new() :: Signal.Signal<any>,
	Ended = Signal.new() :: Signal.Signal<()>,
	-- Disparado para cada jogador que desce pelo elevador.
	PlayerDescended = Signal.new() :: Signal.Signal<Player>,
}

local services: any
local current: any = nil
local lastPromptUse: { [Player]: number } = {}
local emptySince: number? = nil
local EMPTY_GRACE = 10 -- segundos sem ninguém no Abismo antes de desmontar o mapa
local PROMPT_COOLDOWN = 2

local function alive(player: Player): (boolean, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return humanoid ~= nil and humanoid.Health > 0 and root ~= nil, root
end

local function isInAbyss(player: Player): boolean
	local ok, root = alive(player)
	return ok and root ~= nil and root.Position.Y < World.ABYSS_THRESHOLD_Y
end

local function teleport(player: Player, target: CFrame, index: number)
	local ok = alive(player)
	if not ok then
		return
	end
	local character = player.Character :: Model
	-- Com StreamingEnabled, pede ao cliente para carregar a área antes de teleportar.
	if workspace.StreamingEnabled then
		pcall(function()
			player:RequestStreamAroundAsync(target.Position, 5)
		end)
	end
	local angle = index * (math.pi * 2 / 6)
	local offset = Vector3.new(math.cos(angle) * 3, 0, math.sin(angle) * 3)
	character:PivotTo(target + offset)
end

local function broadcast()
	Net.Server.FireAll("ExpeditionState", { state = ExpeditionService.State, seed = ExpeditionService.Seed })
end

local function cooldownOk(player: Player): boolean
	local now = os.clock()
	if lastPromptUse[player] and now - lastPromptUse[player] < PROMPT_COOLDOWN then
		return false
	end
	lastPromptUse[player] = now
	return true
end

local function returnToBase(player: Player)
	teleport(player, services.BaseService:GetSpawnCFrame(), player.UserId % 6)
end

local function startExpedition()
	local seed = Random.new():NextInteger(1, 2_000_000_000)
	current = services.GenerationService:Generate(seed)
	ExpeditionService.State = "Active"
	ExpeditionService.Seed = current.seed
	emptySince = nil

	local console = current.startRoom:FindFirstChild("ReturnConsole")
	if console then
		-- Sair sem extrair: volta à base, mas a carga e as relíquias ficam no Abismo.
		local prompt = PartKit.Prompt(console, "Abandonar expedição", "Elevador (perde a carga)", 2)
		prompt.Triggered:Connect(function(player)
			if cooldownOk(player) and isInAbyss(player) then
				local lost = services.InventoryService:Clear(player)
				services.RelicService:Clear(player)
				returnToBase(player)
				local carried = lost.common + lost.rare
				Net.Server.Fire("Notify", player, {
					text = if carried > 0 then `Expedição abandonada. {carried} cristal(is) ficaram no Abismo.` else "Expedição abandonada.",
					kind = "warning",
				})
			end
		end)
	end
	broadcast()
	ExpeditionService.Started:Fire(current)
end

local function endExpedition()
	ExpeditionService.Ended:Fire()
	services.GenerationService:Clear()
	current = nil
	ExpeditionService.State = "Idle"
	ExpeditionService.Seed = 0
	broadcast()
	print("[Expedition] Expedição encerrada: ninguém no Abismo")
end

local function onElevator(player: Player)
	if not cooldownOk(player) then
		return
	end
	local ok, root = alive(player)
	if not ok or not root then
		return
	end
	local refs = services.BaseService.Refs
	if (root.Position - refs.ElevatorCenter).Magnitude > World.ELEVATOR_RADIUS + 10 then
		return
	end

	local group = { player }
	if ExpeditionService.State == "Idle" then
		startExpedition()
		for _, other in Players:GetPlayers() do
			local otherOk, otherRoot = alive(other)
			if other ~= player and otherOk and otherRoot and (otherRoot.Position - refs.ElevatorCenter).Magnitude <= World.ELEVATOR_RADIUS then
				table.insert(group, other)
			end
		end
	end
	for index, member in group do
		teleport(member, current.spawnCFrame, index)
		ExpeditionService.PlayerDescended:Fire(member)
	end
	print(`[Expedition] {#group} jogador(es) desceram. Seed {ExpeditionService.Seed}`)
end

-- Leva o jogador de volta à base (usado pela extração).
function ExpeditionService:ReturnToBase(player: Player)
	returnToBase(player)
end

-- Expedição em andamento (ou nil).
function ExpeditionService:Current(): any
	return current
end

function ExpeditionService:Init(allServices)
	services = allServices
	Net.Server.On("RequestExpeditionState", function()
		return { state = ExpeditionService.State, seed = ExpeditionService.Seed }
	end)
end

function ExpeditionService:Start()
	services.BaseService.Refs.ElevatorPrompt.Triggered:Connect(onElevator)
	Players.PlayerRemoving:Connect(function(player)
		lastPromptUse[player] = nil
	end)

	-- Desmonta o mapa quando ninguém mais está no Abismo.
	task.spawn(function()
		while true do
			task.wait(2)
			if ExpeditionService.State == "Active" then
				local anyone = false
				for _, player in Players:GetPlayers() do
					if isInAbyss(player) then
						anyone = true
						break
					end
				end
				if anyone then
					emptySince = nil
				else
					emptySince = emptySince or os.clock()
					if os.clock() - (emptySince :: number) >= EMPTY_GRACE then
						endExpedition()
					end
				end
			end
		end
	end)
end

return ExpeditionService
