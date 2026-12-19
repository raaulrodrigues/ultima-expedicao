--!strict
-- Parâmetros da geração procedural (Floresta Mineral).
local Generation = {
	CELL_SIZE = 96, -- cada sala ocupa uma célula quadrada da grade
	ROOM_MIN = 24,
	ROOM_MAX = 34,
	MAX_RADIUS = 8, -- distância máxima da sala inicial em células (evita mapas lineares demais)
	LOOP_CHANCE = 0.28, -- chance de ligar duas salas vizinhas já existentes (cria ciclos)
	CORRIDOR_CHANCE = 0.55, -- salas com 2 portas opostas viram corredor com essa chance
	DEEP_VEIN_FRACTION = 0.6, -- salas a partir de 60% da profundidade máxima podem ser Veio Profundo
	DEEP_VEIN_CHANCE = 0.6,
	DOOR_WIDTH = 14,
	DOOR_HEIGHT = 15,
}

return table.freeze(Generation)
