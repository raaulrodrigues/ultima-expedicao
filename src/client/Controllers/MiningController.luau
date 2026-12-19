--!strict
-- Mira e golpe da picareta. Destaca o cristal sob o cursor (ou o mais próximo à
-- frente, no celular) e pede ao servidor para golpeá-lo.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Mining = require(ReplicatedStorage.Shared.Config.Mining)
local Resources = require(ReplicatedStorage.Shared.Config.Resources)
local Net = require(ReplicatedStorage.Shared.Net)
local World = require(ReplicatedStorage.Shared.Config.World)

local MiningController = { Name = "MiningController" }

local player = Players.LocalPlayer
local highlight: Highlight
local target: Model? = nil
local lastSwing = 0
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local dataController: any = nil

-- Intervalo entre golpes, menor com a melhoria da picareta (o servidor confere).
local function pickaxeCooldown(): number
	local snapshot = dataController and dataController.Snapshot
	local level = if snapshot then snapshot.upgrades.pickaxe else 0
	return Mining.Pickaxe.cooldown - level * Upgrades.PICKAXE_COOLDOWN_PER_LEVEL
end

local RANGE = Mining.Pickaxe.range - 0.5 -- um pouco menor que o servidor, para não pedir golpes recusados

local function crystalFrom(instance: Instance?): Model?
	local current = instance
	while current and current ~= workspace do
		if current:IsA("Model") and current:HasTag("Crystal") then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function edgeDistance(crystal: Model, position: Vector3): number
	local cframe, size = crystal:GetBoundingBox()
	local p = cframe:PointToObjectSpace(position)
	local half = size / 2
	local clamped = Vector3.new(math.clamp(p.X, -half.X, half.X), math.clamp(p.Y, -half.Y, half.Y), math.clamp(p.Z, -half.Z, half.Z))
	return (p - clamped).Magnitude
end

local function pickTarget(): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	if not character or not root or not camera then
		return nil
	end

	-- 1) O que está sob o cursor.
	local mouse = UserInputService:GetMouseLocation()
	local ray = camera:ViewportPointToRay(mouse.X, mouse.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * 80, params)
	local crystal = crystalFrom(result and result.Instance)
	if crystal and edgeDistance(crystal, root.Position) <= RANGE then
		return crystal
	end

	-- 2) O cristal mais próximo à frente do personagem.
	local best: Model? = nil
	local bestScore = math.huge
	for _, tagged in CollectionService:GetTagged("Crystal") do
		if tagged:IsA("Model") and tagged.Parent then
			local distance = edgeDistance(tagged, root.Position)
			if distance <= RANGE then
				local toCrystal = (tagged:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
				local facing = if toCrystal.Magnitude > 0 then root.CFrame.LookVector:Dot(toCrystal.Unit) else 1
				if facing > 0.2 then
					local score = distance - facing * 4
					if score < bestScore then
						bestScore = score
						best = tagged
					end
				end
			end
		end
	end
	return best
end

local function equippedPickaxe(): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return if tool and tool.Name == "Pickaxe" then tool else nil
end

local function swing(tool: Tool)
	local now = os.clock()
	if now - lastSwing < pickaxeCooldown() then
		return
	end
	lastSwing = now
	-- Animação de golpe do script Animate padrão.
	local anim = Instance.new("StringValue")
	anim.Name = "toolanim"
	anim.Value = "Slash"
	anim.Parent = tool
	task.delay(0.3, function()
		anim:Destroy()
	end)
	local crystal = pickTarget()
	if crystal then
		Net.Client.Fire("MineCrystal", crystal)
		return
	end
	-- Sem cristal na mira: golpe corpo a corpo na criatura mais próxima à frente.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local best: Model? = nil
	local bestDistance = Combat.Melee.range - 0.5
	for _, creature in CollectionService:GetTagged("Creature") do
		if creature:IsA("Model") and creature.Parent then
			local distance = edgeDistance(creature, root.Position)
			local toCreature = (creature:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
			local facing = if toCreature.Magnitude > 0 then root.CFrame.LookVector:Dot(toCreature.Unit) else 1
			if distance < bestDistance and facing > 0.3 then
				best = creature
				bestDistance = distance
			end
		end
	end
	if best then
		Net.Client.Fire("MeleeHit", best)
	end
end

local function hookTool(tool: Instance)
	if tool:IsA("Tool") and tool.Name == "Pickaxe" and not tool:GetAttribute("Hooked") then
		tool:SetAttribute("Hooked", true)
		tool.Activated:Connect(function()
			swing(tool)
		end)
	end
end

function MiningController:Init(controllers: any)
	dataController = controllers.DataController
end

function MiningController:Start()
	highlight = Instance.new("Highlight")
	highlight.Name = "MiningTarget"
	highlight.FillTransparency = 1
	highlight.OutlineColor = World.Palette.CrystalCommon
	highlight.OutlineTransparency = 0.1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = player:WaitForChild("PlayerGui")

	local function watchContainer(container: Instance)
		container.ChildAdded:Connect(hookTool)
		for _, child in container:GetChildren() do
			hookTool(child)
		end
	end
	watchContainer(player:WaitForChild("Backpack"))
	player.CharacterAdded:Connect(function(character)
		watchContainer(character)
		watchContainer(player:WaitForChild("Backpack"))
	end)
	if player.Character then
		watchContainer(player.Character)
	end

	local accumulator = 0
	RunService.RenderStepped:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		target = if equippedPickaxe() then pickTarget() else nil
		highlight.Adornee = target
		highlight.Enabled = target ~= nil
		if target then
			local resource = Resources.ById[target:GetAttribute("CrystalKind") :: any]
			highlight.OutlineColor = if resource then resource.color else World.Palette.CrystalCommon
		end
	end)
end

return MiningController
