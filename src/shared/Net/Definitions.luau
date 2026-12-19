--!strict
-- Lista única de todos os remotes do jogo. O servidor cria as instâncias a partir
-- desta lista; nenhum RemoteEvent deve ser criado à mão no Explorer.
--
-- Campos:
--   kind       "Event" (RemoteEvent) ou "Function" (RemoteFunction)
--   direction  "ToServer" (cliente pede) ou "ToClient" (servidor avisa)
--   rate       chamadas por segundo permitidas por jogador (só ToServer)
--   burst      rajada máxima (opcional; padrão = rate)
--   args       validadores dos argumentos (só ToServer); checagem rígida de quantidade
--   studioOnly se true, o servidor recusa fora do Roblox Studio
local Guard = require(script.Parent.Parent.Util.Guard)

export type Definition = {
	kind: "Event" | "Function",
	direction: "ToServer" | "ToClient",
	rate: number?,
	burst: number?,
	args: { Guard.Validator }?,
	studioOnly: boolean?,
}

local Definitions: { [string]: Definition } = {
	-- Dados ------------------------------------------------------------------
	ProfileSnapshot = { kind = "Event", direction = "ToClient" },
	RequestProfile = { kind = "Function", direction = "ToServer", rate = 1, burst = 3, args = {} },

	-- Movimentação e lanterna ----------------------------------------------
	ToggleFlashlight = { kind = "Event", direction = "ToServer", rate = 4, burst = 6, args = { Guard.Boolean() } },

	-- Expedição --------------------------------------------------------------
	ExpeditionState = { kind = "Event", direction = "ToClient" },
	RequestExpeditionState = { kind = "Function", direction = "ToServer", rate = 1, burst = 3, args = {} },
	ElevatorRide = { kind = "Event", direction = "ToClient" },

	-- Mineração e mochila ---------------------------------------------------
	MineCrystal = { kind = "Event", direction = "ToServer", rate = 4, burst = 6, args = { Guard.InstanceIn(workspace, "Model") } },
	CrystalFx = { kind = "Event", direction = "ToClient" },
	InventorySnapshot = { kind = "Event", direction = "ToClient" },
	RequestInventory = { kind = "Function", direction = "ToServer", rate = 1, burst = 3, args = {} },

	-- Combate -----------------------------------------------------------------
	FireNailGun = { kind = "Event", direction = "ToServer", rate = 6, burst = 8, args = { Guard.Vector3(1.05) } },
	ReloadNailGun = { kind = "Event", direction = "ToServer", rate = 2, burst = 3, args = {} },
	MeleeHit = { kind = "Event", direction = "ToServer", rate = 4, burst = 6, args = { Guard.InstanceIn(workspace, "Model") } },
	AmmoState = { kind = "Event", direction = "ToClient" },
	ShotFx = { kind = "Event", direction = "ToClient" },
	DamageFx = { kind = "Event", direction = "ToClient" },

	-- Criaturas e ruído -----------------------------------------------------
	ReportLook = { kind = "Event", direction = "ToServer", rate = 8, burst = 10, args = { Guard.Vector3(1.05) } },
	NoiseLevel = { kind = "Event", direction = "ToClient" },
	AbyssEvent = { kind = "Event", direction = "ToClient" },

	-- Extração ------------------------------------------------------------------
	ExtractionState = { kind = "Event", direction = "ToClient" },

	-- Base: melhorias e armazém ------------------------------------------------
	OpenStation = { kind = "Event", direction = "ToClient" },
	PurchaseUpgrade = { kind = "Event", direction = "ToServer", rate = 2, burst = 4, args = { Guard.OneOf({ "backpack", "pickaxe", "health" }) } },

	-- Relíquias -----------------------------------------------------------------
	RelicOffer = { kind = "Event", direction = "ToClient" },
	ChooseRelic = { kind = "Event", direction = "ToServer", rate = 2, burst = 3, args = { Guard.Integer(1, 3) } },
	RelicState = { kind = "Event", direction = "ToClient" },

	-- Coisas para achar ------------------------------------------------------
	LoreEntry = { kind = "Event", direction = "ToClient" },

	-- Avisos na tela ---------------------------------------------------------
	Notify = { kind = "Event", direction = "ToClient" },

	-- Depuração (só no Studio) ----------------------------------------------
	DebugAddCrystals = {
		kind = "Event",
		direction = "ToServer",
		rate = 5,
		args = { Guard.OneOf({ "common", "rare", "iron", "amber" }), Guard.Integer(1, 100) },
		studioOnly = true,
	},
	DebugDamageSelf = { kind = "Event", direction = "ToServer", rate = 3, args = { Guard.Integer(1, 1000) }, studioOnly = true },
}

return table.freeze(Definitions)
