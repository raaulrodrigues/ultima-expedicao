--!strict
-- Camada de rede. Toda comunicação cliente-servidor passa por aqui.
--
-- Servidor:
--   Net.Server.Init()                         cria os remotes (chamado pelo ServerMain)
--   Net.Server.On(name, handler)              handler(player, ...) recebe argumentos já validados
--   Net.Server.Fire(name, player, ...)        envia para um jogador
--   Net.Server.FireAll(name, ...)             envia para todos
-- Cliente:
--   Net.Client.Fire(name, ...)                pede algo ao servidor
--   Net.Client.Invoke(name, ...)              consulta o servidor (RemoteFunction)
--   Net.Client.On(name, handler)              escuta avisos do servidor
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Definitions = require(script.Definitions)
local Guard = require(script.Parent.Util.Guard)
local RateLimiter = require(script.Parent.Util.RateLimiter)

local FOLDER_NAME = "Remotes"
local IS_SERVER = RunService:IsServer()
local IS_STUDIO = RunService:IsStudio()

local Net = {}
Net.Server = {}
Net.Client = {}

-- Contagem de recusas por jogador, útil para detectar exploits nos logs.
local rejectionCounts: { [Player]: number } = {}

local function getDefinition(name: string): Definitions.Definition
	local definition = Definitions[name]
	assert(definition, `Remote desconhecido: {name}`)
	return definition
end

local function reject(player: Player, name: string, reason: string)
	local count = (rejectionCounts[player] or 0) + 1
	rejectionCounts[player] = count
	if count <= 20 or count % 100 == 0 then
		warn(`[Net] Recusado {name} de {player.Name} ({player.UserId}): {reason} [total {count}]`)
	end
end

-- Servidor -------------------------------------------------------------------

local serverRemotes: { [string]: RemoteEvent | RemoteFunction } = {}
local limiters: { [string]: RateLimiter.RateLimiter } = {}
local handlers: { [string]: (Player, ...any) -> ...any } = {}

function Net.Server.Init()
	assert(IS_SERVER, "Net.Server.Init só roda no servidor")
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME

	for name, definition in Definitions do
		local remote: RemoteEvent | RemoteFunction
		if definition.kind == "Event" then
			remote = Instance.new("RemoteEvent")
		else
			remote = Instance.new("RemoteFunction")
		end
		remote.Name = name
		remote.Parent = folder
		serverRemotes[name] = remote

		if definition.direction == "ToServer" then
			limiters[name] = RateLimiter.new(definition.rate or 10, definition.burst)
			local function gate(player: Player, ...: any): (boolean, ...any)
				if definition.studioOnly and not IS_STUDIO then
					reject(player, name, "remote exclusivo do Studio")
					return false
				end
				if not limiters[name]:Allow(player) then
					reject(player, name, "limite de chamadas")
					return false
				end
				local handler = handlers[name]
				if not handler then
					reject(player, name, "sem handler")
					return false
				end
				local argCount = select("#", ...)
				if not Guard.CheckArgs(definition.args or {}, { ... }, argCount) then
					reject(player, name, "argumentos inválidos")
					return false
				end
				return true, handler(player, ...)
			end

			if remote:IsA("RemoteEvent") then
				remote.OnServerEvent:Connect(function(player, ...)
					local ok, err = pcall(gate, player, ...)
					if not ok then
						warn(`[Net] Erro no handler {name}: {err}`)
					end
				end)
			else
				local remoteFunction = remote :: RemoteFunction
				remoteFunction.OnServerInvoke = function(player, ...)
					local results = table.pack(pcall(gate, player, ...))
					if not results[1] then
						warn(`[Net] Erro no handler {name}: {results[2]}`)
						return nil
					end
					if not results[2] then
						return nil
					end
					return table.unpack(results, 3, results.n)
				end
			end
		end
	end

	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		rejectionCounts[player] = nil
		for _, limiter in limiters do
			limiter:Forget(player)
		end
	end)
end

function Net.Server.On(name: string, handler: (Player, ...any) -> ...any)
	local definition = getDefinition(name)
	assert(definition.direction == "ToServer", `{name} não é um remote ToServer`)
	assert(handlers[name] == nil, `{name} já tem handler`)
	handlers[name] = handler
end

function Net.Server.Fire(name: string, player: Player, ...: any)
	local definition = getDefinition(name)
	assert(definition.direction == "ToClient" and definition.kind == "Event", `{name} não é um evento ToClient`)
	local remote = serverRemotes[name] :: RemoteEvent
	remote:FireClient(player, ...)
end

function Net.Server.FireAll(name: string, ...: any)
	local definition = getDefinition(name)
	assert(definition.direction == "ToClient" and definition.kind == "Event", `{name} não é um evento ToClient`)
	local remote = serverRemotes[name] :: RemoteEvent
	remote:FireAllClients(...)
end

-- Cliente --------------------------------------------------------------------

local clientFolder: Instance? = nil

local function getClientRemote(name: string): Instance
	if not clientFolder then
		clientFolder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
	end
	return (clientFolder :: Instance):WaitForChild(name)
end

function Net.Client.Fire(name: string, ...: any)
	local definition = getDefinition(name)
	assert(definition.direction == "ToServer" and definition.kind == "Event", `{name} não é um evento ToServer`)
	local remote = getClientRemote(name) :: RemoteEvent
	remote:FireServer(...)
end

function Net.Client.Invoke(name: string, ...: any): ...any
	local definition = getDefinition(name)
	assert(definition.direction == "ToServer" and definition.kind == "Function", `{name} não é uma função ToServer`)
	local remote = getClientRemote(name) :: RemoteFunction
	return remote:InvokeServer(...)
end

function Net.Client.On(name: string, handler: (...any) -> ()): RBXScriptConnection
	local definition = getDefinition(name)
	assert(definition.direction == "ToClient" and definition.kind == "Event", `{name} não é um evento ToClient`)
	local remote = getClientRemote(name) :: RemoteEvent
	return remote.OnClientEvent:Connect(handler)
end

return Net
