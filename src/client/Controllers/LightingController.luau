--!strict
-- Troca a atmosfera entre a superfície (base) e o Abismo, só no cliente.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local LightingController = { Name = "LightingController" }

type Preset = {
	lighting: { [string]: any },
	atmosphere: { [string]: any },
	color: { [string]: any },
	dof: { [string]: any },
	bloom: { [string]: any },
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
		-- Fim de tarde quente na superfície.
		color = { Brightness = 0.02, Contrast = 0.08, Saturation = 0.05, TintColor = Color3.fromRGB(255, 244, 232) },
		dof = { FarIntensity = 0.08, FocusDistance = 120, InFocusRadius = 80, NearIntensity = 0 },
		bloom = { Intensity = 0.5, Size = 28, Threshold = 1.7 },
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
		-- Abismo: frio, contrastado; o brilho dos cristais e fungos "sangra" um pouco.
		color = { Brightness = 0, Contrast = 0.16, Saturation = 0.12, TintColor = Color3.fromRGB(226, 240, 255) },
		dof = { FarIntensity = 0.22, FocusDistance = 50, InFocusRadius = 45, NearIntensity = 0 },
		bloom = { Intensity = 0.9, Size = 36, Threshold = 1.25 },
	},
}

local atmosphere: Atmosphere
local bloom: BloomEffect
local colorCorrection: ColorCorrectionEffect
local depthOfField: DepthOfFieldEffect
local sunRays: SunRaysEffect

local function apply(name: string, instant: boolean)
	local preset = PRESETS[name]
	local info = TweenInfo.new(if instant then 0 else 1.5, Enum.EasingStyle.Sine)
	TweenService:Create(Lighting, info, preset.lighting):Play()
	TweenService:Create(atmosphere, info, preset.atmosphere):Play()
	TweenService:Create(colorCorrection, info, preset.color):Play()
	TweenService:Create(depthOfField, info, preset.dof):Play()
	TweenService:Create(bloom, info, preset.bloom):Play()
	sunRays.Enabled = name == "Base"
end

local function effect(className: string, name: string): any
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing :: any
	end
	local created = Instance.new(className :: any)
	created.Name = name
	created.Parent = Lighting
	return created :: any
end

-- Usado pela viagem de elevador para escurecer durante a descida.
function LightingController:Apply(name: string)
	apply(name, false)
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
	colorCorrection = effect("ColorCorrectionEffect", "UEColor") :: ColorCorrectionEffect
	depthOfField = effect("DepthOfFieldEffect", "UEDepth") :: DepthOfFieldEffect
	sunRays = effect("SunRaysEffect", "UESunRays") :: SunRaysEffect
	sunRays.Intensity = 0.06
	sunRays.Spread = 0.6
	apply("Base", true)

	controllers.ExpeditionController.ZoneChanged:Connect(function(inAbyss: boolean)
		apply(if inAbyss then "Abyss" else "Base", false)
	end)
end

return LightingController
