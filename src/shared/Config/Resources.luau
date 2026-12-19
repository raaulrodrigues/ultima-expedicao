--!strict
-- Recursos que o explorador minera, carrega na mochila e guarda no armazém.
-- A ordem de KINDS é a ordem de exibição na interface.
export type Kind = "common" | "rare" | "iron" | "amber"

export type Resource = {
	id: Kind,
	name: string, -- singular
	plural: string,
	short: string, -- rótulo curto (armazém, custos)
	color: Color3,
}

local P = {
	common = Color3.fromHex("3FE0D0"),
	rare = Color3.fromHex("A45CFF"),
	iron = Color3.fromHex("C9784A"),
	amber = Color3.fromHex("FFB21F"),
}

local list: { Resource } = {
	{ id = "common", name = "Cristal comum", plural = "Cristais comuns", short = "comuns", color = P.common },
	{ id = "rare", name = "Cristal raro", plural = "Cristais raros", short = "raros", color = P.rare },
	{ id = "iron", name = "Ferro Abissal", plural = "Ferros Abissais", short = "ferro", color = P.iron },
	{ id = "amber", name = "Âmbar fóssil", plural = "Âmbares fósseis", short = "âmbar", color = P.amber },
}

local byId: { [string]: Resource } = {}
local kinds: { Kind } = {}
for _, r in list do
	byId[r.id] = r
	table.insert(kinds, r.id)
end

return {
	List = list,
	ById = byId,
	KINDS = kinds,
}
