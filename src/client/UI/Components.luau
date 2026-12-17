--!strict
-- Componente UI artizanale: pagini de jurnal din pergament, etichete de lemn,
-- butoane tactile cu Spring. Doar UDim2.fromScale + UIAspectRatioConstraint.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Spring = require(Shared.Modules.Spring)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)

local TweenService = game:GetService("TweenService")

local C = {}

local SHADOW_IMG = "rbxasset://textures/ui/GuiImagePlaceholder.png"

function C.corner(parent: Instance, scale: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0.08, 0)
	c.Parent = parent
	return c
end

function C.stroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.Parent = parent
	return s
end

function C.aspect(parent: Instance, ratio: number)
	local a = Instance.new("UIAspectRatioConstraint")
	a.AspectRatio = ratio
	a.Parent = parent
	return a
end

function C.gradient(parent: Instance, top: Color3, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(top, bottom)
	g.Rotation = 90
	g.Parent = parent
	return g
end

-- Umbra moale in spatele unui element
function C.shadow(target: GuiObject)
	local sh = Instance.new("ImageLabel")
	sh.Name = "Shadow"
	sh.BackgroundTransparency = 0
	sh.BackgroundColor3 = Color3.new(0, 0, 0)
	sh.BackgroundTransparency = 0.72
	sh.Image = SHADOW_IMG
	sh.ImageTransparency = 1
	sh.AnchorPoint = target.AnchorPoint
	sh.Size = target.Size
	sh.Position = target.Position + UDim2.fromScale(0.006, 0.012)
	sh.ZIndex = math.max(0, target.ZIndex - 1)
	sh.Parent = target.Parent
	local corner = target:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = sh
	end
	local ar = target:FindFirstChildOfClass("UIAspectRatioConstraint")
	if ar then
		ar:Clone().Parent = sh
	end
	target:GetPropertyChangedSignal("Visible"):Connect(function()
		sh.Visible = target.Visible
	end)
	target:GetPropertyChangedSignal("Position"):Connect(function()
		sh.Position = target.Position + UDim2.fromScale(0.006, 0.012)
	end)
	target:GetPropertyChangedSignal("Size"):Connect(function()
		sh.Size = target.Size
	end)
	return sh
end

-- Pagina de jurnal: pergament + chenar dublu (maro inchis + auriu interior)
function C.parchment(parent: Instance, name: string, size: UDim2, pos: UDim2, ratio: number?, noShadow: boolean?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = Theme.Pergament
	f.ZIndex = 2
	f.Parent = parent
	C.corner(f, 0.05)
	C.stroke(f, Theme.StejarInchis, 3)
	C.gradient(f, Color3.fromHex("FFF7E6"), Theme.PergamentInchis)
	if ratio then
		C.aspect(f, ratio)
	end
	-- chenar interior auriu subtil
	local inner = Instance.new("Frame")
	inner.Name = "InnerBorder"
	inner.BackgroundTransparency = 1
	inner.AnchorPoint = Vector2.new(0.5, 0.5)
	inner.Position = UDim2.fromScale(0.5, 0.5)
	inner.Size = UDim2.fromScale(0.965, 0.955)
	inner.ZIndex = 2
	inner.Parent = f
	C.corner(inner, 0.04)
	C.stroke(inner, Theme.Auriu, 1.5, 0.35)
	if not noShadow then
		C.shadow(f)
	end
	return f
end

-- Eticheta de lemn
function C.woodTag(parent: Instance, name: string, size: UDim2, pos: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size = size
	f.Position = pos
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundColor3 = Theme.Stejar
	f.ZIndex = 2
	f.Parent = parent
	C.corner(f, 0.25)
	C.stroke(f, Theme.StejarInchis, 2.5)
	C.gradient(f, Color3.fromHex("8A5C38"), Theme.Stejar)
	return f
end

function C.label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = pos
	l.Text = text
	l.TextScaled = true
	l.RichText = true
	l.Font = font or Theme.Font
	l.TextColor3 = color or Theme.Cerneala
	l.ZIndex = 3
	l.Parent = parent
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 64
	c.Parent = l
	return l
end

-- Feedback tactil: +6% si 2° la hover, apasare la click (Spring)
function C.tactile(button: GuiButton, onClick: (() -> ())?)
	local baseSize = button.Size
	button:GetAttributeChangedSignal("BaseSize"):Connect(function()
		baseSize = button:GetAttribute("BaseSize") :: UDim2
		button.Size = baseSize
	end)
	local function scaled(k: number): UDim2
		return UDim2.new(baseSize.X.Scale * k, baseSize.X.Offset, baseSize.Y.Scale * k, baseSize.Y.Offset)
	end
	button.MouseEnter:Connect(function()
		Spring.animate(button, "Size", scaled(1.06), 0.45, 5)
		Spring.animate(button, "Rotation", 2, 0.4, 4)
		SoundController.play("Hover")
	end)
	button.MouseLeave:Connect(function()
		Spring.animate(button, "Size", baseSize, 0.45, 5)
		Spring.animate(button, "Rotation", 0, 0.4, 4)
	end)
	button.MouseButton1Down:Connect(function()
		Spring.animate(button, "Size", scaled(0.93), 0.5, 7)
	end)
	button.MouseButton1Up:Connect(function()
		Spring.animate(button, "Size", scaled(1.06), 0.35, 5)
	end)
	button.Activated:Connect(function()
		SoundController.play("Click")
		if onClick then
			onClick()
		end
	end)
	-- permite schimbarea marimii de baza
	button:SetAttribute("TactileReady", true)
	return function(newSize: UDim2)
		baseSize = newSize
		button.Size = newSize
	end
end

-- Buton de lemn cu text
function C.button(parent: Instance, text: string, size: UDim2, pos: UDim2, onClick: (() -> ())?, color: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.Name = text
	b.Size = size
	b.Position = pos
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.BackgroundColor3 = color or Theme.Cupru
	b.AutoButtonColor = false
	b.Text = text
	b.TextScaled = true
	b.Font = Theme.Font
	b.TextColor3 = Theme.Pergament
	b.ZIndex = 4
	b.Parent = parent
	C.corner(b, 0.3)
	C.stroke(b, Theme.StejarInchis, 2.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	C.gradient(b, Color3.new(1, 1, 1), Color3.fromHex("D9C8B0"))
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.18, 0)
	pad.PaddingBottom = UDim.new(0.18, 0)
	pad.PaddingLeft = UDim.new(0.08, 0)
	pad.PaddingRight = UDim.new(0.08, 0)
	pad.Parent = b
	local ts = Instance.new("UITextSizeConstraint")
	ts.MaxTextSize = 40
	ts.Parent = b
	C.tactile(b, onClick)
	return b
end

-- Fereastra apare jucaus (scale + rotatie elastica)
-- noTilt: ferestrele cu liste (Roblox nu mai decupeaza continutul cat timp parintele e rotit)
function C.popIn(frame: GuiObject, noTilt: boolean?)
	local target = frame.Size
	frame.Size = UDim2.fromScale(target.X.Scale * 0.6, target.Y.Scale * 0.6)
	frame.Rotation = if noTilt then 0 else -4
	frame.Visible = true
	Spring.animate(frame, "Size", target, 0.42, 3.2)
	if not noTilt then
		Spring.animate(frame, "Rotation", 0, 0.35, 2.5)
	end
	SoundController.play("Open")
end

function C.popOut(frame: GuiObject, onDone: (() -> ())?)
	local original = frame.Size
	Spring.animate(frame, "Size", UDim2.fromScale(original.X.Scale * 0.7, original.Y.Scale * 0.7), 1, 6, function()
		frame.Visible = false
		frame.Size = original
		if onDone then
			onDone()
		end
	end)
end

-- Schimba marimea de baza a unui buton tactil (hover-ul porneste de la ea)
function C.resize(button: GuiButton, size: UDim2)
	button:SetAttribute("BaseSize", size)
end

-- 50000 -> 50K, 15000000 -> 15M
function C.shortMoney(n: number): string
	if n >= 1e6 then
		return `{math.floor(n / 1e5) / 10}M`
	elseif n >= 1e3 then
		return `{math.floor(n / 100) / 10}K`
	end
	return tostring(n)
end

-- Inel de lumina care se deschide si se stinge; `parent` trebuie sa fie patrat pentru un cerc
function C.ring(parent: Instance, pos: UDim2, from: UDim2, to: UDim2, color: Color3, corner: number, zindex: number)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.BackgroundTransparency = 1
	f.Position = pos
	f.Size = from
	f.ZIndex = zindex
	f.Parent = parent
	C.corner(f, corner)
	local s = C.stroke(f, color, 5)
	local info = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(f, info, { Size = to }):Play()
	local fade = TweenService:Create(s, info, { Transparency = 1, Thickness = 1 })
	fade.Completed:Once(function()
		f:Destroy()
	end)
	fade:Play()
end

function C.formatMoney(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if out:sub(1, 1) == "." then
		out = out:sub(2)
	end
	return out
end

function C.formatTime(sec: number): string
	sec = math.max(0, math.ceil(sec))
	if sec >= 3600 then
		return string.format("%dh %02dm", sec // 3600, (sec % 3600) // 60)
	elseif sec >= 60 then
		return string.format("%dm %02ds", sec // 60, sec % 60)
	end
	return sec .. "s"
end

return C
