--!strict
-- Modelos de arte importados no Studio (Import 3D) ficam no place, fora do Git:
--   ServerStorage.Assets.Crystals.Common  (variações: Models)
--   ServerStorage.Assets.Crystals.Rare    (variações: Models)
--   ServerStorage.Assets.Creatures.Rastejante / Observador  (Model com malha e ossos;
--       pasta "Animations" opcional com Animation Walk/Attack/Flee/Idle publicadas)
-- Quando um modelo não existe, o código continua usando a versão greybox.
local ServerStorage = game:GetService("ServerStorage")

local Assets = {}

local function folder(...: string): Instance?
	local node: Instance? = ServerStorage:FindFirstChild("Assets")
	for _, name in { ... } do
		if not node then
			return nil
		end
		node = node:FindFirstChild(name)
	end
	return node
end

-- Variações disponíveis de um tipo de cristal ("Common" ou "Rare").
function Assets.CrystalVariants(kind: string): { Model }
	local node = folder("Crystals", kind)
	local result = {}
	if node then
		for _, child in node:GetChildren() do
			if child:IsA("Model") then
				table.insert(result, child)
			end
		end
	end
	return result
end

function Assets.Creature(kind: string): Model?
	local node = folder("Creatures", kind)
	return if node and node:IsA("Model") then node else nil
end

-- Prepara um clone de arte: tudo ancorado; colisão e consulta conforme pedido.
function Assets.Prepare(model: Model, collide: boolean): Model
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = collide
			d.CanQuery = collide
			d.CanTouch = false
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy() -- arte nunca traz código
		end
	end
	return model
end

-- Coloca o modelo com a base do volume na altura de `base` e o centro em X/Z.
function Assets.PlaceOnFloor(model: Model, base: CFrame)
	model:PivotTo(base)
	local cf, size = model:GetBoundingBox()
	local bottom = cf.Position.Y - size.Y / 2
	local horizontal = Vector3.new(base.Position.X - cf.Position.X, 0, base.Position.Z - cf.Position.Z)
	model:PivotTo(model:GetPivot() + horizontal + Vector3.new(0, base.Position.Y - bottom, 0))
end

-- Maior BasePart do modelo (para luz e partículas).
function Assets.LargestPart(model: Model): BasePart?
	local best: BasePart? = nil
	local bestVolume = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > bestVolume then
				best, bestVolume = d, v
			end
		end
	end
	return best
end

return Assets
