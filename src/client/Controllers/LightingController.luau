--!strict
-- Troca a atmosfera entre a superfície (base) e o Abismo, só no cliente.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local LightingController = { Name = "LightingController" }

type Preset = {
	lighting: { [string]: any },
	atmosphere: { [string]: any },
}

local PRESETS: { [string]: Preset } = {
	Base = {
		lighting = {
			ClockTime = 17.6,
			Brightness = 2,
			Ambient = Color3.fromRGB(70, 66, 72),
			OutdoorAmbient = Color3.fromRGB(120, 110, 104),
			EnvironmentDiffuseScale = 0.6,
			EnvironmentSpecularScale = 0.6,
			ExposureCompensation = 0,
		},
		atmosphere = {
			Density = 0.32,
			Haze = 1.2,
			Color = Color3.fromRGB(214, 170, 130),
			Decay = Color3.fromRGB(110, 90, 80),
			Glare = 0.2,
		},
	},
	Abyss = {
		lighting = {
			ClockTime = 0,
			Brightness = 0,
			Ambient = Color3.fromRGB(14, 18, 26),
			OutdoorAmbient = Color3.fromRGB(8, 10, 14),
			EnvironmentDiffuseScale = 0.15,
			EnvironmentSpecularScale = 0.4,
			ExposureCompensation = 0.3,
		},
		atmosphere = {
			Density = 0.42,
			Haze = 2.2,
			Color = Color3.fromRGB(30, 46, 62),
			Decay = Color3.fromRGB(10, 14, 20),
			Glare = 0,
		},
	},
}

local atmosphere: Atmosphere
local bloom: BloomEffect

local function apply(name: string, instant: boolean)
	local preset = PRESETS[name]
	local info = TweenInfo.new(if instant then 0 else 1.5, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, info, preset.lighting):Play()
	TweenService:Create(atmosphere, info, preset.atmosphere):Play()
end

function LightingController:Init(controllers)
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
	bloom = Lighting:FindFirstChild("UEBloom") :: BloomEffect? or Instance.new("BloomEffect")
	bloom.Name = "UEBloom"
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	apply("Base", true)

	controllers.ExpeditionController.ZoneChanged:Connect(function(inAbyss: boolean)
		apply(if inAbyss then "Abyss" else "Base", false)
	end)
end

return LightingController
