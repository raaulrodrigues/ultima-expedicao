--!strict
-- Carrega todos os ModuleScripts de uma pasta, chama Init() em todos e depois
-- Start() em todos. Init serve para preparar estado e ligar dependências; Start
-- para começar a rodar (conectar eventos de jogadores, loops etc.).

local Loader = {}

function Loader.LoadAll(folder: Instance, label: string): { [string]: any }
	local modules: { [string]: any } = {}
	local order: { string } = {}

	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			local ok, result = pcall(require, child)
			if not ok then
				error(`[{label}] Falha ao carregar {child.Name}: {result}`)
			end
			modules[child.Name] = result
			table.insert(order, child.Name)
		end
	end
	table.sort(order)

	for _, name in order do
		local module: any = modules[name]
		if type(module) == "table" and type(module.Init) == "function" then
			local started = os.clock()
			local init: any = module.Init
			init(module, modules)
			local elapsed = os.clock() - started
			if elapsed > 1 then
				warn(`[{label}] {name}:Init levou {string.format("%.2f", elapsed)}s`)
			end
		end
	end

	for _, name in order do
		local module: any = modules[name]
		if type(module) == "table" and type(module.Start) == "function" then
			task.spawn(function()
				local start: any = module.Start
				start(module)
			end)
		end
	end

	print(`[{label}] {#order} módulos iniciados: {table.concat(order, ", ")}`)
	return modules
end

return Loader
