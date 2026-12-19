--!strict
-- Tipos compartilhados entre cliente e servidor.

-- Quantidade de cada recurso (ver Config/Resources).
export type Crystals = {
	common: number,
	rare: number,
	iron: number,
	amber: number,
}

export type Upgrades = {
	backpack: number,
	pickaxe: number,
	health: number,
}

export type Stats = {
	expeditions: number,
	extractions: number,
	deaths: number,
	deepestRoom: number,
}

export type ProfileData = {
	version: number,
	crystals: Crystals,
	upgrades: Upgrades,
	relicsDiscovered: { [string]: boolean },
	loreFound: { [string]: boolean },
	stats: Stats,
}

-- Visão que o cliente recebe do próprio perfil (somente leitura).
export type ProfileSnapshot = {
	crystals: Crystals,
	upgrades: Upgrades,
	stats: Stats,
	relicsDiscovered: { [string]: boolean },
	loreFound: { [string]: boolean },
}

-- Carga que o jogador leva durante a expedição (não é salva até a extração).
export type Inventory = {
	common: number,
	rare: number,
	iron: number,
	amber: number,
	capacity: number,
}

export type Service = {
	Name: string,
	Init: ((self: any) -> ())?,
	Start: ((self: any) -> ())?,
}

return nil
