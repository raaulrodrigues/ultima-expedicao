--!strict
-- Passe de arte do Abismo: veste cada sala com Terrain para virar caverna orgânica.
-- As peças da "casca" (chão, paredes, teto, túneis) continuam como colisão garantida,
-- mas ficam invisíveis; o que o jogador vê é o terreno, com saliências nas paredes,
-- chão de rocha com manchas de musgo e teto irregular. Tudo determinístico pela seed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GenerationConfig = require(ReplicatedStorage.Shared.Config.Generation)

local CELL = GenerationConfig.CELL_SIZE
local DOOR_W = GenerationConfig.DOOR_WIDTH
local DOOR_H = GenerationConfig.DOOR_HEIGHT
local M = Enum.Material

type Rng = { float: () -> number, range: (number, number) -> number, int: (number, number) -> number }

local CaveSkin = {}

local terrain = workspace.Terrain
local DOOR_CLEAR = DOOR_W / 2 + 6 -- saliências não chegam perto das portas
local MAX_PROTRUSION = 3 -- quanto uma saliência pode avançar para dentro da sala

local SHELL_PREFIXES = { "Floor", "Ceiling", "Wall", "Lintel", "Tunnel" }

-- Cores dos materiais do terreno na identidade da Floresta Mineral (vale para o
-- place todo, inclusive a base, que usa os mesmos tons um pouco mais quentes).
function CaveSkin.SetupMaterials()
	terrain:SetMaterialColor(M.Rock, Color3.fromRGB(74, 84, 100))
	terrain:SetMaterialColor(M.Slate, Color3.fromRGB(62, 72, 88))
	terrain:SetMaterialColor(M.Basalt, Color3.fromRGB(34, 40, 52))
	terrain:SetMaterialColor(M.Ground, Color3.fromRGB(66, 64, 66))
	terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(70, 150, 120))
	terrain:SetMaterialColor(M.Limestone, Color3.fromRGB(112, 120, 132))
	terrain:SetMaterialColor(M.Grass, Color3.fromRGB(96, 112, 70))
	terrain:SetMaterialColor(M.Sand, Color3.fromRGB(150, 132, 104))
	-- Terrain.Decoration só pode ser alterado por plugin/Studio (capability PluginOrOpenCloud);
	-- num script de jogo ele derruba o boot do servidor. Fica ligado no place salvo.
	pcall(function()
		terrain.Decoration = true
	end)
end

local function hideShell(model: Model)
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			for _, prefix in SHELL_PREFIXES do
				if string.sub(child.Name, 1, #prefix) == prefix then
					child.Transparency = 1
					child.CastShadow = false
					break
				end
			end
		end
	end
end

type Dims = { hx: number, hz: number, height: number }

local DIRS: { { name: string, rot: CFrame } } = {
	{ name = "N", rot = CFrame.Angles(0, 0, 0) },
	{ name = "E", rot = CFrame.Angles(0, -math.pi / 2, 0) },
	{ name = "S", rot = CFrame.Angles(0, math.pi, 0) },
	{ name = "W", rot = CFrame.Angles(0, math.pi / 2, 0) },
}

-- Veste uma sala. `center` é o centro do chão; `doors` diz quais lados têm porta.
function CaveSkin.Room(model: Model, center: CFrame, kind: string, doors: { [string]: boolean }, dims: Dims, rng: Rng)
	local hx, hz, height = dims.hx, dims.hz, dims.height
	local thick = 10

	-- Chão de rocha (topo exatamente na altura do chão da sala).
	terrain:FillBlock(center * CFrame.new(0, -4, 0), Vector3.new(2 * hx + 2 * thick, 8, 2 * hz + 2 * thick), M.Slate)
	-- Teto
	terrain:FillBlock(center * CFrame.new(0, height + thick / 2, 0), Vector3.new(2 * hx + 2 * thick, thick, 2 * hz + 2 * thick), M.Basalt)

	for _, d in DIRS do
		local frame = center * d.rot
		local halfAlong = if d.name == "N" or d.name == "S" then hx else hz
		local halfDepth = if d.name == "N" or d.name == "S" then hz else hx
		local wallLength = 2 * halfAlong + 2 * thick
		local wallZ = -(halfDepth + thick / 2)
		local hasDoor = doors[d.name] == true

		if not hasDoor then
			terrain:FillBlock(frame * CFrame.new(0, height / 2, wallZ), Vector3.new(wallLength, height + 2, thick), M.Rock)
		else
			local segment = (wallLength - DOOR_W) / 2
			local segX = DOOR_W / 2 + segment / 2
			terrain:FillBlock(frame * CFrame.new(-segX, height / 2, wallZ), Vector3.new(segment, height + 2, thick), M.Rock)
			terrain:FillBlock(frame * CFrame.new(segX, height / 2, wallZ), Vector3.new(segment, height + 2, thick), M.Rock)
			if height > DOOR_H then
				terrain:FillBlock(frame * CFrame.new(0, DOOR_H + (height - DOOR_H) / 2 + 1, wallZ), Vector3.new(DOOR_W, height - DOOR_H, thick), M.Rock)
			end
			-- Túnel até a borda da célula: paredes, teto e chão de terreno.
			local tunnelLength = CELL / 2 - halfDepth
			if tunnelLength > 0.05 then
				local tz = -(halfDepth + tunnelLength / 2)
				terrain:FillBlock(frame * CFrame.new(0, -4, tz), Vector3.new(DOOR_W + 2 * thick, 8, tunnelLength + 2), M.Slate)
				terrain:FillBlock(frame * CFrame.new(0, DOOR_H + thick / 2, tz), Vector3.new(DOOR_W + 2 * thick, thick, tunnelLength + 2), M.Basalt)
				for _, side in { -1, 1 } do
					terrain:FillBlock(frame * CFrame.new(side * (DOOR_W / 2 + thick / 2), DOOR_H / 2, tz), Vector3.new(thick, DOOR_H + 2, tunnelLength + 2), M.Rock)
				end
			end
		end

		-- Saliências irregulares ao longo da parede (longe das portas).
		local bulges = math.max(2, math.floor(halfAlong / 9))
		for _ = 1, bulges do
			local along = rng.range(-halfAlong + 2, halfAlong - 2)
			if not (hasDoor and math.abs(along) < DOOR_CLEAR) then
				-- Limite para a bola não invadir a sala vizinha (interior começa a >= CELL - 42).
				local maxR = (CELL / 2 + 4 - halfDepth + MAX_PROTRUSION) / 2
				local r = math.min(rng.range(5, 10), maxR)
				local y = rng.range(r * 0.4, height - 2)
				-- O centro fica atrás da parede: a bola avança no máximo MAX_PROTRUSION.
				local depth = -(halfDepth + r - MAX_PROTRUSION)
				local material = if rng.float() < 0.3 then M.Basalt elseif rng.float() < 0.15 then M.Limestone else M.Rock
				terrain:FillBall((frame * CFrame.new(along, y, depth)).Position, r, material)
			end
		end
	end

	-- Teto irregular: bolsões que descem um pouco.
	for _ = 1, math.floor((hx * hz) / 260) do
		local r = rng.range(5, 9)
		local p = center * CFrame.new(rng.range(-hx + 4, hx - 4), height + r - rng.range(1.5, 3.5), rng.range(-hz + 4, hz - 4))
		terrain:FillBall(p.Position, r, if rng.float() < 0.5 then M.Basalt else M.Rock)
	end

	-- Manchas no chão: musgo azulado nas câmaras e veias, terra nos corredores.
	if kind ~= "Start" and kind ~= "Extraction" then
		for _ = 1, math.floor((hx * hz) / 220) do
			local w = rng.range(8, 18)
			local l = rng.range(8, 18)
			local material = if kind == "Corridor" then M.Ground elseif rng.float() < 0.55 then M.LeafyGrass else M.Ground
			local x = rng.range(-hx + w / 2, hx - w / 2)
			local z = rng.range(-hz + l / 2, hz - l / 2)
			terrain:FillBlock(center * CFrame.new(x, -2, z) * CFrame.Angles(0, rng.range(0, math.pi), 0), Vector3.new(w, 4, l), material)
		end
	end

	hideShell(model)
end

-- Apaga o terreno de todas as salas de um layout.
function CaveSkin.Clear(layout: any, origin: Vector3)
	for _, key in layout.order do
		local room = layout.rooms[key]
		local center = origin + Vector3.new(room.x * CELL, 24, room.z * CELL)
		terrain:FillBlock(CFrame.new(center), Vector3.new(CELL + 8, 96, CELL + 8), M.Air)
	end
end

return CaveSkin
