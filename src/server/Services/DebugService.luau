--!strict
-- Ferramentas de teste. Só funcionam no Roblox Studio: o remote é marcado como
-- studioOnly e o Net recusa qualquer chamada em servidores publicados.
local RunService = game:GetService("RunService")

local DebugService = { Name = "DebugService" }

local DataService: any = nil

function DebugService:Init(services)
	DataService = services.DataService
	if not RunService:IsStudio() then
		return
	end
	local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
	Net.Server.On("DebugAddCrystals", function(player: Player, kind: "common" | "rare", amount: number)
		if DataService:AddCrystals(player, kind, amount) then
			print(`[Debug] +{amount} cristal {kind} para {player.Name}`)
		end
	end)
end

return DebugService
