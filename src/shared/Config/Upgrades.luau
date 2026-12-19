--!strict
-- Melhorias permanentes compradas na base com cristais extraídos.
-- cost[n] = preço para ir do nível n-1 ao nível n.
export type Cost = { common: number, rare: number, iron: number?, amber: number? }
export type Upgrade = {
	id: string,
	name: string,
	description: string,
	cost: { Cost },
}

local Upgrades: { [string]: Upgrade } = {
	backpack = {
		id = "backpack",
		name = "Mochila reforçada",
		description = "+2 espaços na mochila",
		cost = {
			{ common = 10, rare = 0 },
			{ common = 18, rare = 1 },
			{ common = 28, rare = 2 },
			{ common = 40, rare = 4, iron = 4 },
			{ common = 55, rare = 6, iron = 8, amber = 2 },
		},
	},
	pickaxe = {
		id = "pickaxe",
		name = "Picareta temperada",
		description = "Golpes mais rápidos e +5 de dano corpo a corpo",
		cost = {
			{ common = 12, rare = 0 },
			{ common = 22, rare = 2, iron = 3 },
			{ common = 36, rare = 4, iron = 6, amber = 2 },
		},
	},
	health = {
		id = "health",
		name = "Traje blindado",
		description = "+20 de vida máxima",
		cost = {
			{ common = 14, rare = 1 },
			{ common = 24, rare = 2 },
			{ common = 36, rare = 4, amber = 2 },
			{ common = 50, rare = 6, iron = 6, amber = 4 },
		},
	},
}

-- Efeito da picareta por nível.
local PICKAXE_COOLDOWN_PER_LEVEL = 0.07
local PICKAXE_MELEE_PER_LEVEL = 5

local Module = {
	List = Upgrades,
	ORDER = { "backpack", "pickaxe", "health" },
	PICKAXE_COOLDOWN_PER_LEVEL = PICKAXE_COOLDOWN_PER_LEVEL,
	PICKAXE_MELEE_PER_LEVEL = PICKAXE_MELEE_PER_LEVEL,
	STATION_RANGE = 22, -- distância máxima da estação para comprar
}

function Module.MaxLevel(id: string): number
	return #Upgrades[id].cost
end

function Module.CostFor(id: string, currentLevel: number): Cost?
	return Upgrades[id].cost[currentLevel + 1]
end

-- true se o saldo cobre todos os recursos do custo.
function Module.Affordable(crystals: any, cost: Cost): boolean
	for kind, amount in cost :: any do
		if ((crystals[kind] or 0) :: number) < (amount :: number) then
			return false
		end
	end
	return true
end

return Module
