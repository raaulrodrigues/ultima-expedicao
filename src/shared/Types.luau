--!strict
-- Tipos compartilhados entre cliente e servidor.

export type Crystals = {
	common: number,
	rare: number,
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
	stats: Stats,
}

-- Visão que o cliente recebe do próprio perfil (somente leitura).
export type ProfileSnapshot = {
	crystals: Crystals,
	upgrades: Upgrades,
	stats: Stats,
	relicsDiscovered: { [string]: boolean },
}

-- Carga que o jogador leva durante a expedição (não é salva até a extração).
export type Inventory = {
	common: number,
	rare: number,
	capacity: number,
}

export type Service = {
	Name: string,
	Init: ((self: any) -> ())?,
	Start: ((self: any) -> ())?,
}

return nil
