--!strict
-- Configuração do salvamento.
local Types = require(script.Parent.Parent.Types)

local Data = {}

-- Troque o sufixo apenas se quiser começar do zero (ex.: testes de migração).
Data.STORE_NAME = "PlayerProfiles_v1"

-- Versão atual do formato do perfil. Ao mudar o formato, aumente e escreva a
-- migração em DataService.Migrations.
Data.SCHEMA_VERSION = 3

Data.TEMPLATE = {
	version = 3,
	crystals = { common = 0, rare = 0, iron = 0, amber = 0 },
	upgrades = { backpack = 0, pickaxe = 0, health = 0 },
	relicsDiscovered = {},
	loreFound = {},
	stats = { expeditions = 0, extractions = 0, deaths = 0, deepestRoom = 0 },
} :: Types.ProfileData

-- Limite de segurança para valores salvos (evita números absurdos por bug).
Data.MAX_CRYSTALS = 1_000_000

return table.freeze(Data)
