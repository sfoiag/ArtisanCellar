--!strict
-- Construieste procedural modelele 3D ale produselor (server: modelul real; client: ghost / preview).
-- Reguli anti z-fighting: nicio fata vizibila nu e coplanara cu alta orientata la fel
-- (straturile sunt decalate cu >= 0.01 si ascunse unul in altul).
local ItemsConfig = require(script.Parent.Parent.Config.ItemsConfig)

local ProductBuilder = {}

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- cilindrii Roblox au axa pe X
local GLASS = Color3.fromHex("DCEBE6")
local PAPER = Color3.fromHex("F5ECD7")
local BRASS = Color3.fromHex("B08D57")
local BOARD = Color3.fromHex("8A5A3A")

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- cilindru vertical: inaltime h, diametru d, cu baza la y0 (relativ la baseCF)
local function vcyl(model: Model, name: string, base: CFrame, y0: number, h: number, d: number, color: Color3, material: Enum.Material?): Part
	local p = part(model, name, Vector3.new(h, d, d), base * CFrame.new(0, y0 + h / 2, 0) * UPRIGHT, color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(model, name, size, cf, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

-- Eticheta de hartie pe fata produsului (-Z), cu chenar si banda colorata
local function label(model: Model, base: CFrame, y: number, z: number, w: number, h: number, accent: Color3)
	local p = part(model, "Label", Vector3.new(w, h, 0.03), base * CFrame.new(0, y, z), PAPER, Enum.Material.SmoothPlastic)
	p.CastShadow = false
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(200, math.floor(200 * h / w))
	sg.LightInfluence = 1
	sg.Parent = p
	local border = Instance.new("Frame")
	border.Size = UDim2.fromScale(0.88, 0.82)
	border.Position = UDim2.fromScale(0.06, 0.09)
	border.BackgroundTransparency = 1
	border.Parent = sg
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromHex("6E472B")
	stroke.Thickness = 3
	stroke.Parent = border
	local band = Instance.new("Frame")
	band.Size = UDim2.fromScale(0.88, 0.26)
	band.Position = UDim2.fromScale(0.06, 0.37)
	band.BackgroundColor3 = accent
	band.BorderSizePixel = 0
	band.Parent = sg
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromScale(0.16, 0.16 * w / h)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.BackgroundColor3 = Color3.fromHex("B08D57")
	dot.BorderSizePixel = 0
	dot.Parent = sg
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = dot
end

------------------------------------------------------------------
-- Forme
------------------------------------------------------------------
local function buildJar(model: Model, def: any, base: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	local bodyH = h * 0.76
	local glass = vcyl(model, "Glass", base, 0, bodyH, w, GLASS, Enum.Material.Glass)
	glass.Transparency = 0.55
	glass.CastShadow = false
	-- continut (in interiorul sticlei)
	local fillH = bodyH * 0.86
	local fill = vcyl(model, "Fill", base, 0.03, fillH, w * 0.88, def.culoare, Enum.Material.SmoothPlastic)
	if def.id == "Pickles" then
		fill.Transparency = 0.35
		fill.Color = Color3.fromHex("C9C77A")
		for i = 0, 4 do
			local a = i * (math.pi * 2 / 5)
			local x, z = math.cos(a) * w * 0.22, math.sin(a) * w * 0.22
			local pk = part(model, "Pickle", Vector3.new(fillH * 0.82, w * 0.2, w * 0.2), base * CFrame.new(x, 0.05 + fillH * 0.45, z) * UPRIGHT * CFrame.Angles(math.rad(6 * (i - 2)), 0, 0), def.culoare, Enum.Material.SmoothPlastic)
			pk.Shape = Enum.PartType.Cylinder
		end
		local dill = part(model, "Dill", Vector3.new(0.06, fillH * 0.7, 0.06), base * CFrame.new(0, 0.05 + fillH * 0.4, 0) * CFrame.Angles(0, 0, math.rad(8)), Color3.fromHex("3E5E2A"))
		dill.CastShadow = false
	elseif def.id == "StrawberryJam" then
		for i = 0, 5 do
			local a = i * (math.pi * 2 / 6) + 0.4
			ball(model, "Berry", Vector3.one * w * 0.2, base * CFrame.new(math.cos(a) * w * 0.3, 0.1 + fillH * (0.3 + (i % 3) * 0.2), math.sin(a) * w * 0.3), Color3.fromHex("D8434B"))
		end
	elseif def.id == "Honey" then
		fill.Transparency = 0.15
		part(model, "Comb", Vector3.new(w * 0.12, fillH * 0.6, w * 0.45), base * CFrame.new(w * 0.05, 0.05 + fillH * 0.4, 0) * CFrame.Angles(0, math.rad(30), math.rad(6)), Color3.fromHex("F2C14E"), Enum.Material.SmoothPlastic)
	end
	-- buza, capac, panza, sfoara
	vcyl(model, "Rim", base, bodyH - 0.02, h * 0.05, w * 0.8, GLASS, Enum.Material.Glass).Transparency = 0.4
	local lidY = bodyH + h * 0.02
	vcyl(model, "Lid", base, lidY, h * 0.07, w * 0.86, def.culoareSecundara, Enum.Material.Metal)
	local clothTop = lidY + h * 0.07
	vcyl(model, "ClothSkirt", base, lidY - h * 0.05, h * 0.11, w * 0.96, def.culoareAccent, Enum.Material.Fabric)
	vcyl(model, "Cloth", base, clothTop - 0.005, h * 0.03, w * 1.06, def.culoareAccent, Enum.Material.Fabric)
	vcyl(model, "Twine", base, lidY - h * 0.01, h * 0.025, w * 0.99, Color3.fromHex("C9A86A"), Enum.Material.Fabric)
	if def.id == "Honey" then
		-- lingurita de miere pe capac
		local dipCF = base * CFrame.new(0, clothTop + h * 0.05, 0) * CFrame.Angles(0, math.rad(25), math.rad(90))
		local stick = part(model, "Dipper", Vector3.new(w * 0.9, 0.08, 0.08), dipCF, Color3.fromHex("A0703F"), Enum.Material.Wood)
		stick.Shape = Enum.PartType.Cylinder
		ball(model, "DipperHead", Vector3.new(0.22, 0.22, 0.22), dipCF * CFrame.new(w * 0.45, 0, 0), Color3.fromHex("A0703F"), Enum.Material.Wood)
	end
	label(model, base, bodyH * 0.46, -(w / 2 + 0.03), w * 0.56, bodyH * 0.34, def.culoareAccent)
end

local function buildBottle(model: Model, def: any, base: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	local bodyH = h * 0.56
	local glass = vcyl(model, "Glass", base, 0, bodyH, w, GLASS, Enum.Material.Glass)
	glass.Transparency = 0.5
	glass.CastShadow = false
	vcyl(model, "Fill", base, 0.03, bodyH * 0.9, w * 0.86, def.culoare, Enum.Material.SmoothPlastic)
	local shoulder = ball(model, "Shoulder", Vector3.new(w, h * 0.2, w), base * CFrame.new(0, bodyH, 0), GLASS, Enum.Material.Glass)
	shoulder.Transparency = 0.5
	shoulder.CastShadow = false
	ball(model, "ShoulderFill", Vector3.new(w * 0.86, h * 0.16, w * 0.86), base * CFrame.new(0, bodyH - 0.02, 0), def.culoare)
	local neck = vcyl(model, "Neck", base, bodyH + h * 0.06, h * 0.24, w * 0.32, GLASS, Enum.Material.Glass)
	neck.Transparency = 0.45
	vcyl(model, "NeckFill", base, bodyH + h * 0.05, h * 0.16, w * 0.26, def.culoare)
	local capY = bodyH + h * 0.28
	vcyl(model, "Cap", base, capY, h * 0.09, w * 0.38, def.culoareSecundara, Enum.Material.Wood)
	ball(model, "Seal", Vector3.new(w * 0.44, h * 0.05, w * 0.44), base * CFrame.new(0, capY + h * 0.02, 0), Color3.fromHex("8E2A22"), Enum.Material.SmoothPlastic)
	vcyl(model, "Bow", base, bodyH + h * 0.12, h * 0.03, w * 0.36, Color3.fromHex("C9A86A"), Enum.Material.Fabric)
	label(model, base, bodyH * 0.5, -(w / 2 + 0.03), w * 0.62, bodyH * 0.42, def.culoareAccent)
end

local function buildWheel(model: Model, def: any, base: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	local boardH = 0.14
	-- platou de lemn
	part(model, "Board", Vector3.new(w * 1.22, boardH, w * 1.22), base * CFrame.new(0, boardH / 2, 0), BOARD, Enum.Material.Wood)
	local wheelH = h - boardH
	local wheelD = w * 0.92
	vcyl(model, "Rind", base * CFrame.new(-w * 0.04, 0, w * 0.04), boardH, wheelH, wheelD, def.culoareSecundara, Enum.Material.SmoothPlastic)
	-- sigiliu pe capac
	vcyl(model, "Stamp", base * CFrame.new(-w * 0.04, 0, w * 0.04), boardH + wheelH, 0.03, wheelD * 0.34, def.culoareAccent, Enum.Material.SmoothPlastic)
	-- felie taiata asezata in fata (se vede pasta)
	local sliceL, sliceH = w * 0.42, wheelH * 0.85
	local slice = Instance.new("WedgePart")
	slice.Name = "Slice"
	slice.Size = Vector3.new(w * 0.22, sliceH, sliceL)
	slice.CFrame = base * CFrame.new(w * 0.4, boardH + sliceH / 2 + 0.005, -w * 0.38) * CFrame.Angles(0, math.rad(-55), 0)
	slice.Color = def.culoare
	slice.Material = Enum.Material.SmoothPlastic
	slice.Anchored = true
	slice.CanCollide = false
	slice.CanTouch = false
	slice.Parent = model
	if def.id == "TruffleWheel" then
		local rng = Random.new(7)
		for i = 1, 14 do
			local a = rng:NextNumber(0, math.pi * 2)
			local y = boardH + rng:NextNumber(0.15, 0.85) * wheelH
			local r = wheelD / 2
			ball(model, "Truffle" .. i, Vector3.one * 0.14, base * CFrame.new(-w * 0.04 + math.cos(a) * r, y, w * 0.04 + math.sin(a) * r), Color3.fromHex("1A1412"))
		end
	end
end

local function buildCask(model: Model, def: any, base: CFrame, size: Vector3)
	local L, h, dpt = size.X, size.Y, size.Z
	local D = math.min(h * 0.8, dpt * 0.9)
	local cy = h - D / 2 - 0.02
	-- suport (leagan) de lemn
	for _, sx in { -1, 1 } do
		part(model, "Cradle", Vector3.new(0.22, cy, dpt * 0.9), base * CFrame.new(sx * L * 0.3, cy / 2, 0), Color3.fromHex("5A3A24"), Enum.Material.Wood)
	end
	local axis = base * CFrame.new(0, cy, 0)
	local body = part(model, "Staves", Vector3.new(L * 0.9, D, D), axis, def.culoareSecundara, Enum.Material.Wood)
	body.Shape = Enum.PartType.Cylinder
	ball(model, "Belly", Vector3.new(L * 0.78, D * 1.07, D * 1.07), axis, def.culoareSecundara, Enum.Material.Wood)
	for _, bx in { -0.4, -0.22, 0.22, 0.4 } do
		local band = part(model, "Hoop", Vector3.new(0.07, D * 1.04 + (if math.abs(bx) < 0.3 then D * 0.05 else 0), D * 1.04 + (if math.abs(bx) < 0.3 then D * 0.05 else 0)), axis * CFrame.new(bx * L, 0, 0), Color3.fromHex("3A3530"), Enum.Material.Metal)
		band.Shape = Enum.PartType.Cylinder
	end
	-- capac frontal + robinet de alama
	local headCF = axis * CFrame.new(-L * 0.45 - 0.01, 0, 0)
	local head = part(model, "Head", Vector3.new(0.02, D * 0.9, D * 0.9), headCF, Color3.fromHex("8A5A3A"), Enum.Material.Wood)
	head.Shape = Enum.PartType.Cylinder
	local tap = part(model, "Tap", Vector3.new(0.3, 0.12, 0.12), headCF * CFrame.new(-0.16, -D * 0.25, 0), BRASS, Enum.Material.Metal)
	tap.Shape = Enum.PartType.Cylinder
	part(model, "TapHandle", Vector3.new(0.06, 0.2, 0.06), headCF * CFrame.new(-0.22, -D * 0.25 + 0.14, 0), BRASS, Enum.Material.Metal)
	-- placuta de alama pe fata
	part(model, "Plaque", Vector3.new(L * 0.26, D * 0.18, 0.03), axis * CFrame.new(0, 0, -(D * 1.07) / 2 - 0.02), def.culoareAccent, Enum.Material.Metal)
end

------------------------------------------------------------------
-- Construieste modelul cu baza (Root) la `baseCF` (centru jos). scale = marimeMultiplicator
function ProductBuilder.build(itemId: string, baseCF: CFrame, scale: number?): Model
	local def = ItemsConfig.ById[itemId]
	assert(def, "Produs necunoscut: " .. itemId)
	local s = scale or 1
	local size = def.marime * s
	local model = Instance.new("Model")
	model.Name = itemId

	local root = part(model, "Root", size, baseCF * CFrame.new(0, size.Y / 2, 0), def.culoare)
	root.Transparency = 1
	root.CastShadow = false
	model.PrimaryPart = root

	if def.forma == "Borcan" then
		buildJar(model, def, baseCF, size)
	elseif def.forma == "Sticla" then
		buildBottle(model, def, baseCF, size)
	elseif def.forma == "Butoi" then
		buildCask(model, def, baseCF, size)
	else
		buildWheel(model, def, baseCF, size)
	end

	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanTouch = false
			d.CanCollide = false
			d.Anchored = true
		end
	end
	model:SetAttribute("ItemId", itemId)
	return model
end

-- Face modelul semi-transparent (ghost pentru preview)
function ProductBuilder.ghostify(model: Model, tint: Color3?)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name ~= "Root" then
				d.Transparency = 0.6
				d.Material = Enum.Material.ForceField
				if tint then
					d.Color = tint
				end
			end
			d.CanQuery = false
			d.CastShadow = false
		elseif d:IsA("SurfaceGui") then
			d.Enabled = false
		end
	end
end

return ProductBuilder
