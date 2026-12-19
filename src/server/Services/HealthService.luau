--!strict
-- Vida e morte dos exploradores.
-- - Sem regeneração automática (o script "Health" padrão é removido).
-- - Vida máxima cresce com a melhoria de vida.
-- - Morrer esvazia a mochila: a carga só fica segura depois da extração.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Net = require(ReplicatedStorage.Shared.Net)
local World = require(ReplicatedStorage.Shared.Config.World)

local HealthService = { Name = "HealthService" }

local DataService: any
local InventoryService: any
local allServices: any

local function maxHealthFor(player: Player): number
	local data = DataService:Get(player)
	local level = if data then data.upgrades.health else 0
	local relicBonus = if allServices.RelicService then allServices.RelicService:Modifier(player, "maxHealth") else 0
	return Combat.PLAYER_BASE_HEALTH + level * Combat.HEALTH_PER_UPGRADE + relicBonus
end

-- Recalcula a vida máxima (melhoria comprada ou relíquia ganha/perdida),
-- mantendo a vida atual proporcional (ganhar vida máxima também cura a diferença).
function HealthService:RefreshMaxHealth(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local newMax = maxHealthFor(player)
	local oldMax = humanoid.MaxHealth
	humanoid.MaxHealth = newMax
	if newMax > oldMax then
		humanoid.Health = math.min(humanoid.Health + (newMax - oldMax), newMax)
	else
		humanoid.Health = math.min(humanoid.Health, newMax)
	end
end

local function onCharacter(player: Player, character: Model)
	local regen = character:WaitForChild("Health", 5)
	if regen and regen:IsA("Script") then
		regen:Destroy()
	end
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	local maxHealth = maxHealthFor(player)
	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth

	local lastHealth = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < lastHealth - 0.5 then
			Net.Server.Fire("DamageFx", player, { amount = lastHealth - health })
		end
		lastHealth = health
	end)

	humanoid.Died:Connect(function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local inAbyss = root ~= nil and root.Position.Y < World.ABYSS_THRESHOLD_Y
		local lost = InventoryService:Clear(player)
		local carried = InventoryService.Count(lost)
		if inAbyss then
			DataService:Update(player, function(data: any)
				data.stats.deaths += 1
			end)
		end
		Net.Server.Fire("Notify", player, {
			text = if carried > 0 then `Você caiu. {carried} cristal(is) perdidos no Abismo.` else "Você caiu.",
			kind = "warning",
		})
	end)
end

function HealthService:Init(services)
	allServices = services
	DataService = services.DataService
	InventoryService = services.InventoryService
	Players.RespawnTime = Combat.RESPAWN_TIME

	if RunService:IsStudio() then
		Net.Server.On("DebugDamageSelf", function(player: Player, amount: number)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid:TakeDamage(amount)
				print(`[Debug] {player.Name} recebeu {amount} de dano`)
			end
		end)
	end
end

function HealthService:Start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
end

return HealthService
