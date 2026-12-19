--!strict
-- Signal simples para eventos internos (não atravessa a rede).

export type Connection = { Disconnect: (self: Connection) -> (), Connected: boolean }
export type Signal<T...> = {
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
}

local Signal = {}
Signal.__index = Signal

function Signal.new<T...>(): Signal<T...>
	local self = setmetatable({ _listeners = {} :: { [any]: (T...) -> () } }, Signal)
	return (self :: any) :: Signal<T...>
end

function Signal:Connect(fn)
	local listeners = self._listeners
	local connection = { Connected = true }
	function connection.Disconnect(conn)
		conn.Connected = false
		listeners[conn] = nil
	end
	listeners[connection] = fn
	return connection
end

function Signal:Once(fn)
	local connection: any = nil
	connection = self:Connect(function(...)
		connection:Disconnect()
		fn(...)
	end)
	return connection
end

function Signal:Fire(...)
	for _, fn in self._listeners do
		task.spawn(fn, ...)
	end
end

function Signal:DisconnectAll()
	table.clear(self._listeners)
end

return Signal
