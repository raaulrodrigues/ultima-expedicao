--!strict
-- Guarda a cópia somente leitura do perfil que o servidor envia.
-- Outros Controllers leem daqui; nada no cliente altera dados de verdade.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)

local DataController = {
	Name = "DataController",
	Changed = Signal.new() :: Signal.Signal<Types.ProfileSnapshot>,
	Snapshot = nil :: Types.ProfileSnapshot?,
}

local function apply(snapshot: Types.ProfileSnapshot?)
	if type(snapshot) ~= "table" then
		return
	end
	DataController.Snapshot = snapshot
	DataController.Changed:Fire(snapshot)
end

function DataController:Start()
	Net.Client.On("ProfileSnapshot", apply)
	-- Caso o primeiro snapshot tenha chegado antes de conectarmos.
	if self.Snapshot == nil then
		apply(Net.Client.Invoke("RequestProfile"))
	end
end

return DataController
