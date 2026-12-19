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
	RASTEJANTES_BASE = 4, -- mapa maior (Etapa de conteúdo): mais criaturas
	RASTEJANTES_PER_PLAYER = 1,
	OBSERVADORES = 2,
	MAX_ALIVE = 12,

	Noise = table.freeze({
		mineHit = 4,
		gunShot = 4,
		decayPerSecond = 4,
		timePerSecond = 0.15, -- o Abismo fica inquieto com o tempo
		hearingPerLoudness = 12, -- raio de audição = barulho × isto
		groupDamping = 0.25, -- cada jogador extra no Abismo reduz o barulho individual em 25% (até 4)
		agitatedThreshold = 60, -- surge um Rastejante extra perto da fonte
		collapseThreshold = 100, -- desabamento na sala da fonte
		collapseWarning = 2.5, -- segundos de aviso antes das pedras caírem
		collapseDamage = 35,
	}),
}

return table.freeze(Creatures)
