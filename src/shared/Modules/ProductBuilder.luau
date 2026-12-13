--!strict
-- Construieste procedural modelul 3D al unui produs (folosit de server si pentru "ghost" pe client)
local ItemsConfig = require(script.Parent.Parent.Config.ItemsConfig)
local Theme = require(script.Parent.Parent.Theme)

local ProductBuilder = {}

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- cilindrii Roblox au axa pe X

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

local function cyl(model: Model, name: string, height: number, diameter: number, center: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(model, name, Vector3.new(height, diameter, diameter), center * UPRIGHT, color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = part(model, name, size, cf, color, material)
	p.Shape = Enum.PartType.Ball
	return p
end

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

	local w, h = size.X, size.Y
	local mid = baseCF * CFrame.new(0, h / 2, 0)
	local c1, c2 = def.culoare, def.culoareSecundara

	if def.forma == "Roata" then
		cyl(model, "Body", h * 0.92, w, mid, c1, Enum.Material.Sand)
		cyl(model, "RindTop", h * 0.06, w * 0.96, baseCF * CFrame.new(0, h * 0.97, 0), c2, Enum.Material.SmoothPlastic)
		cyl(model, "RindBottom", h * 0.06, w * 0.96, baseCF * CFrame.new(0, h * 0.03, 0), c2, Enum.Material.SmoothPlastic)
		cyl(model, "Stamp", h * 0.02, w * 0.35, baseCF * CFrame.new(0, h * 1.0, 0), Theme.Cupru, Enum.Material.Fabric)
	elseif def.forma == "Borcan" then
		cyl(model, "Body", h * 0.78, w, baseCF * CFrame.new(0, h * 0.39, 0), c1, Enum.Material.Glass).Transparency = 0.15
		cyl(model, "Lid", h * 0.1, w * 0.86, baseCF * CFrame.new(0, h * 0.83, 0), c2, Enum.Material.Metal)
		ball(model, "Cloth", Vector3.new(w * 1.05, h * 0.18, w * 1.05), baseCF * CFrame.new(0, h * 0.9, 0), Theme.Pergament, Enum.Material.Fabric)
		cyl(model, "Twine", h * 0.05, w * 0.9, baseCF * CFrame.new(0, h * 0.86, 0), Theme.Stejar, Enum.Material.Fabric)
	elseif def.forma == "Sticla" then
		cyl(model, "Body", h * 0.6, w, baseCF * CFrame.new(0, h * 0.3, 0), c1, Enum.Material.Glass).Transparency = 0.2
		ball(model, "Shoulder", Vector3.new(w, h * 0.22, w), baseCF * CFrame.new(0, h * 0.6, 0), c1, Enum.Material.Glass).Transparency = 0.2
		cyl(model, "Neck", h * 0.25, w * 0.32, baseCF * CFrame.new(0, h * 0.78, 0), c2, Enum.Material.Glass)
		cyl(model, "Cork", h * 0.1, w * 0.3, baseCF * CFrame.new(0, h * 0.95, 0), Color3.fromHex("B08A5A"), Enum.Material.Wood)
		cyl(model, "Label", h * 0.22, w * 1.02, baseCF * CFrame.new(0, h * 0.3, 0), Theme.Pergament, Enum.Material.Fabric)
	elseif def.forma == "Butoi" then
		cyl(model, "Body", h, w, mid, c2, Enum.Material.WoodPlanks)
		ball(model, "Belly", Vector3.new(w * 1.08, h * 0.75, w * 1.08), mid, c2, Enum.Material.WoodPlanks)
		cyl(model, "BandTop", h * 0.07, w * 1.04, baseCF * CFrame.new(0, h * 0.82, 0), Theme.Cupru, Enum.Material.Metal)
		cyl(model, "BandBottom", h * 0.07, w * 1.04, baseCF * CFrame.new(0, h * 0.18, 0), Theme.Cupru, Enum.Material.Metal)
		cyl(model, "Top", h * 0.03, w * 0.92, baseCF * CFrame.new(0, h, 0), c1, Enum.Material.Wood)
	else -- Pachet: caș in frunze
		ball(model, "Body", Vector3.new(w * 0.85, h * 0.8, w * 0.85), baseCF * CFrame.new(0, h * 0.42, 0), c1, Enum.Material.Sand)
		for i = 0, 4 do
			local a = i * (math.pi * 2 / 5)
			local leaf = ball(
				model,
				"Leaf",
				Vector3.new(w * 0.22, h * 0.75, w * 0.55),
				baseCF * CFrame.Angles(0, a, 0) * CFrame.new(w * 0.32, h * 0.42, 0) * CFrame.Angles(0, 0, math.rad(18)),
				c2,
				Enum.Material.Grass
			)
			leaf.Name = "Leaf" .. i
		end
		cyl(model, "Twine", h * 0.08, w * 0.9, baseCF * CFrame.new(0, h * 0.5, 0), Theme.Stejar, Enum.Material.Fabric)
	end

	model:SetAttribute("ItemId", itemId)
	return model
end

-- Face modelul semi-transparent (ghost pentru preview)
function ProductBuilder.ghostify(model: Model, tint: Color3?)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Name ~= "Root" then
				d.Transparency = 0.55
				d.Material = Enum.Material.ForceField
				if tint then
					d.Color = tint
				end
			end
			d.CanQuery = false
			d.CastShadow = false
		end
	end
end

return ProductBuilder
