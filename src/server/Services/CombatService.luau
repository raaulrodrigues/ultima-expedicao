--!strict
-- Combate autoritativo. O cliente manda só a direção do tiro ou o alvo do golpe;
-- o servidor confere arma, ritmo, munição e alcance, faz o raycast e aplica o dano.
-- Alvos válidos: Models com tag "Creature", Humanoid e HumanoidRootPart.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local World = require(ReplicatedStorage.Shared.Config.World)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)

local services: any

local CombatService = {
	Name = "CombatService",
	-- (jogador, origem) a cada tiro aceito; o ruído da Etapa 5 escuta isto.
	Shot = Signal.new() :: Signal.Signal<Player, Vector3>,
	CreatureDamaged = Signal.new() :: Signal.Signal<Model, number, Player>,
}

type GunState = { ammo: number, lastShot: number, reloadingUntil: number }
local guns: { [Player]: GunState } = {}
local lastMelee: { [Player]: number } = {}
local GUN = Combat.NailGun

local function gunState(player: Player): GunState
	local state = guns[player]
	if not state then
		state = { ammo = GUN.magazine, lastShot = 0, reloadingUntil = 0 }
		guns[player] = state
	end
	if state.reloadingUntil > 0 and os.clock() >= state.reloadingUntil then
		state.ammo = GUN.magazine
		state.reloadingUntil = 0
	end
	return state
end

local function sendAmmo(player: Player)
	local state = gunState(player)
	Net.Server.Fire("AmmoState", player, { ammo = state.ammo, magazine = GUN.magazine, reloading = state.reloadingUntil > 0 })
end

local function aliveCharacter(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if character and humanoid and humanoid.Health > 0 and head then
		return character, humanoid, head
	end
	return nil, nil, nil
end

local function creatureFrom(instance: Instance?): Model?
	local current = instance
	while current and current ~= workspace do
		if current:IsA("Model") and CollectionService:HasTag(current, "Creature") then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function damageCreature(creature: Model, amount: number, player: Player)
	local humanoid = creature:FindFirstChildOfClass("Humanoid")
	-- O Observador fica invulnerável enquanto alguém olha para ele.
	if creature:GetAttribute("Invulnerable") == true then
		return
	end
	if humanoid and humanoid.Health > 0 then
		humanoid:TakeDamage(amount)
		CombatService.CreatureDamaged:Fire(creature, amount, player)
	end
end

local function onFire(player: Player, direction: Vector3)
	local character, _, head = aliveCharacter(player)
	if not character or not head then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool.Name ~= "NailGun" then
		return
	end
	if direction.Magnitude < 0.9 then
		return
	end
	local state = gunState(player)
	local now = os.clock()
	if state.reloadingUntil > 0 then
		return
	end
	if now - state.lastShot < GUN.fireInterval - GUN.serverTolerance then
		return
	end
	if state.ammo <= 0 then
		sendAmmo(player)
		return
	end
	state.lastShot = now
	state.ammo -= 1

	local origin = head.Position
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character) -- sem fogo amigo
		end
	end
	params.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(origin, direction.Unit * GUN.range, params)
	local hitPosition = if result then result.Position else origin + direction.Unit * GUN.range
	local creature = result and creatureFrom(result.Instance)
	if creature then
		damageCreature(creature, GUN.damage * services.RelicService:Modifier(player, "nailDamageMult"), player)
	end

	CombatService.Shot:Fire(player, origin)
	Net.Server.FireAll("ShotFx", { shooter = player.UserId, origin = origin, hit = hitPosition, hitCreature = creature ~= nil })
	sendAmmo(player)
end

local function onReload(player: Player)
	local state = gunState(player)
	if state.reloadingUntil > 0 or state.ammo >= GUN.magazine then
		return
	end
	state.reloadingUntil = os.clock() + GUN.reloadTime
	sendAmmo(player)
	task.delay(GUN.reloadTime + 0.05, function()
		if player.Parent then
			sendAmmo(player)
		end
	end)
end

local function onMelee(player: Player, target: Model)
	local character, _, _ = aliveCharacter(player)
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not root then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool.Name ~= "Pickaxe" then
		return
	end
	if not CollectionService:HasTag(target, "Creature") then
		return
	end
	local now = os.clock()
	if lastMelee[player] and now - lastMelee[player] < 0.45 then
		return
	end
	local cframe, size = target:GetBoundingBox()
	local p = cframe:PointToObjectSpace(root.Position)
	local half = size / 2
	local clamped = Vector3.new(math.clamp(p.X, -half.X, half.X), math.clamp(p.Y, -half.Y, half.Y), math.clamp(p.Z, -half.Z, half.Z))
	if (p - clamped).Magnitude > Combat.Melee.range then
		return
	end
	lastMelee[player] = now
	local data = services.DataService:Get(player)
	local level = if data then data.upgrades.pickaxe else 0
	damageCreature(target, Combat.Melee.damage + level * Upgrades.PICKAXE_MELEE_PER_LEVEL, player)
	Net.Server.FireAll("ShotFx", { shooter = 0, origin = root.Position, hit = cframe.Position, hitCreature = true, melee = true })
end

-- Alvo de treino na base, para testar armas sem descer.
local function spawnDummy()
	local P = World.Palette
	local model = Instance.new("Model")
	model.Name = "TrainingDummy"
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CFrame = CFrame.new(World.BASE_ORIGIN + Vector3.new(-24, 3, 20))
	root.Parent = model
	local body = Instance.new("Part")
	body.Name = "Torso"
	body.Size = Vector3.new(3, 5, 1.5)
	body.Color = P.Danger
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CFrame = root.CFrame * CFrame.new(0, 0.5, 0)
	body.Parent = model
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(2, 2, 2)
	head.Color = P.RockDark
	head.Anchored = true
	head.CFrame = root.CFrame * CFrame.new(0, 4, 0)
	head.Parent = model
	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = Combat.Dummy.health
	humanoid.Health = Combat.Dummy.health
	humanoid.DisplayName = "Alvo de treino"
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	humanoid.Parent = model
	model.PrimaryPart = root
	CollectionService:AddTag(model, "Creature")
	model.Parent = workspace
	humanoid.Died:Connect(function()
		task.wait(Combat.Dummy.respawn)
		model:Destroy()
		spawnDummy()
	end)
end

function CombatService:Init(allServices)
	services = allServices
	Net.Server.On("FireNailGun", onFire)
	Net.Server.On("ReloadNailGun", onReload)
	Net.Server.On("MeleeHit", onMelee)
end

function CombatService:Start()
	spawnDummy()
	local function hook(player: Player)
		player.CharacterAdded:Connect(function()
			guns[player] = nil
			task.defer(sendAmmo, player)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		guns[player] = nil
		lastMelee[player] = nil
	end)
end

return CombatService
