--!strict
-- Pequenos construtores de interface com a identidade visual do jogo (usado pelos Controllers).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = require(ReplicatedStorage.Shared.Config.World)

local P = World.Palette
local Ui = {}

Ui.QUIET = Color3.fromRGB(150, 162, 178)
Ui.TEXT = Color3.fromRGB(226, 232, 240)

function Ui.Corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function Ui.Stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or P.RockLit
	s.Thickness = thickness or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

function Ui.Panel(parent: Instance, name: string, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = size
	frame.BackgroundColor3 = P.RockDark
	frame.BackgroundTransparency = 0.05
	frame.BorderSizePixel = 0
	Ui.Corner(frame, 10)
	Ui.Stroke(frame, P.Foundation, 1.5)
	frame.Parent = parent
	return frame
end

function Ui.Label(parent: Instance, text: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.Gotham
	l.TextSize = size
	l.TextColor3 = color
	l.Text = text
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Size = UDim2.new(1, 0, 0, size + 6)
	l.Parent = parent
	return l
end

function Ui.Button(parent: Instance, text: string, color: Color3): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextSize = 14
	b.TextColor3 = P.RockDark
	b.Text = text
	b.Size = UDim2.new(1, 0, 0, 34)
	Ui.Corner(b, 6)
	b.Parent = parent
	return b
end

function Ui.List(parent: Instance, padding: number, horizontal: boolean?)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, padding)
	layout.FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = parent
end

function Ui.Padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.Parent = parent
end

-- Botão de fechar no canto superior direito do painel.
function Ui.CloseButton(panel: Frame, onClose: () -> ())
	local b = Instance.new("TextButton")
	b.Name = "Close"
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(1, -8, 0, 8)
	b.Size = UDim2.fromOffset(28, 28)
	b.BackgroundColor3 = P.RockLit
	b.BorderSizePixel = 0
	b.Font = Enum.Font.GothamBold
	b.TextSize = 16
	b.TextColor3 = Ui.TEXT
	b.Text = "X"
	b.ZIndex = 5
	Ui.Corner(b, 6)
	b.Parent = panel
	b.Activated:Connect(function()
		onClose()
	end)
end

return Ui
