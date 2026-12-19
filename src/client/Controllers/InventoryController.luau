--!strict
-- Cópia somente leitura da mochila enviada pelo servidor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mining = require(ReplicatedStorage.Shared.Config.Mining)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local InventoryController = {
	Name = "InventoryController",
	Inventory = { common = 0, rare = 0, capacity = Mining.BACKPACK_BASE_SLOTS } :: Types.Inventory,
	Changed = Signal.new() :: Signal.Signal<Types.Inventory>,
}

local function apply(inventory: any)
	if type(inventory) ~= "table" then
		return
	end
	InventoryController.Inventory = inventory
	InventoryController.Changed:Fire(inventory)
end

function InventoryController:Start()
	Net.Client.On("InventorySnapshot", apply)
	task.spawn(function()
		apply(Net.Client.Invoke("RequestInventory"))
	end)
end

return InventoryController
