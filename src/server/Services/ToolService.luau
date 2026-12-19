--!strict
-- Entrega as ferramentas a cada personagem. Os modelos são greybox gerados por
-- código até a etapa de arte.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)

local ToolService = { Name = "ToolService" }

local P = World.Palette

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = a
end

local function makePickaxe(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Pickaxe"
	tool.ToolTip = "Picareta"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.GripPos = Vector3.new(0, -1.2, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.35, 4, 0.35)
	handle.Color = Color3.fromRGB(92, 64, 44)
	handle.Material = Enum.Material.Wood
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(0.45, 0.45, 2.6)
	head.Color = P.Metal
	head.Material = Enum.Material.Metal
	head.CanCollide = false
	head.Massless = true
	head.CFrame = handle.CFrame * CFrame.new(0, 1.8, 0)
	head.Parent = tool
	weld(handle, head)

	local tip = Instance.new("Part")
	tip.Name = "Tip"
	tip.Size = Vector3.new(0.3, 0.3, 0.5)
	tip.Color = P.CrystalCommon
	tip.Material = Enum.Material.Neon
	tip.CanCollide = false
	tip.Massless = true
	tip.CFrame = head.CFrame * CFrame.new(0, 0, -1.4)
	tip.Parent = tool
	weld(head, tip)

	return tool
end

local function makeNailGun(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "NailGun"
	tool.ToolTip = "Disparador de Pregos"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.GripPos = Vector3.new(0, -0.3, 0.6)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.5, 1.2, 0.6)
	handle.Color = P.RockDark
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.7, 0.8, 2.4)
	body.Color = P.Metal
	body.Material = Enum.Material.Metal
	body.CanCollide = false
	body.Massless = true
	body.CFrame = handle.CFrame * CFrame.new(0, 0.7, -0.7)
	body.Parent = tool
	weld(handle, body)

	local stripe = Instance.new("Part")
	stripe.Name = "Stripe"
	stripe.Size = Vector3.new(0.72, 0.15, 1.6)
	stripe.Color = P.Foundation
	stripe.Material = Enum.Material.Neon
	stripe.CanCollide = false
	stripe.Massless = true
	stripe.CFrame = body.CFrame * CFrame.new(0, 0.42, 0)
	stripe.Parent = tool
	weld(body, stripe)

	local muzzle = Instance.new("Attachment")
	muzzle.Name = "Muzzle"
	muzzle.Position = Vector3.new(0, 0, -1.25)
	muzzle.Parent = body

	return tool
end

local function equip(player: Player)
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack then
		return
	end
	if not backpack:FindFirstChild("Pickaxe") then
		makePickaxe().Parent = backpack
	end
	if not backpack:FindFirstChild("NailGun") then
		makeNailGun().Parent = backpack
	end
end

function ToolService:Start()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			equip(player)
		end)
		if player.Character then
			task.spawn(equip, player)
		end
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
end

return ToolService
