--!strict
-- Estações da base: abre o painel de melhorias/armazém e processa compras.
-- Toda compra é validada aqui: perto da estação, fora do Abismo, nível abaixo do
-- máximo e cristais suficientes no perfil salvo.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local World = require(ReplicatedStorage.Shared.Config.World)

local UpgradeService = { Name = "UpgradeService" }

local services: any

local function nearStation(player: Player, station: BasePart): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return humanoid ~= nil
		and humanoid.Health > 0
		and root ~= nil
		and root.Position.Y > World.ABYSS_THRESHOLD_Y
		and (root.Position - station.Position).Magnitude <= Upgrades.STATION_RANGE
end

local function onPurchase(player: Player, id: string)
	local refs = services.BaseService.Refs
	if not refs or not nearStation(player, refs.UpgradeStation) then
		return
	end
	local data = services.DataService:Get(player)
	if not data then
		return
	end
	local level = data.upgrades[id] :: number
	local cost = Upgrades.CostFor(id, level)
	if not cost then
		Net.Server.Fire("Notify", player, { text = "Nível máximo", kind = "warning" })
		return
	end
	if data.crystals.common < cost.common or data.crystals.rare < cost.rare then
		Net.Server.Fire("Notify", player, { text = "Cristais insuficientes", kind = "warning" })
		return
	end
	local ok = services.DataService:Update(player, function(profile: any)
		-- Confere de novo dentro da alteração, com os valores atuais.
		if profile.upgrades[id] ~= level or profile.crystals.common < cost.common or profile.crystals.rare < cost.rare then
			return
		end
		profile.crystals.common -= cost.common
		profile.crystals.rare -= cost.rare
		profile.upgrades[id] = level + 1
	end)
	local after = services.DataService:Get(player)
	if not ok or not after or after.upgrades[id] ~= level + 1 then
		return
	end
	if id == "backpack" then
		services.InventoryService:RefreshCapacity(player)
	elseif id == "health" then
		services.HealthService:RefreshMaxHealth(player)
	end
	Net.Server.Fire("Notify", player, { text = `{Upgrades.List[id].name} nível {level + 1}`, kind = "rare" })
	print(`[Upgrade] {player.Name} comprou {id} nível {level + 1}`)
end

function UpgradeService:Init(allServices)
	services = allServices
	Net.Server.On("PurchaseUpgrade", onPurchase)
end

function UpgradeService:Start()
	local refs = services.BaseService.Refs
	refs.UpgradePrompt.Triggered:Connect(function(player: Player)
		Net.Server.Fire("OpenStation", player, { station = "Upgrades" })
	end)
	refs.StoragePrompt.Triggered:Connect(function(player: Player)
		Net.Server.Fire("OpenStation", player, { station = "Storage" })
	end)
end

return UpgradeService
