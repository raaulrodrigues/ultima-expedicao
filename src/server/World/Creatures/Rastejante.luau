--!strict
-- Rastejante: caçador covarde. Vaga pelas salas, persegue o jogador mais isolado,
-- investiga barulhos e foge de grupos (2+ jogadores juntos) e da lanterna.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreaturesConfig = require(ReplicatedStorage.Shared.Config.Creatures)
local World = require(ReplicatedStorage.Shared.Config.World)
local Common = require(script.Parent.Common)

local CFG = CreaturesConfig.Rastejante
local HEIGHT = 1.3 -- altura do centro do corpo acima do chão
local REPATH = 0.5
local LIGHT_COS = math.cos(math.rad(CFG.lightConeDegrees))

local Rastejante = {}

local rng = Random.new()

function Rastejante.new(position: Vector3): Common.Creature
	local P = World.Palette
	local skin = P.RockDark:Lerp(Color3.new(0, 0, 0), 0.2)
	local parts: { Common.PartSpec } = {
		{ name = "Body", size = Vector3.new(3, 1.2, 4.6), offset = CFrame.new(0, 0, 0), color = skin, material = Enum.Material.Slate },
		{ name = "Back", size = Vector3.new(2.2, 0.8, 3), offset = CFrame.new(0, 0.8, 0.4), color = skin, material = Enum.Material.Slate },
		{ name = "EyeL", size = Vector3.new(0.4, 0.4, 0.2), offset = CFrame.new(-0.6, 0.25, -2.35), color = P.Danger, material = Enum.Material.Neon },
		{ name = "EyeR", size = Vector3.new(0.4, 0.4, 0.2), offset = CFrame.new(0.6, 0.25, -2.35), color = P.Danger, material = Enum.Material.Neon },
		{ name = "LegFL", size = Vector3.new(2.4, 0.35, 0.35), offset = CFrame.new(-2, -0.6, -1.4) * CFrame.Angles(0, 0, 0.5), color = skin },
		{ name = "LegFR", size = Vector3.new(2.4, 0.35, 0.35), offset = CFrame.new(2, -0.6, -1.4) * CFrame.Angles(0, 0, -0.5), color = skin },
		{ name = "LegBL", size = Vector3.new(2.4, 0.35, 0.35), offset = CFrame.new(-2, -0.6, 1.4) * CFrame.Angles(0, 0, 0.5), color = skin },
		{ name = "LegBR", size = Vector3.new(2.4, 0.35, 0.35), offset = CFrame.new(2, -0.6, 1.4) * CFrame.Angles(0, 0, -0.5), color = skin },
	}
	local cframe = CFrame.new(Vector3.new(position.X, World.ABYSS_ORIGIN.Y + HEIGHT, position.Z))
	local creature = Common.MakeModel("Rastejante", cframe, parts, CFG.health)
	Common.AttachArt(creature, HEIGHT, 6)
	creature.state = "Wander"
	creature.data.nextThink = 0
	creature.data.idleUntil = 0
	creature.data.fleeUntil = 0
	creature.data.repathAt = 0
	return creature
end

-- Quantos jogadores (incluindo o próprio) estão a menos de groupRadius dele.
local function groupSize(target: Common.PlayerInfo, players: { Common.PlayerInfo }): number
	local count = 0
	for _, other in players do
		if Common.FlatDistance(other.root.Position, target.root.Position) <= CFG.groupRadius then
			count += 1
		end
	end
	return count
end

-- Alguma lanterna acesa apontada para ele, perto e com visão livre?
local function litBy(creature: Common.Creature, ctx: Common.Context): Common.PlayerInfo?
	local position = creature.root.Position
	for _, info in ctx.players do
		if ctx.flashlightOn(info) then
			local toCreature = position - info.head.Position
			local distance = toCreature.Magnitude
			if distance <= CFG.lightRange and distance > 0.1 then
				local look = ctx.lookOf(info)
				if look:Dot(toCreature.Unit) >= LIGHT_COS and Common.LineOfSight(info.head.Position, position, { creature.model, info.player.Character :: Model }) then
					return info
				end
			end
		end
	end
	return nil
end

local function startFlee(creature: Common.Creature, ctx: Common.Context, from: Vector3)
	creature.state = "Flee"
	creature.data.fleeUntil = ctx.now + CFG.fleeDuration
	-- Foge para a sala vizinha mais distante da ameaça (ou para o canto oposto da sala atual).
	local position = creature.root.Position
	local best: Vector3? = nil
	local bestDistance = -math.huge
	local key = Common.RoomKeyOf(position)
	local room = ctx.layout.rooms[key]
	if room then
		for dir, isOpen in room.doors do
			if isOpen then
				local offset = ({ N = Vector3.new(0, 0, -1), E = Vector3.new(1, 0, 0), S = Vector3.new(0, 0, 1), W = Vector3.new(-1, 0, 0) } :: any)[dir]
				local info = ctx.rooms[`{room.x + offset.X},{room.z + offset.Z}`]
				if info then
					local d = Common.FlatDistance(info.center, from)
					if d > bestDistance then
						bestDistance = d
						best = info.center
					end
				end
			end
		end
	end
	if best then
		creature.path = Common.PathTo(ctx.layout, position, best)
	else
		local away = Vector3.new(position.X - from.X, 0, position.Z - from.Z)
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
		creature.path = { position + away * 20 }
	end
end

local function chooseTarget(creature: Common.Creature, ctx: Common.Context): Common.PlayerInfo?
	local position = creature.root.Position
	local best: Common.PlayerInfo? = nil
	local bestScore = math.huge
	for _, info in ctx.players do
		local distance = (info.root.Position - position).Magnitude
		if distance <= CFG.senseRadius then
			local sees = distance <= 20 or Common.LineOfSight(position, info.root.Position, { creature.model, info.player.Character :: Model })
			if sees then
				-- Prefere o mais isolado; empate decidido pela distância.
				local score = groupSize(info, ctx.players) * 1000 + distance
				if score < bestScore then
					bestScore = score
					best = info
				end
			end
		end
	end
	return best
end

local function loudestNoise(creature: Common.Creature, ctx: Common.Context): Vector3?
	local position = creature.root.Position
	local best: Vector3? = nil
	local bestLoudness = 0
	for _, noise in ctx.noises do
		local radius = noise.loudness * CreaturesConfig.Noise.hearingPerLoudness
		if (noise.position - position).Magnitude <= radius and noise.loudness > bestLoudness then
			bestLoudness = noise.loudness
			best = noise.position
		end
	end
	return best
end

local function wander(creature: Common.Creature, ctx: Common.Context)
	if #creature.path > 0 or ctx.now < creature.data.idleUntil then
		return
	end
	local position = creature.root.Position
	local key = Common.RoomKeyOf(position)
	local destination: Vector3? = nil
	if rng:NextNumber() < 0.35 then
		-- Muda de sala de vez em quando.
		local room = ctx.layout.rooms[key]
		if room then
			local options = {}
			for dir, isOpen in room.doors do
				if isOpen then
					local offset = ({ N = { 0, -1 }, E = { 1, 0 }, S = { 0, 1 }, W = { -1, 0 } } :: any)[dir]
					local info = ctx.rooms[`{room.x + offset[1]},{room.z + offset[2]}`]
					if info and info.depth >= 1 then
						table.insert(options, info)
					end
				end
			end
			if #options > 0 then
				destination = Common.RandomPointIn(options[rng:NextInteger(1, #options)], rng, 8)
			end
		end
	end
	if not destination then
		local info = ctx.rooms[key]
		if info then
			destination = Common.RandomPointIn(info, rng, 6)
		end
	end
	if destination then
		creature.path = Common.PathTo(ctx.layout, position, destination)
	end
	creature.data.idleUntil = ctx.now + rng:NextNumber(1, 3)
end

-- Decisão (10 Hz).
function Rastejante.Think(creature: Common.Creature, ctx: Common.Context)
	local position = creature.root.Position

	if creature.state == "Flee" then
		if ctx.now < creature.data.fleeUntil then
			return
		end
		creature.state = "Wander"
		creature.path = {}
	end

	local light = litBy(creature, ctx)
	if light then
		startFlee(creature, ctx, light.root.Position)
		return
	end

	local target = chooseTarget(creature, ctx)
	if target then
		if groupSize(target, ctx.players) >= 2 and (target.root.Position - position).Magnitude <= CFG.groupRadius + 10 then
			startFlee(creature, ctx, target.root.Position)
			return
		end
		creature.state = "Stalk"
		creature.data.target = target.player
		local distance = (target.root.Position - position).Magnitude
		if distance <= CFG.attackRange then
			creature.path = {}
			Common.Face(creature, target.root.Position)
			Common.Attack(creature, target, CFG.damage, CFG.attackInterval, ctx.now)
		elseif ctx.now >= creature.data.repathAt or #creature.path == 0 then
			creature.data.repathAt = ctx.now + REPATH
			creature.path = Common.PathTo(ctx.layout, position, target.root.Position)
		end
		return
	end

	local noise = loudestNoise(creature, ctx)
	if noise then
		if creature.state ~= "Investigate" or (creature.data.noiseAt and (creature.data.noiseAt - noise).Magnitude > 8) then
			creature.state = "Investigate"
			creature.data.noiseAt = noise
			creature.path = Common.PathTo(ctx.layout, position, noise)
		end
		return
	end

	if creature.state ~= "Wander" then
		creature.state = "Wander"
		creature.path = {}
	end
	wander(creature, ctx)
end

-- Movimento (todo frame).
function Rastejante.Move(creature: Common.Creature, dt: number)
	local speed = if creature.state == "Flee"
		then CFG.fleeSpeed
		elseif creature.state == "Stalk" or creature.state == "Investigate" then CFG.stalkSpeed
		else CFG.wanderSpeed
	local moving = #creature.path > 0
	Common.Step(creature, speed, dt, HEIGHT)
	if creature.state == "Flee" then
		Common.PlayAnim(creature, if creature.data.tracks and creature.data.tracks.Flee then "Flee" else "Walk", 1.4)
	else
		Common.PlayAnim(creature, if moving then "Walk" else "Idle", if creature.state == "Wander" then 0.6 else 1.2)
	end
end

return Rastejante
