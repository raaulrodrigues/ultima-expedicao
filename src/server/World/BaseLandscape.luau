--!strict
-- Passe de arte da superfície: paisagem de terreno em volta da base (planalto
-- rochoso, morros ao redor, pedras e nuvens). Determinística e refeita a cada boot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)
local CaveProps = require(script.Parent.CaveProps)

local M = Enum.Material
local BaseLandscape = {}

function BaseLandscape.Build(parent: Instance)
	local terrain = workspace.Terrain
	local o = World.BASE_ORIGIN
	local rng = Random.new(1907)
	local r = {
		float = function(): number
			return rng:NextNumber()
		end,
		range = function(a: number, b: number): number
			return rng:NextNumber(a, b)
		end,
		int = function(a: number, b: number): number
			return rng:NextInteger(a, b)
		end,
	}

	-- Planalto: chão de terra com manchas de grama seca, areia e rocha.
	terrain:FillBlock(CFrame.new(o + Vector3.new(0, -8, 0)), Vector3.new(1400, 16, 1400), M.Ground)
	for _ = 1, 70 do
		local size = Vector3.new(r.range(30, 90), 4, r.range(30, 90))
		local p = o + Vector3.new(r.range(-640, 640), -2.2, r.range(-640, 640))
		if math.abs(p.X - o.X) > 110 or math.abs(p.Z - o.Z) > 110 then
			local roll = r.float()
			local material = if roll < 0.55 then M.Grass elseif roll < 0.8 then M.Sand else M.Rock
			terrain:FillBlock(CFrame.new(p) * CFrame.Angles(0, r.range(0, math.pi), 0), size, material)
		end
	end

	-- Morros e paredões ao redor (deixam a base num vale).
	for i = 1, 16 do
		local angle = (i / 16) * math.pi * 2 + r.range(-0.15, 0.15)
		local distance = r.range(380, 560)
		local radius = r.range(55, 105)
		local center = o + Vector3.new(math.cos(angle) * distance, r.range(-radius * 0.55, -radius * 0.2), math.sin(angle) * distance)
		terrain:FillBall(center, radius, if r.float() < 0.7 then M.Rock else M.Slate)
		-- Picos menores sobre o morro
		terrain:FillBall(center + Vector3.new(r.range(-30, 30), radius * 0.6, r.range(-30, 30)), radius * r.range(0.35, 0.5), M.Rock)
	end

	-- Pátio de concreto: tira o terreno debaixo para não atravessar a laje.
	terrain:FillBlock(CFrame.new(o + Vector3.new(0, -6, 0)), Vector3.new(184, 12, 184), M.Air)

	-- Pedras espalhadas fora da cerca.
	local props = Instance.new("Folder")
	props.Name = "Landscape"
	for _ = 1, 40 do
		local angle = r.range(0, math.pi * 2)
		local distance = r.range(110, 330)
		CaveProps.Boulder(props, CFrame.new(o + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)), r)
	end
	props.Parent = parent

	-- Céu com nuvens.
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.6
	clouds.Color = Color3.fromRGB(255, 226, 200)
	clouds.Parent = terrain
end

return BaseLandscape
