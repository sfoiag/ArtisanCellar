--!strict
-- Genereaza procedural cate o pivnita boltita pentru fiecare jucator:
-- piatra de rau cu muschi, grinzi de stejar, felinare calde, praf auriu, rafturi extensibile.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local HttpService = game:GetService("HttpService")
local Types = require(Shared.Types)

local Services = script.Parent
local DataService = require(Services.DataService)
local AtmosphereService = require(Services.AtmosphereService)

type PlayerData = Types.PlayerData

local CellarService = {}

-- Dimensiuni pivnita (spatiu local)
local HALF_W = 17
local HALF_L = 38
local WALL_H = 9
local VAULT_R = HALF_W
local PLOT_SPACING = 120
local SLOT_SPACING = 3.6
local SHELF_LEN = GameConfig.SlotsPerShelf * SLOT_SPACING + 1.6
local SHELF_Z = { 26, 8, -10, -28 } -- de la intrare spre fund
local SHELF_DEPTH = 3.4
local BOARD_Y = 2.4

export type Cellar = {
	owner: Player,
	index: number,
	origin: CFrame,
	model: Model,
	shelves: Folder,
	slots: Folder,
	products: Folder,
}

local cellars: { [Player]: Cellar } = {}
local usedIndices: { [number]: boolean } = {}
local rng = Random.new()
local root: Folder

------------------------------------------------------------------
-- Helpers de constructie
------------------------------------------------------------------
-- Text localizat pe client: atribut Loc_<Proprietate> = {k, a}; tag "Localized"
local function localize(inst: Instance, prop: string, key: string, args: { [string]: any }?)
	(inst :: any)[prop] = Locale.t(key, args, "en")
	inst:SetAttribute("Loc_" .. prop, HttpService:JSONEncode({ k = key, a = args or {} }))
	CollectionService:AddTag(inst, "Localized")
end

local function vary(c: Color3, amount: number): Color3
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.clamp(s + rng:NextNumber(-amount, amount) * 0.5, 0, 1), math.clamp(v + rng:NextNumber(-amount, amount), 0, 1))
end

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = if collide == nil then true else collide
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function cylinder(parent: Instance, name: string, height: number, d: number, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = block(parent, name, Vector3.new(height, d, d), cf * CFrame.Angles(0, 0, math.rad(90)), color, material, false)
	p.Shape = Enum.PartType.Cylinder
	return p
end

------------------------------------------------------------------
-- Elemente
------------------------------------------------------------------
local function buildShell(model: Model, o: CFrame)
	local shell = Instance.new("Folder")
	shell.Name = "Shell"
	shell.Parent = model

	-- Podea din piatra + dale organice
	block(shell, "Floor", Vector3.new(HALF_W * 2 + 2, 1, HALF_L * 2 + 2), o * CFrame.new(0, -0.5, 0), Theme.PiatraInchisa, Enum.Material.Cobblestone)
	for _ = 1, 46 do
		local sx, sz = rng:NextNumber(2.5, 5), rng:NextNumber(2.5, 5)
		local x, z = rng:NextNumber(-HALF_W + 2, HALF_W - 2), rng:NextNumber(-HALF_L + 2, HALF_L - 2)
		block(shell, "Flag", Vector3.new(sx, 0.2, sz), o * CFrame.new(x, 0.05, z) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), vary(Theme.Piatra, 0.08), Enum.Material.Slate, false)
	end

	-- Pereti laterali
	for _, side in { -1, 1 } do
		local x = side * (HALF_W + 0.75)
		block(shell, "Wall", Vector3.new(1.5, WALL_H, HALF_L * 2), o * CFrame.new(x, WALL_H / 2, 0), Theme.Piatra, Enum.Material.Cobblestone)
		-- pietre iesite + muschi
		for _ = 1, 28 do
			local sz = Vector3.new(0.6, rng:NextNumber(0.8, 1.6), rng:NextNumber(1.4, 3))
			local y, z = rng:NextNumber(0.6, WALL_H - 0.5), rng:NextNumber(-HALF_L + 1, HALF_L - 1)
			block(shell, "Stone", sz, o * CFrame.new(x - side * 0.85, y, z), vary(Theme.Piatra, 0.1), Enum.Material.Slate, false)
		end
		for _ = 1, 10 do
			local z = rng:NextNumber(-HALF_L + 2, HALF_L - 2)
			local moss = block(shell, "Moss", Vector3.new(0.3, rng:NextNumber(0.6, 1.6), rng:NextNumber(2, 5)), o * CFrame.new(x - side * 0.8, rng:NextNumber(0.2, 1.2), z), vary(Theme.Salvie, 0.06), Enum.Material.Grass, false)
			moss.Shape = Enum.PartType.Block
		end
	end

	-- Bolta (cilindru segmentat) + nervuri de stejar
	local segments = 14
	local segAngle = math.pi / segments
	local segW = 2 * VAULT_R * math.sin(segAngle / 2) + 0.15
	for i = 0, segments - 1 do
		local a = segAngle * (i + 0.5)
		local cx, cy = math.cos(a) * (VAULT_R + 0.6), WALL_H + math.sin(a) * (VAULT_R + 0.6)
		local cf = o * CFrame.new(cx, cy, 0) * CFrame.Angles(0, 0, a - math.pi / 2)
		block(shell, "Vault", Vector3.new(segW, 1.2, HALF_L * 2), cf, vary(Theme.Piatra, 0.05), Enum.Material.Slate)
	end
	local ribZ = -HALF_L + 6
	while ribZ < HALF_L - 2 do
		for i = 0, segments - 1 do
			local a = segAngle * (i + 0.5)
			local cx, cy = math.cos(a) * (VAULT_R - 0.3), WALL_H + math.sin(a) * (VAULT_R - 0.3)
			local cf = o * CFrame.new(cx, cy, ribZ) * CFrame.Angles(0, 0, a - math.pi / 2)
			block(shell, "Rib", Vector3.new(segW, 1, 1.4), cf, Theme.Stejar, Enum.Material.Wood, false)
		end
		-- stalpi sub nervuri
		for _, side in { -1, 1 } do
			block(shell, "Post", Vector3.new(1.2, WALL_H, 1.4), o * CFrame.new(side * (HALF_W - 0.4), WALL_H / 2, ribZ), Theme.Stejar, Enum.Material.Wood, false)
		end
		ribZ += 12
	end

	-- Peretii din capete (fund + intrare cu usa arcuita)
	for _, zEnd in { -1, 1 } do
		local z = zEnd * (HALF_L + 0.75)
		local y = 0
		while y < WALL_H + VAULT_R do
			local rowH = 1.5
			local yc = y + rowH / 2
			local width = if yc <= WALL_H then HALF_W * 2 else 2 * math.sqrt(math.max(0, VAULT_R * VAULT_R - (yc - WALL_H) ^ 2))
			if width > 0.5 then
				if zEnd == 1 and yc < 8 then
					-- deschidere pentru usa (latime 6)
					local sideW = (width - 6) / 2
					for _, s in { -1, 1 } do
						block(shell, "EndWall", Vector3.new(sideW, rowH, 1.5), o * CFrame.new(s * (3 + sideW / 2), yc, z), vary(Theme.Piatra, 0.05), Enum.Material.Cobblestone)
					end
				else
					block(shell, "EndWall", Vector3.new(width + 0.5, rowH, 1.5), o * CFrame.new(0, yc, z), vary(Theme.Piatra, 0.05), Enum.Material.Cobblestone)
				end
			end
			y += rowH
		end
	end
	-- usa din lemn (inchisa, decor) + rama arcuita
	block(shell, "Door", Vector3.new(6, 8, 0.6), o * CFrame.new(0, 4, HALF_L + 0.3), Theme.Stejar, Enum.Material.WoodPlanks)
	for i = 0, 6 do
		local a = math.pi * i / 6
		block(shell, "DoorArch", Vector3.new(1.4, 1, 1.8), o * CFrame.new(math.cos(a) * 3.4, 7.2 + math.sin(a) * 1.6, HALF_L - 0.2) * CFrame.Angles(0, 0, a - math.pi / 2), Theme.Stejar, Enum.Material.Wood, false)
	end
	for _, s in { -1, 1 } do
		block(shell, "DoorBand", Vector3.new(5.6, 0.4, 0.15), o * CFrame.new(0, 4 + s * 2.2, HALF_L - 0.05), Theme.Cupru, Enum.Material.Metal, false)
	end
end

local function buildLantern(parent: Instance, o: CFrame, pos: Vector3, chainLen: number)
	local m = Instance.new("Model")
	m.Name = "Lantern"
	local anchorCF = o * CFrame.new(pos)
	local anchor = block(m, "Anchor", Vector3.new(0.4, 0.4, 0.4), anchorCF, Theme.Cupru, Enum.Material.Metal, false)
	m.PrimaryPart = anchor
	block(m, "Chain", Vector3.new(0.12, chainLen, 0.12), anchorCF * CFrame.new(0, -chainLen / 2, 0), Theme.StejarInchis, Enum.Material.Metal, false)
	local bodyCF = anchorCF * CFrame.new(0, -chainLen - 0.8, 0)
	block(m, "Cap", Vector3.new(1.3, 0.35, 1.3), bodyCF * CFrame.new(0, 0.85, 0), Theme.Cupru, Enum.Material.Metal, false)
	block(m, "Base", Vector3.new(1.2, 0.25, 1.2), bodyCF * CFrame.new(0, -0.8, 0), Theme.Cupru, Enum.Material.Metal, false)
	local glass = block(m, "Glass", Vector3.new(1, 1.4, 1), bodyCF, Color3.fromHex("FFD9A0"), Enum.Material.Glass, false)
	glass.Transparency = 0.45
	local flame = block(m, "Flame", Vector3.new(0.35, 0.55, 0.35), bodyCF * CFrame.new(0, -0.2, 0), Theme.Felinar, Enum.Material.Neon, false)
	flame.Shape = Enum.PartType.Ball
	flame.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = Theme.Felinar
	light.Range = 28
	light.Brightness = 1.6
	light.Shadows = true
	light.Parent = flame
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(m, "Bar", Vector3.new(0.12, 1.5, 0.12), bodyCF * CFrame.new(sx * 0.52, 0, sz * 0.52), Theme.Cupru, Enum.Material.Metal, false)
		end
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
	m.Parent = parent
	CollectionService:AddTag(m, "Lantern")
end

local function buildDecor(model: Model, o: CFrame)
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = model

	-- Felinare pe axa centrala, atarnate de bolta
	for z = -HALF_L + 8, HALF_L - 6, 14 do
		buildLantern(decor, o, Vector3.new(0, WALL_H + VAULT_R - 0.4, z), rng:NextNumber(5, 8))
	end

	-- Butoaie stivuite in fund
	local function barrel(cf: CFrame)
		local b = block(decor, "Barrel", Vector3.new(3.6, 3, 3), cf * CFrame.Angles(0, math.rad(90), 0), vary(Theme.Stejar, 0.06), Enum.Material.WoodPlanks)
		b.Shape = Enum.PartType.Cylinder
		for _, dz in { -1.1, 1.1 } do
			local band = block(decor, "Band", Vector3.new(0.25, 3.08, 3.08), cf * CFrame.new(0, 0, dz) * CFrame.Angles(0, math.rad(90), 0), Theme.Cupru, Enum.Material.Metal, false)
			band.Shape = Enum.PartType.Cylinder
		end
	end
	for i = -2, 2 do
		barrel(o * CFrame.new(i * 3.2, 1.5, -HALF_L + 2.2))
	end
	for i = -1, 1 do
		barrel(o * CFrame.new(i * 3.2 + 1.6, 4.3, -HALF_L + 2.2))
	end

	-- Fereastra inalta cu raza de lumina calda (fund)
	local winCF = o * CFrame.new(0, WALL_H + 8, -HALF_L - 0.2)
	local win = block(decor, "Window", Vector3.new(3, 3.5, 0.4), winCF, Color3.fromHex("FFE2B0"), Enum.Material.Neon, false)
	win.Transparency = 0.1
	local shaftLen = 26
	local dir = Vector3.new(0, -math.sin(math.rad(38)), math.cos(math.rad(38)))
	local winPos = winCF.Position
	local shaftCF = CFrame.lookAt(winPos, winPos + o:VectorToWorldSpace(dir)) * CFrame.new(0, 0, -shaftLen / 2)
	local shaft = block(decor, "LightShaft", Vector3.new(3.2, 3.6, shaftLen), shaftCF, Color3.fromHex("FFD9A0"), Enum.Material.Neon, false)
	shaft.Transparency = 0.93
	shaft.CastShadow = false
	shaft.CanQuery = false
	AtmosphereService.createDust(decor, shaftCF, Vector3.new(4, 4, shaftLen), 10)

	-- Ciuperci luminoase pe langa pereti (accent Ghibli)
	for _ = 1, 9 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x, z = side * (HALF_W - rng:NextNumber(0.6, 1.4)), rng:NextNumber(-HALF_L + 3, HALF_L - 3)
		local base = o * CFrame.new(x, 0, z)
		local h = rng:NextNumber(0.4, 0.9)
		cylinder(decor, "Stem", h, 0.22, base * CFrame.new(0, h / 2, 0), Theme.Pergament, Enum.Material.SmoothPlastic)
		local cap = block(decor, "Cap", Vector3.new(0.8, 0.35, 0.8), base * CFrame.new(0, h, 0), Color3.fromHex("9BE3C8"), Enum.Material.Neon, false)
		cap.Shape = Enum.PartType.Ball
		cap.Transparency = 0.15
	end

	-- Buchete de ierburi uscate atarnate
	for _ = 1, 8 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local z = rng:NextNumber(-HALF_L + 3, HALF_L - 3)
		local cf = o * CFrame.new(side * (HALF_W - 0.6), WALL_H - 0.8, z)
		block(decor, "Herb", Vector3.new(0.5, 1.4, 0.5), cf, vary(Theme.Muschi, 0.1), Enum.Material.Grass, false)
		block(decor, "HerbTie", Vector3.new(0.55, 0.15, 0.55), cf * CFrame.new(0, 0.6, 0), Theme.Cupru, Enum.Material.Fabric, false)
	end

	-- Praf auriu prin toata pivnita
	AtmosphereService.createDust(decor, o * CFrame.new(0, 6, 0), Vector3.new(HALF_W * 2 - 2, 10, HALF_L * 2 - 4), 12)
end

------------------------------------------------------------------
-- Rafturi
------------------------------------------------------------------
local function shelfTransform(raftIndex: number): (number, number)
	-- impare: stanga, pare: dreapta; perechi de la intrare spre fund
	local side = if raftIndex % 2 == 1 then -1 else 1
	local row = math.ceil(raftIndex / 2)
	return side, SHELF_Z[row] or SHELF_Z[#SHELF_Z]
end

local function shelfCFrame(c: Cellar, raftIndex: number): CFrame
	local side, z = shelfTransform(raftIndex)
	local x = side * (HALF_W - SHELF_DEPTH / 2 - 0.3)
	-- orientat cu fata spre centru: -side pe X
	return c.origin * CFrame.new(x, 0, z) * CFrame.Angles(0, if side == -1 then math.rad(-90) else math.rad(90), 0)
end

-- CFrame-ul bazei unui produs pe slot
function CellarService.slotCFrame(c: Cellar, raftIndex: number, slotIndex: number): CFrame
	local cf = shelfCFrame(c, raftIndex)
	local offset = (slotIndex - (GameConfig.SlotsPerShelf + 1) / 2) * SLOT_SPACING
	return cf * CFrame.new(offset, BOARD_Y + 0.2, 0)
end

local function buildShelf(c: Cellar, raftIndex: number)
	local m = Instance.new("Model")
	m.Name = "Shelf" .. raftIndex
	local cf = shelfCFrame(c, raftIndex)
	local oak = vary(Theme.Stejar, 0.04)
	-- stalpi
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(m, "Upright", Vector3.new(0.5, 9, 0.5), cf * CFrame.new(sx * (SHELF_LEN / 2 - 0.25), 4.5, sz * (SHELF_DEPTH / 2 - 0.25)), oak, Enum.Material.Wood)
		end
	end
	-- polite: jos (produse), sus (decor)
	block(m, "Board", Vector3.new(SHELF_LEN, 0.4, SHELF_DEPTH), cf * CFrame.new(0, BOARD_Y, 0), oak, Enum.Material.WoodPlanks)
	block(m, "TopBoard", Vector3.new(SHELF_LEN, 0.35, SHELF_DEPTH), cf * CFrame.new(0, 8.6, 0), oak, Enum.Material.WoodPlanks)
	block(m, "Back", Vector3.new(SHELF_LEN, 8.8, 0.2), cf * CFrame.new(0, 4.6, SHELF_DEPTH / 2 - 0.1), vary(Theme.StejarInchis, 0.04), Enum.Material.WoodPlanks)
	-- borcanase decorative sus
	for i = 1, 3 do
		local jar = block(m, "DecoJar", Vector3.new(0.6, 0.8, 0.6), cf * CFrame.new(-SHELF_LEN / 2 + i * (SHELF_LEN / 4), 9.2, 0), vary(Theme.Felinar, 0.15), Enum.Material.Glass, false)
		jar.Transparency = 0.3
	end
	-- eticheta de lemn cu numarul raftului
	local tag = block(m, "Tag", Vector3.new(1.6, 0.8, 0.1), cf * CFrame.new(0, BOARD_Y - 0.6, -SHELF_DEPTH / 2 - 0.05), Theme.PergamentInchis, Enum.Material.Wood, false)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(160, 80)
	sg.LightInfluence = 0.6
	sg.Parent = tag
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	localize(lbl, "Text", "shelf_n", { n = raftIndex })
	lbl.Font = Theme.Font
	lbl.TextScaled = true
	lbl.TextColor3 = Theme.Cerneala
	lbl.Parent = sg
	m.Parent = c.shelves

	-- sloturi (invizibile, tinta pentru plasare)
	for s = 1, GameConfig.SlotsPerShelf do
		local slotCF = CellarService.slotCFrame(c, raftIndex, s)
		local slot = block(c.slots, "Slot", Vector3.new(SLOT_SPACING - 0.4, 0.3, SHELF_DEPTH - 0.4), slotCF * CFrame.new(0, 0.05, 0), Theme.Felinar, Enum.Material.Neon, false)
		slot.Transparency = 1
		slot.CastShadow = false
		slot:SetAttribute("Owner", c.owner.UserId)
		slot:SetAttribute("Raft", raftIndex)
		slot:SetAttribute("Slot", s)
		CollectionService:AddTag(slot, "CellarSlot")
	end
end

local function shelfCount(data: PlayerData): number
	return math.min(GameConfig.MaxShelves, GameConfig.StartingShelves + data.nivelPivnita - 1)
end
CellarService.shelfCount = shelfCount

local function buildUpgradeSign(c: Cellar, data: PlayerData)
	local old = c.model:FindFirstChild("UpgradeSign")
	if old then
		old:Destroy()
	end
	local count = shelfCount(data)
	if count >= GameConfig.MaxShelves then
		return
	end
	local cost = GameConfig.ShelfUpgradeCost(data.nivelPivnita)
	local cf = shelfCFrame(c, count + 1)
	local m = Instance.new("Model")
	m.Name = "UpgradeSign"
	block(m, "Post", Vector3.new(0.4, 4, 0.4), cf * CFrame.new(0, 2, 0), Theme.Stejar, Enum.Material.Wood)
	local board = block(m, "Board", Vector3.new(4, 2.2, 0.3), cf * CFrame.new(0, 4.2, 0), Theme.PergamentInchis, Enum.Material.Wood)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(400, 220)
	sg.LightInfluence = 0.5
	sg.Parent = board
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.92, 0.9)
	lbl.Position = UDim2.fromScale(0.04, 0.05)
	lbl.BackgroundTransparency = 1
	lbl.RichText = true
	localize(lbl, "Text", "new_shelf_sign", { cost = cost })
	lbl.Font = Theme.Font
	lbl.TextScaled = true
	lbl.TextColor3 = Theme.Cerneala
	lbl.Parent = sg
	local prompt = Instance.new("ProximityPrompt")
	localize(prompt, "ActionText", "prompt_build_shelf")
	localize(prompt, "ObjectText", "prompt_cost", { cost = cost })
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = board
	prompt.Triggered:Connect(function(p: Player)
		if p == c.owner then
			CellarService.upgradeShelf(p)
		end
	end)
	m.Parent = c.model
end

local function buildNameSign(c: Cellar)
	local cf = c.origin * CFrame.new(0, 10.2, HALF_L - 0.1)
	local board = block(c.model, "NameSign", Vector3.new(9, 1.8, 0.3), cf, Theme.PergamentInchis, Enum.Material.Wood, false)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(900, 180)
	sg.LightInfluence = 0.5
	sg.Parent = board
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	localize(lbl, "Text", "cellar_of", { name = c.owner.DisplayName })
	lbl.Font = Theme.FontScris
	lbl.TextScaled = true
	lbl.TextColor3 = Theme.Cerneala
	lbl.Parent = sg
end

function CellarService.rebuildShelves(player: Player)
	local c = cellars[player]
	local data = DataService.get(player)
	if not c or not data then
		return
	end
	c.shelves:ClearAllChildren()
	c.slots:ClearAllChildren()
	for i = 1, shelfCount(data) do
		buildShelf(c, i)
	end
	buildUpgradeSign(c, data)
end

function CellarService.upgradeShelf(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	if shelfCount(data) >= GameConfig.MaxShelves then
		Remotes.event("Notify"):FireClient(player, "n_shelves_full", nil, "info")
		return
	end
	local cost = GameConfig.ShelfUpgradeCost(data.nivelPivnita)
	if data.bani < cost then
		Remotes.event("Notify"):FireClient(player, "n_need_money", { n = cost - math.floor(data.bani) }, "error")
		return
	end
	DataService.mutate(player, function(d)
		d.bani -= cost
		d.nivelPivnita += 1
	end)
	CellarService.rebuildShelves(player)
	Remotes.event("Notify"):FireClient(player, "n_new_shelf", nil, "success")
end

------------------------------------------------------------------
-- Ciclu de viata
------------------------------------------------------------------
-- LoadCharacterAsync (API nou) cu fallback pe LoadCharacter
local function loadCharacter(player: Player)
	if player.Parent == nil then
		return
	end
	local ok = pcall(function()
		player:LoadCharacterAsync()
	end)
	if not ok and player.Parent then
		(player :: any):LoadCharacter()
	end
end

local function allocIndex(): number
	local i = 1
	while usedIndices[i] do
		i += 1
	end
	usedIndices[i] = true
	return i
end

function CellarService.get(player: Player): Cellar?
	return cellars[player]
end

function CellarService.getByUserId(userId: number): Cellar?
	for p, c in cellars do
		if p.UserId == userId then
			return c
		end
	end
	return nil
end

function CellarService.spawnCFrame(c: Cellar): CFrame
	return c.origin * CFrame.new(0, 3.5, HALF_L - 6) * CFrame.Angles(0, 0, 0)
end

function CellarService.isInside(c: Cellar, pos: Vector3): boolean
	local lp = c.origin:PointToObjectSpace(pos)
	return math.abs(lp.X) <= HALF_W + 1 and math.abs(lp.Z) <= HALF_L + 1 and lp.Y > -5 and lp.Y < WALL_H + VAULT_R
end

function CellarService.teleport(player: Player, c: Cellar)
	local char = player.Character
	if char then
		char:PivotTo(CellarService.spawnCFrame(c))
	end
	player:SetAttribute("VisitingUserId", c.owner.UserId)
end

local function createCellar(player: Player, _data: PlayerData)
	local index = allocIndex()
	local origin = CFrame.new((index - 1) * PLOT_SPACING, 0, 0)
	local model = Instance.new("Model")
	model.Name = "Cellar_" .. player.UserId
	model:SetAttribute("Owner", player.UserId)

	local shelves = Instance.new("Folder")
	shelves.Name = "Shelves"
	shelves.Parent = model
	local slots = Instance.new("Folder")
	slots.Name = "Slots"
	slots.Parent = model
	local products = Instance.new("Folder")
	products.Name = "Products"
	products.Parent = model

	local c: Cellar = {
		owner = player,
		index = index,
		origin = origin,
		model = model,
		shelves = shelves,
		slots = slots,
		products = products,
	}
	cellars[player] = c

	buildShell(model, origin)
	buildDecor(model, origin)
	buildNameSign(c)
	model.Parent = root
	CellarService.rebuildShelves(player)

	local function onChar(char: Model)
		char:WaitForChild("HumanoidRootPart", 10)
		CellarService.teleport(player, c)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Died:Connect(function()
				task.wait(Players.RespawnTime)
				task.spawn(loadCharacter, player)
			end)
		end
	end
	player.CharacterAdded:Connect(onChar)
	-- personajul apare abia dupa ce pivnita exista (nu cade in gol)
	task.spawn(loadCharacter, player)
end

function CellarService.Init()
	root = Instance.new("Folder")
	root.Name = "Cellars"
	root.Parent = workspace

	-- spawn neutru (jucatorii sunt mutati imediat in pivnita lor)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(0, -0.5 + 0.01, HALF_L - 6)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Duration = 0
	spawn.Parent = workspace

	Players.CharacterAutoLoads = false
end

function CellarService.Start()
	DataService.onLoaded(createCellar)
	Players.PlayerRemoving:Connect(function(player: Player)
		local c = cellars[player]
		if c then
			-- vizitatorii se intorc acasa
			for _, other in Players:GetPlayers() do
				if other ~= player and other:GetAttribute("VisitingUserId") == player.UserId then
					local home = cellars[other]
					if home then
						CellarService.teleport(other, home)
					end
				end
			end
			c.model:Destroy()
			usedIndices[c.index] = nil
			cellars[player] = nil
		end
	end)

	Remotes.event("UpgradeShelf").OnServerEvent:Connect(function(player: Player)
		CellarService.upgradeShelf(player)
	end)

	Remotes.event("VisitCellar").OnServerEvent:Connect(function(player: Player, targetUserId: any)
		if type(targetUserId) ~= "number" then
			return
		end
		local target = CellarService.getByUserId(targetUserId)
		if target then
			CellarService.teleport(player, target)
		end
	end)
end

return CellarService
