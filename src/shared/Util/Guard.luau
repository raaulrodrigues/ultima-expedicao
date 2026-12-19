--!strict
-- Validadores de argumentos vindos do cliente. Cada validador devolve true se o
-- valor é aceitável. Nunca confie em nada que vem da rede sem passar por aqui.

export type Validator = (value: any) -> boolean

local Guard = {}

function Guard.Number(min: number?, max: number?): Validator
	return function(value)
		if typeof(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
			return false
		end
		if min and value < min then
			return false
		end
		if max and value > max then
			return false
		end
		return true
	end
end

function Guard.Integer(min: number?, max: number?): Validator
	local isNumber = Guard.Number(min, max)
	return function(value)
		return isNumber(value) and value % 1 == 0
	end
end

function Guard.String(maxLength: number): Validator
	return function(value)
		return typeof(value) == "string" and #value <= maxLength and utf8.len(value) ~= nil
	end
end

function Guard.OneOf(options: { string }): Validator
	local set = {}
	for _, option in options do
		set[option] = true
	end
	return function(value)
		return typeof(value) == "string" and set[value] == true
	end
end

function Guard.Boolean(): Validator
	return function(value)
		return typeof(value) == "boolean"
	end
end

function Guard.Vector3(maxMagnitude: number): Validator
	return function(value)
		if typeof(value) ~= "Vector3" then
			return false
		end
		local m = value.Magnitude
		return m == m and m <= maxMagnitude
	end
end

-- Aceita uma Instance que seja descendente de `ancestor` e do ClassName dado.
function Guard.InstanceIn(ancestor: Instance, className: string?): Validator
	return function(value)
		if typeof(value) ~= "Instance" then
			return false
		end
		local instance = value :: Instance
		if className and not instance:IsA(className) then
			return false
		end
		return instance:IsDescendantOf(ancestor)
	end
end

-- Confere a lista completa de argumentos; rejeita argumentos extras.
function Guard.CheckArgs(validators: { Validator }, args: { any }, argCount: number): boolean
	if argCount ~= #validators then
		return false
	end
	for index, validator in validators do
		if not validator(args[index]) then
			return false
		end
	end
	return true
end

return table.freeze(Guard)
