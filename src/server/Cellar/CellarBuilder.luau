--!strict
-- Geometria pivnitei "Old Money Cozy": bolta de caramida cu nervuri de nuc, lambriuri cu panouri,
-- pilastri cu capiteluri si aplice de alama, parchet cu covor persan, semineu de marmura,
-- biblioteci, fotolii Chesterfield, candelabre, ceas cu pendul, rafturi-dulap.
--
-- REGULA anti z-fighting: nicio fata VIZIBILA nu e coplanara cu alta orientata la fel.
-- Elementele "lipite" de alta suprafata sunt decalate cu >= 0.02 sau isi ascund fetele una in alta.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PaintingsConfig = require(Shared.Config.PaintingsConfig)
local Locale = require(Shared.Locale)
local GameConfig = require(Shared.Config.GameConfig)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local CellarSpace = require(Shared.Modules.CellarSpace)

local B = {}

------------------------------------------------------------------
-- Dimensiuni (spatiu local, origine = centrul podelei)
------------------------------------------------------------------
B.HALF_W = 17
B.HALF_L = 40
B.BOARD_SPOT = CFrame.new(0, 3.35, -2.15) * CFrame.Angles(0, math.rad(90), 0) -- pe masa de degustare
B.WALL_H = 10
B.VAULT_B = 7 -- inaltimea boltii eliptice peste peretele drept
B.SLOT_SPACING = 3.2
B.SHELF_LEN = GameConfig.SlotsPerShelf * B.SLOT_SPACING + 1.2
B.SHELF_DEPTH = 3
B.BOARD_Y = 2.2
B.PILASTERS = { -30.4, -15.2, 0, 15.2, 30.4 }
B.SHELF_Z = { 22.8, 7.6, -7.6, -22.8 } -- golfuri dintre pilastri, de la intrare spre semineu

local HALF_W, HALF_L, WALL_H, VB = B.HALF_W, B.HALF_L, B.WALL_H, B.VAULT_B

------------------------------------------------------------------
-- Paleta "old money"
------------------------------------------------------------------
local h = Color3.fromHex
local C = {
	walnut = h("4A2E1C"),
	walnutDark = h("35200F"),
	walnutLight = h("6B4428"),
	floor = h("5E3E26"),
	brick = h("8A6A5C"),
	brickDark = h("74594D"),
	marble = h("ECE6DA"),
	marbleVein = h("CFC6B6"),
	brass = h("B8935A"),
	brassDark = h("8C6A3C"),
	leather = h("5A1E17"),
	velvet = h("6B1420"),
	navy = h("1F2A44"),
	rugRed = h("7A1F23"),
	gold = h("C9A45C"),
	cream = h("F3E9D2"),
	candle = h("F6EEDB"),
	flame = h("FFB45E"),
	soot = h("1C1512"),
	leaf = h("3F5E36"),
	light = h("FFE0B8"),
}
B.Colors = C

------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function P(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- cilindru vertical cu baza la y0
local function V(parent: Instance, name: string, base: CFrame, y0: number, height: number, d: number, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = P(parent, name, Vector3.new(height, d, d), base * CFrame.new(0, y0 + height / 2, 0) * UPRIGHT, color, material, collide)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = P(parent, name, size, cf, color, material, false)
	p.Shape = Enum.PartType.Ball
	return p
end

B.P, B.V, B.ball = P, V, ball

local function neon(p: Part)
	p.Material = Enum.Material.Neon
	p.CastShadow = false
	p.CanQuery = false
end

local function noQuery(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
		end
	end
end

-- Text localizat pe client (atribut Loc_<Prop> + tag "Localized")
function B.localize(inst: Instance, prop: string, key: string, args: { [string]: any }?)
	(inst :: any)[prop] = Locale.t(key, args, "en")
	inst:SetAttribute("Loc_" .. prop, HttpService:JSONEncode({ k = key, a = args or {} }))
	CollectionService:AddTag(inst, "Localized")
end

function B.surfaceText(part: BasePart, face: Enum.NormalId, ppStud: number, color: Color3, font: Enum.Font): TextLabel
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = ppStud
	sg.LightInfluence = 0.6
	sg.Parent = part
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(0.9, 0.8)
	lbl.Position = UDim2.fromScale(0.05, 0.1)
	lbl.Font = font
	lbl.TextScaled = true
	lbl.RichText = true
	lbl.TextColor3 = color
	lbl.Parent = sg
	return lbl
end

-- x la distanta d de peretele lateral s (s = -1 stanga, 1 dreapta), spre interior
local function xi(s: number, d: number): number
	return s * (HALF_W - d)
end

------------------------------------------------------------------
-- Covor persan (straturi decalate + model desenat cu SurfaceGui, fara texturi)
------------------------------------------------------------------
function B.rug(parent: Instance, cf: CFrame, w: number, l: number, field: Color3, border: Color3, medallions: number)
	local m = Instance.new("Model")
	m.Name = "Rug"
	P(m, "Border", Vector3.new(w, 0.06, l), cf * CFrame.new(0, 0.03, 0), border, Enum.Material.Fabric)
	local top = P(m, "Field", Vector3.new(w - 1.2, 0.04, l - 1.2), cf * CFrame.new(0, 0.08, 0), field, Enum.Material.Fabric)
	for _, sz in { -1, 1 } do
		P(m, "Fringe", Vector3.new(w - 0.4, 0.03, 0.35), cf * CFrame.new(0, 0.015, sz * (l / 2 + 0.175)), C.cream, Enum.Material.Fabric)
	end
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Top
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 16
	sg.LightInfluence = 1
	sg.Parent = top
	local function line(inset: number, thick: number, color: Color3)
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.new(1, -inset * 2, 1, -inset * 2)
		f.Parent = sg
		local s = Instance.new("UIStroke")
		s.Color = color
		s.Thickness = thick
		s.Parent = f
	end
	local gold = h("A88850")
	line(6, 2, gold)
	line(14, 2, border)
	line(20, 1, gold)
	-- medalioane: romburi plate in straturi (fiecare strat mai mic si mai sus cu 0.02)
	local fw, fl = w - 1.2, l - 1.2
	local side = math.min(fw * 0.42, fl / medallions * 0.5)
	for k = 1, medallions do
		local zc = -fl / 2 + (k - 0.5) * fl / medallions
		local layers: { { any } } = { { 1, gold }, { 0.82, border }, { 0.5, gold }, { 0.32, field } }
		for i, spec in layers do
			local s = side * spec[1] / math.sqrt(2)
			P(m, "Medallion", Vector3.new(s, 0.03, s), cf * CFrame.new(0, 0.1 + i * 0.03, zc) * CFrame.Angles(0, math.rad(45), 0), spec[2], Enum.Material.Fabric)
		end
	end
	noQuery(m)
	m.Parent = parent
	return m
end

------------------------------------------------------------------
-- Tablou cu rama aurie: natura moarta celebra (PaintingsConfig) sau, fara imagine, un peisaj din gradiente
------------------------------------------------------------------
local function painting(parent: Instance, cf: CFrame, art: PaintingsConfig.Painting, palette: { Color3 })
	local w, hgt = art.latime, art.inaltime
	-- cf: centrul tabloului, fata spre -Z local
	local m = Instance.new("Model")
	m.Name = "Painting"
	local canvas = P(m, "Canvas", Vector3.new(w, hgt, 0.08), cf * CFrame.new(0, 0, 0.04), palette[1], Enum.Material.SmoothPlastic)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 1
	sg.Parent = canvas
	if art.imagine ~= "" then
		sg.LightInfluence = 0.55 -- pictura ramane lizibila si in colturile intunecate
		local img = Instance.new("ImageLabel")
		img.Name = "Art"
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundColor3 = h("2A1B12")
		img.BorderSizePixel = 0
		img.ScaleType = Enum.ScaleType.Crop
		img.Image = art.imagine
		img.ZIndex = 10
		img.Parent = sg
	end
	local sky = Instance.new("Frame")
	sky.Size = UDim2.fromScale(1, 1)
	sky.BorderSizePixel = 0
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	sky.Parent = sg
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(palette[1], palette[2])
	g.Parent = sky
	local hills: { { any } } = { { 0.58, 0.9, -0.15, palette[3] }, { 0.68, 1.2, 0.35, palette[4] }, { 0.8, 1.4, -0.1, palette[5] } }
	local clip = Instance.new("Frame")
	clip.Size = UDim2.fromScale(1, 1)
	clip.BackgroundTransparency = 1
	clip.ClipsDescendants = true
	clip.ZIndex = 2
	clip.Parent = sg
	for i, spec in hills do
		local hill = Instance.new("Frame")
		hill.AnchorPoint = Vector2.new(0.5, 0)
		hill.Position = UDim2.fromScale(0.5 + spec[3], spec[1])
		hill.Size = UDim2.fromScale(spec[2], 0.9)
		hill.BackgroundColor3 = spec[4]
		hill.BorderSizePixel = 0
		hill.ZIndex = i + 1
		hill.Parent = clip
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = hill
	end
	local sun = Instance.new("Frame")
	sun.AnchorPoint = Vector2.new(0.5, 0.5)
	sun.Position = UDim2.fromScale(0.72, 0.3)
	sun.Size = UDim2.fromScale(0.14, 0.14)
	sun.BackgroundColor3 = h("F7DFA6")
	sun.BorderSizePixel = 0
	sun.Parent = sg
	local sar = Instance.new("UIAspectRatioConstraint")
	sar.Parent = sun
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(0.5, 0)
	sc.Parent = sun
	-- rama: 4 bare + bordura interioara (mai in fata decat panza)
	local fw = 0.32
	for _, s in { -1, 1 } do
		P(m, "FrameH", Vector3.new(w + fw * 2, fw, 0.22), cf * CFrame.new(0, s * (hgt / 2 + fw / 2), -0.03), C.gold, Enum.Material.Metal)
		P(m, "FrameV", Vector3.new(fw, hgt, 0.22), cf * CFrame.new(s * (w / 2 + fw / 2), 0, -0.03), C.gold, Enum.Material.Metal)
		P(m, "LipH", Vector3.new(w, 0.06, 0.06), cf * CFrame.new(0, s * (hgt / 2 - 0.03), -0.03), C.brassDark, Enum.Material.Metal)
	end
	noQuery(m)
	m.Parent = parent
end

------------------------------------------------------------------
-- Ceasuri. Cadran rotund, fata spre -Z local: disc de alama, email crem, cifre romane.
-- Fiecare strat iese cu minimum 0.02 in fata celui de dedesubt (fara z-fighting).
------------------------------------------------------------------
local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII" }
local FACE_TURN = CFrame.Angles(0, math.rad(90), 0) -- axa cilindrului pe Z

local function clockDial(parent: Instance, cf: CFrame, d: number, numerals: boolean)
	local bezel = P(parent, "DialBezel", Vector3.new(0.1, d, d), cf * CFrame.new(0, 0, -0.02) * FACE_TURN, C.brass, Enum.Material.Metal)
	bezel.Shape = Enum.PartType.Cylinder
	local enamel = P(parent, "DialFace", Vector3.new(0.1, d * 0.88, d * 0.88), cf * CFrame.new(0, 0, -0.05) * FACE_TURN, C.cream, Enum.Material.SmoothPlastic)
	enamel.Shape = Enum.PartType.Cylinder
	enamel.CastShadow = false
	local glass = P(parent, "DialPrint", Vector3.new(d * 0.88, d * 0.88, 0.02), cf * CFrame.new(0, 0, -0.14), C.cream, Enum.Material.SmoothPlastic)
	glass.Transparency = 1
	glass.CastShadow = false
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(300, 300)
	sg.LightInfluence = 1
	sg.Parent = glass
	local function rod(angle: number, from: number, to: number, w: number, color: Color3, z: number)
		-- Roblox roteste in jurul centrului, deci bara se pune direct la mijlocul ei
		local a, mid = math.rad(angle), (from + to) / 2
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5 + math.sin(a) * mid, 0.5 - math.cos(a) * mid)
		f.Size = UDim2.fromScale(w, to - from)
		f.Rotation = angle
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.ZIndex = z
		f.Parent = sg
	end
	for i = 1, 12 do
		local a = math.rad(i * 30)
		if numerals then
			rod(i * 30, 0.43, 0.46, if i % 3 == 0 then 0.016 else 0.009, C.walnutDark, 1)
			local n = Instance.new("TextLabel")
			n.BackgroundTransparency = 1
			n.AnchorPoint = Vector2.new(0.5, 0.5)
			n.Position = UDim2.fromScale(0.5 + math.sin(a) * 0.345, 0.5 - math.cos(a) * 0.345)
			n.Size = UDim2.fromScale(0.17, 0.12)
			n.Font = Enum.Font.Garamond
			n.TextScaled = true
			n.Text = ROMAN[i]
			n.TextColor3 = C.walnutDark
			n.Parent = sg
		else
			rod(i * 30, 0.36, 0.44, if i % 3 == 0 then 0.035 else 0.018, C.walnutDark, 1)
		end
	end
	rod(305, -0.05, 0.2, 0.03, C.soot, 2)
	rod(60, -0.06, 0.32, 0.02, C.soot, 3)
	local pin = Instance.new("Frame")
	pin.AnchorPoint = Vector2.new(0.5, 0.5)
	pin.Position = UDim2.fromScale(0.5, 0.5)
	pin.Size = UDim2.fromScale(0.06, 0.06)
	pin.BackgroundColor3 = C.brassDark
	pin.BorderSizePixel = 0
	pin.ZIndex = 4
	pin.Parent = sg
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0.5, 0)
	pc.Parent = pin
end

-- Ceas inalt cu cutie deschisa: pendulul si greutatile stau in adancime, fara geam
local function grandfatherClock(parent: Instance, cc: CFrame)
	local W = Enum.Material.Wood
	local clock = Instance.new("Model")
	clock.Name = "GrandfatherClock"
	P(clock, "Plinth", Vector3.new(2.0, 0.35, 1.2), cc * CFrame.new(0, 0.175, 0), C.walnutDark, W, true)
	P(clock, "Base", Vector3.new(1.8, 1.25, 1.04), cc * CFrame.new(0, 0.975, 0), C.walnut, W, true)
	P(clock, "BasePanel", Vector3.new(1.2, 0.75, 0.06), cc * CFrame.new(0, 0.975, -0.53), C.walnutDark, W)
	P(clock, "BaseMould", Vector3.new(1.9, 0.14, 1.12), cc * CFrame.new(0, 1.67, 0), C.brassDark, Enum.Material.Metal)
	-- trunchiul: spate, doi montanti si doua traverse in jurul deschiderii
	P(clock, "CaseBack", Vector3.new(1.1, 3.8, 0.2), cc * CFrame.new(0, 3.64, 0.36), h("2A1810"), W, true)
	for _, s in { -1, 1 } do
		P(clock, "Post", Vector3.new(0.24, 3.8, 0.9), cc * CFrame.new(s * 0.67, 3.64, 0.01), C.walnut, W, true)
		P(clock, "PostTrim", Vector3.new(0.06, 3.1, 0.06), cc * CFrame.new(s * 0.67, 3.64, -0.46), C.brass, Enum.Material.Metal)
	end
	P(clock, "RailLow", Vector3.new(1.1, 0.3, 0.8), cc * CFrame.new(0, 1.89, 0), C.walnut, W, true)
	P(clock, "RailTop", Vector3.new(1.1, 0.3, 0.8), cc * CFrame.new(0, 5.39, 0), C.walnut, W, true)
	P(clock, "HoodMould", Vector3.new(1.9, 0.14, 1.12), cc * CFrame.new(0, 5.61, 0), C.brassDark, Enum.Material.Metal)
	P(clock, "Hood", Vector3.new(1.8, 1.75, 1.04), cc * CFrame.new(0, 6.555, 0), C.walnut, W, true)
	P(clock, "Crown", Vector3.new(2.05, 0.22, 1.2), cc * CFrame.new(0, 7.54, 0), C.walnutDark, W)
	P(clock, "CrownStep", Vector3.new(1.2, 0.26, 0.8), cc * CFrame.new(0, 7.78, 0), C.walnut, W)
	for _, x in { -0.85, 0, 0.85 } do
		local y = if x == 0 then 8.05 else 7.78
		ball(clock, "Finial", Vector3.one * (if x == 0 then 0.32 else 0.26), cc * CFrame.new(x, y, 0), C.brass, Enum.Material.Metal)
	end
	clockDial(clock, cc * CFrame.new(0, 6.555, -0.52), 1.5, true)
	for _, s in { -1, 1 } do
		local at = cc * CFrame.new(s * 0.34, 0, 0.1)
		V(clock, "Chain", at, 3.9, 1.34, 0.04, C.brassDark, Enum.Material.Metal)
		V(clock, "Weight", at, if s < 0 then 3.0 else 3.2, if s < 0 then 0.92 else 0.72, 0.2, C.brass, Enum.Material.Metal)
	end
	-- pendul (animat pe client, tag "Pendulum")
	local pend = Instance.new("Model")
	pend.Name = "Pendulum"
	local pivot = P(pend, "Pivot", Vector3.new(0.1, 0.1, 0.1), cc * CFrame.new(0, 5.2, -0.16), C.brass, Enum.Material.Metal)
	pivot.Transparency = 1
	pend.PrimaryPart = pivot
	P(pend, "Rod", Vector3.new(0.05, 2.4, 0.04), cc * CFrame.new(0, 4.0, -0.16), C.brass, Enum.Material.Metal)
	local bob = P(pend, "Bob", Vector3.new(0.1, 0.46, 0.46), cc * CFrame.new(0, 2.75, -0.16) * FACE_TURN, C.gold, Enum.Material.Metal)
	bob.Shape = Enum.PartType.Cylinder
	pend.Parent = clock
	CollectionService:AddTag(pend, "Pendulum")
	noQuery(clock)
	clock.Parent = parent
end

------------------------------------------------------------------
-- Aplica de alama cu lumanare (lumina mica, fara umbre)
------------------------------------------------------------------
local function sconce(parent: Instance, wallCF: CFrame)
	-- wallCF: punct pe suprafata peretelui, -Z local spre camera
	local m = Instance.new("Model")
	m.Name = "Sconce"
	P(m, "Backplate", Vector3.new(0.5, 0.9, 0.08), wallCF * CFrame.new(0, 0, -0.04), C.brass, Enum.Material.Metal)
	local arm = P(m, "Arm", Vector3.new(0.6, 0.09, 0.09), wallCF * CFrame.new(0, -0.15, -0.38) * CFrame.Angles(0, math.rad(90), 0), C.brass, Enum.Material.Metal)
	arm.Shape = Enum.PartType.Cylinder
	local cupCF = wallCF * CFrame.new(0, -0.12, -0.72)
	ball(m, "Cup", Vector3.new(0.38, 0.16, 0.38), cupCF, C.brass, Enum.Material.Metal)
	V(m, "Candle", cupCF, 0.04, 0.5, 0.15, C.candle, Enum.Material.SmoothPlastic)
	local flame = ball(m, "Flame", Vector3.new(0.12, 0.22, 0.12), cupCF * CFrame.new(0, 0.66, 0), C.flame, Enum.Material.Neon)
	neon(flame)
	local glass = V(m, "Chimney", cupCF, 0.06, 0.8, 0.36, h("FFF2DC"), Enum.Material.Glass)
	glass.Transparency = 0.78
	glass.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = C.light
	light.Range = 11
	light.Brightness = 0.9
	light.Shadows = false
	light.Parent = flame
	noQuery(m)
	m.Parent = parent
end

------------------------------------------------------------------
-- Candelabru de alama (static, o singura lumina cu umbre)
------------------------------------------------------------------
local function chandelier(parent: Instance, o: CFrame, z: number)
	local m = Instance.new("Model")
	m.Name = "Chandelier"
	local top = WALL_H + VB
	local base = o * CFrame.new(0, 0, z)
	V(m, "Rose", base, top - 0.25, 0.2, 1.2, C.brass, Enum.Material.Metal)
	V(m, "Chain", base, top - 3.6, 3.4, 0.12, C.brassDark, Enum.Material.Metal)
	local ringY = top - 4.4
	V(m, "Stem", base, ringY - 0.6, 1.0, 0.34, C.brass, Enum.Material.Metal)
	ball(m, "Finial", Vector3.new(0.5, 0.5, 0.5), base * CFrame.new(0, ringY - 0.75, 0), C.brass, Enum.Material.Metal)
	local arms = 8
	local r = 1.7
	for i = 0, arms - 1 do
		local a = i * (math.pi * 2 / arms)
		local x, zz = math.cos(a) * r, math.sin(a) * r
		local mid = base * CFrame.new(x / 2, ringY, zz / 2)
		local armP = P(m, "Arm", Vector3.new(r, 0.08, 0.08), mid * CFrame.Angles(0, -a, 0), C.brass, Enum.Material.Metal)
		armP.Shape = Enum.PartType.Cylinder
		local tip = base * CFrame.new(x, ringY, zz)
		ball(m, "Cup", Vector3.new(0.3, 0.14, 0.3), tip, C.brass, Enum.Material.Metal)
		V(m, "Candle", tip, 0.05, 0.6, 0.15, C.candle, Enum.Material.SmoothPlastic)
		local flame = ball(m, "Flame", Vector3.new(0.12, 0.22, 0.12), tip * CFrame.new(0, 0.77, 0), C.flame, Enum.Material.Neon)
		neon(flame)
		-- cristale atarnate
		local drop = ball(m, "Crystal", Vector3.new(0.12, 0.22, 0.12), base * CFrame.new(math.cos(a + 0.39) * r * 0.75, ringY - 0.35, math.sin(a + 0.39) * r * 0.75), h("F4F1EA"), Enum.Material.Glass)
		drop.Transparency = 0.3
		drop.Reflectance = 0.3
		drop.CastShadow = false
	end
	local core = ball(m, "LightCore", Vector3.new(0.2, 0.2, 0.2), base * CFrame.new(0, ringY + 0.9, 0), C.flame, Enum.Material.Neon)
	core.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = C.light
	light.Range = 30
	light.Brightness = 1.25
	light.Shadows = true
	light.Parent = core
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
			if d.Name ~= "Flame" then
				d.CastShadow = false -- umbre stabile: candelabrul nu-si umbreste propria lumina
			end
		end
	end
	m.Parent = parent
end

------------------------------------------------------------------
-- Carti (biblioteca, rafturi decor)
------------------------------------------------------------------
local BOOK_COLORS = { h("5A1E17"), h("1F2A44"), h("2F4A33"), h("8C6A3C"), h("2B2320"), h("6B1420"), h("4A3A5A") }
local function books(parent: Instance, shelfCF: CFrame, width: number, rng: Random)
	-- shelfCF: centrul fetei de sus a politei, randul de carti de-a lungul X
	local x = -width / 2 + 0.05
	while x < width / 2 - 0.3 do
		local bw = rng:NextNumber(0.16, 0.3)
		local bh = rng:NextNumber(0.85, 1.25)
		local lean = if rng:NextNumber() < 0.08 then math.rad(12) else 0
		local book = P(parent, "Book", Vector3.new(bw, bh, rng:NextNumber(0.65, 0.8)), shelfCF * CFrame.new(x + bw / 2, bh / 2 + 0.005, 0) * CFrame.Angles(0, 0, lean), BOOK_COLORS[rng:NextInteger(1, #BOOK_COLORS)], Enum.Material.SmoothPlastic)
		book.CanQuery = false
		if rng:NextNumber() < 0.5 then
			P(parent, "Gilt", Vector3.new(bw + 0.02, 0.05, 0.1), book.CFrame * CFrame.new(0, bh * 0.3, -book.Size.Z / 2 + 0.04), C.gold, Enum.Material.Metal).CanQuery = false
		end
		x += bw + rng:NextNumber(0.0, 0.03)
		if rng:NextNumber() < 0.1 then
			x += rng:NextNumber(0.3, 0.8)
		end
	end
end

B.sconce, B.chandelier = sconce, chandelier
B.grandfatherClock, B.books = grandfatherClock, books

------------------------------------------------------------------
-- Zid cu deschideri arcuite. cf = mijlocul bazei, X de-a lungul zidului; spring = de unde incepe arcul.
-- Treptele din colturile arcului (0.3) sunt acoperite de ancadrament (archTrim, gros de minimum 0.35)
------------------------------------------------------------------
export type Opening = { x: number, w: number, sill: number, spring: number }
function B.archedWall(parent: Instance, name: string, cf: CFrame, size: Vector3, openings: { Opening }, color: Color3, material: Enum.Material)
	local W, H, T = size.X, size.Y, size.Z
	local function block(x0: number, x1: number, y0: number, y1: number)
		if x1 - x0 > 0.01 and y1 - y0 > 0.01 then
			P(parent, name, Vector3.new(x1 - x0, y1 - y0, T), cf * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0), color, material, true)
		end
	end
	local cur = -W / 2
	for _, op in openings do
		local r = op.w / 2
		block(cur, op.x - r, 0, H)
		block(op.x - r, op.x + r, 0, op.sill)
		block(op.x - r, op.x + r, op.spring + r, H)
		local n = math.ceil(r / 0.3)
		for i = 1, n do
			local y0, y1 = r * (i - 1) / n, r * i / n
			local half = math.sqrt(math.max(0, r * r - y1 * y1))
			if half < 0.05 then
				block(op.x - r, op.x + r, op.spring + y0, op.spring + y1)
			else
				block(op.x - r, op.x - half, op.spring + y0, op.spring + y1)
				block(op.x + half, op.x + r, op.spring + y0, op.spring + y1)
			end
		end
		cur = op.x + r
	end
	block(cur, W / 2, 0, H)
end

-- Ancadramentul unei deschideri; cf = mijlocul bazei zidului (ca la archedWall)
function B.archTrim(parent: Instance, cf: CFrame, op: Opening, depth: number, thick: number, color: Color3, material: Enum.Material)
	local r = op.w / 2
	cf *= CFrame.new(op.x, 0, 0)
	for _, sx in { -1, 1 } do
		P(parent, "ArchJamb", Vector3.new(thick, op.spring - op.sill, depth + 0.02), cf * CFrame.new(sx * (r - thick / 2), (op.spring + op.sill) / 2, 0), color, material)
	end
	local n = if r > 3 then 16 else 10
	local len = 2 * r * math.tan(math.pi / n / 2) + 0.04
	for i = 0, n - 1 do
		local t = (i + 0.5) / n * math.pi
		P(parent, "ArchRing", Vector3.new(len, thick, depth + (i % 2) * 0.04), cf * CFrame.new(math.cos(t) * (r - thick / 2), op.spring + math.sin(t) * (r - thick / 2), 0) * CFrame.Angles(0, 0, t - math.pi / 2), color, material)
	end
end

------------------------------------------------------------------
-- Structura camerei
------------------------------------------------------------------
local function ellipse(theta: number): (number, number)
	return math.cos(theta) * HALF_W, WALL_H + math.sin(theta) * VB
end

local function arcSegments(n: number, fn: (cx: number, cy: number, len: number, phi: number, nx: number, ny: number) -> ())
	for i = 0, n - 1 do
		local t0, t1 = math.pi * i / n, math.pi * (i + 1) / n
		local x0, y0 = ellipse(t0)
		local x1, y1 = ellipse(t1)
		local dx, dy = x1 - x0, y1 - y0
		local len = math.sqrt(dx * dx + dy * dy)
		local nx, ny = dy / len, -dx / len -- normala spre exterior
		fn((x0 + x1) / 2, (y0 + y1) / 2, len, math.atan2(dy, dx), nx, ny)
	end
end

local function buildWalls(shell: Instance, o: CFrame)
	for _, s in { -1, 1 } do
		-- perete de caramida
		P(shell, "BrickWall", Vector3.new(1, WALL_H, HALF_L * 2 + 2), o * CFrame.new(s * (HALF_W + 0.5), WALL_H / 2, 0), C.brick, Enum.Material.Brick, true)

		-- segmente de lambriu intre pilastri
		local edges = { -HALF_L }
		for _, z in B.PILASTERS do
			table.insert(edges, z - 0.6)
			table.insert(edges, z + 0.6)
		end
		table.insert(edges, HALF_L)
		for i = 1, #edges, 2 do
			local z0, z1 = edges[i], edges[i + 1]
			local L = z1 - z0
			local zc = (z0 + z1) / 2
			P(shell, "Wainscot", Vector3.new(0.35, 4.2, L), o * CFrame.new(xi(s, 0.175), 2.1, zc), C.walnut, Enum.Material.Wood, true)
			P(shell, "Baseboard", Vector3.new(0.5, 0.6, L), o * CFrame.new(xi(s, 0.25), 0.3, zc), C.walnutDark, Enum.Material.Wood)
			P(shell, "ChairRail", Vector3.new(0.5, 0.3, L), o * CFrame.new(xi(s, 0.25), 4.35, zc), C.walnutDark, Enum.Material.Wood)
			local n = math.max(1, math.floor(L / 3.2))
			local pw = L / n
			for k = 1, n do
				local pz = z0 + (k - 0.5) * pw
				P(shell, "Panel", Vector3.new(0.06, 2.6, pw - 0.7), o * CFrame.new(xi(s, 0.38), 2.35, pz), C.walnutLight, Enum.Material.Wood)
				P(shell, "PanelInset", Vector3.new(0.05, 2.0, pw - 1.3), o * CFrame.new(xi(s, 0.435), 2.35, pz), C.walnut, Enum.Material.Wood)
			end
		end

		-- pilastri cu soclu, inel de alama, capitel si aplica
		for _, z in B.PILASTERS do
			P(shell, "Pilaster", Vector3.new(0.9, WALL_H, 1.2), o * CFrame.new(xi(s, 0.45), WALL_H / 2, z), C.walnutDark, Enum.Material.Wood, true)
			P(shell, "Plinth", Vector3.new(1.15, 0.9, 1.5), o * CFrame.new(xi(s, 0.575), 0.45, z), C.walnut, Enum.Material.Wood)
			P(shell, "Capital", Vector3.new(1.2, 0.6, 1.6), o * CFrame.new(xi(s, 0.6), WALL_H - 0.3, z), C.walnut, Enum.Material.Wood)
			P(shell, "BrassBand", Vector3.new(0.95, 0.12, 1.25), o * CFrame.new(xi(s, 0.475), 7.6, z), C.brass, Enum.Material.Metal)
			-- aplica: fata peretelui pilastrului e la d = 0.9
			local wallCF = o * CFrame.new(xi(s, 0.9), 6.0, z) * CFrame.Angles(0, if s == 1 then math.rad(90) else math.rad(-90), 0)
			sconce(shell, wallCF)
		end
	end

	-- bolta eliptica de caramida
	arcSegments(18, function(cx, cy, len, phi, nx, ny)
		P(shell, "Vault", Vector3.new(len + 0.15, 1, HALF_L * 2 + 2), o * CFrame.new(cx + nx * 0.5, cy + ny * 0.5, 0) * CFrame.Angles(0, 0, phi), C.brickDark, Enum.Material.Brick, true)
	end)
	-- nervuri de nuc deasupra pilastrilor
	for _, z in B.PILASTERS do
		arcSegments(18, function(cx, cy, len, phi, nx, ny)
			P(shell, "Rib", Vector3.new(len + 0.06, 0.6, 1.2), o * CFrame.new(cx - nx * 0.3, cy - ny * 0.3, z) * CFrame.Angles(0, 0, phi), C.walnutDark, Enum.Material.Wood)
		end)
	end
	-- grinda de coama
	P(shell, "RidgeBeam", Vector3.new(0.9, 0.5, HALF_L * 2), o * CFrame.new(0, WALL_H + VB - 0.25, 0), C.walnutDark, Enum.Material.Wood)

	-- peretii de capat (randuri sub elipsa; cei de sus se ascund in bolta)
	for _, se in { -1, 1 } do
		local zc = se * (HALF_L + 0.5)
		if se == -1 then
			-- doua usi spre scari, in colturi (FloorsBuilder le inchide sau le deschide)
			local door = CellarSpace.STAIR_DOOR
			local openings: { Opening } = { { x = door.basement, w = 4.4, sill = 0, spring = 5 }, { x = door.upperGallery, w = 4.4, sill = 0, spring = 5 } }
			B.archedWall(shell, "EndWall", o * CFrame.new(0, 0, zc), Vector3.new(HALF_W * 2 + 2, WALL_H, 1), openings, C.brick, Enum.Material.Brick)
		else
			-- intrare: deschidere de 6.4 x 8.6
			local sideW = (HALF_W * 2 + 2 - 6.4) / 2
			for _, sx in { -1, 1 } do
				P(shell, "EndWall", Vector3.new(sideW, WALL_H, 1), o * CFrame.new(sx * (3.2 + sideW / 2), WALL_H / 2, zc), C.brick, Enum.Material.Brick, true)
			end
			P(shell, "Lintel", Vector3.new(6.4, WALL_H - 8.6, 1), o * CFrame.new(0, 8.6 + (WALL_H - 8.6) / 2, zc), C.brick, Enum.Material.Brick, true)
		end
		local y = WALL_H
		while y < WALL_H + VB do
			local t = (y - WALL_H) / VB
			local w = 2 * HALF_W * math.sqrt(math.max(0, 1 - t * t)) + 2
			P(shell, "Lunette", Vector3.new(w, 1, 1), o * CFrame.new(0, y + 0.5, zc), C.brick, Enum.Material.Brick, true)
			y += 1
		end
	end
end

------------------------------------------------------------------
-- Zona de intrare: usa dubla, topiari, ceas cu pendul, portrete
------------------------------------------------------------------
local function buildEntrance(decor: Instance, o: CFrame, ownerName: string)
	local zf = HALF_L
	-- tocul usii
	for _, sx in { -1, 1 } do
		P(decor, "Jamb", Vector3.new(0.6, 8.9, 0.5), o * CFrame.new(sx * 3.5, 4.45, zf - 0.25), C.walnutDark, Enum.Material.Wood, true)
	end
	P(decor, "DoorHead", Vector3.new(7.8, 0.7, 0.6), o * CFrame.new(0, 9.25, zf - 0.3), C.walnutDark, Enum.Material.Wood, true)
	P(decor, "Pediment", Vector3.new(8.4, 0.25, 0.8), o * CFrame.new(0, 9.725, zf - 0.4), C.walnut, Enum.Material.Wood)
	-- usile (in golul din perete): fiecare canat e un model cu balamaua ca PrimaryPart,
	-- rotit pe client (tag "CellarDoor"); Swing = unghiul cand e deschisa
	for _, sx in { -1, 1 } do
		local door = Instance.new("Model")
		door.Name = "CellarDoor"
		local hinge = P(door, "Hinge", Vector3.new(0.1, 0.1, 0.1), o * CFrame.new(sx * 3.02, 4.3, zf + 0.55), C.brass, Enum.Material.Metal)
		hinge.Transparency = 1
		door.PrimaryPart = hinge
		local leafCF = o * CFrame.new(sx * 1.6, 4.3, zf + 0.55)
		P(door, "DoorLeaf", Vector3.new(3.18, 8.6, 0.3), leafCF, C.walnut, Enum.Material.Wood, true)
		for _, face in { -1, 1 } do
			for _, py in { -2.0, 1.9 } do
				P(door, "DoorPanel", Vector3.new(2.3, 3.0, 0.06), leafCF * CFrame.new(0, py, face * 0.18), C.walnutLight, Enum.Material.Wood)
				P(door, "DoorInset", Vector3.new(1.8, 2.5, 0.05), leafCF * CFrame.new(0, py, face * 0.235), C.walnut, Enum.Material.Wood)
			end
			P(door, "Handle", Vector3.new(0.1, 1.1, 0.1), leafCF * CFrame.new(-sx * 1.2, -0.3, face * 0.32), C.brass, Enum.Material.Metal)
			ball(door, "Knob", Vector3.new(0.22, 0.22, 0.22), leafCF * CFrame.new(-sx * 1.2, -0.3, face * 0.42), C.brass, Enum.Material.Metal)
		end
		door:SetAttribute("Swing", -sx * 88)
		noQuery(door)
		door.Parent = decor
		CollectionService:AddTag(door, "CellarDoor")
	end

	-- comutatorul usii: felinar rosu (incuiat) / verde (descuiat), langa tocul drept
	local sw = o * CFrame.new(-4.5, 3.7, zf)
	P(decor, "SwitchPlate", Vector3.new(0.9, 1.5, 0.12), sw * CFrame.new(0, 0, -0.06), C.walnutDark, Enum.Material.Wood)
	P(decor, "SwitchTrim", Vector3.new(0.7, 1.3, 0.06), sw * CFrame.new(0, 0, -0.14), C.brass, Enum.Material.Metal)
	local lamp = ball(decor, "DoorLamp", Vector3.new(0.5, 0.5, 0.5), sw * CFrame.new(0, 0.25, -0.32), C.flame, Enum.Material.Neon)
	neon(lamp)
	P(decor, "SwitchLever", Vector3.new(0.12, 0.5, 0.12), sw * CFrame.new(0, -0.32, -0.28) * CFrame.Angles(math.rad(35), 0, 0), C.brass, Enum.Material.Metal)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DoorPrompt"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	B.localize(prompt, "ObjectText", "prompt_door")
	CollectionService:AddTag(prompt, "OwnerPrompt")
	prompt.Parent = lamp

	-- pe fatada: felinare cu aceeasi culoare si placuta cu numele + starea usii
	for _, sx in { -1, 1 } do
		local fl = o * CFrame.new(sx * 5.2, 6.4, zf + 2.05)
		P(decor, "FrontLampBracket", Vector3.new(0.2, 0.9, 0.5), fl * CFrame.new(0, 0.3, 0.25), C.walnutDark, Enum.Material.Wood)
		P(decor, "FrontLampCap", Vector3.new(0.7, 0.12, 0.7), fl * CFrame.new(0, 0.42, 0.75), C.brassDark, Enum.Material.Metal)
		neon(ball(decor, "DoorLamp", Vector3.new(0.55, 0.55, 0.55), fl * CFrame.new(0, 0.05, 0.75), C.flame, Enum.Material.Neon))
	end
	local plate = P(decor, "FrontSign", Vector3.new(8, 1.9, 0.2), o * CFrame.new(0, 11.2, zf + 2.2), C.walnutDark, Enum.Material.Wood)
	P(decor, "FrontSignTrim", Vector3.new(8.3, 2.2, 0.1), o * CFrame.new(0, 11.2, zf + 2.1), C.brass, Enum.Material.Metal)
	local title = B.surfaceText(plate, Enum.NormalId.Back, 40, C.gold, Enum.Font.Garamond)
	title.Size = UDim2.fromScale(0.9, 0.52)
	title.Position = UDim2.fromScale(0.05, 0.06)
	B.localize(title, "Text", "cellar_of", { name = ownerName })
	local state = title:Clone()
	state.Name = "DoorStateText"
	state.Size = UDim2.fromScale(0.9, 0.3)
	state.Position = UDim2.fromScale(0.05, 0.62)
	state.Parent = title.Parent
	-- aplice langa usa
	for _, sx in { -1, 1 } do
		sconce(decor, o * CFrame.new(sx * 5, 6.2, zf))
	end
	-- topiari in urne de alama
	for _, sx in { -1, 1 } do
		local b = o * CFrame.new(sx * 6.2, 0, zf - 1.6)
		V(decor, "UrnBase", b, 0, 0.3, 0.9, C.brassDark, Enum.Material.Metal, true)
		V(decor, "Urn", b, 0.3, 1.1, 1.3, C.brass, Enum.Material.Metal, true)
		V(decor, "UrnRim", b, 1.4, 0.12, 1.45, C.brassDark, Enum.Material.Metal)
		V(decor, "Soil", b, 1.36, 0.1, 1.2, h("3B2A1E"), Enum.Material.Ground)
		V(decor, "TopiaryStem", b, 1.4, 1.0, 0.18, C.walnut, Enum.Material.Wood)
		ball(decor, "Topiary", Vector3.new(1.9, 1.9, 1.9), b * CFrame.new(0, 3.2, 0), C.leaf, Enum.Material.LeafyGrass)
		ball(decor, "TopiaryTop", Vector3.new(1.1, 1.1, 1.1), b * CFrame.new(0, 4.6, 0), C.leaf, Enum.Material.LeafyGrass)
	end
	-- portrete pe peretele de intrare
	painting(decor, o * CFrame.new(-10.5, 6.2, zf - 0.15), PaintingsConfig.IntrareDreapta, { h("C9D8E0"), h("F1DCB8"), h("6E8B5E"), h("4F6B47"), h("3A4F36") })
	painting(decor, o * CFrame.new(10.5, 6.2, zf - 0.15), PaintingsConfig.IntrareStanga, { h("E8C9A0"), h("F6E2C4"), h("B07A4F"), h("7E5A3C"), h("5A3E2A") })

	-- ceas cu pendul (coltul stang)
	grandfatherClock(decor, o * CFrame.new(-HALF_W + 0.95, 0, zf - 4.5) * CFrame.Angles(0, math.rad(-90), 0))
end

------------------------------------------------------------------
-- Zona semineului: marmura, foc, tablou, biblioteci, fotolii, covor
------------------------------------------------------------------
local function armchair(parent: Instance, cf: CFrame)
	-- cf: centrul la podea, fata spre -Z
	local m = Instance.new("Model")
	m.Name = "Armchair"
	P(m, "Seat", Vector3.new(2.2, 1.0, 2.3), cf * CFrame.new(0, 0.75, 0), C.leather, Enum.Material.Leather, true)
	P(m, "Cushion", Vector3.new(2.0, 0.35, 1.9), cf * CFrame.new(0, 1.425, -0.1), C.leather, Enum.Material.Leather)
	P(m, "Back", Vector3.new(2.2, 2.3, 0.6), cf * CFrame.new(0, 1.75, 1.45), C.leather, Enum.Material.Leather, true)
	local backRoll = P(m, "BackRoll", Vector3.new(2.3, 0.6, 0.6), cf * CFrame.new(0, 2.9, 1.45), C.leather, Enum.Material.Leather)
	backRoll.Shape = Enum.PartType.Cylinder
	for _, sx in { -1, 1 } do
		P(m, "Arm", Vector3.new(0.55, 1.5, 2.9), cf * CFrame.new(sx * 1.375, 1.0, 0.3), C.leather, Enum.Material.Leather, true)
		local roll = P(m, "ArmRoll", Vector3.new(0.7, 0.7, 2.95), cf * CFrame.new(sx * 1.375, 1.85, 0.3), C.leather, Enum.Material.Leather)
		roll.Shape = Enum.PartType.Ball
		for _, sz in { -1, 1 } do
			ball(m, "Foot", Vector3.new(0.3, 0.3, 0.3), cf * CFrame.new(sx * 1.4, 0.15, 0.3 + sz * 1.2), C.walnutDark, Enum.Material.Wood)
		end
		-- capse de alama pe fata bratului
		for k = 0, 4 do
			ball(m, "Stud", Vector3.new(0.08, 0.08, 0.08), cf * CFrame.new(sx * 1.375, 0.45 + k * 0.28, -1.17), C.brass, Enum.Material.Metal)
		end
	end
	noQuery(m)
	m.Parent = parent
end

local function buildFireplace(decor: Instance, o: CFrame)
	local zb = -HALF_L -- fata peretelui din spate
	local f = Instance.new("Model")
	f.Name = "Fireplace"
	P(f, "Hearth", Vector3.new(8, 0.3, 2.4), o * CFrame.new(0, 0.15, zb + 1.2), C.marble, Enum.Material.Marble, true)
	-- cutia focului (inchisa la culoare, in fata peretelui)
	P(f, "Firebox", Vector3.new(4.6, 4.4, 0.4), o * CFrame.new(0, 2.5, zb + 0.2), C.soot, Enum.Material.Slate, true)
	P(f, "FireboxFloor", Vector3.new(4.6, 0.1, 1.2), o * CFrame.new(0, 0.35, zb + 0.6), h("2A1F1A"), Enum.Material.Slate)
	for _, sx in { -1, 1 } do
		P(f, "Jamb", Vector3.new(1.3, 4.7, 1.3), o * CFrame.new(sx * 2.95, 2.65, zb + 0.65), C.marble, Enum.Material.Marble, true)
		P(f, "JambBase", Vector3.new(1.5, 0.5, 1.5), o * CFrame.new(sx * 2.95, 0.55, zb + 0.75), C.marbleVein, Enum.Material.Marble)
		-- capra de alama (andiron)
		local andCF = o * CFrame.new(sx * 1.1, 0.4, zb + 0.9)
		P(f, "Andiron", Vector3.new(0.12, 0.5, 1.0), andCF * CFrame.new(0, 0.25, 0), C.soot, Enum.Material.Metal)
		ball(f, "AndironKnob", Vector3.new(0.3, 0.3, 0.3), andCF * CFrame.new(0, 0.7, -0.5), C.brass, Enum.Material.Metal)
	end
	P(f, "Lintel", Vector3.new(7.2, 1.1, 1.3), o * CFrame.new(0, 5.55, zb + 0.65), C.marble, Enum.Material.Marble, true)
	P(f, "Keystone", Vector3.new(1.0, 0.9, 0.1), o * CFrame.new(0, 5.55, zb + 1.35), C.marbleVein, Enum.Material.Marble)
	P(f, "Mantel", Vector3.new(8.2, 0.35, 1.9), o * CFrame.new(0, 6.275, zb + 0.95), C.marble, Enum.Material.Marble, true)
	-- busteni + jar
	for i, spec in { { -0.6, 0.62, 0.2 }, { 0.6, 0.62, -0.2 }, { 0, 0.95, 0.05 } } do
		local log = P(f, "Log" .. i, Vector3.new(2.4, 0.42, 0.42), o * CFrame.new(spec[1] * 0.3, spec[2], zb + 0.95) * CFrame.Angles(0, spec[3], 0), h("4A3022"), Enum.Material.Wood)
		log.Shape = Enum.PartType.Cylinder
	end
	local embers = P(f, "Embers", Vector3.new(2.6, 0.08, 0.9), o * CFrame.new(0, 0.44, zb + 0.95), h("FF7A2E"), Enum.Material.Neon)
	embers.CastShadow = false
	local fireCore = P(f, "FireCore", Vector3.new(2.2, 1.6, 0.6), o * CFrame.new(0, 1.6, zb + 0.95), C.flame, Enum.Material.Neon)
	fireCore.Transparency = 1
	fireCore.CastShadow = false
	local flames = Instance.new("ParticleEmitter")
	flames.Name = "Flames"
	flames.Texture = "rbxasset://textures/particles/fire_main.dds"
	flames.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, h("FFD27A")), ColorSequenceKeypoint.new(0.5, h("FF8A3C")), ColorSequenceKeypoint.new(1, h("B8401E")) })
	flames.LightEmission = 0.9
	flames.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.1) })
	flames.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	flames.Lifetime = NumberRange.new(0.5, 0.9)
	flames.Rate = 40
	flames.Speed = NumberRange.new(1.2, 2.2)
	flames.SpreadAngle = Vector2.new(12, 12)
	flames.EmissionDirection = Enum.NormalId.Top
	flames.Shape = Enum.ParticleEmitterShape.Box
	flames.Parent = fireCore
	local light = Instance.new("PointLight")
	light.Color = h("FFB36E")
	light.Range = 18
	light.Brightness = 1.4
	light.Shadows = true
	light.Parent = fireCore
	-- decor pe polita: sfesnice, ceas mic, carti
	for _, sx in { -1, 1 } do
		local base = o * CFrame.new(sx * 3.2, 6.45, zb + 0.9)
		V(f, "CandlestickBase", base, 0, 0.12, 0.45, C.brass, Enum.Material.Metal)
		V(f, "Candlestick", base, 0.12, 0.8, 0.12, C.brass, Enum.Material.Metal)
		V(f, "MantelCandle", base, 0.92, 0.55, 0.16, C.candle, Enum.Material.SmoothPlastic)
		neon(ball(f, "Flame", Vector3.new(0.12, 0.22, 0.12), base * CFrame.new(0, 1.6, 0), C.flame, Enum.Material.Neon))
	end
	local mc = o * CFrame.new(0, 6.45, zb + 0.8)
	P(f, "MantelClock", Vector3.new(1.3, 0.9, 0.5), mc * CFrame.new(0, 0.45, 0), C.walnutDark, Enum.Material.Wood)
	clockDial(f, mc * CFrame.new(0, 0.47, 0.25) * CFrame.Angles(0, math.pi, 0), 0.64, false)
	noQuery(f)
	f.Parent = decor

	-- tablou mare deasupra polite
	painting(decor, o * CFrame.new(0, 8.75, zb + 0.15) * CFrame.Angles(0, math.pi, 0), PaintingsConfig.Semineu, { h("8FA8B8"), h("F0D2A8"), h("7C8F5A"), h("566B44"), h("3E4E33") })

	-- biblioteci de o parte si de alta
	local rng = Random.new(42)
	for _, sx in { -1, 1 } do
		local bc = o * CFrame.new(sx * 8.6, 0, zb + 0.75) * CFrame.Angles(0, math.pi, 0)
		local m = Instance.new("Model")
		m.Name = "Bookcase"
		local W, H, D = 5, 8.8, 1.5
		for _, ex in { -1, 1 } do
			P(m, "Side", Vector3.new(0.3, H, D), bc * CFrame.new(ex * (W / 2 - 0.15), H / 2, 0), C.walnutDark, Enum.Material.Wood, true)
		end
		P(m, "Back", Vector3.new(W - 0.6, H - 0.5, 0.12), bc * CFrame.new(0, H / 2 + 0.2, D / 2 - 0.06), C.walnut, Enum.Material.Wood)
		P(m, "Plinth", Vector3.new(W - 0.6, 0.5, D - 0.1), bc * CFrame.new(0, 0.25, 0.05), C.walnutDark, Enum.Material.Wood, true)
		P(m, "Cornice", Vector3.new(W + 0.4, 0.4, D + 0.3), bc * CFrame.new(0, H + 0.2, -0.05), C.walnut, Enum.Material.Wood)
		for k = 0, 3 do
			local y = 0.5 + k * 2.05
			P(m, "Shelf", Vector3.new(W - 0.6, 0.12, D - 0.2), bc * CFrame.new(0, y + 0.06, 0), C.walnut, Enum.Material.Wood)
			books(m, bc * CFrame.new(0, y + 0.12, -0.05), W - 0.7, rng)
		end
		noQuery(m)
		m.Parent = decor
	end

	-- aplice pe peretele din spate, deasupra usilor spre scari
	for _, sx in { -1, 1 } do
		sconce(decor, o * CFrame.new(sx * 13.95, 9.6, zb) * CFrame.Angles(0, math.pi, 0)) -- deasupra placutei cu numele etajului
	end

	-- fotolii + masuta
	armchair(decor, o * CFrame.new(-3.4, 0, zb + 8) * CFrame.Angles(0, math.rad(-20), 0))
	armchair(decor, o * CFrame.new(3.4, 0, zb + 8) * CFrame.Angles(0, math.rad(20), 0))
	local tb = o * CFrame.new(0, 0, zb + 9.2)
	V(decor, "TableFoot", tb, 0, 0.15, 1.0, C.walnutDark, Enum.Material.Wood, true)
	V(decor, "TablePedestal", tb, 0.15, 1.8, 0.3, C.walnut, Enum.Material.Wood, true)
	V(decor, "TableTop", tb, 1.95, 0.15, 1.8, C.marble, Enum.Material.Marble, true)
	V(decor, "TableCandle", tb, 2.1, 0.5, 0.2, C.candle, Enum.Material.SmoothPlastic)
	neon(ball(decor, "Flame", Vector3.new(0.12, 0.22, 0.12), tb * CFrame.new(0, 2.72, 0), C.flame, Enum.Material.Neon))
	P(decor, "TableBook", Vector3.new(0.7, 0.14, 0.95), tb * CFrame.new(0.45, 2.17, 0.1) * CFrame.Angles(0, 0.4, 0), C.rugRed, Enum.Material.Fabric)

	B.rug(decor, o * CFrame.new(0, 0, zb + 7.5), 11, 7, C.navy, C.rugRed, 1)
end

------------------------------------------------------------------
-- Centru: masa lunga de degustare
------------------------------------------------------------------
local function buildCenter(decor: Instance, o: CFrame)
	B.rug(decor, o * CFrame.new(0, 0, 0), 8, 56, C.rugRed, C.navy, 6)
	local t = o * CFrame.new(0, 0, 0)
	local m = Instance.new("Model")
	m.Name = "TastingTable"
	P(m, "Top", Vector3.new(3.4, 0.25, 10), t * CFrame.new(0, 3.225, 0), C.marble, Enum.Material.Marble, true)
	P(m, "Apron", Vector3.new(3.0, 0.5, 9.6), t * CFrame.new(0, 2.85, 0), C.walnutDark, Enum.Material.Wood, true)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local legBase = t * CFrame.new(sx * 1.3, 0.1, sz * 4.5)
			V(m, "Leg", legBase, 0, 2.5, 0.32, C.walnut, Enum.Material.Wood, true)
			ball(m, "LegTurn", Vector3.new(0.48, 0.4, 0.48), legBase * CFrame.new(0, 1.0, 0), C.walnut, Enum.Material.Wood)
			ball(m, "Foot", Vector3.new(0.4, 0.25, 0.4), legBase * CFrame.new(0, 0.02, 0), C.brass, Enum.Material.Metal)
		end
	end
	-- sfesnic cu 3 brate
	local cb = t * CFrame.new(0, 3.35, 0)
	V(m, "CandelabraBase", cb, 0, 0.12, 0.6, C.brass, Enum.Material.Metal)
	V(m, "CandelabraStem", cb, 0.12, 1.1, 0.12, C.brass, Enum.Material.Metal)
	P(m, "CandelabraArm", Vector3.new(0.1, 0.1, 1.4), cb * CFrame.new(0, 1.2, 0), C.brass, Enum.Material.Metal)
	for _, dz in { -0.7, 0, 0.7 } do
		local tip = cb * CFrame.new(0, 1.25, dz)
		V(m, "Candle", tip, 0, 0.6, 0.15, C.candle, Enum.Material.SmoothPlastic)
		neon(ball(m, "Flame", Vector3.new(0.12, 0.22, 0.12), tip * CFrame.new(0, 0.72, 0), C.flame, Enum.Material.Neon))
	end
	-- clopot de sticla cu branza
	local cl = t * CFrame.new(0, 3.35, -4.2)
	V(m, "ClocheBoard", cl, 0, 0.12, 1.4, C.walnutLight, Enum.Material.Wood)
	local wedge = Instance.new("WedgePart")
	wedge.Size = Vector3.new(0.3, 0.45, 0.6)
	wedge.CFrame = cl * CFrame.new(0, 0.345, 0) * CFrame.Angles(0, 0.6, 0)
	wedge.Color = h("F2C35A")
	wedge.Material = Enum.Material.SmoothPlastic
	wedge.Anchored = true
	wedge.CanCollide = false
	wedge.Parent = m
	local dome = ball(m, "Cloche", Vector3.new(1.2, 1.5, 1.2), cl * CFrame.new(0, 0.12, 0), h("F4F1EA"), Enum.Material.Glass)
	dome.Transparency = 0.7
	dome.CastShadow = false
	ball(m, "ClocheKnob", Vector3.new(0.18, 0.18, 0.18), cl * CFrame.new(0, 0.9, 0), C.brass, Enum.Material.Metal)
	-- registru deschis + calimara
	local lg = t * CFrame.new(0.4, 3.35, 3)
	P(m, "LedgerL", Vector3.new(0.65, 0.08, 0.9), lg * CFrame.new(-0.33, 0.04, 0) * CFrame.Angles(0, 0, math.rad(4)), C.cream, Enum.Material.SmoothPlastic)
	P(m, "LedgerR", Vector3.new(0.65, 0.08, 0.9), lg * CFrame.new(0.33, 0.04, 0) * CFrame.Angles(0, 0, math.rad(-4)), C.cream, Enum.Material.SmoothPlastic)
	P(m, "LedgerCover", Vector3.new(1.4, 0.03, 0.96), lg * CFrame.new(0, -0.015, 0), C.leather, Enum.Material.Leather)
	V(m, "Inkwell", t * CFrame.new(-0.8, 3.35, 3.4), 0, 0.3, 0.3, C.soot, Enum.Material.Glass)
	-- locul unde se pregatesc platourile
	local spot = P(m, "BoardSpot", Vector3.new(2.4, 0.4, 1.6), o * B.BOARD_SPOT, C.marble, Enum.Material.SmoothPlastic)
	spot.Transparency = 1
	spot.CastShadow = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BoardPrompt"
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	B.localize(prompt, "ActionText", "prompt_board")
	B.localize(prompt, "ObjectText", "win_boards")
	prompt:AddTag("OwnerPrompt")
	prompt.Parent = spot
	noQuery(m)
	m.Parent = decor
end

------------------------------------------------------------------
-- API: camera completa
------------------------------------------------------------------
function B.buildRoom(model: Model, o: CFrame, ownerName: string)
	local shell = Instance.new("Folder")
	shell.Name = "Shell"
	shell.Parent = model
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = model

	-- podea de parchet
	P(shell, "Floor", Vector3.new(HALF_W * 2 + 2, 1, HALF_L * 2 + 2), o * CFrame.new(0, -0.5, 0), C.floor, Enum.Material.WoodPlanks, true)
	buildWalls(shell, o)
	buildEntrance(decor, o, ownerName)
	buildFireplace(decor, o)
	buildCenter(decor, o)
	chandelier(decor, o, -12)
	chandelier(decor, o, 12)

	-- placa cu numele pivnitei deasupra usii
	local sign = P(decor, "NameSign", Vector3.new(8.6, 1.3, 0.2), o * CFrame.new(0, 10.75, HALF_L - 0.1), C.walnutDark, Enum.Material.Wood)
	sign.CanQuery = false
	P(decor, "NameSignTrim", Vector3.new(8.9, 1.6, 0.1), o * CFrame.new(0, 10.75, HALF_L - 0.05), C.brass, Enum.Material.Metal).CanQuery = false
	local lbl = B.surfaceText(sign, Enum.NormalId.Front, 40, C.gold, Enum.Font.Garamond)
	B.localize(lbl, "Text", "cellar_of", { name = ownerName })

	-- praf auriu in aer
	return decor
end

------------------------------------------------------------------
-- Teme: zonele de zid, bolta si podea primesc alt material/culoare; mobila ramane
------------------------------------------------------------------
local ZONES: { [string]: string } = {
	BrickWall = "Pereti",
	EndWall = "Pereti",
	Lintel = "Pereti",
	Lunette = "Pereti",
	Vault = "Bolta",
	Floor = "Podea",
	Wainscot = "Panouri",
	PanelInset = "Insertii",
	Panel = "PanouriDeschise",
	Baseboard = "Cadre",
	ChairRail = "Cadre",
	Pilaster = "Cadre",
	Plinth = "Cadre",
	Capital = "Cadre",
	Rib = "Cadre",
	RidgeBeam = "Cadre",
	BrassBand = "Accent",
}
type Look = { culoare: Color3, material: Enum.Material }
local originals: { [Model]: { [BasePart]: Look } } = {}

function B.applyTheme(cellar: Model, themeId: string)
	B.themeFloors(cellar, themeId)
	local shell = cellar:FindFirstChild("Shell")
	if not shell or (cellar:GetAttribute("Theme") or UpgradesPlusConfig.DefaultTheme) == themeId then
		return
	end
	local def = UpgradesPlusConfig.ThemesById[themeId]
	local aspect = if def and def.aspect then def.aspect else {}
	local saved = originals[cellar]
	if not saved then
		saved = {}
		originals[cellar] = saved
		cellar.Destroying:Once(function()
			originals[cellar] = nil
		end)
	end
	for _, p in shell:GetChildren() do
		local zone = ZONES[p.Name]
		if zone and p:IsA("BasePart") then
			saved[p] = saved[p] or { culoare = p.Color, material = p.Material }
			local look = aspect[zone] or saved[p]
			p.Color = look.culoare
			p.Material = look.material
		end
	end
	B.tintLights(cellar, themeId)
	cellar:SetAttribute("Theme", themeId)
end

-- Etajele (FloorsBuilder): aceleasi zone, cu numele pieselor de acolo. Culoarea originala sta
-- in atribute, pentru ca etajele se reconstruiesc la cumparare.
local FLOOR_ZONES: { [string]: string } = {
	DeepWall = "Pereti",
	StairWall = "Pereti",
	StairEnd = "Pereti",
	StairOuter = "Pereti",
	GalleryWall = "Pereti",
	TowerWall = "Pereti",
	DeepVault = "Bolta",
	StairVault = "Bolta",
	DeepFloor = "Podea",
	GalleryFloor = "Podea",
	TowerLanding = "Podea",
	StairLanding = "Podea",
	Tread = "Podea",
	DeepRib = "Cadre",
	DeepPillar = "Cadre",
	DeepCapital = "Cadre",
	DeepPlinth = "Cadre",
	ArchRing = "Cadre",
	ArchJamb = "Cadre",
	Skirt = "Cadre",
	Sill = "Cadre",
	Timber = "Cadre",
	TieBeam = "Cadre",
	KingPost = "Cadre",
	Strut = "Cadre",
	GalleryBase = "Cadre",
	WallCornice = "Cadre",
	WallCorniceLip = "Cadre",
	WallSkirting = "Cadre",
	Slat = "Panouri",
	WallBacking = "Panouri",
	WallPost = "Insertii",
	WallRail = "Accent",
	WallSkirtingCap = "Accent",
	Handrail = "Accent",
}
-- Aerul fiecarei teme pe etaje: particule fine, ca tema sa se simta si acolo
local AIR: { [string]: { culoare: Color3, sus: number, rata: number } } = {
	EnchantedForest = { culoare = h("C6E87E"), sus = 0.05, rata = 14 },
	WhiteMarble = { culoare = h("FFE3A3"), sus = 0.02, rata = 12 },
	VolcanicObsidian = { culoare = h("FF8A3A"), sus = 0.5, rata = 18 },
	RoyalManor = { culoare = h("F3C969"), sus = 0.02, rata = 14 },
	NightGarden = { culoare = h("E6FF8A"), sus = 0.04, rata = 16 },
}
local ROOMS: { [string]: { cf: CFrame, size: Vector3 } } = {
	upperGallery = { cf = CFrame.new(0, 27, -14), size = Vector3.new(26, 8, 52) },
	basement = { cf = CFrame.new(10, -15, -24), size = Vector3.new(24, 7, 32) },
}

function B.themeFloors(cellar: Model, themeId: string)
	local floors = cellar:FindFirstChild("Floors")
	if not floors or floors:GetAttribute("Theme") == themeId then
		return
	end
	local def = UpgradesPlusConfig.ThemesById[themeId]
	local aspect = if def and def.aspect then def.aspect else {}
	for _, p in floors:GetDescendants() do
		local zone = FLOOR_ZONES[p.Name]
		if zone and p:IsA("BasePart") then
			if p:GetAttribute("ThemeC") == nil then
				p:SetAttribute("ThemeC", p.Color)
				p:SetAttribute("ThemeM", p.Material.Name)
			end
			local look = aspect[zone]
			if look then
				p.Color = look.culoare
				p.Material = look.material
			else
				p.Color = p:GetAttribute("ThemeC") :: Color3
				p.Material = (Enum.Material :: any)[p:GetAttribute("ThemeM")]
			end
		end
	end
	local origin = cellar:GetAttribute("Origin")
	local built = tostring(cellar:GetAttribute("Floors") or "")
	local air = AIR[themeId]
	for _, m in floors:GetChildren() do
		local old = m:FindFirstChild("ThemeAir")
		if old then
			old:Destroy()
		end
		local fdef = UpgradesPlusConfig.FloorsById[m.Name]
		local camp = if fdef then fdef.camp else nil
		local room = if camp then ROOMS[camp] else nil
		if air and room and camp and typeof(origin) == "CFrame" and string.find(built, camp, 1, true) then
			local box = P(m, "ThemeAir", room.size, origin * room.cf, C.cream, Enum.Material.SmoothPlastic)
			box.Transparency = 1
			box.CanCollide = false
			box.CanQuery = false
			box.CanTouch = false
			box.CastShadow = false
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(air.culoare)
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.18), NumberSequenceKeypoint.new(1, 0) })
			e.Transparency = NumberSequence.new(0.15)
			e.Lifetime = NumberRange.new(4, 7)
			e.Rate = air.rata
			e.Speed = NumberRange.new(0.2, 0.6)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Acceleration = Vector3.new(0, air.sus, 0)
			e.Shape = Enum.ParticleEmitterShape.Box
			e.Parent = box
		end
	end
	floors:SetAttribute("Theme", themeId)
end

-- Felinare si candelabre (focul din semineu ramane cald)
function B.tintLights(cellar: Model, themeId: string)
	local def = UpgradesPlusConfig.ThemesById[themeId]
	local glow = if def then def.lumina else nil
	for _, d in cellar:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Flame" then
			d.Color = if glow then glow.flacara else C.flame
		elseif d:IsA("PointLight") and d.Parent and (d.Parent.Name == "Flame" or d.Parent.Name == "LightCore") then
			d.Color = if glow then glow.lumina else C.light
		end
	end
end

-- Coroana de aur; cf = centrul bazei, s = scara
function B.crown(parent: Instance, cf: CFrame, s: number)
	local gold = h("E6B84E")
	V(parent, "CrownBand", cf, 0, 0.3 * s, 1.3 * s, gold, Enum.Material.Metal)
	V(parent, "CrownVelvet", cf, 0.3 * s, 0.06 * s, 1.05 * s, C.velvet, Enum.Material.Fabric)
	for i = 0, 5 do
		local at = cf * CFrame.Angles(0, i * math.pi / 3, 0) * CFrame.new(0, 0.36 * s, 0.58 * s)
		P(parent, "CrownPoint", Vector3.new(0.4, 0.4, 0.08) * s, at * CFrame.Angles(0, 0, math.rad(45)), gold, Enum.Material.Metal)
		ball(parent, "CrownPearl", Vector3.one * 0.15 * s, at * CFrame.new(0, 0.33 * s, 0), C.cream, Enum.Material.SmoothPlastic)
	end
end

-- Patron VIP: firma de la usa si cea din interior devin aurii
function B.setVip(cellar: Model)
	local decor = cellar:FindFirstChild("Decor")
	if not decor or cellar:GetAttribute("VIP") then
		return
	end
	cellar:SetAttribute("VIP", true)
	local ink = h("2A170D")
	for _, p in decor:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == "FrontSign" or p.Name == "NameSign" then
			p.Color = h("E2B24A")
			p.Material = Enum.Material.SmoothPlastic
			p.Reflectance = 0.12
			for _, l in p:GetDescendants() do
				if l:IsA("SurfaceGui") then
					-- foaie de aur: ramane aurie si in umbra fatadei
					l.LightInfluence = 0.3
					local foil = Instance.new("Frame")
					foil.Name = "Gold"
					foil.Size = UDim2.fromScale(1, 1)
					foil.BackgroundColor3 = Color3.new(1, 1, 1)
					foil.BorderSizePixel = 0
					foil.ZIndex = 0
					local shade = Instance.new("UIGradient")
					shade.Rotation = 75
					shade.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, h("F8D77C")), ColorSequenceKeypoint.new(0.5, h("E3A93A")), ColorSequenceKeypoint.new(1, h("B97A1E")) })
					shade.Parent = foil
					foil.Parent = l
				elseif l:IsA("TextLabel") then
					if l.Name == "DoorStateText" then
						-- culoarea usii (rosu / verde) ramane lizibila pe fond inchis
						l.BackgroundColor3 = ink
						l.BackgroundTransparency = 0
						l.Size = UDim2.fromScale(0.5, 0.32)
						l.Position = UDim2.fromScale(0.25, 0.61)
						local corner = Instance.new("UICorner")
						corner.CornerRadius = UDim.new(0.3, 0)
						corner.Parent = l
					else
						l.TextColor3 = ink
					end
				end
			end
			if p.Name == "FrontSign" then
				local m = Instance.new("Model")
				m.Name = "VipCrown"
				B.crown(m, p.CFrame * CFrame.new(0, p.Size.Y / 2 + 0.18, 0), 1)
				noQuery(m)
				m.Parent = decor
			end
		elseif p.Name == "FrontSignTrim" or p.Name == "NameSignTrim" then
			p.Color = C.walnutDark
			p.Material = Enum.Material.Wood
		end
	end
end

-- Rosu = incuiat, verde = descuiat (felinare, placuta, prompt, coliziune)
function B.setDoorState(cellar: Model, open: boolean)
	cellar:SetAttribute("DoorOpen", open)
	local color = if open then h("7BD66B") else h("E2503F")
	for _, d in cellar:GetDescendants() do
		if d.Name == "DoorLamp" and d:IsA("BasePart") then
			d.Color = color
		elseif d.Name == "DoorLeaf" and d:IsA("BasePart") then
			d.CanCollide = not open
		elseif d.Name == "DoorStateText" and d:IsA("TextLabel") then
			d.TextColor3 = color
			B.localize(d, "Text", if open then "door_open_sign" else "door_locked_sign")
		elseif d.Name == "DoorPrompt" then
			B.localize(d, "ActionText", if open then "prompt_lock" else "prompt_unlock")
		end
	end
end

-- Matura de nuiele; cf = locul de prindere, coada de-a lungul Y
function B.buildBroom(cf: CFrame, color: Color3, gold: boolean?): Model
	local m = Instance.new("Model")
	m.Name = "Broom"
	local shine = h("FFC53A")
	local handle = V(m, "Handle", cf, -1.2, 4.4, 0.16, if gold then shine else C.walnutLight, if gold then Enum.Material.SmoothPlastic else Enum.Material.Wood)
	V(m, "Binding", cf, 3.0, 0.35, 0.42, C.rugRed, Enum.Material.Fabric)
	local rng = Random.new(5)
	for i = 1, 14 do
		local a = i * 2.4
		local r = 0.04 + (i % 4) * 0.05
		P(m, "Twig", Vector3.new(0.09, 1.5, 0.09), cf * CFrame.new(math.cos(a) * r, 3.9, math.sin(a) * r) * CFrame.Angles(rng:NextNumber(-0.22, 0.22), 0, rng:NextNumber(-0.22, 0.22)), if gold then shine else color, if gold then Enum.Material.SmoothPlastic else Enum.Material.Wood)
	end
	if gold then
		local e = Instance.new("ParticleEmitter")
		e.Name = "GoldGlints"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(h("FFE08A"))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.45), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.3, 0.6)
		e.Rate = 45
		e.Speed = NumberRange.new(0.5, 1.5)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Parent = handle
		-- dara aurie la lovire (X-ul cilindrului e de-a lungul cozii, nuielele la capatul +X)
		local tip, mid = Instance.new("Attachment"), Instance.new("Attachment")
		tip.Position = Vector3.new(2.5, 0, 0)
		mid.Position = Vector3.new(0.7, 0, 0)
		tip.Parent = handle
		mid.Parent = handle
		local trail = Instance.new("Trail")
		trail.Name = "GoldTrail"
		trail.Attachment0 = tip
		trail.Attachment1 = mid
		trail.Color = ColorSequence.new(h("FFF0B8"), h("F0A92E"))
		trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) })
		trail.WidthScale = NumberSequence.new(1, 0.15)
		trail.LightEmission = 0.8
		trail.LightInfluence = 0
		trail.Lifetime = 0.28
		trail.FaceCamera = true
		trail.Parent = handle
	end
	noQuery(m)
	return m
end

------------------------------------------------------------------
-- API: rafturi
------------------------------------------------------------------
function B.shelfCFrame(o: CFrame, raftIndex: number): CFrame
	local side = if raftIndex % 2 == 1 then -1 else 1
	local turn = CFrame.Angles(0, if side == -1 then math.rad(-90) else math.rad(90), 0)
	if raftIndex > GameConfig.MaxShelves then
		-- 9-10 in Galerie, 11-12 in Crama
		local up = raftIndex <= GameConfig.MaxShelves + 2
		local g, b = CellarSpace.Gallery, CellarSpace.Basement
		local half = (if up then g.half else b.half) - 0.4 - B.SHELF_DEPTH / 2
		return o * CFrame.new((if up then 0 else b.x) + side * half, if up then g.y else b.y, if up then -4 else -17.5) * turn
	end
	local row = math.ceil(raftIndex / 2)
	local z = B.SHELF_Z[row] or B.SHELF_Z[#B.SHELF_Z]
	local x = side * (HALF_W - 0.4 - B.SHELF_DEPTH / 2)
	return o * CFrame.new(x, 0, z) * turn
end

function B.slotCFrame(o: CFrame, raftIndex: number, slotIndex: number): CFrame
	local cf = B.shelfCFrame(o, raftIndex)
	local offset = (slotIndex - (GameConfig.SlotsPerShelf + 1) / 2) * B.SLOT_SPACING
	return cf * CFrame.new(offset, B.BOARD_Y, -0.1)
end

-- Dulap-raft de nuc: soclu, usi jos cu manere de alama, polita principala cu bara de alama,
-- polita de sus cu carti, cornisa dubla, placuta gravata.
function B.buildShelf(parent: Instance, o: CFrame, raftIndex: number): Model
	local m = Instance.new("Model")
	m.Name = "Shelf" .. raftIndex
	local cf = B.shelfCFrame(o, raftIndex)
	local L, D = B.SHELF_LEN, B.SHELF_DEPTH
	local inner = L - 0.8
	for _, ex in { -1, 1 } do
		P(m, "Side", Vector3.new(0.4, 9.6, D), cf * CFrame.new(ex * (L / 2 - 0.2), 4.8, 0), C.walnutDark, Enum.Material.Wood, true)
	end
	P(m, "Plinth", Vector3.new(inner, 0.6, D - 0.2), cf * CFrame.new(0, 0.3, 0.1), C.walnutDark, Enum.Material.Wood, true)
	P(m, "Back", Vector3.new(inner, 9.0, 0.2), cf * CFrame.new(0, 5.1, D / 2 - 0.1), C.walnut, Enum.Material.Wood, true)
	-- usi de dulap
	for _, ex in { -1, 1 } do
		local dcf = cf * CFrame.new(ex * inner / 4, 1.25, -D / 2 + 0.06)
		P(m, "CabinetDoor", Vector3.new(inner / 2 - 0.04, 1.3, 0.12), dcf, C.walnut, Enum.Material.Wood, true)
		P(m, "DoorPanel", Vector3.new(inner / 2 - 0.9, 0.8, 0.05), dcf * CFrame.new(0, 0, -0.085), C.walnutLight, Enum.Material.Wood)
		ball(m, "Knob", Vector3.new(0.18, 0.18, 0.18), dcf * CFrame.new(ex * (inner / 4 - 0.6), 0, -0.13), C.brass, Enum.Material.Metal)
	end
	-- polita principala
	P(m, "Board", Vector3.new(inner, 0.3, D - 0.2), cf * CFrame.new(0, B.BOARD_Y - 0.15, 0.1), C.walnut, Enum.Material.Wood, true)
	P(m, "BoardLip", Vector3.new(inner, 0.12, 0.12), cf * CFrame.new(0, B.BOARD_Y - 0.06, -D / 2 + 0.06), C.brass, Enum.Material.Metal)
	-- polita de sus cu carti
	P(m, "TopBoard", Vector3.new(inner, 0.22, D - 0.6), cf * CFrame.new(0, 8.2, 0.3), C.walnut, Enum.Material.Wood)
	books(m, cf * CFrame.new(0, 8.31, 0.35), inner - 0.4, Random.new(raftIndex * 17))
	-- cornisa
	P(m, "Cornice", Vector3.new(L + 0.5, 0.3, D + 0.4), cf * CFrame.new(0, 9.75, -0.2), C.walnut, Enum.Material.Wood)
	P(m, "CorniceTop", Vector3.new(L + 0.8, 0.18, D + 0.6), cf * CFrame.new(0, 9.99, -0.3), C.walnutDark, Enum.Material.Wood)
	-- placuta de alama gravata
	local plaque = P(m, "Plaque", Vector3.new(2.0, 0.55, 0.04), cf * CFrame.new(0, 1.25, -D / 2 - 0.1), C.brass, Enum.Material.Metal)
	local lbl = B.surfaceText(plaque, Enum.NormalId.Front, 60, C.walnutDark, Enum.Font.Garamond)
	B.localize(lbl, "Text", "shelf_n", { n = raftIndex })
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Board" then
			d.CanQuery = false
		end
	end
	m.Parent = parent
	return m
end

-- Golf blocat: stalpi de alama cu cordon de catifea + placuta "Raft nou" cu prompt
function B.buildLockedBay(parent: Instance, o: CFrame, raftIndex: number, cost: number): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "UpgradeSign"
	local cf = B.shelfCFrame(o, raftIndex)
	local L = B.SHELF_LEN
	for _, ex in { -1, 1 } do
		local sb = cf * CFrame.new(ex * (L / 2 - 1.2), 0, -1.2)
		V(m, "StanchionBase", sb, 0, 0.12, 0.8, C.brass, Enum.Material.Metal, true)
		V(m, "Stanchion", sb, 0.12, 2.6, 0.16, C.brass, Enum.Material.Metal, true)
		ball(m, "StanchionTop", Vector3.new(0.32, 0.32, 0.32), sb * CFrame.new(0, 2.85, 0), C.brass, Enum.Material.Metal)
	end
	local rope = P(m, "VelvetRope", Vector3.new(L - 2.4, 0.18, 0.18), cf * CFrame.new(0, 2.45, -1.2), C.velvet, Enum.Material.Fabric)
	rope.Shape = Enum.PartType.Cylinder
	-- pupitru cu placuta
	local ec = cf * CFrame.new(0, 0, -2.6)
	V(m, "LecternBase", ec, 0, 0.12, 0.9, C.brass, Enum.Material.Metal, true)
	V(m, "LecternPole", ec, 0.12, 2.6, 0.14, C.brass, Enum.Material.Metal, true)
	local board = P(m, "Board", Vector3.new(2.6, 1.5, 0.12), ec * CFrame.new(0, 3.2, 0) * CFrame.Angles(math.rad(-20), 0, 0), C.walnutDark, Enum.Material.Wood)
	local face = P(m, "Face", Vector3.new(2.3, 1.2, 0.03), board.CFrame * CFrame.new(0, 0, -0.075), C.cream, Enum.Material.SmoothPlastic)
	local lbl = B.surfaceText(face, Enum.NormalId.Front, 60, C.walnutDark, Enum.Font.Garamond)
	B.localize(lbl, "Text", "new_shelf_sign", { cost = cost })
	noQuery(m)
	m.Parent = parent
	return m, board
end

return B
