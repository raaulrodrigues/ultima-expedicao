--!strict
-- Mineração autoritativa: o cliente só diz "golpeei este cristal"; o servidor
-- confere picareta equipada, distância, linha de visão, ritmo dos golpes e espaço
-- na mochila antes de qualquer recompensa.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mining = require(ReplicatedStorage.Shared.Config.Mining)
local Net = require(ReplicatedStorage.Shared.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local MiningService = {
	Name = "MiningService",
	-- (jogador, cristal, tipo) a cada golpe aceito; usado pelo ruído na Etapa 5.
	Hit = Signal.new() :: Signal.Signal<Player, Model, string>,
	Broken = Signal.new() :: Signal.Signal<Player, string, number>,
}

local InventoryService: any
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)

local allServices: any
local lastHit: { [Player]: number } = {}
local dropRandom = Random.new()

local function reject(player: Player, reason: string)
	-- Recusas normais (fora de alcance, mochila cheia) não são exploits; só registramos.
	if reason ~= "" then
		print(`[Mining] Golpe recusado de {player.Name}: {reason}`)
	end
end

local function onMine(player: Player, crystal: Model)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not character or not humanoid or humanoid.Health <= 0 or not root or not head then
		return reject(player, "personagem inválido")
	end

	local expedition = workspace:FindFirstChild("Expedition")
	if not expedition or not crystal:IsDescendantOf(expedition) or not crystal:HasTag("Crystal") then
		return reject(player, "alvo não é um cristal da expedição")
	end

	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or tool.Name ~= "Pickaxe" then
		return reject(player, "sem picareta equipada")
	end

	local now = os.clock()
	local data = allServices.DataService:Get(player)
	local pickaxeLevel = if data then data.upgrades.pickaxe else 0
	local cooldown = Mining.Pickaxe.cooldown - pickaxeLevel * Upgrades.PICKAXE_COOLDOWN_PER_LEVEL - Mining.Pickaxe.serverTolerance
	if lastHit[player] and now - lastHit[player] < cooldown then
		return reject(player, "golpes rápidos demais")
	end

	local kind = crystal:GetAttribute("CrystalKind")
	local stats = if kind == "rare" then Mining.Crystals.rare elseif kind == "common" then Mining.Crystals.common else nil
	if not stats then
		return reject(player, "cristal sem tipo")
	end

	-- Distância até a borda do cristal (não até o centro), para cristais grandes.
	local cframe, size = crystal:GetBoundingBox()
	local localPoint = cframe:PointToObjectSpace(root.Position)
	local half = size / 2
	local clamped = Vector3.new(math.clamp(localPoint.X, -half.X, half.X), math.clamp(localPoint.Y, -half.Y, half.Y), math.clamp(localPoint.Z, -half.Z, half.Z))
	local distance = (localPoint - clamped).Magnitude
	if distance > Mining.Pickaxe.range then
		return reject(player, string.format("fora de alcance (%.1f studs)", distance))
	end

	-- Linha de visão da cabeça até o cristal.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local direction = cframe.Position - head.Position
	local hit = workspace:Raycast(head.Position, direction, params)
	if hit and not hit.Instance:IsDescendantOf(crystal) then
		return reject(player, "sem linha de visão")
	end

	if InventoryService:FreeSlots(player) <= 0 then
		Net.Server.Fire("Notify", player, { text = "Mochila cheia", kind = "warning" })
		return reject(player, "mochila cheia")
	end

	lastHit[player] = now
	local remaining = crystal:GetAttribute("HitsLeft")
	if typeof(remaining) ~= "number" then
		remaining = stats.hits
	end
	local power = 1 + allServices.RelicService:Modifier(player, "pickaxePower")
	remaining = math.max((remaining :: number) - power, 0)
	crystal:SetAttribute("HitsLeft", remaining)
	MiningService.Hit:Fire(player, crystal, kind :: string)

	local position = cframe.Position
	if remaining > 0 then
		Net.Server.FireAll("CrystalFx", { position = position, kind = kind, broken = false })
		return
	end

	local amount = dropRandom:NextInteger(stats.dropMin, stats.dropMax)
	local added = InventoryService:Add(player, kind, amount)
	crystal:Destroy()
	Net.Server.FireAll("CrystalFx", { position = position, kind = kind, broken = true })
	Net.Server.Fire("Notify", player, {
		text = `+{added} {if added > 1 then stats.pluralName else stats.displayName}` .. (if added < amount then " (mochila cheia)" else ""),
		kind = if kind == "rare" then "rare" else "common",
	})
	MiningService.Broken:Fire(player, kind :: string, added)
end

function MiningService:Init(services)
	allServices = services
	InventoryService = services.InventoryService
	Net.Server.On("MineCrystal", onMine)
end

function MiningService:Start()
	Players.PlayerRemoving:Connect(function(player)
		lastHit[player] = nil
	end)
end

return MiningService
