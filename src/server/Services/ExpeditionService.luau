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
local ElevatorCabin = require(game:GetService("ServerStorage"):WaitForChild("World"):WaitForChild("ElevatorCabin"))
local Elevator = require(ReplicatedStorage.Shared.Config.Elevator)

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
local cabin: ElevatorCabin.Cabin? = nil
local riding: { [Player]: number } = {} -- id da viagem em curso
local rideCounter = 0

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

local function setAnchored(player: Player, anchored: boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.Anchored = anchored
	end
end

-- Viagem de elevador: o jogador fica ancorado na cabine enquanto o cliente anima o
-- poço; no fim vai para `target`. Se morrer ou sair no meio, a viagem é cancelada.
local function ride(player: Player, direction: "down" | "up", target: () -> CFrame?, index: number, onArrive: (() -> ())?)
	local cab = cabin
	local ok = alive(player)
	if not ok or not cab then
		local destination = target()
		if destination then
			teleport(player, destination, index)
		end
		return
	end
	rideCounter += 1
	local id = rideCounter
	riding[player] = id
	local slot = cab.slots[((index - 1) % #cab.slots) + 1]
	setAnchored(player, true)
	;(player.Character :: Model):PivotTo(slot)
	local duration = if direction == "down" then Elevator.RIDE_DOWN else Elevator.RIDE_UP
	Net.Server.Fire("ElevatorRide", player, { direction = direction, duration = duration, cabin = cab.center })
	task.delay(duration, function()
		if riding[player] ~= id then
			return
		end
		riding[player] = nil
		local destination = target()
		if destination and alive(player) then
			teleport(player, destination, index)
		end
		setAnchored(player, false)
		if onArrive then
			onArrive()
		end
	end)
end

local function returnToBase(player: Player)
	ride(player, "up", function()
		return services.BaseService:GetSpawnCFrame()
	end, player.UserId % 6 + 1)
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
				local carried = services.InventoryService.Count(lost)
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
		ExpeditionService.PlayerDescended:Fire(member)
		ride(member, "down", function()
			return if current then current.spawnCFrame else nil
		end, index)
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

-- Alguém está descendo ou subindo agora?
function ExpeditionService:AnyoneRiding(): boolean
	return next(riding) ~= nil
end

function ExpeditionService:Init(allServices)
	services = allServices
	cabin = ElevatorCabin.Build()
	Net.Server.On("RequestExpeditionState", function()
		return { state = ExpeditionService.State, seed = ExpeditionService.Seed }
	end)
end

function ExpeditionService:Start()
	services.BaseService.Refs.ElevatorPrompt.Triggered:Connect(onElevator)
	Players.PlayerRemoving:Connect(function(player)
		lastPromptUse[player] = nil
		riding[player] = nil
	end)

	-- Desmonta o mapa quando ninguém mais está no Abismo.
	task.spawn(function()
		while true do
			task.wait(2)
			if ExpeditionService.State == "Active" then
				local anyone = next(riding) ~= nil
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
