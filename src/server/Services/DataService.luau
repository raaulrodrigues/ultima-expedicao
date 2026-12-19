--!strict
-- Carrega, protege e salva o perfil de cada jogador usando ProfileStore
-- (session locking, autosave e salvamento ao fechar o servidor).
--
-- Regra de ouro: só o servidor altera dados, e sempre por funções deste módulo
-- (ou de Services que as chamam). O cliente recebe uma cópia somente leitura.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DataConfig = require(Shared.Config.Data)
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local Resources = require(Shared.Config.Resources)
local Types = require(Shared.Types)
local ProfileStore = require(ServerStorage:WaitForChild("Packages"):WaitForChild("ProfileStore"))

type Profile = any

local DataService = {
	Name = "DataService",
	-- Disparado quando o perfil do jogador fica pronto.
	ProfileLoaded = Signal.new() :: Signal.Signal<Player, Types.ProfileData>,
	-- Disparado depois de qualquer alteração feita por DataService:Update.
	ProfileChanged = Signal.new() :: Signal.Signal<Player, Types.ProfileData>,
}

local store = ProfileStore.New(DataConfig.STORE_NAME, DataConfig.TEMPLATE :: any)
local profiles: { [Player]: Profile } = {}
local loadedWaiters: { [Player]: { thread } } = {}

-- Migrações: cada função leva o perfil da versão N para N + 1.
local Migrations: { [number]: (data: any) -> () } = {
	-- v1 → v2: novos recursos (Ferro Abissal e Âmbar fóssil).
	[1] = function(data)
		data.crystals.iron = data.crystals.iron or 0
		data.crystals.amber = data.crystals.amber or 0
	end,
	-- v2 → v3: diários da Expedição Aurora já lidos.
	[2] = function(data)
		data.loreFound = data.loreFound or {}
	end,
}

local function migrate(data: any)
	local version = tonumber(data.version) or 1
	while version < DataConfig.SCHEMA_VERSION do
		local step = Migrations[version]
		assert(step, `Falta migração do perfil v{version}`)
		step(data)
		version += 1
	end
	data.version = DataConfig.SCHEMA_VERSION
end

local function clampData(data: Types.ProfileData)
	local crystals = data.crystals :: any
	for _, kind in Resources.KINDS do
		crystals[kind] = math.clamp(math.floor(tonumber(crystals[kind]) or 0), 0, DataConfig.MAX_CRYSTALS)
	end
end

local function snapshot(data: Types.ProfileData): Types.ProfileSnapshot
	return {
		crystals = table.clone(data.crystals),
		upgrades = table.clone(data.upgrades),
		stats = table.clone(data.stats),
		relicsDiscovered = table.clone(data.relicsDiscovered),
		loreFound = table.clone(data.loreFound),
	}
end

local function sendSnapshot(player: Player)
	local profile = profiles[player]
	if profile then
		Net.Server.Fire("ProfileSnapshot", player, snapshot(profile.Data))
	end
end

local function resumeWaiters(player: Player)
	local waiters = loadedWaiters[player]
	loadedWaiters[player] = nil
	if waiters then
		for _, thread in waiters do
			task.spawn(thread)
		end
	end
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		-- Outro servidor não liberou o perfil, ou o jogador saiu durante o carregamento.
		resumeWaiters(player)
		if player.Parent == Players then
			player:Kick("Não foi possível carregar seus dados. Tente entrar de novo em alguns segundos.")
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()
	migrate(profile.Data)
	clampData(profile.Data)

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Sua sessão de dados foi encerrada. Entre de novo.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		resumeWaiters(player)
		return
	end

	profiles[player] = profile
	resumeWaiters(player)
	DataService.ProfileLoaded:Fire(player, profile.Data)
	sendSnapshot(player)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if profile then
		profile:EndSession()
	end
	profiles[player] = nil
end

-- API pública -----------------------------------------------------------------

-- Devolve os dados do jogador (nil se ainda não carregou). Não guarde a tabela.
function DataService:Get(player: Player): Types.ProfileData?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

-- Espera o perfil carregar (ou o jogador sair). Use em Services que dependem de dados.
function DataService:WaitFor(player: Player): Types.ProfileData?
	if profiles[player] then
		return profiles[player].Data
	end
	if player.Parent ~= Players then
		return nil
	end
	local waiters = loadedWaiters[player] or {}
	loadedWaiters[player] = waiters
	table.insert(waiters, coroutine.running())
	coroutine.yield()
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

-- Única forma de alterar dados. `mutator` recebe a tabela e a modifica.
-- Devolve false se o perfil não estiver ativo (a alteração não aconteceu).
function DataService:Update(player: Player, mutator: (data: Types.ProfileData) -> ()): boolean
	local profile = profiles[player]
	if not profile or not profile:IsActive() then
		return false
	end
	mutator(profile.Data)
	clampData(profile.Data)
	self.ProfileChanged:Fire(player, profile.Data)
	sendSnapshot(player)
	return true
end

function DataService:AddCrystals(player: Player, kind: Resources.Kind, amount: number): boolean
	assert(amount == math.floor(amount) and amount > 0, "quantidade inválida")
	return self:Update(player, function(data: Types.ProfileData)
		local crystals = data.crystals :: any
		crystals[kind] += amount
	end)
end

function DataService:Init()
	ProfileStore.OnError:Connect(function(message, storeName, key)
		warn(`[DataService] Erro do ProfileStore em {storeName}/{key}: {message}`)
	end)

	Net.Server.On("RequestProfile", function(player)
		local profile = profiles[player]
		return if profile then snapshot(profile.Data) else nil
	end)
end

function DataService:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.delay(5, function()
		local state = ProfileStore.DataStoreState
		if state ~= "Access" then
			warn(`[DataService] DataStore sem acesso ({state}). No Studio, publique a experiência e ligue "Enable Studio Access to API Services". Os dados NÃO estão sendo salvos.`)
		else
			print("[DataService] DataStore com acesso: salvamento ativo.")
		end
	end)
end

return DataService
