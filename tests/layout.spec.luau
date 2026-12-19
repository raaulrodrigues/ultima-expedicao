-- Testes da geração de layout. Rodar fora do Studio com o Luau CLI:
--   luau tests/layout.spec.luau
local Layout = require("../src/server/World/Layout")

local config = {
	ROOM_MIN = 12,
	ROOM_MAX = 20,
	MAX_RADIUS = 6,
	LOOP_CHANCE = 0.12,
	CORRIDOR_CHANCE = 0.55,
	DEEP_VEIN_FRACTION = 0.6,
	DEEP_VEIN_CHANCE = 0.6,
}

local failures = 0
local kinds = {}
local fingerprints = {}
local SEEDS = 50

for i = 1, SEEDS do
	local seed = i * 7919 + 13
	local layout = Layout.Generate(seed, config)
	local ok, reason = Layout.Validate(layout, config)
	if not ok then
		failures += 1
		print(`FALHA seed {seed}: {reason}`)
	end
	local again = Layout.Generate(seed, config)
	if Layout.Fingerprint(layout) ~= Layout.Fingerprint(again) then
		failures += 1
		print(`FALHA seed {seed}: mesma seed gerou mapas diferentes`)
	end
	fingerprints[Layout.Fingerprint(layout)] = true
	for _, roomKey in layout.order do
		local kind = layout.rooms[roomKey].kind
		kinds[kind] = (kinds[kind] or 0) + 1
	end
end

local distinct = 0
for _ in fingerprints do
	distinct += 1
end
if distinct < SEEDS then
	failures += 1
	print(`FALHA: só {distinct} mapas distintos em {SEEDS} seeds`)
end

print(`{SEEDS} seeds, {distinct} mapas distintos. Tipos: Start={kinds.Start} Chamber={kinds.Chamber or 0} Corridor={kinds.Corridor or 0} DeepVein={kinds.DeepVein or 0} Extraction={kinds.Extraction}`)
if failures > 0 then
	print(`{failures} falha(s)`)
	error("testes falharam")
end
print("OK: todos os testes de layout passaram")
