--!strict
-- Único Script de boot do servidor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Loader = require(Shared.Util.Loader)

Net.Server.Init()
Loader.LoadAll(ServerStorage:WaitForChild("Services"), "Server")
