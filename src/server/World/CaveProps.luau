--!strict
-- Passe de arte do Abismo: detalhes de escala média (estalactites, estalagmites,
-- pedras soltas, suprimentos abandonados da Fundação). Só peças simples, sem assets.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)
local PartKit = require(script.Parent.PartKit)

local P = World.Palette
local ROCK = Color3.fromRGB(58, 66, 80)
local ROCK_LIGHT = Color3.fromRGB(92, 100, 114)
local WOOD = Color3.fromRGB(122, 84, 52)

type Rng = { float: () -> number, range: (number, number) -> number, int: (number, number) -> number }

local CaveProps = {}

-- Ponta de rocha afinando em 3 segmentos. `down` = true pendura do teto.
local function spike(parent: Instance, base: CFrame, length: number, width: number, down: boolean, rng: Rng, collide: boolean)
	local sign = if down then -1 else 1
	local y = 0
	local spin = rng.range(0, math.pi / 2)
	local color = if rng.float() < 0.4 then ROCK_LIGHT else ROCK
	for i, share in { 0.45, 0.33, 0.22 } do
		local segLength = length * share
		local w = width * (1 - (i - 1) * 0.32)
		local part = PartKit.Part({
			Name = if down then "Stalactite" else "Stalagmite",
			Size = Vector3.new(w, segLength + 0.4, w),
			CFrame = base * CFrame.new(0, sign * (y + segLength / 2), 0) * CFrame.Angles(0, spin + i * 0.6, 0) * CFrame.Angles(rng.range(-0.06, 0.06), 0, rng.range(-0.06, 0.06)),
			Color = color,
			Material = if i == 1 then Enum.Material.Basalt else Enum.Material.Limestone,
			CanCollide = collide,
			CastShadow = false,
			Parent = parent,
		})
		part.CanQuery = collide
		y += segLength
	end
end

function CaveProps.Stalactites(parent: Instance, center: CFrame, hx: number, hz: number, height: number, rng: Rng, count: number)
	for _ = 1, count do
		local base = center * CFrame.new(rng.range(-hx + 3, hx - 3), height, rng.range(-hz + 3, hz - 3))
		spike(parent, base, rng.range(4, 11), rng.range(1.4, 3), true, rng, false)
	end
end

function CaveProps.Stalagmite(parent: Instance, base: CFrame, rng: Rng)
	spike(parent, base, rng.range(3, 8), rng.range(2, 3.5), false, rng, true)
end

-- Pedra solta meio enterrada no chão.
function CaveProps.Boulder(parent: Instance, base: CFrame, rng: Rng)
	local s = rng.range(2, 5.5)
	local part = PartKit.Part({
		Name = "Boulder",
		Size = Vector3.new(s * rng.range(0.9, 1.5), s * rng.range(0.6, 1), s * rng.range(0.9, 1.4)),
		CFrame = base * CFrame.new(0, s * 0.25, 0) * CFrame.Angles(rng.range(-0.4, 0.4), rng.range(0, math.pi), rng.range(-0.4, 0.4)),
		Color = if rng.float() < 0.5 then ROCK else ROCK_LIGHT,
		Material = Enum.Material.Rock,
		Parent = parent,
	})
	part.CanQuery = false -- decorativa: não bloqueia mineração nem a visão das criaturas
	-- Pedrinhas em volta
	for _ = 1, rng.int(1, 3) do
		local p = rng.range(0.6, 1.4)
		PartKit.Part({
			Name = "Pebble",
			Size = Vector3.new(p * 1.3, p * 0.8, p),
			CFrame = base * CFrame.new(rng.range(-s, s), p * 0.3, rng.range(-s, s)) * CFrame.Angles(rng.range(-0.5, 0.5), rng.range(0, math.pi), 0),
			Color = ROCK,
			Material = Enum.Material.Rock,
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	return part
end

-- Caixote da Fundação com cintas de metal.
local function crate(parent: Instance, cframe: CFrame, size: number)
	PartKit.Part({ Name = "Crate", Size = Vector3.new(size, size, size), CFrame = cframe, Color = WOOD, Material = Enum.Material.WoodPlanks, Parent = parent })
	for _, y in { -size * 0.3, size * 0.3 } do
		PartKit.Part({ Name = "CrateBand", Size = Vector3.new(size + 0.1, 0.25, size + 0.1), CFrame = cframe * CFrame.new(0, y, 0), Color = P.Metal, Material = Enum.Material.Metal, CanCollide = false, CastShadow = false, Parent = parent })
	end
	local stripe = PartKit.Part({ Name = "CrateMark", Size = Vector3.new(size * 0.5, size * 0.12, 0.05), CFrame = cframe * CFrame.new(0, 0, -size / 2 - 0.03), Color = P.Foundation, Material = Enum.Material.SmoothPlastic, CanCollide = false, CastShadow = false, Parent = parent })
	stripe.CanQuery = false
end

-- Acampamento abandonado: caixotes empilhados e uma lanterna âmbar.
function CaveProps.Camp(parent: Instance, base: CFrame, rng: Rng)
	local model = Instance.new("Model")
	model.Name = "AbandonedCamp"
	local turn = CFrame.Angles(0, rng.range(0, math.pi * 2), 0)
	crate(model, base * turn * CFrame.new(0, 1.5, 0), 3)
	crate(model, base * turn * CFrame.new(3.4, 1.25, 0.4) * CFrame.Angles(0, 0.3, 0), 2.5)
	if rng.float() < 0.6 then
		crate(model, base * turn * CFrame.new(0.3, 3.0 + 1.25, 0.2) * CFrame.Angles(0, -0.4, 0), 2.5)
	end
	local pole = PartKit.Part({ Name = "LanternPole", Size = Vector3.new(0.3, 5, 0.3), CFrame = base * turn * CFrame.new(-2.6, 2.5, 1.8), Color = P.Metal, Material = Enum.Material.Metal, Parent = model })
	pole.CanQuery = false
	local lamp = PartKit.Part({ Name = "Lantern", Size = Vector3.new(0.9, 1.1, 0.9), CFrame = base * turn * CFrame.new(-2.6, 5.3, 1.8), Color = P.Foundation, Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = model })
	PartKit.Light(lamp, P.Foundation, 16, 1.1)
	model.Parent = parent
end

-- Pilha organizada de suprimentos (salas da Fundação: início e extração).
function CaveProps.Supplies(parent: Instance, base: CFrame, rng: Rng)
	local model = Instance.new("Model")
	model.Name = "Supplies"
	local count = rng.int(3, 5)
	for i = 0, count - 1 do
		local x = (i - (count - 1) / 2) * 3.3
		crate(model, base * CFrame.new(x, 1.5, 0), 3)
		if rng.float() < 0.5 then
			crate(model, base * CFrame.new(x, 4.5, 0) * CFrame.Angles(0, rng.range(-0.2, 0.2), 0), 3)
		end
	end
	model.Parent = parent
end

return CaveProps
