--!strict
-- Balanceamento de combate e vida.
local Combat = {
	PLAYER_BASE_HEALTH = 100,
	HEALTH_PER_UPGRADE = 20,
	RESPAWN_TIME = 5,

	NailGun = table.freeze({
		damage = 18,
		fireInterval = 0.28, -- segundos entre tiros
		range = 140,
		magazine = 12,
		reloadTime = 1.6,
		serverTolerance = 0.08,
	}),

	Melee = table.freeze({
		damage = 15, -- golpe da picareta em criaturas
		range = 8, -- do centro do jogador até a borda da criatura
	}),

	Dummy = table.freeze({
		health = 120,
		respawn = 3,
	}),
}

return table.freeze(Combat)
