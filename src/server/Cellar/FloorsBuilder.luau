--!strict
-- Etajele pivnitei: Galeria de Degustare (pe culmea dealului) si Crama Adanca (sub pivnita).
-- Scarile stau intr-o anexa de piatra, lipita de spatele dealului; usile lor sunt in colturile din spate.
-- Cat timp un etaj nu e cumparat, usa lui e sigilata. Toate luminile sunt fixe.
-- Coordonate: spatiul local al pivnitei; y-ul si limitele camerelor vin din CellarSpace.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local CellarSpace = require(Shared.Modules.CellarSpace)
local UpgradesPlusConfig = require(Shared.Config.UpgradesPlusConfig)
local CellarBuilder = require(script.Parent.CellarBuilder)

local B = CellarBuilder
local P, V, ball, C = B.P, B.V, B.ball, B.Colors
local h = Color3.fromHex
local M = Enum.Material
type Opening = CellarBuilder.Opening

local Floors = {}

local STONE, STONE_DARK, COOL = h("A39A8B"), h("7F776B"), h("77808A")
local PLASTER, OAK, OAK_LIGHT = h("E9DCC0"), h("8A5E38"), h("B5854F")
local UP, DOWN = CellarSpace.Gallery, CellarSpace.Basement
-- Casa scarilor: intre fata interioara a peretelui din spate si zidul exterior
local IN_Z, OUT_Z = -42.5, -46.5
local MID_Z = (IN_Z + OUT_Z) / 2
local TEX = "rbxasset://textures/particles/"

-- Fiecare bloc e dat prin colturi: se vede usor ce se atinge cu ce
local function span(m: Instance, name: string, o: CFrame, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3, material: Enum.Material, collide: boolean?): Part
	return P(m, name, Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)), o * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), color, material, collide ~= false)
end

local function wedge(m: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.Anchored = true
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = m
end

local function pointLight(m: Instance, at: CFrame, color: string, range: number, brightness: number)
	local p = P(m, "FloorLight", Vector3.one * 0.2, at, h(color), M.SmoothPlastic)
	p.Transparency = 1
	p.CastShadow = false
	local l = Instance.new("PointLight")
	l.Color = h(color)
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l.Parent = p
end

------------------------------------------------------------------
-- Piese comune: scara, bolta, fereastra
------------------------------------------------------------------
-- Trepte de-a lungul lui X. Se merge pe o rampa invizibila, ca urcatul sa fie lin.
local function stairs(m: Instance, o: CFrame, x0: number, y0: number, x1: number, y1: number, tread: Color3, treadMat: Enum.Material, body: Color3, bodyMat: Enum.Material)
	local n = math.ceil(math.abs(y1 - y0) / 0.75)
	local rise, run = (y1 - y0) / n, (x1 - x0) / n
	local width = IN_Z - OUT_Z
	for i = 1, n do
		local x, y = x0 + (i - 0.5) * run, y0 + i * rise
		P(m, "Step", Vector3.new(math.abs(run), 1.3, width), o * CFrame.new(x, y - 0.78, MID_Z), body, bodyMat)
		P(m, "Tread", Vector3.new(math.abs(run) + 0.12, 0.13, width), o * CFrame.new(x, y - 0.065, MID_Z), tread, treadMat)
	end
	local dx, dy = x1 - x0, y1 - y0
	local len = math.sqrt(dx * dx + dy * dy)
	local slope = math.atan2(dy * math.sign(dx), math.abs(dx))
	local ramp = P(m, "Ramp", Vector3.new(len + 0.4, 0.6, width), o * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2 + rise / 2, MID_Z) * CFrame.Angles(0, 0, slope) * CFrame.new(0, -0.3, 0), body, M.SmoothPlastic, true)
	ramp.Transparency = 1
	ramp.CastShadow = false
	-- balustrada de alama pe zidul exterior
	local rail = P(m, "Handrail", Vector3.new(len, 0.16, 0.16), o * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2 + 3, OUT_Z + 0.35) * CFrame.Angles(0, 0, slope), C.brass, M.Metal)
	rail.Shape = Enum.PartType.Cylinder
	for i = 2, n - 1, 5 do
		P(m, "RailBracket", Vector3.new(0.1, 0.1, 0.34), o * CFrame.new(x0 + i * run, y0 + i * rise + 2.94, OUT_Z + 0.17), C.brassDark, M.Metal)
	end
end

-- Bolta semicirculara peste casa scarilor (raza 2), dreapta sau inclinata
local function stairVault(m: Instance, o: CFrame, x0: number, y0: number, x1: number, y1: number, spring: number)
	local dx, dy = x1 - x0, y1 - y0
	local base = o * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, MID_Z) * CFrame.Angles(0, 0, math.atan2(dy, dx))
	local n, r = 8, 2
	for k = 0, n - 1 do
		local t = (k + 0.5) / n * math.pi
		P(m, "StairVault", Vector3.new(math.sqrt(dx * dx + dy * dy), 0.5, 2 * (r + 0.5) * math.tan(math.pi / n / 2) + 0.05), base * CFrame.new(0, spring + math.sin(t) * (r + 0.25), math.cos(t) * (r + 0.25)) * CFrame.Angles(math.pi / 2 - t, 0, 0), if k % 2 == 0 then STONE else h("988F81"), M.Cobblestone, true)
	end
end

-- Geam dintr-o bucata (colturile intra in zid), sipci si ancadrament; cf = baza zidului
local function window(m: Instance, cf: CFrame, op: Opening, depth: number, trim: Color3, trimMat: Enum.Material)
	local top = op.spring + op.w / 2
	local at = cf * CFrame.new(op.x, 0, 0)
	local pane = P(m, "Pane", Vector3.new(op.w, top - op.sill, 0.12), at * CFrame.new(0, (top + op.sill) / 2, 0), h("FFE9BE"), M.Glass, true)
	pane.Transparency = 0.62
	pane.CastShadow = false
	local bars = if op.w > 6 then 3 else 1
	for i = 1, bars do
		local x = (i / (bars + 1) - 0.5) * op.w
		local rise = math.sqrt(math.max(0, (op.w / 2) ^ 2 - x * x)) - 0.1
		P(m, "Mullion", Vector3.new(0.16, op.spring + rise - op.sill, 0.26), at * CFrame.new(x, (op.spring + rise + op.sill) / 2, 0), trim, trimMat)
	end
	for _, y in { (op.sill + op.spring) / 2, op.spring } do
		P(m, "Mullion", Vector3.new(op.w - 0.3, 0.16, 0.3), at * CFrame.new(0, y, 0), trim, trimMat)
	end
	P(m, "Sill", Vector3.new(op.w + 0.5, 0.28, depth + 0.5), at * CFrame.new(0, op.sill - 0.1, 0), trim, trimMat)
	B.archTrim(m, cf, op, depth, 0.35, trim, trimMat)
end

------------------------------------------------------------------
-- Usa sigilata: scanduri, benzi de alama, sigiliu de ceara si placuta cu pretul
------------------------------------------------------------------
local function dots(n: number): string
	local s = string.gsub(string.reverse(tostring(n)), "(%d%d%d)", "%1.")
	return (string.gsub(string.reverse(s), "^%.", ""))
end

local function sealedDoor(m: Instance, o: CFrame, x: number, def: Types.UpgradeDef)
	local cf = o * CFrame.new(x, 0, -40.35)
	local round = CFrame.Angles(0, math.rad(90), 0)
	local leaf = if def.camp == "basement" then h("4A3A2E") else h("5E3A22")
	P(m, "SealedLeaf", Vector3.new(3.74, 5, 0.32), cf * CFrame.new(0, 2.5, 0), leaf, M.WoodPlanks, true)
	local arch = P(m, "SealedArch", Vector3.new(0.26, 3.74, 3.74), cf * CFrame.new(0, 5, 0) * round, leaf, M.WoodPlanks, true)
	arch.Shape = Enum.PartType.Cylinder
	for _, y in { 0.9, 4.75 } do
		P(m, "DoorBand", Vector3.new(3.7, 0.36, 0.42), cf * CFrame.new(0, y, 0), C.brassDark, M.Metal)
		for _, sx in { -1.5, -0.75, 0.75, 1.5 } do
			ball(m, "DoorStud", Vector3.one * 0.2, cf * CFrame.new(sx, y, 0.22), C.brass, M.Metal)
		end
	end
	-- panglici incrucisate si sigiliul rosu cu coroana
	for _, a in { 34, -34 } do
		P(m, "SealRibbon", Vector3.new(3.1, 0.22, if a > 0 then 0.37 else 0.39), cf * CFrame.new(0, 5.55, 0) * CFrame.Angles(0, 0, math.rad(a)), h("7A1F23"), M.Fabric)
	end
	local wax = P(m, "WaxSeal", Vector3.new(0.5, 1.15, 1.15), cf * CFrame.new(0, 5.55, 0) * round, h("B0202E"), M.SmoothPlastic)
	wax.Shape = Enum.PartType.Cylinder
	local rim = P(m, "WaxRim", Vector3.new(0.56, 0.78, 0.78), cf * CFrame.new(0, 5.55, 0) * round, h("8E1522"), M.SmoothPlastic)
	rim.Shape = Enum.PartType.Cylinder
	P(m, "WaxMark", Vector3.new(0.36, 0.36, 0.64), cf * CFrame.new(0, 5.55, 0) * CFrame.Angles(0, 0, math.rad(45)), C.gold, M.Metal)
	-- placuta
	P(m, "PlaqueFrame", Vector3.new(3.4, 1.7, 0.1), cf * CFrame.new(0, 2.9, 0.25), C.brass, M.Metal)
	local face = P(m, "Plaque", Vector3.new(3.15, 1.45, 0.1), cf * CFrame.new(0, 2.9, 0.3), C.cream, M.SmoothPlastic)
	B.localize(B.surfaceText(face, Enum.NormalId.Back, 60, C.walnutDark, Enum.Font.Garamond), "Text", "floor_sign", { upgrade = def.id, cost = dots(def.pret) })
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FloorPrompt"
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	B.localize(prompt, "ActionText", "prompt_unlock_" .. def.id)
	B.localize(prompt, "ObjectText", "prompt_cost", { cost = dots(def.pret) })
	prompt:SetAttribute("Floor", def.id)
	CollectionService:AddTag(prompt, "OwnerPrompt")
	CollectionService:AddTag(prompt, "FloorPrompt")
	prompt.Parent = face
end

-- Placuta discreta deasupra arcului: lemn de nuc, litere de alama, sageata in sus/jos
local function doorSign(m: Instance, o: CFrame, x: number, def: Types.UpgradeDef)
	local cf = o * CFrame.new(x, 8.1, -40.37)
	P(m, "SignBoard", Vector3.new(3.6, 0.9, 1.25), cf, C.walnutDark, M.Wood)
	for _, dy in { -0.405, 0.405 } do
		P(m, "SignEdge", Vector3.new(3.7, 0.09, 1.31), cf * CFrame.new(0, dy, 0), C.brassDark, M.Metal)
	end
	local face = P(m, "SignFace", Vector3.new(3.3, 0.66, 0.06), cf * CFrame.new(0, 0, 0.65), C.walnut, M.Wood)
	local lbl = B.surfaceText(face, Enum.NormalId.Back, 60, C.brass, Enum.Font.Garamond)
	lbl.Size, lbl.Position = UDim2.fromScale(0.94, 0.86), UDim2.fromScale(0.03, 0.07)
	B.localize(lbl, "Text", "floor_dir", { upgrade = def.id, arrow = if def.camp == "basement" then "▼" else "▲" })
end

------------------------------------------------------------------
-- Crama Adanca
------------------------------------------------------------------
-- Butoi culcat, cu fundul spre camera; cf: X-ul local iese din perete
local function cask(m: Instance, cf: CFrame)
	local function ring(name: string, x: number, len: number, d: number, color: Color3, material: Enum.Material)
		P(m, name, Vector3.new(len, d, d), cf * CFrame.new(x, 0, 0), color, material).Shape = Enum.PartType.Cylinder
	end
	ring("CaskBody", 0, 3.2, 2.1, OAK, M.Wood)
	ring("CaskBelly", 0, 1.9, 2.3, OAK, M.Wood)
	ring("CaskHead", 0, 3.24, 1.75, OAK_LIGHT, M.Wood)
	for _, x in { -1.35, -0.8, 0.8, 1.35 } do
		ring("CaskHoop", x, 0.16, if math.abs(x) > 1 then 2.2 else 2.38, C.brassDark, M.Metal)
	end
	ball(m, "CaskTap", Vector3.one * 0.24, cf * CFrame.new(1.66, -0.55, 0), C.brass, M.Metal)
end

local function basement(m: Instance, o: CFrame)
	local y, xb, half = DOWN.y, DOWN.x, DOWN.half
	local left, right, front, back = xb - half, xb + half, DOWN.front, DOWN.back
	local top = -4.7
	local door = CellarSpace.STAIR_DOOR.basement

	-- casa scarii: la suprafata, o anexa joasa; apoi tunelul boltit
	local above: Opening = { x = door + 8.25, w = 4.4, sill = 0, spring = 5 }
	B.archedWall(m, "StairWall", o * CFrame.new(-8.25, 0, IN_Z + 0.25), Vector3.new(19.5, 8.6, 0.5), { above }, STONE, M.Cobblestone)
	span(m, "StairWall", o, -18, 1.5, top, 0, IN_Z, back, STONE_DARK, M.Slate)
	span(m, "StairOuter", o, -18, 13.5, y - 1, -0.5, OUT_Z, OUT_Z - 1, STONE, M.Cobblestone)
	span(m, "StairOuter", o, -18, 1.5, -0.5, 8.6, OUT_Z, OUT_Z - 1, STONE, M.Cobblestone)
	span(m, "StairEnd", o, -18, -17, y - 1, 8.6, OUT_Z, IN_Z, STONE, M.Cobblestone)
	span(m, "StairEnd", o, 12.5, 13.5, y, top, OUT_Z, IN_Z, STONE, M.Cobblestone)
	span(m, "StairEnd", o, 1, 1.5, -4.2, 8.6, OUT_Z, IN_Z, STONE, M.Cobblestone)
	span(m, "StairRoof", o, -18.3, 1.8, 8.6, 9, OUT_Z - 1.3, -42, STONE_DARK, M.Slate)
	span(m, "StairLanding", o, -17, -11.5, -1, 0, OUT_Z, IN_Z, STONE_DARK, M.Slate)
	stairs(m, o, -11.5, 0, 7.5, y, h("8F8A82"), M.Slate, STONE_DARK, M.Cobblestone)
	stairVault(m, o, -17, 0, -10.5, 0, 6)
	-- perpendiculara pe panta impinge bolta spre vale cu ~4.2: o tragem inapoi pe aceeasi panta
	stairVault(m, o, -15.8, 4.3, 4.1, y + 3.4, 4.24)
	stairVault(m, o, 7, y, 12.5, y, 6)
	B.sconce(m, o * CFrame.new(-16.2, 5, OUT_Z) * CFrame.Angles(0, math.pi, 0))
	B.sconce(m, o * CFrame.new(-2, -4.2, OUT_Z) * CFrame.Angles(0, math.pi, 0))
	B.sconce(m, o * CFrame.new(12.5, y + 5.4, MID_Z) * CFrame.Angles(0, math.rad(90), 0))

	-- camera de piatra
	span(m, "DeepFloor", o, left - 1, right + 1, y - 0.6, y, OUT_Z, front + 0.5, h("6F757A"), M.Cobblestone)
	local arch: Opening = { x = xb - 3, w = 4.4, sill = 0, spring = 5 } -- relativ la peretele centrat in x = 3: arcul e la x = xb, pe mijloc
	B.archedWall(m, "DeepWall", o * CFrame.new(3, y, (IN_Z + back) / 2), Vector3.new(42, top - y, back - IN_Z), { arch }, COOL, M.Cobblestone)
	B.archTrim(m, o * CFrame.new(3, y, (IN_Z + back) / 2), arch, back - IN_Z + 0.3, 0.4, STONE, M.Slate)
	local spring = 10.2
	for _, s in { -1, 1 } do
		span(m, "DeepWall", o, if s < 0 then left - 1 else right, if s < 0 then left else right + 1, y, y + spring + 0.4, back, front, COOL, M.Cobblestone)
		span(m, "DeepPlinth", o, if s < 0 then left else right - 0.3, if s < 0 then left + 0.3 else right, y, y + 1, back, front, STONE_DARK, M.Slate)
	end
	span(m, "DeepWall", o, left - 1, right + 1, y, top, front, front + 1, COOL, M.Cobblestone)
	local n, rise = 12, 3.3
	local function ribbon(name: string, inset: number, thick: number, z: number, depth: number, color: Color3, material: Enum.Material)
		for i = 0, n - 1 do
			local t0, t1 = math.pi * i / n, math.pi * (i + 1) / n
			local ax, ay = math.cos(t0) * (half - inset), math.sin(t0) * (rise - inset)
			local bx, by = math.cos(t1) * (half - inset), math.sin(t1) * (rise - inset)
			local dx, dy = bx - ax, by - ay
			local len = math.sqrt(dx * dx + dy * dy)
			P(m, name, Vector3.new(len + 0.12, thick, depth), o * CFrame.new(xb + (ax + bx) / 2 + dy / len * thick / 2, y + spring + (ay + by) / 2 - dx / len * thick / 2, z) * CFrame.Angles(0, 0, math.atan2(dy, dx)), color, material, true)
		end
	end
	ribbon("DeepVault", 0, 0.7, (back + front) / 2, front - back, h("6A6F78"), M.Brick)
	for _, z in { -27, -8 } do
		ribbon("DeepRib", 0.35, 0.5, z, 1, STONE, M.Slate)
		for _, s in { -1, 1 } do
			local wx = xb + s * half
			P(m, "DeepPillar", Vector3.new(0.9, spring, 1.3), o * CFrame.new(wx - s * 0.45, y + spring / 2, z), STONE, M.Slate, true)
			P(m, "DeepCapital", Vector3.new(1.2, 0.5, 1.6), o * CFrame.new(wx - s * 0.6, y + spring - 0.25, z), STONE_DARK, M.Slate)
			if z == -27 then
				B.sconce(m, o * CFrame.new(wx - s * 0.9, y + 6, z) * CFrame.Angles(0, s * math.rad(90), 0))
			end
		end
	end

	-- peretele usii, in stil de cabana: riflaj de sipci verticale pe un fond de nuc inchis, plinta, cornisa,
	-- o bagheta de alama si stalpi mai grosi din loc in loc, simetrici fata de mijlocul camerei
	local wz = back -- fata peretelui de piatra
	local ax, ar = xb, 2.2 -- arcul usii
	local x0, x1 = left + 0.35, right - 0.35
	local function archTop(x: number): number
		local dx = math.abs(x - ax)
		return if dx < ar + 0.1 then 5 + math.sqrt(math.max(0, (ar + 0.1) ^ 2 - dx * dx)) else 0
	end
	-- fondul (piese care ocolesc arcul)
	span(m, "WallBacking", o, x0, ax - ar, y + 0.7, y + spring, wz, wz + 0.1, C.walnutDark, M.Wood)
	span(m, "WallBacking", o, ax + ar, x1, y + 0.7, y + spring, wz, wz + 0.1, C.walnutDark, M.Wood)
	span(m, "WallBacking", o, ax - ar, ax + ar, y + 7.35, y + spring, wz, wz + 0.1, C.walnutDark, M.Wood)
	local posts: { { number } } = {}
	for _, d in { { 3.2, 0.75 }, { 8.2, 0.6 }, { 12.4, 0.6 } } do -- distanta fata de mijloc, grosime
		table.insert(posts, { xb - d[1], d[2] })
		table.insert(posts, { xb + d[1], d[2] })
	end
	local function nearPost(sx: number): boolean
		for _, post in posts do
			if math.abs(sx - post[1]) < post[2] / 2 + 0.25 then
				return true
			end
		end
		return false
	end
	local rngSlat = Random.new(41)
	local pitch, sw = 0.5, 0.4
	-- sipcile pornesc din mijloc spre margini, ca riflajul sa fie oglindit fata de usa
	local count = math.floor((x1 - xb) / pitch)
	for i = -count, count do
		local sx = xb + i * pitch
		if not nearPost(sx) then
			local over = archTop(sx)
			local bottom = if over > 0 then over + 0.15 elseif math.abs(sx - ax) < ar + 0.1 + sw / 2 then 7.35 else 0.7
			local tone = OAK:Lerp(OAK_LIGHT, rngSlat:NextNumber(0.1, 0.6))
			span(m, "Slat", o, sx - sw / 2, sx + sw / 2, y + bottom, y + spring - 0.3, wz + 0.1, wz + 0.32, tone, M.Wood)
		end
	end
	for _, post in posts do
		local px, thick = post[1], post[2]
		local ceiling = spring + math.sin(math.acos(math.clamp((px - xb) / half, -1, 1))) * rise
		span(m, "WallPost", o, px - thick / 2, px + thick / 2, y, y + ceiling + 0.3, wz, wz + 0.62, C.walnut, M.Wood, true)
	end
	-- aplice calde de alama pe stalpii din mijlocul fiecarei jumatati
	for _, sx in { -1, 1 } do
		B.sconce(m, o * CFrame.new(xb + sx * 8.2, y + 6.2, wz + 0.62) * CFrame.Angles(0, math.pi, 0))
	end
	-- plinta, cornisa si bagheta de alama (intrerupte de usa)
	for _, seg in { { x0 - 0.3, ax - ar }, { ax + ar, x1 + 0.3 } } do
		span(m, "WallSkirting", o, seg[1], seg[2], y, y + 0.7, wz, wz + 0.42, C.walnutDark, M.Wood)
		span(m, "WallSkirtingCap", o, seg[1], seg[2], y + 0.7, y + 0.82, wz, wz + 0.47, C.brassDark, M.Metal)
		span(m, "WallRail", o, seg[1], seg[2], y + 3.4, y + 3.52, wz + 0.32, wz + 0.4, C.brass, M.Metal)
	end
	span(m, "WallCornice", o, x0 - 0.3, x1 + 0.3, y + spring - 0.3, y + spring + 0.05, wz, wz + 0.5, C.walnutDark, M.Wood)
	span(m, "WallCorniceLip", o, x0 - 0.3, x1 + 0.3, y + spring - 0.42, y + spring - 0.3, wz, wz + 0.56, C.walnut, M.Wood)

	-- butoaie de otet balsamic pe ambele laturi
	for _, s in { -1, 1 } do
		local x = xb + s * (half - 2)
		local face = if s < 0 then CFrame.new() else CFrame.Angles(0, math.pi, 0)
		for _, dz in { -2.5, 0, 2.5 } do
			cask(m, o * CFrame.new(x, y + 1.5, -33.5 + dz) * face)
		end
		for _, dz in { -1.25, 1.25 } do
			cask(m, o * CFrame.new(x, y + 3.55, -33.5 + dz) * face)
		end
		for _, dx in { -0.9, 0.9 } do
			P(m, "CaskRail", Vector3.new(0.4, 0.45, 7.8), o * CFrame.new(x + dx, y + 0.225, -33.5), C.walnutDark, M.Wood, true)
		end
		local block = span(m, "CaskBlock", o, x - 1.6, x + 1.6, y, y + 4.6, -37.2, -29.8, OAK, M.Wood)
		block.Transparency = 1
		block.CastShadow = false
	end

	-- rastel cu roti de branza la maturat, pe peretele din fata
	local rng = Random.new(23)
	local rind = { h("E5B84B"), h("D99A3A"), h("F0D58A"), h("B5552E"), h("CFC3A6") }
	local rack = o * CFrame.new(xb, y, front - 1.1)
	for _, x in { -6, -2, 2, 6 } do
		P(m, "RackPost", Vector3.new(0.35, 8.6, 2), rack * CFrame.new(x, 4.3, 0), C.walnutDark, M.Wood, true)
	end
	for level = 0, 3 do
		local ly = 0.8 + level * 2.1
		P(m, "RackBoard", Vector3.new(12, 0.2, 1.9), rack * CFrame.new(0, ly, 0), C.walnut, M.Wood, true)
		for k = 0, 5 do
			if rng:NextNumber() < 0.88 then
				local d, high = rng:NextNumber(1.3, 1.65), rng:NextNumber(0.5, 0.95)
				V(m, "RackWheel", rack * CFrame.new(-5 + k * 2, 0, rng:NextNumber(-0.1, 0.1)), ly + 0.1, high, d, rind[rng:NextInteger(1, #rind)], M.SmoothPlastic)
			end
		end
	end

	-- izvorul rece din mijloc: apa, gheata si ceata joasa
	local well = o * CFrame.new(xb, y, -25.5)
	V(m, "WellBase", well, 0, 0.35, 5.4, STONE_DARK, M.Slate, true)
	V(m, "WellWall", well, 0.35, 1.3, 4.7, COOL, M.Cobblestone, true)
	V(m, "WellRim", well, 1.65, 0.25, 5, STONE, M.Slate, true)
	local water = V(m, "WellWater", well, 1.75, 0.2, 4, h("7FC4DA"), M.SmoothPlastic)
	water.Transparency = 0.15
	water.Reflectance = 0.1
	for i = 1, 9 do
		local a = i * 2.4
		local size = rng:NextNumber(0.35, 0.6)
		local ice = P(m, "Ice", Vector3.new(size, size * rng:NextNumber(1.6, 2.8), size), well * CFrame.new(math.cos(a) * 0.95 * (i % 3) / 2, 2.1, math.sin(a) * 0.95 * (i % 3) / 2) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), a, rng:NextNumber(-0.4, 0.4)), h("BFE9F7"), M.SmoothPlastic)
		ice.Transparency = 0.15
		ice.Reflectance = 0.12
	end
	pointLight(m, well * CFrame.new(0, 4, 0), "A9DDF2", 18, 0.9)
	pointLight(m, o * CFrame.new(xb, y + 9.5, -14), "E8D3B0", 26, 0.75)
	pointLight(m, o * CFrame.new(xb, y + 9, -36), "E8D3B0", 22, 0.7)
	local mist = P(m, "ColdMist", Vector3.new(20, 0.6, 30), o * CFrame.new(xb, y + 0.5, -24), COOL, M.SmoothPlastic)
	mist.Transparency = 1
	mist.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Name = "Mist"
	e.Texture = TEX .. "smoke_main.dds"
	e.Color = ColorSequence.new(h("CFE3EE"))
	e.LightInfluence = 0.6
	e.Size = NumberSequence.new(3, 6)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(0.7, 0.92), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(7, 11)
	e.Rate = 5
	e.Speed = NumberRange.new(0.1, 0.4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.RotSpeed = NumberRange.new(-8, 8)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Parent = mist
end

------------------------------------------------------------------
-- Galeria de Degustare
------------------------------------------------------------------
local function roundTable(m: Instance, cf: CFrame, stools: number)
	V(m, "TableFoot", cf, 0, 0.2, 1.7, C.walnutDark, M.Wood, true)
	V(m, "TablePost", cf, 0.2, 2.4, 0.45, C.walnut, M.Wood, true)
	V(m, "TableTop", cf, 2.6, 0.25, 4, C.marble, M.Marble, true)
	V(m, "TableEdge", cf, 2.64, 0.14, 4.12, C.brass, M.Metal)
	for i = 1, stools do
		local s = cf * CFrame.Angles(0, (i - 0.5) * math.pi * 2 / stools, 0) * CFrame.new(0, 0, 3.1)
		V(m, "StoolBase", s, 0, 0.12, 1, C.brassDark, M.Metal, true)
		V(m, "StoolPost", s, 0.12, 1.5, 0.2, C.brass, M.Metal, true)
		V(m, "StoolSeat", s, 1.62, 0.35, 1.35, h("7A2E2A"), M.Leather, true)
	end
end

local function gallery(m: Instance, o: CFrame, withBasement: boolean)
	local y, half, back, front = UP.y, UP.half, UP.back, UP.front
	local door = CellarSpace.STAIR_DOOR.upperGallery

	-- casa scarii: peretele dinspre deal, zidul exterior cu ferestre care urca odata cu treptele
	local below: Opening = { x = door - 9.75, w = 4.4, sill = 0, spring = 5 }
	B.archedWall(m, "TowerWall", o * CFrame.new(9.75, 0, IN_Z + 0.25), Vector3.new(16.5, y - 0.8, 0.5), { below }, PLASTER, M.Plaster)
	span(m, "TowerWall", o, -15, 1.5, 9, y - 0.8, IN_Z, back, PLASTER, M.Plaster) -- sub el e usa Cramei
	span(m, "TowerWall", o, 15, 18, y - 0.8, 34, IN_Z, back, PLASTER, M.Plaster)
	span(m, "TowerWall", o, -15, 15, y + 10.6, 34, IN_Z, back - 0.02, PLASTER, M.Plaster)
	span(m, "Threshold", o, 11.5, 17, -0.6, 0, OUT_Z, -41, STONE_DARK, M.Slate)
	local low = o * CFrame.new(9.75, -0.3, OUT_Z - 0.5)
	local lowWindows: { Opening } = { { x = -2.75, w = 2.4, sill = 9.8, spring = 13 }, { x = 4.75, w = 2.4, sill = 5, spring = 8.2 } }
	B.archedWall(m, "TowerOuter", low, Vector3.new(16.5, 17.3, 1), lowWindows, STONE, M.Cobblestone)
	local high: Opening = { x = 4.75, w = 3, sill = 4, spring = 9 }
	B.archedWall(m, "TowerOuter", low * CFrame.new(0, 17.3, 0), Vector3.new(16.5, 17, 1), { high }, PLASTER, M.Plaster)
	window(m, low, lowWindows[1], 1.3, OAK, M.Wood)
	window(m, low, lowWindows[2], 1.3, OAK, M.Wood)
	window(m, low * CFrame.new(0, 17.3, 0), high, 1.3, OAK, M.Wood)
	local far = o * CFrame.new(-7, 17, OUT_Z - 0.5)
	local farWindows: { Opening } = { { x = -5, w = 2.8, sill = 8, spring = 12 }, { x = 4, w = 2.8, sill = 1.5, spring = 5.5 } }
	B.archedWall(m, "TowerOuter", far, Vector3.new(17, 17, 1), farWindows, PLASTER, M.Plaster)
	span(m, "TowerOuter", o, -15.5, 1.5, 9, 17, OUT_Z, OUT_Z - 1, STONE, M.Cobblestone)
	for _, w in farWindows do
		window(m, far, w, 1.3, OAK, M.Wood)
	end
	if not withBasement then
		span(m, "TowerBase", o, -15.5, 1.5, -0.4, 9, OUT_Z - 1, back, STONE, M.Cobblestone)
	end
	span(m, "TowerEnd", o, 17, 18, -0.4, 34, OUT_Z, IN_Z, STONE, M.Cobblestone)
	span(m, "TowerEnd", o, -15.5, -14.5, 9, 34, OUT_Z, IN_Z, PLASTER, M.Plaster)
	span(m, "TowerRoof", o, -16.1, 18.6, 34, 34.5, OUT_Z - 1.6, back - 0.4, h("8C4A34"), M.ClayRoofTiles)
	span(m, "TowerLanding", o, -14.5, -9.5, y - 0.8, y, OUT_Z, IN_Z, OAK, M.WoodPlanks)
	-- cadre de lemn pe fata din spate a turnului
	for _, ty in { 17, y + 0.2, 33.4 } do
		span(m, "Timber", o, -15.5, 18, ty - 0.3, ty + 0.3, OUT_Z - 1, OUT_Z - 1.2, C.walnut, M.Wood, false)
	end
	for _, x in { -15.2, -7.5, 1.5, 9.7, 17.7 } do
		span(m, "Timber", o, x - 0.3, x + 0.3, 17.3, 33.1, OUT_Z - 1, OUT_Z - 1.18, C.walnut, M.Wood, false)
	end
	stairs(m, o, 11.5, 0, -9.5, y, OAK_LIGHT, M.Wood, C.walnut, M.Wood)
	B.sconce(m, o * CFrame.new(17, 5.6, MID_Z) * CFrame.Angles(0, math.rad(90), 0))
	B.sconce(m, o * CFrame.new(2, 17.6, OUT_Z) * CFrame.Angles(0, math.pi, 0))
	B.sconce(m, o * CFrame.new(-14.5, y + 5.6, MID_Z) * CFrame.Angles(0, math.rad(-90), 0))

	-- soclul de piatra care o aseaza pe deal (ramane in afara boltii pivnitei)
	for _, s in { -1, 1 } do
		span(m, "Skirt", o, s * 14, s * 15.4, 16.4, y - 0.8, back, front + 1.4, STONE, M.Cobblestone)
		span(m, "Skirt", o, s * 8, s * 14, 17, y - 0.8, front, front + 1.4, STONE, M.Cobblestone)
	end
	span(m, "Skirt", o, -8, 8, 18.6, y - 0.8, front, front + 1.4, STONE, M.Cobblestone)
	span(m, "GalleryFloor", o, -15, 15, y - 0.8, y, IN_Z, front + 1, OAK_LIGHT, M.WoodPlanks)

	-- pereti cu ferestre arcuite; cea mare se vede din piateta
	local H = 10.6
	local rear = o * CFrame.new(0, y, IN_Z + 0.25)
	local gate: Opening = { x = -12, w = 3.8, sill = 0, spring = 5 }
	B.archedWall(m, "GalleryWall", rear, Vector3.new(30, H, 0.5), { gate }, PLASTER, M.Plaster)
	B.archTrim(m, rear, gate, 0.9, 0.35, OAK, M.Wood)
	for _, s in { -1, 1 } do
		local side = o * CFrame.new(s * (half + 0.5), y, (back + front) / 2) * CFrame.Angles(0, math.rad(-90), 0)
		local windows: { Opening } = {}
		for _, z in { -36, -28, -20, 8.5 } do
			table.insert(windows, { x = z - (back + front) / 2, w = 4, sill = 2.6, spring = 6 })
		end
		B.archedWall(m, "GalleryWall", side, Vector3.new(front - back, H, 1), windows, PLASTER, M.Plaster)
		for _, w in windows do
			window(m, side, w, 1.3, OAK, M.Wood)
		end
		-- grinzi la vedere pe fatada
		for _, z in { -40.5, -32, -24, -14, 2, 12.5 } do
			span(m, "Timber", o, s * 15, s * 15.2, y - 0.2, y + H, z - 0.3, z + 0.3, C.walnut, M.Wood)
		end
		span(m, "Timber", o, s * 15, s * 15.3, y + 9, y + 9.5, back, front + 1, C.walnut, M.Wood)
		span(m, "GalleryBase", o, s * (half - 0.25), s * half, y, y + 0.7, back, front, C.walnut, M.Wood)
	end
	local face = o * CFrame.new(0, y, front + 0.5)
	local frontWindows: { Opening } = { { x = -10, w = 3, sill = 2.8, spring = 6.2 }, { x = 0, w = 9, sill = 1.2, spring = 5.4 }, { x = 10, w = 3, sill = 2.8, spring = 6.2 } }
	B.archedWall(m, "GalleryWall", face, Vector3.new(30, H, 1), frontWindows, PLASTER, M.Plaster)
	for _, w in frontWindows do
		window(m, face, w, 1.4, OAK, M.Wood)
	end
	for _, x in { -14.6, -6.6, 6.6, 14.6 } do
		span(m, "Timber", o, x - 0.35, x + 0.35, y - 0.2, y + H, front + 1, front + 1.2, C.walnut, M.Wood)
	end
	local petals = { h("F5D36B"), h("E58FA6"), h("F2F0E6"), h("B79BE0") }
	for _, x in { -10, 10 } do
		P(m, "FlowerBox", Vector3.new(3.6, 0.7, 0.9), face * CFrame.new(x, 2.1, 0.95), C.walnutLight, M.WoodPlanks)
		for k = -3, 3 do
			ball(m, "Flower", Vector3.one * 0.55, face * CFrame.new(x + k * 0.5, 2.6 + (k % 2) * 0.14, 0.95), petals[k % #petals + 1], M.SmoothPlastic)
		end
	end

	-- acoperis in doua ape, cu grinzile la vedere
	local eaveX, eaveY, ridgeY = 15.8, y + 10.3, y + 17
	local rise = ridgeY - eaveY
	local len, pitch = math.sqrt(eaveX * eaveX + rise * rise), math.atan2(rise, eaveX)
	local z0, z1 = back - 0.4, front + 2
	for _, s in { -1, 1 } do
		local slope = o * CFrame.new(s * eaveX / 2, (eaveY + ridgeY) / 2, (z0 + z1) / 2) * CFrame.Angles(0, 0, -s * pitch)
		P(m, "RoofBoards", Vector3.new(len, 0.4, z1 - z0), slope * CFrame.new(0, 0.2, 0), OAK, M.WoodPlanks, true)
		P(m, "RoofTiles", Vector3.new(len + 0.5, 0.35, z1 - z0 + 0.5), slope * CFrame.new(s * 0.2, 0.575, 0), h("8C4A34"), M.ClayRoofTiles)
		for _, z in { back - 0.25, front + 0.5 } do
			wedge(m, "Gable", Vector3.new(if z < 0 then 0.5 else 1, rise * 15 / eaveX - 0.1, 15), o * CFrame.new(s * 7.5, y + H + (rise * 15 / eaveX - 0.1) / 2, z) * CFrame.Angles(0, -s * math.rad(90), 0), PLASTER, M.Plaster)
		end
	end
	span(m, "RidgeCap", o, -0.5, 0.5, ridgeY + 0.3, ridgeY + 1, z0 - 0.4, z1 + 0.4, h("74392A"), M.ClayRoofTiles, false)
	for _, z in { -39.8, -22, -8, 8 } do
		span(m, "TieBeam", o, -14, 14, y + H - 0.7, y + H - 0.1, z - 0.3, z + 0.3, C.walnut, M.Wood, false)
		span(m, "KingPost", o, -0.28, 0.28, y + H - 0.1, ridgeY - 0.2, z - 0.28, z + 0.28, C.walnut, M.Wood, false)
		for _, s in { -1, 1 } do
			P(m, "Strut", Vector3.new(5.2, 0.4, 0.4), o * CFrame.new(s * 2.2, y + H + 2.2, z) * CFrame.Angles(0, 0, s * math.rad(48)), C.walnutLight, M.Wood)
		end
	end

	-- cosul semineului trece prin galerie
	span(m, "ChimneyStack", o, -1.5, 1.5, y, ridgeY + 0.5, -37.5, -34.5, h("9A6A52"), M.Brick)
	span(m, "ChimneyBand", o, -1.65, 1.65, y + 4.6, y + 5, -37.65, -34.35, C.brassDark, M.Metal, false)
	span(m, "ChimneyFoot", o, -1.75, 1.75, y, y + 0.8, -37.75, -34.25, STONE_DARK, M.Slate, false)

	-- turnulet-felinar pe coama, aprins: se vede din tot satul
	local lantern = o * CFrame.new(0, ridgeY + 0.6, 7)
	P(m, "CupolaBase", Vector3.new(3, 1.4, 3), lantern * CFrame.new(0, 0.2, 0), STONE, M.Cobblestone)
	local glow = P(m, "CupolaGlow", Vector3.new(1.9, 1.9, 1.9), lantern * CFrame.new(0, 1.85, 0), h("F4B860"), M.Neon)
	glow.CastShadow = false
	for _, x in { -1.1, 1.1 } do
		for _, z in { -1.1, 1.1 } do
			P(m, "CupolaPost", Vector3.new(0.3, 1.9, 0.3), lantern * CFrame.new(x, 1.85, z), C.walnut, M.Wood)
		end
	end
	for i = 0, 4 do
		local w = 3.3 - i * 0.65
		P(m, "CupolaRoof", Vector3.new(w, 0.45, w), lantern * CFrame.new(0, 3.02 + i * 0.44, 0), h("8C4A34"), M.ClayRoofTiles)
	end
	V(m, "VanePole", lantern, 5, 1.8, 0.14, C.brass, M.Metal)
	P(m, "VaneArrow", Vector3.new(2.2, 0.12, 0.12), lantern * CFrame.new(0, 6.1, 0) * CFrame.Angles(0, 0.6, 0), C.brass, M.Metal)
	ball(m, "VaneWheel", Vector3.one * 0.7, lantern * CFrame.new(0, 6.9, 0), h("F2C35A"), M.SmoothPlastic)

	-- interior: covor, mese de degustare, plante, candelabre
	B.rug(m, o * CFrame.new(0, y, -9), 9, 40, h("35506A"), h("8A6A3A"), 5)
	roundTable(m, o * CFrame.new(0, y, -24), 4)
	roundTable(m, o * CFrame.new(0, y, 6), 4)
	for i, z in { -24, 6 } do
		local top = o * CFrame.new(0, y + 2.85, z)
		if i == 1 then
			V(m, "TastingBoard", top, 0, 0.12, 1.8, C.walnutLight, M.Wood)
			V(m, "TastingWheel", top * CFrame.new(-0.2, 0, 0.1), 0.12, 0.5, 1, h("E5B84B"), M.SmoothPlastic)
			wedge(m, "TastingSlice", Vector3.new(0.4, 0.35, 0.6), top * CFrame.new(0.6, 0.295, -0.2) * CFrame.Angles(0, 0.8, 0), h("F4D98B"), M.SmoothPlastic)
		else
			-- aici apare ultimul platou livrat (BoardService)
			local spot = P(m, "GalleryBoardSpot", Vector3.one * 0.2, top, C.marble, M.SmoothPlastic)
			spot.Transparency = 1
			spot.CastShadow = false
		end
	end
	for _, at in { Vector3.new(-12.6, 0, -24), Vector3.new(12.6, 0, -24), Vector3.new(12.6, 0, -32), Vector3.new(-12.4, 0, 12.4), Vector3.new(12.4, 0, 12.4) } do
		local pot = o * CFrame.new(at.X, y, at.Z)
		V(m, "Pot", pot, 0, 1.3, 1.5, h("B5684A"), M.SmoothPlastic, true)
		V(m, "PotRim", pot, 1.3, 0.2, 1.7, h("9A5238"), M.SmoothPlastic)
		for k = 0, 4 do
			local a = k * 2.4
			ball(m, "Foliage", Vector3.one * (1.5 - k * 0.12), pot * CFrame.new(math.cos(a) * 0.45, 2 + k * 0.5, math.sin(a) * 0.45), if k % 2 == 0 then h("5E8A48") else h("77A558"), M.LeafyGrass)
		end
	end
	for _, z in { -30, 0 } do
		-- B.chandelier atarna de bolta pivnitei (y = 17): aici e mutat sub coama
		B.chandelier(m, o * CFrame.new(0, y + 13 - 17, 0), z)
		V(m, "ChandelierChain", o * CFrame.new(0, 0, z), y + 12.8, ridgeY - y - 13, 0.12, C.brassDark, M.Metal)
	end
	for _, d in m:GetDescendants() do
		if d:IsA("PointLight") then
			d.Shadows = false
		end
	end
end

------------------------------------------------------------------
-- API: (re)construieste doar cand s-a schimbat ceva
------------------------------------------------------------------
function Floors.build(cellar: Model, o: CFrame, unlocked: { basement: boolean, upperGallery: boolean })
	local ids: { string } = {}
	if unlocked.upperGallery then
		table.insert(ids, "upperGallery")
	end
	if unlocked.basement then
		table.insert(ids, "basement")
	end
	local state = table.concat(ids, ",")
	local old = cellar:FindFirstChild("Floors")
	if old and cellar:GetAttribute("Floors") == state then
		return
	elseif old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Floors"
	for _, def in UpgradesPlusConfig.Floors do
		local camp = def.camp :: string
		local m = Instance.new("Model")
		m.Name = def.id
		local x = CellarSpace.STAIR_DOOR[camp]
		B.archTrim(m, o * CFrame.new(0, 0, -41.25), { x = x, w = 4.4, sill = 0, spring = 5 }, 2.9, 0.35, C.marbleVein, M.Marble)
		doorSign(m, o, x, def)
		if not (unlocked :: any)[camp] then
			sealedDoor(m, o, x, def)
		elseif camp == "basement" then
			basement(m, o)
		else
			gallery(m, o, unlocked.basement)
		end
		m.Parent = folder
	end
	folder.Parent = cellar
	cellar:SetAttribute("Floors", state)
end

return Floors
