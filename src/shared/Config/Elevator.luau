--!strict
-- Viagem de elevador entre a base e o Abismo (cabine num poço; o poço é animado no cliente).
local Elevator = {
	RIDE_DOWN = 9, -- segundos de descida
	RIDE_UP = 7, -- segundos de subida (extração / abandono)
	CABIN_ORIGIN = Vector3.new(0, -600, 2600), -- longe de tudo, acima do limiar do Abismo
	SHAFT_SPEED = 38, -- studs/s que as paredes do poço passam
	FADE = 0.45,
}

return table.freeze(Elevator)
