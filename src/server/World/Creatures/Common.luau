--!strict
-- Peças comuns às criaturas: modelo greybox, navegação pelo grafo de salas,
-- movimento cinemático e consultas sobre jogadores.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GenerationConfig = require(ReplicatedStorage.Shared.Config.Generation)
local World = require(ReplicatedStorage.Shared.Config.World)

local Assets = require(script.Parent.Parent.Assets)

local CELL = GenerationConfig.CELL_SIZE
local ORIGIN = World.ABYSS_ORIGIN

local Common = {}

export type Creature = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	kind: string,
	state: string,
	data: { [string]: any },
	path: { Vector3 },
	lastAttack: number,
}

export type PlayerInfo = { player: Player, root: BasePart, humanoid: Humanoid, head: BasePart }

export type Noise = { position: Vector3, loudness: number, time: number }

export type RoomInfo = { center: Vector3, hx: number, hz: number, depth: number }

export type Context = {
	layout: any,
	rooms: { [string]: RoomInfo },
	now: number,
	players: { PlayerInfo },
	noises: { Noise },
	lookOf: (info: PlayerInfo) -> Vector3,
	flashlightOn: (info: PlayerInfo) -> boolean,
}

-- Modelo -------------------------------------------------------------------------

export type PartSpec = { name: string, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material? }

function Common.MakeModel(kind: string, cframe: CFrame, parts: { PartSpec }, health: number): Creature
	local model = Instance.new("Model")
	model.Name = kind
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CFrame = cframe
	root.Parent = model
	for _, spec in parts do
		local part = Instance.new("Part")
		part.Name = spec.name
		part.Size = spec.size
		part.Color = spec.color
		part.Material = spec.material or Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CFrame = cframe * spec.offset
		part.Parent = model
	end
	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = health
	humanoid.Health = health
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
	humanoid.NameDisplayDistance = 0
	humanoid.Parent = model
	model.PrimaryPart = root
	model:SetAttribute("CreatureKind", kind)
	CollectionService:AddTag(model, "Creature")
	return {
		model = model,
		root = root,
		humanoid = humanoid,
		kind = kind,
		state = "Idle",
		data = {},
		path = {},
		lastAttack = 0,
	}
end

-- Arte importada (opcional) ----------------------------------------------------

-- Troca as peças greybox pelo modelo de arte (ServerStorage.Assets.Creatures.<kind>),
-- escalado para `size` (maior dimensão em studs) e apoiado no chão abaixo do root.
-- Devolve true se trocou. As animações (pasta "Animations" do modelo) tocam pelo
-- Animator do Humanoid da criatura.
function Common.AttachArt(creature: Creature, height: number, size: number): boolean
	local source = Assets.Creature(creature.kind)
	if not source then
		return false
	end
	for _, child in creature.model:GetChildren() do
		if child:IsA("BasePart") and child ~= creature.root then
			child:Destroy()
		end
	end
	local art = source:Clone()
	art.Name = "Art"
	for _, d in art:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = true -- os tiros precisam acertar a malha
			d.CanTouch = false
		elseif d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		end
	end
	local _, bbox = art:GetBoundingBox()
	local biggest = math.max(bbox.X, bbox.Y, bbox.Z)
	if biggest > 0.01 then
		art:ScaleTo(art:GetScale() * (size / biggest))
	end
	local floor = creature.root.CFrame * CFrame.new(0, -height, 0)
	Assets.PlaceOnFloor(art, floor)
	art.Parent = creature.model

	local animator = Instance.new("Animator")
	animator.Parent = creature.humanoid
	local tracks: { [string]: AnimationTrack } = {}
	local animations = art:FindFirstChild("Animations")
	if animations then
		for _, anim in animations:GetChildren() do
			if anim:IsA("Animation") and anim.AnimationId ~= "" then
				local ok, track = pcall(function()
					return animator:LoadAnimation(anim)
				end)
				if ok and track then
					tracks[anim.Name] = track
				end
			end
		end
	end
	creature.data.tracks = tracks
	return true
end

-- Toca a animação `name` (Walk, Attack, Flee, Idle) se existir; para as outras em loop.
function Common.PlayAnim(creature: Creature, name: string, speed: number?)
	local tracks = creature.data.tracks
	if not tracks then
		return
	end
	local track = tracks[name]
	if not track or creature.data.currentAnim == name then
		return
	end
	local current = creature.data.currentAnim and tracks[creature.data.currentAnim]
	if current and current.Looped then
		current:Stop(0.2)
	end
	track:Play(0.2, 1, speed or 1)
	if track.Looped then
		creature.data.currentAnim = name
	end
end

-- Congela (ou solta) a pose atual: o Observador parado quando é observado.
function Common.FreezeAnims(creature: Creature, frozen: boolean)
	local tracks = creature.data.tracks
	if not tracks or creature.data.animFrozen == frozen then
		return
	end
	creature.data.animFrozen = frozen
	for _, track in tracks do
		if track.IsPlaying then
			track:AdjustSpeed(if frozen then 0 else 1)
		end
	end
end

-- Grade e salas ----------------------------------------------------------------

function Common.CellOf(position: Vector3): (number, number)
	local rel = position - ORIGIN
	return math.floor(rel.X / CELL + 0.5), math.floor(rel.Z / CELL + 0.5)
end

function Common.CellCenter(x: number, z: number): Vector3
	return ORIGIN + Vector3.new(x * CELL, 0, z * CELL)
end

local OFFSET: { [string]: { number } } = { N = { 0, -1 }, E = { 1, 0 }, S = { 0, 1 }, W = { -1, 0 } }

-- Caminho de salas (busca em largura) e pontos de passagem pelas portas.
function Common.PathTo(layout: any, from: Vector3, to: Vector3): { Vector3 }
	local fx, fz = Common.CellOf(from)
	local tx, tz = Common.CellOf(to)
	local startKey, goalKey = `{fx},{fz}`, `{tx},{tz}`
	if startKey == goalKey or not layout.rooms[startKey] or not layout.rooms[goalKey] then
		return { to }
	end
	local previous: { [string]: string } = {}
	local queue = { startKey }
	local visited = { [startKey] = true }
	local head = 1
	while head <= #queue do
		local key = queue[head]
		head += 1
		if key == goalKey then
			break
		end
		local room = layout.rooms[key]
		for dir, offset in OFFSET do
			if room.doors[dir] then
				local nKey = `{room.x + offset[1]},{room.z + offset[2]}`
				if layout.rooms[nKey] and not visited[nKey] then
					visited[nKey] = true
					previous[nKey] = key
					table.insert(queue, nKey)
				end
			end
		end
	end
	if not visited[goalKey] then
		return { to }
	end
	local chain = {}
	local key = goalKey
	while key ~= startKey do
		table.insert(chain, 1, key)
		key = previous[key]
	end
	-- Passa pelo centro de cada sala: as salas são caixas, então as linhas retas
	-- centro → porta → centro nunca atravessam paredes.
	local prevRoom = layout.rooms[startKey]
	local points = { Common.CellCenter(prevRoom.x, prevRoom.z) }
	for _, k in chain do
		local room = layout.rooms[k]
		local a = Common.CellCenter(prevRoom.x, prevRoom.z)
		local b = Common.CellCenter(room.x, room.z)
		table.insert(points, (a + b) / 2)
		table.insert(points, b)
		prevRoom = room
	end
	table.insert(points, to)
	return points
end

-- Movimento -------------------------------------------------------------------

-- Anda em direção ao próximo ponto do caminho. Devolve true quando chegou ao fim.
function Common.Step(creature: Creature, speed: number, dt: number, height: number): boolean
	local path = creature.path
	if #path == 0 then
		return true
	end
	local position = creature.root.Position
	local target = path[1]
	local flatTarget = Vector3.new(target.X, ORIGIN.Y + height, target.Z)
	local delta = flatTarget - Vector3.new(position.X, ORIGIN.Y + height, position.Z)
	local distance = delta.Magnitude
	local stepSize = speed * dt
	local newPosition
	if distance <= stepSize then
		newPosition = flatTarget
		table.remove(path, 1)
	else
		newPosition = Vector3.new(position.X, ORIGIN.Y + height, position.Z) + delta.Unit * stepSize
	end
	local look = if distance > 0.05 then delta.Unit else creature.root.CFrame.LookVector
	creature.model:PivotTo(CFrame.lookAt(newPosition, newPosition + Vector3.new(look.X, 0, look.Z)))
	return #path == 0
end

function Common.Face(creature: Creature, position: Vector3)
	local p = creature.root.Position
	local flat = Vector3.new(position.X, p.Y, position.Z)
	if (flat - p).Magnitude > 0.05 then
		creature.model:PivotTo(CFrame.lookAt(p, flat))
	end
end

-- Jogadores -------------------------------------------------------------------

function Common.AlivePlayersInAbyss(): { PlayerInfo }
	local result = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local head = character and character:FindFirstChild("Head") :: BasePart?
		if humanoid and humanoid.Health > 0 and root and head and root.Position.Y < World.ABYSS_THRESHOLD_Y then
			table.insert(result, { player = player, root = root, humanoid = humanoid, head = head })
		end
	end
	return result
end

function Common.LineOfSight(from: Vector3, to: Vector3, ignore: { Instance }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(from, to - from, params)
	return result == nil
end

-- Ponto aleatório dentro da sala (com margem das paredes).
function Common.RandomPointIn(room: RoomInfo, rng: Random, margin: number): Vector3
	local hx = math.max(room.hx - margin, 1)
	local hz = math.max(room.hz - margin, 1)
	return room.center + Vector3.new(rng:NextNumber(-hx, hx), 0, rng:NextNumber(-hz, hz))
end

function Common.RoomKeyOf(position: Vector3): string
	local x, z = Common.CellOf(position)
	return `{x},{z}`
end

function Common.FlatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function Common.Attack(creature: Creature, target: PlayerInfo, damage: number, interval: number, now: number): boolean
	if now - creature.lastAttack < interval then
		return false
	end
	creature.lastAttack = now
	Common.PlayAnim(creature, "Attack")
	target.humanoid:TakeDamage(damage)
	return true
end

return Common
