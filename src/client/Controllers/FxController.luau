--!strict
-- Efeitos visuais vindos do servidor (sem assets externos por enquanto).
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Resources = require(ReplicatedStorage.Shared.Config.Resources)
local World = require(ReplicatedStorage.Shared.Config.World)

local FxController = { Name = "FxController" }
local rng = Random.new()

local function shardBurst(position: Vector3, color: Color3, count: number, speed: number)
	for _ = 1, count do
		local shard = Instance.new("Part")
		shard.Anchored = true
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CanTouch = false
		shard.CastShadow = false
		shard.Material = Enum.Material.Neon
		shard.Color = color
		local s = rng:NextNumber(0.2, 0.5)
		shard.Size = Vector3.new(s, s * 1.8, s)
		shard.CFrame = CFrame.new(position) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), 0)
		shard.Parent = workspace
		local direction = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.2, 1), rng:NextNumber(-1, 1)).Unit
		local goal = shard.CFrame + direction * rng:NextNumber(speed * 0.5, speed)
		TweenService:Create(shard, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = goal, Transparency = 1, Size = shard.Size * 0.3 }):Play()
		Debris:AddItem(shard, 0.6)
	end
end

local function tracer(origin: Vector3, hit: Vector3, color: Color3)
	local distance = (hit - origin).Magnitude
	if distance < 0.5 then
		return
	end
	local beam = Instance.new("Part")
	beam.Anchored = true
	beam.CanCollide = false
	beam.CanQuery = false
	beam.CanTouch = false
	beam.CastShadow = false
	beam.Material = Enum.Material.Neon
	beam.Color = color
	beam.Size = Vector3.new(0.08, 0.08, distance)
	beam.CFrame = CFrame.lookAt(origin, hit) * CFrame.new(0, 0, -distance / 2)
	beam.Parent = workspace
	TweenService:Create(beam, TweenInfo.new(0.12), { Transparency = 1 }):Play()
	Debris:AddItem(beam, 0.15)
end

function FxController:Init(controllers)
	controllers.CombatController.LocalShot:Connect(function(origin: Vector3, hit: Vector3)
		tracer(origin, hit, World.Palette.Foundation)
		shardBurst(hit, World.Palette.Concrete, 3, 2)
	end)
end

function FxController:Start()
	local localUserId = game:GetService("Players").LocalPlayer.UserId
	Net.Client.On("ShotFx", function(payload: any)
		if type(payload) ~= "table" or typeof(payload.origin) ~= "Vector3" or typeof(payload.hit) ~= "Vector3" then
			return
		end
		if payload.hitCreature then
			shardBurst(payload.hit, World.Palette.Danger, 6, 4)
		end
		if payload.shooter ~= localUserId and not payload.melee then
			tracer(payload.origin, payload.hit, World.Palette.Foundation)
		end
	end)

	Net.Client.On("CrystalFx", function(payload: any)
		if type(payload) ~= "table" or typeof(payload.position) ~= "Vector3" then
			return
		end
		local resource = Resources.ById[payload.kind]
		local color = if resource then resource.color else World.Palette.CrystalCommon
		if payload.broken then
			shardBurst(payload.position, color, 16, 9)
		else
			shardBurst(payload.position, color, 5, 4)
		end
	end)
end

return FxController
