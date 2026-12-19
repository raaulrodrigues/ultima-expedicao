--!strict
-- Único LocalScript de boot do cliente.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loader = require(Shared.Util.Loader)
local Controllers = ReplicatedStorage:WaitForChild("Client"):WaitForChild("Controllers")

Loader.LoadAll(Controllers, "Client")
