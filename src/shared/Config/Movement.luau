--!strict
-- Balanceamento de movimentação e lanterna.
local Movement = {
	WALK_SPEED = 16,
	SPRINT_SPEED = 25,
	STAMINA_MAX = 100,
	STAMINA_DRAIN_PER_SECOND = 22, -- correndo
	STAMINA_REGEN_PER_SECOND = 16, -- parado ou andando
	STAMINA_REGEN_DELAY = 1.0, -- segundos sem correr antes de regenerar
	STAMINA_MIN_TO_START = 15, -- precisa disso para voltar a correr depois de zerar
	SPRINT_FOV = 78,
	NORMAL_FOV = 70,

	FLASHLIGHT_RANGE = 48,
	FLASHLIGHT_ANGLE = 55,
	FLASHLIGHT_BRIGHTNESS = 2.4,
	FLASHLIGHT_COLOR = Color3.fromRGB(255, 233, 176),
}

return table.freeze(Movement)
