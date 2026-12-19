--!strict
-- Melhorias permanentes compradas na base com cristais extraídos.
-- cost[n] = preço para ir do nível n-1 ao nível n.
export type Cost = { common: number, rare: number }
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
			{ common = 40, rare = 4 },
			{ common = 55, rare = 6 },
		},
	},
	pickaxe = {
		id = "pickaxe",
		name = "Picareta temperada",
		description = "Golpes mais rápidos e +5 de dano corpo a corpo",
		cost = {
			{ common = 12, rare = 0 },
			{ common = 22, rare = 2 },
			{ common = 36, rare = 4 },
		},
	},
	health = {
		id = "health",
		name = "Traje blindado",
		description = "+20 de vida máxima",
		cost = {
			{ common = 14, rare = 1 },
			{ common = 24, rare = 2 },
			{ common = 36, rare = 4 },
			{ common = 50, rare = 6 },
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

return Module
