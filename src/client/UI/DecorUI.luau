--!strict
-- Tabul "Decor" din "Pivnita mea" si fereastra in care alegi locul obiectului.
-- Clientul trimite doar id-uri (BuyDecor, PlaceDecor); DecorService verifica tot.
-- Obiectul tocmai asezat cade elastic in pivnita (Spring) cu o ploaie de scantei aurii.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local Spring = require(Shared.Modules.Spring)
local DecorConfig = require(Shared.Config.DecorConfig)
local C = require(script.Parent.Components)
local Layout = require(script.Parent.Layout)
local Windows = require(script.Parent.Windows)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local VFX = require(script.Parent.Parent.Controllers.VFX)

type DecorDef = DecorConfig.DecorDef
type DecorSlot = DecorConfig.DecorSlot

local DecorUI = {}

-- Bucati detinute si asezate (ownedDecor are cate o intrare pe bucata)
local function counts(id: string): (number, number)
	local d = ClientState.data
	local owned, placed = 0, 0
	if d then
		for _, o in d.ownedDecor do
			if o == id then
				owned += 1
			end
		end
		for _, p in d.placedDecor do
			if p.id == id then
				placed += 1
			end
		end
	end
	return owned, placed
end

local function occupant(slotId: string): string?
	local d = ClientState.data
	if not d then
		return nil
	end
	for _, p in d.placedDecor do
		if p.slot == slotId then
			return p.id
		end
	end
	return nil
end

-- "Galeria de Degustare 2" cand sunt mai multe locuri de acelasi fel in aceeasi zona
local function zoneName(slot: DecorSlot): string
	local n, mine = 0, 0
	for _, s in DecorConfig.Slots do
		if s.zona == slot.zona and s.fel == slot.fel then
			n += 1
			if s == slot then
				mine = n
			end
		end
	end
	return Locale.t(slot.zona) .. (if n > 1 then ` {mine}` else "")
end

-- Obiectul 3D adevarat (copie din ReplicatedStorage.DecorModels)
local function preview(parent: Instance, def: DecorDef)
	C.gradient(parent, Color3.fromHex("4E3A2A"), Color3.fromHex("241710"))
	local folder = ReplicatedStorage:FindFirstChild("DecorModels")
	local source = folder and folder:FindFirstChild(def.id)
	if not source then
		C.label(parent, def.emoji, UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.15, 0.15)).ZIndex = 6
		return
	end
	local model = source:Clone() :: Model
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.LightColor = Color3.fromHex("FFE3BC")
	vp.LightDirection = Vector3.new(0.5, -1.2, 0.8)
	vp.Ambient = Color3.fromHex("A08C74")
	vp.ZIndex = 5
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	local up = if def.fel == "rug" then 1.3 elseif def.fel == "ceiling" then 0.1 else 0.35
	local dir = Vector3.new(0.5, up, -1).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + dir * size.Magnitude * 1.75, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
end

local function art(f: Frame, def: DecorDef, w: number)
	local a = Instance.new("Frame")
	a.Size = UDim2.fromScale(w, 0.8)
	a.Position = UDim2.fromScale(0.025, 0.1)
	a.BackgroundColor3 = Color3.new(1, 1, 1)
	a.BorderSizePixel = 0
	a.ZIndex = 4
	a.Parent = f
	C.aspect(a, 1)
	C.corner(a, 0.14)
	C.stroke(a, Theme.Auriu, 2)
	preview(a, def)
end

local function text(parent: Instance, s: string, size: UDim2, pos: UDim2, color: Color3, font: Enum.Font): TextLabel
	local l = C.label(parent, s, size, pos, color, font)
	l.TextXAlignment = Enum.TextXAlignment.Left
	return l
end

-- Tabul din "Pivnita mea"
function DecorUI.render()
	local d = ClientState.data
	if not d then
		return
	end
	local touch = Layout.touch()
	local height = Windows.bodyHeight()
	local at = Windows.grid(#DecorConfig.List, 2, height / (if touch then 2 else 3))
	for i, def in DecorConfig.List do
		local f = Windows.card(at(i))
		art(f, def, 0.25)
		local owned, placed = counts(def.id)
		text(f, Locale.name(def), UDim2.fromScale(0.66, 0.24), UDim2.fromScale(0.31, 0.08), Theme.Cerneala, Theme.Font)
		local desc = text(f, Locale.desc(def), UDim2.fromScale(0.64, 0.26), UDim2.fromScale(0.31, 0.32), Theme.Stejar, Theme.FontText)
		desc.TextYAlignment = Enum.TextYAlignment.Top
		local status = if owned > 0 then Locale.t("decor_owned", { n = owned, p = placed }) else Locale.t("decor_kind_" .. def.fel)
		local st = text(f, status, UDim2.fromScale(0.64, 0.13), UDim2.fromScale(0.31, 0.585), if owned > 0 then Theme.Salvie else Theme.Stejar, Theme.FontText)
		st.TextTransparency = if owned > 0 then 0 else 0.25
		local size = UDim2.fromScale(0.315, 0.24)
		if owned > 0 then
			Windows.smallButton(f, Locale.t("decor_place"), size, UDim2.fromScale(0.31, 0.73), function()
				Windows.open("DecorLoc", def.id)
			end, Theme.Cupru)
		end
		-- se poate cumpara oricand inca o bucata
		local rich = d.bani >= def.pret
		Windows.smallButton(f, `{C.formatMoney(def.pret)} 💰`, size, UDim2.fromScale(0.655, 0.73), function()
			if rich then
				Remotes.event("BuyDecor"):FireServer(def.id)
			else
				ClientState.notify(Locale.t("n_no_money"), "error")
			end
		end, if rich then Theme.Salvie else Theme.PiatraInchisa)
	end
end

-- Fereastra cu locurile potrivite pentru un obiect (tab = id-ul obiectului)
local function renderSlots(id: string?)
	local d = ClientState.data
	local def = if id then DecorConfig.ById[id] else nil
	if not d or not def then
		return
	end
	local slots: { DecorSlot } = {}
	for _, s in DecorConfig.Slots do
		if s.fel == def.fel then
			table.insert(slots, s)
		end
	end
	local owned, placed = counts(def.id)
	local spare = owned - placed
	local n = #slots + 1
	local at = Windows.rows(n, Windows.bodyHeight() / math.max(4.5, math.min(n, 6)))
	local head = Windows.card(at(1))
	art(head, def, 0.17)
	text(head, Locale.name(def), UDim2.fromScale(0.75, 0.42), UDim2.fromScale(0.22, 0.1), Theme.Cerneala, Theme.Font)
	text(head, Locale.t("decor_spare", { n = owned, s = spare }), UDim2.fromScale(0.75, 0.32), UDim2.fromScale(0.22, 0.56), Theme.Stejar, Theme.FontText)
	-- fereastra ramane deschisa: se redeseneaza la fiecare schimbare, ca sa poti umple mai multe locuri
	local rich = d.bani >= def.pret
	for i, slot in slots do
		local f = Windows.card(at(i + 1))
		local open = slot.camp == nil or (d.unlockedFloors :: any)[slot.camp] == true
		local other = occupant(slot.id)
		text(f, zoneName(slot), UDim2.fromScale(0.6, 0.45), UDim2.fromScale(0.04, 0.08), Theme.Cerneala, Theme.Font)
		local state = if not open then Locale.t("decor_locked") elseif other and other ~= def.id then Locale.t("decor_taken", { decor = other }) elseif other then Locale.t("decor_is_here") else Locale.t("decor_free")
		text(f, state, UDim2.fromScale(0.6, 0.34), UDim2.fromScale(0.04, 0.56), if open and not other then Theme.Salvie else Theme.Stejar, Theme.FontText)
		local size, pos = UDim2.fromScale(0.3, 0.62), UDim2.fromScale(0.67, 0.19)
		if not open then
			continue
		elseif other == def.id then
			Windows.smallButton(f, Locale.t("decor_remove"), size, pos, function()
				Remotes.event("PlaceDecor"):FireServer(def.id, nil, slot.id)
			end, Theme.Stejar)
		elseif spare > 0 then
			Windows.smallButton(f, Locale.t(if other then "decor_swap" else "decor_here"), size, pos, function()
				Remotes.event("PlaceDecor"):FireServer(def.id, slot.id)
			end, if other then Theme.Cupru else Theme.Salvie)
		else
			-- nicio bucata in cufar: cumperi una noua direct pe locul acesta
			Windows.smallButton(f, `🛒 {C.formatMoney(def.pret)} 💰`, size, pos, function()
				if rich then
					Remotes.event("BuyDecor"):FireServer(def.id, slot.id)
				else
					ClientState.notify(Locale.t("n_no_money"), "error")
				end
			end, if rich then Theme.Salvie else Theme.PiatraInchisa)
		end
	end
end

-- Obiectul tocmai asezat: cade de sus, se turteste si sare (arc amortizat)
local function drop(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local placed = m:GetAttribute("PlacedAt")
	local cam = Workspace.CurrentCamera
	if type(placed) ~= "number" or Workspace:GetServerTimeNow() - placed > 3 or not cam then
		return
	end
	for _ = 1, 30 do
		if m.PrimaryPart then
			break
		end
		task.wait(0.05)
	end
	if not m.PrimaryPart or (m:GetPivot().Position - cam.CFrame.Position).Magnitude > 80 then
		return
	end
	local base = m:GetPivot()
	local _, size = m:GetBoundingBox()
	VFX.burst(base.Position + Vector3.new(0, math.min(size.Y, 6) / 2, 0), math.max(size.X, size.Z) / 2 + 1, VFX.Gold, 30)
	SoundController.play("Place")
	if m:GetAttribute("Fel") == "ceiling" then
		return -- ce atarna nu cade
	end
	local fall = Spring.new(3, 0.5, 3.2)
	fall:SetTarget(0)
	local squash = Spring.new(1, 0.28, 4)
	squash:SetTarget(1)
	local landed = false
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt: number)
		if m.Parent == nil then
			conn:Disconnect()
			return
		end
		local y = fall:Step(dt)
		if not landed and y < 0.08 then
			landed = true
			squash:Impulse(-2.2) -- turtire la atingere
			SoundController.play("Wood")
		end
		local k = math.clamp(squash:Step(dt), 0.75, 1.25)
		m:ScaleTo(k)
		m:PivotTo(base * CFrame.new(0, math.max(y, 0), 0))
		if landed and fall:IsResting(0.01) and squash:IsResting(0.002) then
			m:ScaleTo(1)
			m:PivotTo(base)
			conn:Disconnect()
		end
	end)
end

function DecorUI.Init()
	Windows.register("DecorLoc", { title = "win_decor_slot", render = renderSlots })
end

function DecorUI.Start()
	CollectionService:GetInstanceAddedSignal("DecorItem"):Connect(function(m: Instance)
		task.spawn(drop, m)
	end)
end

return DecorUI
