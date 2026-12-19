--!strict
-- Relíquias: o jogador escolhe 1 entre 3 no altar da expedição. Valem até o fim
-- da expedição (extração ou morte). Modificadores:
--   maxHealth (+), backpack (+), pickaxePower (+ golpes por batida),
--   noiseMult (×), nailDamageMult (×), staminaMult (×)
export type Relic = {
	id: string,
	name: string,
	description: string,
	color: Color3,
	modifiers: { [string]: number },
}

local list: { Relic } = {
	{
		id = "QuartzHeart",
		name = "Coração de Quartzo",
		description = "+30 de vida máxima",
		color = Color3.fromHex("FF6A8A"),
		modifiers = { maxHealth = 30 },
	},
	{
		id = "AbyssPouch",
		name = "Bolsa do Abismo",
		description = "+4 espaços na mochila",
		color = Color3.fromHex("FFB347"),
		modifiers = { backpack = 4 },
	},
	{
		id = "ResonantHammer",
		name = "Martelo Ressonante",
		description = "Cada golpe da picareta vale por dois nos cristais",
		color = Color3.fromHex("3FE0D0"),
		modifiers = { pickaxePower = 1 },
	},
	{
		id = "MossSteps",
		name = "Passos de Musgo",
		description = "Você faz metade do barulho",
		color = Color3.fromHex("7BE36A"),
		modifiers = { noiseMult = 0.5 },
	},
	{
		id = "MoltenNails",
		name = "Pregos Incandescentes",
		description = "+50% de dano da arma de pregos",
		color = Color3.fromHex("FF6A3D"),
		modifiers = { nailDamageMult = 1.5 },
	},
	{
		id = "BasaltLungs",
		name = "Pulmões de Basalto",
		description = "+60% de stamina para correr",
		color = Color3.fromHex("A45CFF"),
		modifiers = { staminaMult = 1.6 },
	},
}

local byId: { [string]: Relic } = {}
for _, relic in list do
	byId[relic.id] = relic
end

return {
	List = list,
	ById = byId,
	OFFER_SIZE = 3,
	ALTAR_RANGE = 14,
}
