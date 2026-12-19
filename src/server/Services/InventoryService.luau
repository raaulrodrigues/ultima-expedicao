--!strict
-- Mochila da expedição. Fica só na memória do servidor: o que o jogador carrega
-- só vira progresso salvo na extração (Etapa 6) e se perde na morte (Etapa 4).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mining = require(ReplicatedStorage.Shared.Config.Mining)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)
local Resources = require(ReplicatedStorage.Shared.Config.Resources)

local InventoryService = {
	Name = "InventoryService",
	Changed = Signal.new() :: Signal.Signal<Player, Types.Inventory>,
}

local inventories: { [Player]: Types.Inventory } = {}
local DataService: any
local allServices: any

local function capacityFor(player: Player): number
	local data = DataService and DataService:Get(player)
	local level = if data then data.upgrades.backpack else 0
	local relicBonus = if allServices and allServices.RelicService then allServices.RelicService:Modifier(player, "backpack") else 0
	return Mining.BACKPACK_BASE_SLOTS + level * Mining.BACKPACK_SLOTS_PER_UPGRADE + relicBonus
end

local function get(player: Player): Types.Inventory
	local inventory = inventories[player]
	if not inventory then
		inventory = { common = 0, rare = 0, iron = 0, amber = 0, capacity = capacityFor(player) }
		inventories[player] = inventory
	end
	return inventory
end

local function sync(player: Player)
	local inventory = get(player)
	Net.Server.Fire("InventorySnapshot", player, table.clone(inventory))
	InventoryService.Changed:Fire(player, inventory)
end

function InventoryService:Get(player: Player): Types.Inventory
	return table.clone(get(player))
end

local function countOf(inventory: Types.Inventory): number
	local n = 0
	for _, kind in Resources.KINDS do
		n += ((inventory :: any)[kind] or 0) :: number
	end
	return n
end

function InventoryService:Used(player: Player): number
	return countOf(get(player))
end

function InventoryService:FreeSlots(player: Player): number
	local inventory = get(player)
	return inventory.capacity - countOf(inventory)
end

-- Adiciona até `amount`; devolve quantos couberam.
function InventoryService:Add(player: Player, kind: Resources.Kind, amount: number): number
	local inventory = get(player)
	local free = inventory.capacity - countOf(inventory)
	local fit = math.clamp(math.floor(amount), 0, math.max(free, 0))
	if fit > 0 then
		local bag = inventory :: any
		bag[kind] = (bag[kind] or 0) + fit
		sync(player)
	end
	return fit
end

-- Total de itens numa mochila (cópia).
function InventoryService.Count(inventory: Types.Inventory): number
	return countOf(inventory)
end

-- Esvazia a mochila e devolve o que havia nela.
function InventoryService:Clear(player: Player): Types.Inventory
	local inventory = get(player)
	local removed = table.clone(inventory)
	for _, kind in Resources.KINDS do
		(inventory :: any)[kind] = 0
	end
	sync(player)
	return removed
end

function InventoryService:RefreshCapacity(player: Player)
	get(player).capacity = capacityFor(player)
	sync(player)
end

function InventoryService:Init(services)
	allServices = services
	DataService = services.DataService
	Net.Server.On("RequestInventory", function(player)
		return table.clone(get(player))
	end)
end

function InventoryService:Start()
	DataService.ProfileLoaded:Connect(function(player: Player)
		self:RefreshCapacity(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		inventories[player] = nil
	end)
end

return InventoryService
