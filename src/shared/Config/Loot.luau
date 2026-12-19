--!strict
-- Coisas para achar no Abismo: baús de suprimentos, cofres da Fundação,
-- kits médicos e diários. Quem abre primeiro leva (cooperativo).
export type Roll = { kind: string, min: number, max: number, chance: number }
export type Table = {
	name: string,
	rolls: { Roll },
	healChance: number,
	heal: number,
	loreChance: number,
	holdDuration: number, -- segundos segurando E para abrir
	noise: number, -- barulho ao abrir (o Abismo escuta)
}

local Tables: { [string]: Table } = {
	supply = {
		name = "Baú de suprimentos",
		rolls = {
			{ kind = "common", min = 2, max = 4, chance = 1 },
			{ kind = "rare", min = 1, max = 1, chance = 0.35 },
			{ kind = "iron", min = 1, max = 2, chance = 0.5 },
			{ kind = "amber", min = 1, max = 1, chance = 0.2 },
		},
		healChance = 0.25,
		heal = 25,
		loreChance = 0.1,
		holdDuration = 1,
		noise = 6,
	},
	vault = {
		name = "Cofre da Fundação",
		rolls = {
			{ kind = "common", min = 3, max = 5, chance = 1 },
			{ kind = "rare", min = 2, max = 3, chance = 1 },
			{ kind = "iron", min = 2, max = 3, chance = 1 },
			{ kind = "amber", min = 1, max = 2, chance = 0.8 },
		},
		healChance = 1,
		heal = 40,
		loreChance = 1,
		holdDuration = 3.5,
		noise = 30,
	},
}

return table.freeze({
	Tables = Tables,
	MEDKIT_HEAL = 35,
	PROMPT_RANGE = 9,
	-- Chances de aparecer por sala (sorteadas na geração, determinísticas pela seed).
	CHEST_CHANCE_CHAMBER = 0.35,
	CHEST_CHANCE_CORRIDOR = 0.08,
	VAULT_CHANCE_DEEP = 0.5, -- Veio Profundo com profundidade >= VAULT_MIN_DEPTH
	VAULT_MIN_DEPTH = 3,
	MEDKIT_CHANCE_CHAMBER = 0.2,
	MEDKIT_CHANCE_CORRIDOR = 0.1,
	LORE_CHANCE_CHAMBER = 0.08,
	LORE_CHANCE_MINE = 0.5,
	LORE_CHANCE_CAMP = 0.6,
})
