--!strict
-- Platou 3D "old money": tava ovala (lemn / marmura / alama, dupa raritate), produsele comenzii
-- si garnituri (struguri, biscuiti, smochine, nuci, rozmarin). Fata platoului e spre -Z.
local Shared = script.Parent.Parent
local BoardsConfig = require(Shared.Config.BoardsConfig)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local ProductBuilder = require(script.Parent.ProductBuilder)

local BoardBuilder = {}

local h = Color3.fromHex
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

type Style = { rim: Color3, rimMat: Enum.Material, wood: Color3, top: Color3, topMat: Enum.Material }
local STYLES: { [string]: Style } = {
	Comun = { rim = h("5A3620"), rimMat = Enum.Material.Wood, wood = h("8A5A3A"), top = h("B98A5A"), topMat = Enum.Material.Wood },
	Rar = { rim = h("B08D57"), rimMat = Enum.Material.Metal, wood = h("6E472B"), top = h("A87648"), topMat = Enum.Material.Wood },
	Epic = { rim = h("B08D57"), rimMat = Enum.Material.Metal, wood = h("4A2C1B"), top = h("ECE6DA"), topMat = Enum.Material.Marble },
	Legendar = { rim = h("D4A537"), rimMat = Enum.Material.Metal, wood = h("3A2114"), top = h("F3EEE2"), topMat = Enum.Material.Marble },
	Mitic = { rim = h("E8BE55"), rimMat = Enum.Material.Metal, wood = h("2A1710"), top = h("2B2A30"), topMat = Enum.Material.Marble },
}

-- pozitiile produselor (x, z), in functie de cate sunt
local LAYOUT: { [number]: { Vector2 } } = {
	[3] = { Vector2.new(0, 0.38), Vector2.new(-0.95, 0.16), Vector2.new(0.95, 0.16) },
	[4] = { Vector2.new(-0.38, 0.4), Vector2.new(0.4, 0.4), Vector2.new(-1.12, 0.06), Vector2.new(1.12, 0.06) },
	[5] = { Vector2.new(0, 0.46), Vector2.new(-0.64, 0.36), Vector2.new(0.64, 0.36), Vector2.new(-1.2, -0.02), Vector2.new(1.2, -0.02) },
}
local FOOTPRINT: { [string]: number } = { Borcan = 0.52, Sticla = 0.4, Butoi = 0.72, Roata = 0.72 }

function BoardBuilder.build(boardId: string, base: CFrame, s: number): Model
	local def = BoardsConfig.ById[boardId]
	assert(def, "Platou necunoscut: " .. boardId)
	local style = STYLES[def.raritate] or STYLES.Comun
	local model = Instance.new("Model")
	model.Name = "Board_" .. boardId

	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * s
		p.CFrame = base * (CFrame.new(cf.Position * s) * cf.Rotation)
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local function mesh(p: Part, kind: Enum.MeshType): Part
		local m = Instance.new("SpecialMesh")
		m.MeshType = kind
		m.Parent = p
		return p
	end
	-- tava cu capete rotunde: baza la y0, inaltime t, lungime l (x), latime w (z).
	-- Capetele sunt cu un fir mai joase decat mijlocul, ca fetele sa nu fie coplanare.
	local function oval(name: string, y0: number, t: number, l: number, w: number, color: Color3, mat: Enum.Material): Part
		local mid = l - w
		for _, sx in { -1, 1 } do
			local cap = part(name .. "Cap", Vector3.new(t - 0.004, w, w), CFrame.new(sx * mid / 2, y0 + t / 2, 0) * UPRIGHT, color, mat)
			cap.Shape = Enum.PartType.Cylinder
		end
		return part(name, Vector3.new(mid, t, w), CFrame.new(0, y0 + t / 2, 0), color, mat)
	end
	local function ball(name: string, d: Vector3, pos: Vector3, color: Color3): Part
		return mesh(part(name, d, CFrame.new(pos), color), Enum.MeshType.Sphere)
	end

	local root = oval("Rim", 0, 0.07, 3.72, 2.22, style.rim, style.rimMat)
	model.PrimaryPart = root
	oval("Wood", 0.02, 0.15, 3.6, 2.1, style.wood, Enum.Material.Wood)
	oval("Inlay", 0.03, 0.155, 3.34, 1.84, style.rim, style.rimMat)
	oval("Top", 0.04, 0.16, 3.24, 1.74, style.top, style.topMat)
	for _, sx in { -1, 1 } do
		-- manere de alama
		ball("HandlePost", Vector3.new(0.14, 0.2, 0.14), Vector3.new(sx * 1.74, 0.2, -0.22), style.rim).Material = style.rimMat
		ball("HandlePost", Vector3.new(0.14, 0.2, 0.14), Vector3.new(sx * 1.74, 0.2, 0.22), style.rim).Material = style.rimMat
		local bar = part("Handle", Vector3.new(0.5, 0.08, 0.08), CFrame.new(sx * 1.74, 0.29, 0) * CFrame.Angles(0, math.rad(90), 0), style.rim, style.rimMat)
		bar.Shape = Enum.PartType.Cylinder
	end
	local top = 0.2

	-- produsele comenzii, cele inalte in spate
	local items: { string } = {}
	for _, ing in def.ingrediente do
		for _ = 1, ing.n do
			table.insert(items, ing.item)
		end
	end
	local function miniScale(id: string): number
		local d = ItemsConfig.ById[id]
		return FOOTPRINT[d.forma] / math.max(d.marime.X, d.marime.Z)
	end
	table.sort(items, function(a: string, b: string): boolean
		local ha, hb = ItemsConfig.ById[a].marime.Y * miniScale(a), ItemsConfig.ById[b].marime.Y * miniScale(b)
		return if ha == hb then a < b else ha > hb
	end)
	local slots = LAYOUT[math.clamp(#items, 3, 5)]
	for i, id in items do
		local at = slots[i]
		if at then
			local k = miniScale(id)
			local m = ProductBuilder.build(id, CFrame.new())
			local lift = 0
			local wheelBoard = m:FindFirstChild("Board")
			if wheelBoard then
				wheelBoard:Destroy()
				lift = 0.14 * k
			end
			m:ScaleTo(k * s)
			local y = top + ItemsConfig.ById[id].marime.Y * k / 2 - lift
			m:PivotTo(base * CFrame.new(at.X * s, y * s, at.Y * s) * CFrame.Angles(0, at.X * -0.25, 0))
			m.Parent = model
		end
	end

	-- garnituri
	local rng = Random.new(#boardId * 31 + #items)
	local grape = if def.raritate == "Comun" then h("8FA84A") else h("5B2E55")
	for i = 0, 10 do
		local row = i // 4
		ball("Grape", Vector3.one * 0.15, Vector3.new(-0.62 + (i % 4) * 0.12 + row * 0.05, top + 0.07 + row * 0.09, -0.5 + (i % 2) * 0.1), grape:Lerp(Color3.new(1, 1, 1), rng:NextNumber(0, 0.12)))
	end
	local stem = part("Stem", Vector3.new(0.2, 0.03, 0.03), CFrame.new(-0.36, top + 0.34, -0.45) * CFrame.Angles(0, 0.4, 0.6), h("6B4A2A"), Enum.Material.Wood)
	stem.Shape = Enum.PartType.Cylinder
	for i = 0, 4 do
		-- evantai de biscuiti
		local c = part("Cracker", Vector3.new(0.035, 0.3, 0.3), CFrame.new(-0.06 + i * 0.1, top + 0.15, -0.5 + i * 0.015) * CFrame.Angles(0, math.rad(8), math.rad(-28)), if i % 2 == 0 then h("E3BE82") else h("D9AE6C"))
		c.Shape = Enum.PartType.Cylinder
	end
	for i = 0, 2 do
		-- smochine taiate
		local a = Vector3.new(0.62 + i * 0.2, top + 0.08, -0.5 + i * 0.11)
		ball("Fig", Vector3.new(0.2, 0.17, 0.2), a, h("4B2A45"))
		ball("FigCut", Vector3.new(0.15, 0.05, 0.15), a + Vector3.new(0, 0.07, 0), h("C9566A"))
	end
	for i = 0, 5 do
		ball("Nut", Vector3.new(0.12, 0.09, 0.09), Vector3.new(-1.0 + (i % 3) * 0.11, top + 0.04, -0.4 + (i // 3) * 0.12), h("A9713F"):Lerp(h("7C4D28"), rng:NextNumber()))
	end
	for _, at in { Vector3.new(-0.5, top + 0.02, 0.02), Vector3.new(0.48, top + 0.02, -0.08) } do
		-- crengute de rozmarin
		part("Sprig", Vector3.new(0.42, 0.02, 0.02), CFrame.new(at) * CFrame.Angles(0, at.X, 0), h("5A4A2E"))
		for i = -3, 3 do
			part("Leaf", Vector3.new(0.02, 0.02, 0.15), CFrame.new(at) * CFrame.Angles(0, at.X, 0) * CFrame.new(i * 0.06, 0.015, 0) * CFrame.Angles(0, if i % 2 == 0 then 0.6 else -0.6, 0), h("4F7048"))
		end
	end
	if def.raritate == "Legendar" or def.raritate == "Mitic" then
		-- foita de aur
		for _ = 1, 9 do
			local a = rng:NextNumber(0, math.pi * 2)
			local flake = part("Gold", Vector3.new(0.07, 0.012, 0.05), CFrame.new(math.cos(a) * rng:NextNumber(0.5, 1.4), top + 0.01, math.sin(a) * rng:NextNumber(0.2, 0.7)) * CFrame.Angles(0, a, 0), h("FFD36A"), Enum.Material.Metal)
			flake.CastShadow = false
		end
	end
	return model
end

return BoardBuilder
