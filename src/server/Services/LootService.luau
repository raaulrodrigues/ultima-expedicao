--!strict
-- Coisas para achar no Abismo. Ao começar a expedição, procura as tags criadas
-- pelo RoomBuilder e liga um ProximityPrompt em cada uma. O prompt dispara no
-- servidor, que confere distância, se o jogador está vivo e no Abismo, e se o
-- objeto ainda não foi usado antes de entregar qualquer coisa.
--   LootChest (LootTier supply/vault) → recursos na mochila, cura, chance de diário
--   Medkit → cura
--   LoreNote → revela o próximo diário da Expedição Aurora que o jogador não leu
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Loot = require(ReplicatedStorage.Shared.Config.Loot)
local Lore = require(ReplicatedStorage.Shared.Config.Lore)
local Resources = require(ReplicatedStorage.Shared.Config.Resources)
local Net = require(ReplicatedStorage.Shared.Net)
local PartKit = require(ServerStorage:WaitForChild("World"):WaitForChild("PartKit"))

local LootService = { Name = "LootService" }

local services: any
local rng = Random.new()
local used: { [Instance]: boolean } = {}

local function aliveNear(player: Player, target: Model): (boolean, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not root then
		return false, nil
	end
	local expedition = workspace:FindFirstChild("Expedition")
	if not expedition or not target:IsDescendantOf(expedition) then
		return false, nil
	end
	if (target:GetPivot().Position - root.Position).Magnitude > Loot.PROMPT_RANGE + 6 then
		return false, nil
	end
	return true, humanoid
end

local function heal(humanoid: Humanoid, amount: number): number
	local before = humanoid.Health
	humanoid.Health = math.min(humanoid.MaxHealth, before + amount)
	return math.floor(humanoid.Health - before + 0.5)
end

-- Próximo diário que o jogador ainda não leu (ou um já lido, se leu todos).
local function readLore(player: Player)
	local data = services.DataService:Get(player)
	if not data then
		return
	end
	local found = data.loreFound
	local entry = nil
	for _, candidate in Lore.List do
		if not found[candidate.id] then
			entry = candidate
			break
		end
	end
	local isNew = entry ~= nil
	if not entry then
		entry = Lore.List[rng:NextInteger(1, #Lore.List)]
	end
	if not entry then
		return
	end
	local entryId = entry.id
	if isNew then
		services.DataService:Update(player, function(profile: any)
			profile.loreFound[entryId] = true
		end)
	end
	local count = 0
	for _ in services.DataService:Get(player).loreFound do
		count += 1
	end
	Net.Server.Fire("LoreEntry", player, {
		id = entry.id,
		title = entry.title,
		author = entry.author,
		text = entry.text,
		isNew = isNew,
		found = count,
		total = #Lore.List,
	})
	print(`[Loot] {player.Name} leu o diário {entry.id}{if isNew then " (novo)" else ""}`)
end

local function hidePrompt(target: Model)
	for _, d in target:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			d.Enabled = false
		end
	end
end

local function openChest(player: Player, chest: Model)
	if used[chest] then
		return
	end
	local ok, humanoid = aliveNear(player, chest)
	if not ok or not humanoid then
		return
	end
	local tier = chest:GetAttribute("LootTier")
	local tableDef = Loot.Tables[if tier == "vault" then "vault" else "supply"]
	if services.InventoryService:FreeSlots(player) <= 0 then
		Net.Server.Fire("Notify", player, { text = "Mochila cheia: libere espaço para abrir", kind = "warning" })
		return
	end
	used[chest] = true
	hidePrompt(chest)

	local gained = {}
	local lost = 0
	for _, roll in tableDef.rolls do
		if rng:NextNumber() <= roll.chance then
			local amount = rng:NextInteger(roll.min, roll.max)
			local added = services.InventoryService:Add(player, roll.kind, amount)
			lost += amount - added
			if added > 0 then
				local resource = Resources.ById[roll.kind]
				table.insert(gained, `+{added} {if resource then resource.short else roll.kind}`)
			end
		end
	end
	if rng:NextNumber() <= tableDef.healChance then
		local healed = heal(humanoid, tableDef.heal)
		if healed > 0 then
			table.insert(gained, `+{healed} vida`)
		end
	end
	services.NoiseService:Emit(chest:GetPivot().Position, tableDef.noise)

	local lid = chest:FindFirstChild("Lid") or chest:FindFirstChild("Door")
	if lid and lid:IsA("BasePart") then
		lid.CFrame = lid.CFrame * CFrame.new(0, 0.6, 1.2) * CFrame.Angles(math.rad(-70), 0, 0)
	end
	local glow = chest:FindFirstChild("Stripe") or chest:FindFirstChild("Panel")
	if glow and glow:IsA("BasePart") then
		glow.Color = Color3.fromRGB(80, 80, 80)
		local light = glow:FindFirstChildOfClass("PointLight")
		if light then
			light.Enabled = false
		end
	end

	local text = `{tableDef.name}: ` .. (if #gained > 0 then table.concat(gained, "  ") else "vazio")
	if lost > 0 then
		text ..= " (mochila cheia)"
	end
	Net.Server.Fire("Notify", player, { text = text, kind = if tier == "vault" then "rare" else "common" })
	print(`[Loot] {player.Name} abriu {chest.Name}: {table.concat(gained, " ")}`)
	if rng:NextNumber() <= tableDef.loreChance then
		readLore(player)
	end
end

local function useMedkit(player: Player, kit: Model)
	if used[kit] then
		return
	end
	local ok, humanoid = aliveNear(player, kit)
	if not ok or not humanoid then
		return
	end
	if humanoid.Health >= humanoid.MaxHealth then
		Net.Server.Fire("Notify", player, { text = "Vida cheia: guarde o kit para depois", kind = "warning" })
		return
	end
	used[kit] = true
	local healed = heal(humanoid, Loot.MEDKIT_HEAL)
	Net.Server.Fire("Notify", player, { text = `Kit médico: +{healed} vida`, kind = "common" })
	kit:Destroy()
end

local function readNote(player: Player, note: Model)
	if used[note] then
		return
	end
	local ok = aliveNear(player, note)
	if not ok then
		return
	end
	used[note] = true
	note:Destroy()
	readLore(player)
end

local function wire(expedition: any)
	used = {}
	local chests, kits, notes = 0, 0, 0
	for _, d in expedition.model:GetDescendants() do
		if not d:IsA("Model") or not d.PrimaryPart then
			continue
		end
		local primary = d.PrimaryPart :: BasePart
		if d:HasTag("LootChest") then
			local tier = d:GetAttribute("LootTier")
			local def = Loot.Tables[if tier == "vault" then "vault" else "supply"]
			local prompt = PartKit.Prompt(primary, "Abrir", def.name, def.holdDuration)
			prompt.MaxActivationDistance = Loot.PROMPT_RANGE
			local model = d
			prompt.Triggered:Connect(function(player)
				openChest(player, model)
			end)
			chests += 1
		elseif d:HasTag("Medkit") then
			local prompt = PartKit.Prompt(primary, "Usar", "Kit médico", 0.6)
			prompt.MaxActivationDistance = Loot.PROMPT_RANGE
			local model = d
			prompt.Triggered:Connect(function(player)
				useMedkit(player, model)
			end)
			kits += 1
		elseif d:HasTag("LoreNote") then
			local prompt = PartKit.Prompt(primary, "Ler", "Diário da Expedição Aurora", 0.4)
			prompt.MaxActivationDistance = Loot.PROMPT_RANGE
			local model = d
			prompt.Triggered:Connect(function(player)
				readNote(player, model)
			end)
			notes += 1
		end
	end
	print(`[Loot] {chests} baú(s)/cofre(s), {kits} kit(s) médico(s), {notes} diário(s)`)
end

function LootService:Init(allServices)
	services = allServices
end

function LootService:Start()
	services.ExpeditionService.Started:Connect(wire)
	services.ExpeditionService.Ended:Connect(function()
		used = {}
	end)
end

return LootService
