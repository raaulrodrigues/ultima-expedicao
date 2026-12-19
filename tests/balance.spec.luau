-- Checagens de balanceamento (Etapa 8). Rodar fora do Studio:
--   luau tests/balance.spec.luau
-- Usa os valores reais de Config e médias tiradas da geração (RoomBuilder/Layout).
local Layout = require("../src/server/World/Layout")
local Mining = require("../src/shared/Config/Mining")
local Upgrades = require("../src/shared/Config/Upgrades")
local Combat = require("../src/shared/Config/Combat")
local Creatures = require("../src/shared/Config/Creatures")

local failures = 0
local function check(ok: boolean, message: string)
	if not ok then
		failures += 1
		print("FALHA: " .. message)
	end
end

-- 1) Cristais disponíveis por mapa (médias das faixas do RoomBuilder).
local config = { ROOM_MIN = 12, ROOM_MAX = 20, MAX_RADIUS = 6, LOOP_CHANCE = 0.12, CORRIDOR_CHANCE = 0.55, DEEP_VEIN_FRACTION = 0.6, DEEP_VEIN_CHANCE = 0.6 }
local COMMON_CLUSTERS = { Start = 1, Chamber = 4, Corridor = 1, DeepVein = 1.5, Extraction = 2 }
local RARE_CLUSTERS = { DeepVein = 2.5 }
local commonDrop = (Mining.Crystals.common.dropMin + Mining.Crystals.common.dropMax) / 2
local rareDrop = (Mining.Crystals.rare.dropMin + Mining.Crystals.rare.dropMax) / 2
local totalCommon, totalRare, maps = 0, 0, 40
for seed = 1, maps do
	local layout = Layout.Generate(seed * 7919, config)
	for _, key in layout.order do
		local kind = layout.rooms[key].kind
		totalCommon += (COMMON_CLUSTERS[kind] or 0) * commonDrop
		totalRare += (RARE_CLUSTERS[kind] or 0) * rareDrop
	end
end
local mapCommon, mapRare = totalCommon / maps, totalRare / maps
print(string.format("Cristais por mapa (média): %.0f comuns, %.1f raros", mapCommon, mapRare))
check(mapCommon >= Mining.BACKPACK_BASE_SLOTS * 3, "o mapa deve ter bem mais cristais do que cabem na mochila")

-- 2) Progressão: quantas extrações até cada melhoria, supondo mochila cheia e
--    ~20% de raros quando o jogador desce às veias profundas.
local RARE_SHARE = 0.2
local function runsFor(totalC: number, totalR: number, capacity: number): number
	local perRunC, perRunR = capacity * (1 - RARE_SHARE), capacity * RARE_SHARE
	return math.max(totalC / perRunC, totalR / perRunR)
end
local sumC, sumR, runs, capacity = 0, 0, 0, Mining.BACKPACK_BASE_SLOTS
for _, id in Upgrades.ORDER do
	local costs = Upgrades.List[id].cost
	for level = 2, #costs do
		check(costs[level].common >= costs[level - 1].common and costs[level].rare >= costs[level - 1].rare, `custo de {id} deve crescer por nível`)
	end
end
local first = Upgrades.List.backpack.cost[1]
local firstRuns = runsFor(first.common, first.rare, capacity)
print(string.format("Primeira melhoria (mochila 1): %.1f extração(ões)", firstRuns))
check(firstRuns <= 2, "a primeira melhoria deve sair em até 2 extrações")
-- Compra intercalada: mochila primeiro (aumenta o ganho por extração).
for _, id in Upgrades.ORDER do
	for level, cost in Upgrades.List[id].cost do
		runs += runsFor(cost.common, cost.rare, capacity)
		sumC += cost.common
		sumR += cost.rare
		if id == "backpack" then
			capacity = Mining.BACKPACK_BASE_SLOTS + level * Mining.BACKPACK_SLOTS_PER_UPGRADE
		end
	end
end
print(string.format("Todas as melhorias: %d comuns + %d raros ≈ %.0f extrações", sumC, sumR, runs))
check(runs >= 12 and runs <= 40, "completar as melhorias deve levar entre 12 e 40 extrações no MVP")

-- 3) Combate: tiros para matar e tempo de sobrevivência.
local gun = Combat.NailGun
local function shotsToKill(health: number): number
	return math.ceil(health / gun.damage)
end
local rShots, oShots = shotsToKill(Creatures.Rastejante.health), shotsToKill(Creatures.Observador.health)
print(string.format("Tiros para matar: Rastejante %d (%.1f s), Observador %d", rShots, rShots * gun.fireInterval, oShots))
check(rShots <= gun.magazine / 2, "um pente deve matar pelo menos 2 Rastejantes")
check(oShots > gun.magazine * 0.5, "o Observador deve exigir mais da metade de um pente")
local secondsToDie = Combat.PLAYER_BASE_HEALTH / Creatures.Rastejante.damage * Creatures.Rastejante.attackInterval
print(string.format("Rastejante sozinho mata um explorador novo em %.0f s", secondsToDie))
check(secondsToDie >= 6, "o jogador deve ter tempo de reagir a um Rastejante")
check(Creatures.Rastejante.stalkSpeed < 25, "correr (25) precisa escapar do Rastejante")
check(Creatures.Observador.speed < 25 + 5, "Observador não pode ser muito mais rápido que correr")

-- 4) Ruído: tiros contínuos até a agitação.
local noise = Creatures.Noise
local shotsPerSecond = 1 / gun.fireInterval
local netPerSecond = shotsPerSecond * noise.gunShot - noise.decayPerSecond
print(string.format("Atirando sem parar: agitação em %.1f s, desabamento em %.1f s", noise.agitatedThreshold / netPerSecond, noise.collapseThreshold / netPerSecond))
check(noise.collapseThreshold / netPerSecond >= 8, "um desabamento não deve vir com menos de 8 s de tiros contínuos")
check(noise.agitatedThreshold / netPerSecond >= 4, "agitação não deve vir com menos de 4 s de tiros contínuos")

if failures == 0 then
	print("OK: checagens de balanceamento passaram")
else
	print(`{failures} falha(s)`)
end
