--!strict
-- Balanceamento de mineração e mochila.
local Mining = {
	Crystals = table.freeze({
		common = table.freeze({ hits = 3, dropMin = 1, dropMax = 2, displayName = "Cristal comum", pluralName = "Cristais comuns" }),
		rare = table.freeze({ hits = 5, dropMin = 1, dropMax = 1, displayName = "Cristal raro", pluralName = "Cristais raros" }),
	}),

	Pickaxe = table.freeze({
		cooldown = 0.55, -- segundos entre golpes (o servidor confere com tolerância)
		range = 12, -- alcance do golpe a partir da borda do cristal
		serverTolerance = 0.1, -- folga para atraso de rede
	}),

	BACKPACK_BASE_SLOTS = 10, -- cada cristal ocupa 1 espaço
	BACKPACK_SLOTS_PER_UPGRADE = 2,
}

return table.freeze(Mining)
