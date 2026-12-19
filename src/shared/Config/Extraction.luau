--!strict
-- Extração: a única forma de salvar a carga.
local Extraction = {
	COUNTDOWN = 20, -- segundos até o elevador de carga chegar
	NOISE_PER_SECOND = 6, -- o sinal do elevador atrai o Abismo (ruído por segundo)
	ZONE_PADDING = 2, -- folga além da zona para contar como dentro
	PROMPT_COOLDOWN = 3,
}

return table.freeze(Extraction)
