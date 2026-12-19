--!strict
-- Observador: só se move quando ninguém está olhando para ele. Enquanto é observado
-- fica parado e invulnerável; depois de observado por tempo suficiente, recua para
-- a escuridão (reaparece longe dos jogadores).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CreaturesConfig = require(ReplicatedStorage.Shared.Config.Creatures)
local World = require(ReplicatedStorage.Shared.Config.World)
local Common = require(script.Parent.Common)

local CFG = CreaturesConfig.Observador
local HEIGHT = 4.6
local REPATH = 0.4
local VIEW_COS = math.cos(math.rad(CFG.viewDegrees))
local RETREAT_AFTER = 4 -- segundos observado sem parar até recuar

local Observador = {}

local rng = Random.new()

function Observador.new(position: Vector3): Common.Creature
	local P = World.Palette
	local body = Color3.fromRGB(20, 22, 30)
	local parts: { Common.PartSpec } = {
		{ name = "Torso", size = Vector3.new(1.6, 5, 1), offset = CFrame.new(0, 0.6, 0), color = body, material = Enum.Material.Slate },
		{ name = "Head", size = Vector3.new(1.4, 1.8, 1.2), offset = CFrame.new(0, 4, 0), color = body, material = Enum.Material.Slate },
		{ name = "Eye", size = Vector3.new(0.7, 0.7, 0.2), offset = CFrame.new(0, 4.2, -0.62), color = P.CrystalRare, material = Enum.Material.Neon },
		{ name = "ArmL", size = Vector3.new(0.4, 6, 0.4), offset = CFrame.new(-1.1, -0.2, 0), color = body },
		{ name = "ArmR", size = Vector3.new(0.4, 6, 0.4), offset = CFrame.new(1.1, -0.2, 0), color = body },
		{ name = "LegL", size = Vector3.new(0.5, 2.6, 0.5), offset = CFrame.new(-0.45, -3.3, 0), color = body },
		{ name = "LegR", size = Vector3.new(0.5, 2.6, 0.5), offset = CFrame.new(0.45, -3.3, 0), color = body },
	}
	local cframe = CFrame.new(Vector3.new(position.X, World.ABYSS_ORIGIN.Y + HEIGHT, position.Z))
	local creature = Common.MakeModel("Observador", cframe, parts, CFG.health)
	Common.AttachArt(creature, HEIGHT, 9.5)
	creature.state = "Dormant"
	creature.data.repathAt = 0
	creature.data.watchedSince = nil
	creature.model:SetAttribute("Invulnerable", false)
	return creature
end

local function headPosition(creature: Common.Creature): Vector3
	return creature.root.Position + Vector3.new(0, 4, 0)
end

-- Algum jogador está olhando para ele (dentro do cone, perto e com visão livre)?
local function isWatched(creature: Common.Creature, ctx: Common.Context): boolean
	local center = creature.root.Position + Vector3.new(0, 1.5, 0)
	for _, info in ctx.players do
		local toCreature = center - info.head.Position
		local distance = toCreature.Magnitude
		if distance <= CFG.viewRange and distance > 0.1 then
			local look = ctx.lookOf(info)
			if look:Dot(toCreature.Unit) >= VIEW_COS then
				local ignore: { Instance } = { creature.model, info.player.Character :: Model }
				if Common.LineOfSight(info.head.Position, center, ignore) or Common.LineOfSight(info.head.Position, headPosition(creature), ignore) then
					return true
				end
			end
		end
	end
	return false
end

local function nearest(creature: Common.Creature, ctx: Common.Context): (Common.PlayerInfo?, number)
	local best: Common.PlayerInfo? = nil
	local bestDistance = math.huge
	for _, info in ctx.players do
		local d = (info.root.Position - creature.root.Position).Magnitude
		if d < bestDistance then
			best, bestDistance = info, d
		end
	end
	return best, bestDistance
end

-- Reaparece na sala mais distante de todos os jogadores.
local function retreat(creature: Common.Creature, ctx: Common.Context)
	local bestRoom: Common.RoomInfo? = nil
	local bestScore = -math.huge
	for _, room in ctx.rooms do
		if room.depth >= 2 then
			local closest = math.huge
			for _, info in ctx.players do
				closest = math.min(closest, Common.FlatDistance(room.center, info.root.Position))
			end
			if closest > bestScore then
				bestScore = closest
				bestRoom = room
			end
		end
	end
	if bestRoom then
		local p = Common.RandomPointIn(bestRoom, rng, 8)
		creature.model:PivotTo(CFrame.new(Vector3.new(p.X, World.ABYSS_ORIGIN.Y + HEIGHT, p.Z)))
	end
	creature.path = {}
	creature.data.watchedSince = nil
	creature.state = "Dormant"
end

function Observador.Think(creature: Common.Creature, ctx: Common.Context)
	local watched = isWatched(creature, ctx)
	creature.model:SetAttribute("Invulnerable", watched)
	Common.FreezeAnims(creature, watched)
	if watched then
		creature.path = {}
		creature.state = "Frozen"
		creature.data.watchedSince = creature.data.watchedSince or ctx.now
		if ctx.now - creature.data.watchedSince >= RETREAT_AFTER then
			retreat(creature, ctx)
		end
		return
	end
	creature.data.watchedSince = nil

	local target, distance = nearest(creature, ctx)
	if not target or distance > CFG.activationRadius then
		creature.state = "Dormant"
		creature.path = {}
		return
	end

	creature.state = "Hunt"
	if distance <= CFG.attackRange then
		creature.path = {}
		Common.Face(creature, target.root.Position)
		Common.Attack(creature, target, CFG.damage, CFG.attackInterval, ctx.now)
	elseif ctx.now >= creature.data.repathAt or #creature.path == 0 then
		creature.data.repathAt = ctx.now + REPATH
		creature.path = Common.PathTo(ctx.layout, creature.root.Position, target.root.Position)
	end
end

function Observador.Move(creature: Common.Creature, dt: number)
	if creature.state == "Hunt" then
		Common.Step(creature, CFG.speed, dt, HEIGHT)
		Common.PlayAnim(creature, "Walk", 1.3)
	elseif creature.state == "Dormant" then
		Common.PlayAnim(creature, "Idle")
	end
end

return Observador
