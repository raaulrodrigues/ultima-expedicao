--!strict
-- Posições do mundo e paleta da identidade visual.
local World = {
	BASE_ORIGIN = Vector3.new(0, 0, 0),
	ABYSS_ORIGIN = Vector3.new(0, -2000, 0),
	-- Abaixo desta altura o cliente considera que está no Abismo (iluminação, som).
	ABYSS_THRESHOLD_Y = -1000,

	ELEVATOR_RADIUS = 14, -- jogadores nesse raio do elevador descem juntos

	Palette = table.freeze({
		RockDark = Color3.fromHex("141A24"),
		RockLit = Color3.fromHex("3A4656"),
		CrystalCommon = Color3.fromHex("3FE0D0"),
		CrystalRare = Color3.fromHex("A45CFF"),
		Fungus = Color3.fromHex("7BE36A"),
		Danger = Color3.fromHex("FF6A3D"),
		Foundation = Color3.fromHex("FFB347"),
		Metal = Color3.fromHex("4A5260"),
		Concrete = Color3.fromHex("8C8F94"),
	}),
}

return table.freeze(World)
