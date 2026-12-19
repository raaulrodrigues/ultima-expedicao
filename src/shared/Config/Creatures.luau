--!strict
-- Balanceamento das criaturas e do "Abismo reage" (ruído).
local Creatures = {
	Rastejante = table.freeze({
		health = 60,
		wanderSpeed = 7,
		stalkSpeed = 18, -- mais rápido que andar (16), mais lento que correr (25)
		fleeSpeed = 22,
		damage = 12,
		attackInterval = 1.2,
		attackRange = 4.5,
		senseRadius = 70, -- percebe jogadores nesse raio
		groupRadius = 16, -- 2+ jogadores juntos dentro disso afugentam o Rastejante
		fleeDuration = 3,
		lightConeDegrees = 30, -- lanterna apontada nesse cone o afugenta
		lightRange = 40,
	}),
	Observador = table.freeze({
		health = 150,
		speed = 24,
		damage = 25,
		attackInterval = 2,
		attackRange = 5,
		activationRadius = 90, -- só caça jogadores dentro desse raio
		viewDegrees = 42, -- metade do ângulo de visão considerado "olhando"
		viewRange = 90,
	}),

	-- Quantidades por expedição
	RASTEJANTES_BASE = 2,
	RASTEJANTES_PER_PLAYER = 1,
	OBSERVADORES = 1,
	MAX_ALIVE = 8,

	Noise = table.freeze({
		mineHit = 5,
		gunShot = 7,
		decayPerSecond = 2.5,
		timePerSecond = 0.15, -- o Abismo fica inquieto com o tempo
		hearingPerLoudness = 9, -- raio de audição = barulho × isto
		agitatedThreshold = 60, -- surge um Rastejante extra perto da fonte
		collapseThreshold = 100, -- desabamento na sala da fonte
		collapseWarning = 2.5, -- segundos de aviso antes das pedras caírem
		collapseDamage = 35,
	}),
}

return table.freeze(Creatures)
