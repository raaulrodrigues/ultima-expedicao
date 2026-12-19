--!strict
-- Relíquias: um altar por expedição numa sala do meio do mapa. Cada jogador
-- examina o altar uma vez por expedição, recebe 3 relíquias sorteadas e escolhe 1.
-- O efeito vale até a extração, a morte ou o abandono da expedição.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Relics = require(ReplicatedStorage.Shared.Config.Relics)
local World = require(ReplicatedStorage.Shared.Config.World)
local PartKit = require(ServerStorage:WaitForChild("World"):WaitForChild("PartKit"))

local RelicService = { Name = "RelicService" }

local services: any
local active: { [Player]: { string } } = {}
local offers: { [Player]: { string } } = {}
local taken: { [Player]: boolean } = {}
local altar: BasePart? = nil
local rng = Random.new()

local ADDITIVE = { maxHealth = true, backpack = true, pickaxePower = true }

-- Soma (aditivos) ou produto (multiplicadores) dos efeitos das relíquias do jogador.
function RelicService:Modifier(player: Player, key: string): number
	local additive = ADDITIVE[key] == true
	local value = if additive then 0 else 1
	for _, id in active[player] or {} do
		local relic = Relics.ById[id]
		local m = relic and relic.modifiers[key]
		if m then
			value = if additive then value + m else value * m
		end
	end
	return value
end

function RelicService:Active(player: Player): { string }
	return table.clone(active[player] or {})
end

local function refreshEffects(player: Player)
	player:SetAttribute("StaminaMult", RelicService:Modifier(player, "staminaMult"))
	services.InventoryService:RefreshCapacity(player)
	services.HealthService:RefreshMaxHealth(player)
	local list = {}
	for _, id in active[player] or {} do
		table.insert(list, id)
	end
	Net.Server.Fire("RelicState", player, { relics = list })
end

-- Remove as relíquias do jogador (fim da expedição para ele).
function RelicService:Clear(player: Player)
	offers[player] = nil
	if active[player] and #active[player] > 0 then
		active[player] = {}
		refreshEffects(player)
	end
end

local function playerNear(player: Player, position: Vector3, range: number): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return humanoid ~= nil and humanoid.Health > 0 and root ~= nil and (root.Position - position).Magnitude <= range
end

local function roll(): { string }
	local pool = {}
	for _, relic in Relics.List do
		table.insert(pool, relic.id)
	end
	local result = {}
	for _ = 1, math.min(Relics.OFFER_SIZE, #pool) do
		local index = rng:NextInteger(1, #pool)
		table.insert(result, table.remove(pool, index) :: string)
	end
	return result
end

local function onExamine(player: Player)
	local part = altar
	if not part or not playerNear(player, part.Position, Relics.ALTAR_RANGE + 4) then
		return
	end
	if taken[player] then
		Net.Server.Fire("Notify", player, { text = "O altar já respondeu a você nesta expedição", kind = "warning" })
		return
	end
	local offer = offers[player] or roll()
	offers[player] = offer
	Net.Server.Fire("RelicOffer", player, { relics = offer })
end

local function onChoose(player: Player, index: number)
	local offer = offers[player]
	local part = altar
	if not offer or taken[player] or not part or not playerNear(player, part.Position, Relics.ALTAR_RANGE + 8) then
		return
	end
	local id = offer[index]
	if not id then
		return
	end
	taken[player] = true
	offers[player] = nil
	active[player] = active[player] or {}
	table.insert(active[player], id)
	services.DataService:Update(player, function(data: any)
		data.relicsDiscovered[id] = true
	end)
	refreshEffects(player)
	Net.Server.Fire("Notify", player, { text = `Relíquia: {Relics.ById[id].name}`, kind = "rare" })
	print(`[Relic] {player.Name} escolheu {id}`)
end

-- Sala do altar: Chamber ou DeepVein com profundidade perto da metade do mapa.
local function pickRoom(expedition: any): Model?
	local layout = expedition.layout
	local target = math.max(2, math.floor(layout.maxDepth / 2))
	local best: Model? = nil
	local bestScore = math.huge
	for _, room in expedition.model:GetChildren() do
		local kind = room:GetAttribute("Kind")
		local depth = room:GetAttribute("Depth")
		if room:IsA("Model") and (kind == "Chamber" or kind == "DeepVein") and typeof(depth) == "number" then
			local score = math.abs(depth - target) + rng:NextNumber() * 0.5
			if score < bestScore then
				bestScore = score
				best = room
			end
		end
	end
	return best
end

local function buildAltar(room: Model): BasePart
	local x, z = room:GetAttribute("GridX") :: number, room:GetAttribute("GridZ") :: number
	local floor = room:FindFirstChild("Floor") :: BasePart
	local base = CFrame.new(Vector3.new(floor.Position.X, World.ABYSS_ORIGIN.Y, floor.Position.Z))
	local model = Instance.new("Model")
	model.Name = "RelicAltar"
	local P = World.Palette
	PartKit.Part({ Name = "AltarBase", Size = Vector3.new(7, 1, 7), CFrame = base * CFrame.new(0, 0.5, 0), Color = P.RockDark, Material = Enum.Material.Basalt, Parent = model })
	local pedestal = PartKit.Part({ Name = "AltarPedestal", Size = Vector3.new(3, 3.5, 3), CFrame = base * CFrame.new(0, 2.75, 0), Color = P.RockLit, Material = Enum.Material.Slate, Parent = model })
	for i = 0, 3 do
		local angle = i * math.pi / 2 + math.pi / 4
		PartKit.Part({ Name = "AltarRune", Size = Vector3.new(0.6, 4.5, 0.6), CFrame = base * CFrame.new(math.cos(angle) * 4.2, 2.25, math.sin(angle) * 4.2), Color = P.CrystalRare, Material = Enum.Material.Neon, CastShadow = false, Parent = model })
	end
	local orb = PartKit.Part({ Name = "RelicOrb", Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), CFrame = base * CFrame.new(0, 5.6, 0), Color = P.Foundation, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = model })
	PartKit.Light(orb, P.Foundation, 24, 2)
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Motes"
	sparkles.Color = ColorSequence.new(P.Foundation, P.CrystalRare)
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.25, 0)
	sparkles.Lifetime = NumberRange.new(1.5, 2.5)
	sparkles.Rate = 8
	sparkles.Speed = NumberRange.new(1, 2)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Parent = orb
	local prompt = PartKit.Prompt(pedestal, "Examinar relíquia", "Altar antigo", 1)
	prompt.MaxActivationDistance = Relics.ALTAR_RANGE
	prompt.Triggered:Connect(onExamine)
	CollectionService:AddTag(model, "RelicAltar")
	model:SetAttribute("GridX", x)
	model:SetAttribute("GridZ", z)
	model.Parent = room
	return pedestal
end

function RelicService:Init(allServices)
	services = allServices
	Net.Server.On("ChooseRelic", onChoose)
end

function RelicService:Start()
	services.ExpeditionService.Started:Connect(function(expedition: any)
		offers = {}
		taken = {}
		local room = pickRoom(expedition)
		altar = if room then buildAltar(room) else nil
		if room then
			print(`[Relic] Altar em {room.Name}`)
		end
	end)
	services.ExpeditionService.Ended:Connect(function()
		altar = nil
		for _, player in Players:GetPlayers() do
			RelicService:Clear(player)
		end
		offers = {}
		taken = {}
	end)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
			if humanoid then
				humanoid.Died:Connect(function()
					RelicService:Clear(player)
				end)
			end
		end)
	end
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(player)
		active[player] = nil
		offers[player] = nil
		taken[player] = nil
	end)
end

return RelicService
