--!strict
-- Efeitos visuais vindos do servidor (sem assets externos por enquanto).
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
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

function FxController:Start()
	Net.Client.On("CrystalFx", function(payload: any)
		if type(payload) ~= "table" or typeof(payload.position) ~= "Vector3" then
			return
		end
		local color = if payload.kind == "rare" then World.Palette.CrystalRare else World.Palette.CrystalCommon
		if payload.broken then
			shardBurst(payload.position, color, 16, 9)
		else
			shardBurst(payload.position, color, 5, 4)
		end
	end)
end

return FxController
