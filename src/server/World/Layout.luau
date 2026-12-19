--!strict
-- Gera o grafo de salas de uma expedição a partir de uma seed.
-- Módulo PURO: não usa nenhuma API do Roblox, para poder ser testado fora do
-- Studio (tests/layout.spec.luau) e para que a mesma seed gere sempre o mesmo mapa
-- em qualquer servidor.

export type Dir = "N" | "E" | "S" | "W"
export type RoomKind = "Start" | "Chamber" | "Corridor" | "DeepVein" | "Extraction"
export type Room = {
	key: string,
	x: number,
	z: number,
	kind: RoomKind,
	depth: number,
	doors: { [string]: boolean },
	variant: number, -- número estável para variações visuais
}
export type Layout = {
	seed: number,
	rooms: { [string]: Room },
	order: { string }, -- chaves em ordem de criação (determinística)
	startKey: string,
	extractionKey: string,
	maxDepth: number,
}
export type Config = {
	ROOM_MIN: number,
	ROOM_MAX: number,
	MAX_RADIUS: number,
	LOOP_CHANCE: number,
	CORRIDOR_CHANCE: number,
	DEEP_VEIN_FRACTION: number,
	DEEP_VEIN_CHANCE: number,
}

local DIRS: { string } = { "N", "E", "S", "W" }
local OFFSET: { [string]: { number } } = {
	N = { 0, -1 },
	E = { 1, 0 },
	S = { 0, 1 },
	W = { -1, 0 },
}
local OPPOSITE: { [string]: Dir } = { N = "S", E = "W", S = "N", W = "E" }

-- Gerador Park-Miller (MINSTD). Exato em números de ponto flutuante de 64 bits.
type Rng = { state: number }
local MODULUS = 2147483647

local function newRng(seed: number): Rng
	local s = math.floor(math.abs(seed)) % MODULUS
	if s == 0 then
		s = 1
	end
	return { state = s }
end

local function nextFloat(rng: Rng): number
	rng.state = (rng.state * 48271) % MODULUS
	return (rng.state - 1) / (MODULUS - 1)
end

local function nextInt(rng: Rng, min: number, max: number): number
	return min + math.floor(nextFloat(rng) * (max - min + 1)) % (max - min + 1)
end

local function key(x: number, z: number): string
	return `{x},{z}`
end

local Layout = {}
Layout.OPPOSITE = OPPOSITE
Layout.OFFSET = OFFSET

function Layout.Generate(seed: number, config: Config): Layout
	local rng = newRng(seed)
	local target = nextInt(rng, config.ROOM_MIN, config.ROOM_MAX)

	local rooms: { [string]: Room } = {}
	local order: { string } = {}

	local function addRoom(x: number, z: number): Room
		local room: Room = {
			key = key(x, z),
			x = x,
			z = z,
			kind = "Chamber",
			depth = 0,
			doors = { N = false, E = false, S = false, W = false },
			variant = nextInt(rng, 1, 1000),
		}
		rooms[room.key] = room
		table.insert(order, room.key)
		return room
	end

	local function connect(a: Room, dir: string, b: Room)
		a.doors[dir] = true
		b.doors[OPPOSITE[dir]] = true
	end

	local function freeDirs(room: Room): { string }
		local result = {}
		for _, dir in DIRS do
			local nx, nz = room.x + OFFSET[dir][1], room.z + OFFSET[dir][2]
			if rooms[key(nx, nz)] == nil and math.abs(nx) <= config.MAX_RADIUS and math.abs(nz) <= config.MAX_RADIUS then
				table.insert(result, dir)
			end
		end
		return result
	end

	local start = addRoom(0, 0)
	start.kind = "Start"

	-- Crescimento em árvore: favorece expandir as salas mais recentes, o que
	-- gera ramos longos (exploração) em vez de um bloco compacto.
	local guard = 0
	while #order < target and guard < 10_000 do
		guard += 1
		local pickIndex
		if nextFloat(rng) < 0.65 then
			pickIndex = math.max(1, #order - nextInt(rng, 0, 2))
		else
			pickIndex = nextInt(rng, 1, #order)
		end
		local from = rooms[order[pickIndex]]
		local options = freeDirs(from)
		-- A sala inicial tem no máximo 2 saídas, para a chegada ser legível.
		if from == start then
			local used = 0
			for _, dir in DIRS do
				if start.doors[dir] then
					used += 1
				end
			end
			if used >= 2 then
				options = {}
			end
		end
		if #options > 0 then
			local dir = options[nextInt(rng, 1, #options)]
			local room = addRoom(from.x + OFFSET[dir][1], from.z + OFFSET[dir][2])
			connect(from, dir, room)
		end
	end

	-- Ciclos: liga algumas salas vizinhas que ainda não se conectam.
	for _, roomKey in order do
		local room = rooms[roomKey]
		for _, dir in { "E", "S" } do
			local neighbor = rooms[key(room.x + OFFSET[dir][1], room.z + OFFSET[dir][2])]
			if neighbor and not room.doors[dir] and room ~= start and neighbor ~= start then
				if nextFloat(rng) < config.LOOP_CHANCE then
					connect(room, dir, neighbor)
				end
			end
		end
	end

	-- Profundidade = distância em salas a partir da entrada (busca em largura).
	local queue = { start.key }
	local visited = { [start.key] = true }
	local head = 1
	local maxDepth = 0
	while head <= #queue do
		local room = rooms[queue[head]]
		head += 1
		for _, dir in DIRS do
			if room.doors[dir] then
				local neighbor = rooms[key(room.x + OFFSET[dir][1], room.z + OFFSET[dir][2])]
				if neighbor and not visited[neighbor.key] then
					visited[neighbor.key] = true
					neighbor.depth = room.depth + 1
					maxDepth = math.max(maxDepth, neighbor.depth)
					table.insert(queue, neighbor.key)
				end
			end
		end
	end

	-- Extração na sala mais profunda (desempate pela ordem de criação).
	local extractionKey = start.key
	for _, roomKey in order do
		if rooms[roomKey].depth > rooms[extractionKey].depth then
			extractionKey = roomKey
		end
	end
	rooms[extractionKey].kind = "Extraction"

	-- Tipos das demais salas.
	for _, roomKey in order do
		local room = rooms[roomKey]
		if room.kind == "Chamber" then
			local d = room.doors
			local doorCount = (if d.N then 1 else 0) + (if d.E then 1 else 0) + (if d.S then 1 else 0) + (if d.W then 1 else 0)
			local straight = doorCount == 2 and ((d.N and d.S) or (d.E and d.W))
			if straight and nextFloat(rng) < config.CORRIDOR_CHANCE then
				room.kind = "Corridor"
			elseif maxDepth > 0 and room.depth >= maxDepth * config.DEEP_VEIN_FRACTION and nextFloat(rng) < config.DEEP_VEIN_CHANCE then
				room.kind = "DeepVein"
			end
		end
	end

	return {
		seed = seed,
		rooms = rooms,
		order = order,
		startKey = start.key,
		extractionKey = extractionKey,
		maxDepth = maxDepth,
	}
end

-- Confere invariantes. Devolve (true) ou (false, motivo).
function Layout.Validate(layout: Layout, config: Config): (boolean, string?)
	local count = #layout.order
	if count < config.ROOM_MIN or count > config.ROOM_MAX then
		return false, `quantidade de salas fora do intervalo: {count}`
	end
	local seen = {}
	for _, roomKey in layout.order do
		if seen[roomKey] then
			return false, `célula repetida: {roomKey}`
		end
		seen[roomKey] = true
		local room = layout.rooms[roomKey]
		for _, dir in DIRS do
			if room.doors[dir] then
				local neighbor = layout.rooms[key(room.x + OFFSET[dir][1], room.z + OFFSET[dir][2])]
				if not neighbor then
					return false, `porta {dir} de {roomKey} leva ao vazio`
				end
				if not neighbor.doors[OPPOSITE[dir]] then
					return false, `porta {dir} de {roomKey} sem contrapartida`
				end
			end
		end
		if roomKey ~= layout.startKey and room.depth == 0 then
			return false, `sala inalcançável: {roomKey}`
		end
	end
	if layout.extractionKey == layout.startKey then
		return false, "extração na sala inicial"
	end
	return true, nil
end

-- Assinatura textual do mapa, para comparar se duas gerações são idênticas.
function Layout.Fingerprint(layout: Layout): string
	local parts = {}
	for _, roomKey in layout.order do
		local r = layout.rooms[roomKey]
		table.insert(parts, `{roomKey}:{r.kind}:{r.depth}:{if r.doors.N then "N" else ""}{if r.doors.E then "E" else ""}{if r.doors.S then "S" else ""}{if r.doors.W then "W" else ""}:{r.variant}`)
	end
	return table.concat(parts, "|")
end

return Layout
