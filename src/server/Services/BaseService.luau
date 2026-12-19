--!strict
-- Garante que a base de operações exista e controla o nascimento na base.
local ServerStorage = game:GetService("ServerStorage")

local BaseBuilder = require(ServerStorage:WaitForChild("World"):WaitForChild("BaseBuilder"))

local BaseService = {
	Name = "BaseService",
	Refs = nil :: BaseBuilder.BaseRefs?,
}

function BaseService:Init()
	local existing = workspace:FindFirstChild("Base")
	if existing then
		existing:Destroy() -- versão greybox gerada por código; um modelo de arte final virá depois
	end
	self.Refs = BaseBuilder.Build()

	-- Desliga spawns que não são da base (ex.: o SpawnLocation padrão do template).
	-- Só em tempo de execução: o place salvo não muda.
	for _, d in workspace:GetDescendants() do
		if d:IsA("SpawnLocation") and not d:IsDescendantOf(self.Refs.Model) then
			d.Enabled = false
		end
	end
end

function BaseService:GetSpawnCFrame(): CFrame
	assert(self.Refs, "Base ainda não construída")
	return self.Refs.SpawnCFrame
end

return BaseService
