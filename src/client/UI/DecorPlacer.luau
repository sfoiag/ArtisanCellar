--!strict
-- Asezarea libera a decorului: o fantoma urmareste mouse-ul (sau degetul) prin pivnita ta,
-- verde unde se poate pune, rosie unde nu (DecorSpot, aceeasi verificare ca pe server).
-- Clic / ✔ = pune, R / ↻ = roteste, Q / ✖ = renunta. In modul "Aranjeaza" dai clic pe un obiect ca sa-l muti.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local DecorConfig = require(Shared.Config.DecorConfig)
local DecorSpot = require(Shared.Modules.DecorSpot)
local C = require(script.Parent.Components)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)

local player = Players.LocalPlayer

local Placer = {}

type State = {
	id: string?, -- nil = modul "Aranjeaza" (alegi ce muti)
	key: string?, -- bucata asezata care se muta
	ghost: Model?,
	highlight: Highlight?,
	rot: number,
	at: { number }?,
	ok: boolean,
}

local state: State? = nil
local pointer: Vector2? = nil -- ultima atingere pe telefon
local gui: ScreenGui
local hint: TextLabel
local buttons: { [string]: TextButton } = {}
local sellSure = false
local GREEN, RED = Color3.fromHex("7BE08A"), Color3.fromHex("FF6B5E")

local function myCellar(): (Model?, CFrame?)
	local cellars = Workspace:FindFirstChild("Cellars")
	if not cellars then
		return nil, nil
	end
	for _, m in cellars:GetChildren() do
		local origin = m:GetAttribute("Origin")
		if m:IsA("Model") and m:GetAttribute("Owner") == player.UserId and typeof(origin) == "CFrame" then
			return m, origin
		end
	end
	return nil, nil
end

local function pointerPos(): Vector2
	return pointer or UserInputService:GetMouseLocation()
end

-- Raza din ecran; trece prin cutiile altor obiecte de decor (sau le cauta, in modul Aranjeaza)
local function cast(cellar: Model, wantHitbox: boolean): RaycastResult?
	local cam = Workspace.CurrentCamera
	if not cam then
		return nil
	end
	local pos = pointerPos()
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { cellar }
	local origin, dir = ray.Origin, ray.Direction * 250
	for _ = 1, 6 do
		local hit = Workspace:Raycast(origin, dir, params)
		if not hit then
			return nil
		end
		local isBox = hit.Instance.Name == "DecorHitbox"
		if isBox == wantHitbox then
			return hit
		elseif wantHitbox then
			return nil -- un zid in fata obiectului
		end
		origin = hit.Position + ray.Direction * 0.05
	end
	return nil
end

local function ignoreModel(cellar: Model, key: string?): Instance?
	local folder = cellar:FindFirstChild("PlacedDecor")
	return if key and folder then folder:FindFirstChild(key) else nil
end

local function setButtons()
	local s = state
	local id = s and s.id
	local def = if id then DecorConfig.ById[id] else nil
	buttons.Confirm.Visible = id ~= nil
	buttons.Rotate.Visible = def ~= nil and def.fel ~= "wall"
	buttons.Store.Visible = s ~= nil and s.key ~= nil
	buttons.Sell.Visible = s ~= nil and s.key ~= nil
	sellSure = false
	buttons.Sell.Text = Locale.t("decor_btn_sell")
	hint.Text = if not s then "" elseif not def then Locale.t("decor_arrange_hint") else Locale.t("decor_place_hint_" .. def.fel, { decor = def.id })
end

local function clearGhost()
	local s = state
	if s and s.ghost then
		s.ghost:Destroy()
		s.ghost = nil
		s.highlight = nil
	end
end

function Placer.stop()
	clearGhost()
	state = nil
	pointer = nil
	gui.Enabled = false
	-- clicul care a oprit asezarea nu trebuie sa ajunga la rafturi
	task.defer(function()
		if not state then
			ClientState.decorPlacing = false
		end
	end)
end

local function makeGhost(id: string): (Model?, Highlight?)
	local folder = ReplicatedStorage:FindFirstChild("DecorModels")
	local source = folder and folder:FindFirstChild(id)
	if not source then
		return nil, nil
	end
	local g = source:Clone() :: Model
	g.Name = "DecorGhost"
	for _, d in g:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Transparency = math.max(d.Transparency, 0.35)
		end
	end
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 0.6
	hl.OutlineTransparency = 0
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.Parent = g
	g.Parent = Workspace
	return g, hl
end

-- Porneste asezarea unei bucati: din cufar (key = nil) sau mutarea uneia asezate
function Placer.start(id: string, key: string?)
	if not DecorConfig.ById[id] then
		return
	end
	clearGhost()
	ClientState.select(nil)
	ClientState.decorPlacing = true
	local g, hl = makeGhost(id)
	state = { id = id, key = key, ghost = g, highlight = hl, rot = 0, at = nil, ok = false }
	gui.Enabled = true
	setButtons()
end

-- Modul "Aranjeaza": clic pe un obiect de decor al tau ca sa-l muti sau sa-l pui in cufar
function Placer.arrange()
	clearGhost()
	ClientState.select(nil)
	ClientState.decorPlacing = true
	state = { id = nil, key = nil, rot = 0, at = nil, ok = false }
	gui.Enabled = true
	setButtons()
end

-- Tinta fixa pe ecran (ca o atingere), folosita si de auto-test
function Placer.point(pos: Vector2?)
	pointer = pos
end

function Placer.active(): boolean
	return state ~= nil
end

-- Locul propus pentru raza curenta (y lipit de podea, perete = fata spre camera)
local function propose(cellar: Model, origin: CFrame, fel: string, rot: number): ({ number }?, Vector3?)
	local hit = cast(cellar, false)
	if not hit then
		return nil, nil
	end
	local n = origin:VectorToObjectSpace(hit.Normal)
	local lp = origin:PointToObjectSpace(hit.Position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { cellar }
	local function floorBelow(from: Vector3): number?
		local down = Workspace:Raycast(from, origin:VectorToWorldSpace(Vector3.new(0, -30, 0)), params)
		return if down then origin:PointToObjectSpace(down.Position).Y else nil
	end
	if fel == "wall" then
		if math.abs(n.Y) > 0.35 then
			return nil, hit.Position
		end
		local hn = Vector3.new(n.X, 0, n.Z).Unit
		local y = floorBelow(hit.Position + hit.Normal * 0.6)
		if not y then
			return nil, hit.Position
		end
		return { lp.X, y, lp.Z, math.deg(math.atan2(-hn.X, -hn.Z)) }, hit.Position
	end
	if n.Y > 0.7 then
		return { lp.X, lp.Y, lp.Z, rot }, hit.Position
	elseif fel == "ceiling" and n.Y < -0.7 then
		local y = floorBelow(hit.Position + hit.Normal * 0.3)
		if y then
			return { lp.X, y, lp.Z, rot }, hit.Position
		end
	end
	return nil, hit.Position
end

local function update()
	local s = state
	if not s or not s.id or not s.ghost then
		return
	end
	local cellar, origin = myCellar()
	local def = DecorConfig.ById[s.id]
	if not cellar or not origin or not def then
		return
	end
	local at, where = propose(cellar, origin, def.fel, s.rot)
	local ignore = ignoreModel(cellar, s.key)
	local spot: DecorSpot.Result? = nil
	if at then
		if def.fel == "wall" then
			-- pe peretii cu lambriu sau pilastri, obiectul se trage putin in fata pana incape
			local hn = CFrame.Angles(0, math.rad(at[4]), 0).LookVector
			for step = 0, 8 do
				local tryAt = { at[1] + hn.X * step * 0.1, at[2], at[3] + hn.Z * step * 0.1, at[4] }
				local r = DecorSpot.check(cellar, origin, s.id, tryAt, ignore)
				if r then
					at, spot = tryAt, r
					break
				end
			end
		else
			spot = DecorSpot.check(cellar, origin, s.id, at, ignore)
		end
	end
	s.at = at
	s.ok = spot ~= nil
	local g = s.ghost :: Model
	if spot then
		g:PivotTo(origin * spot.cf * CFrame.new(0, if def.fel == "ceiling" then spot.top - 10 else 0, 0))
	elseif at then
		g:PivotTo(origin * CFrame.new(at[1], at[2], at[3]) * CFrame.Angles(0, math.rad(at[4]), 0))
	elseif where then
		g:PivotTo(CFrame.new(where) * origin.Rotation * CFrame.Angles(0, math.rad(s.rot), 0))
	end
	local hl = s.highlight
	if hl then
		hl.FillColor = if s.ok then GREEN else RED
		hl.OutlineColor = if s.ok then GREEN else RED
	end
end

local function confirm()
	local s = state
	if not s then
		return
	end
	if not s.id then
		-- Aranjeaza: alege bucata pe care ai dat clic
		local cellar = myCellar()
		local hit = cellar and cast(cellar, true)
		local m = hit and hit.Instance.Parent
		if m and m:IsA("Model") and m:GetAttribute("Owner") == player.UserId then
			local id = m:GetAttribute("Id")
			if type(id) == "string" then
				Placer.start(id, m.Name)
				SoundController.play("Wood")
			end
		end
		return
	end
	if not s.ok or not s.at then
		SoundController.play("Error")
		return
	end
	local at = s.at :: { number }
	Remotes.event("PlaceDecor"):FireServer(s.id, { at[1], at[2], at[3], at[4] }, s.key)
	Placer.stop()
end

local function rotate()
	local s = state
	if s then
		s.rot = (s.rot + DecorConfig.RotateStep) % 360
	end
end

-- Vinde bucata asezata care se muta (al doilea clic confirma)
local function sell()
	local s = state
	if not s or not s.id or not s.key then
		return
	end
	if not sellSure then
		sellSure = true
		buttons.Sell.Text = Locale.t("decor_sell_sure")
		return
	end
	Remotes.event("SellDecor"):FireServer(s.id, s.key)
	Placer.stop()
end

local function store()
	local s = state
	if s and s.id and s.key then
		Remotes.event("PlaceDecor"):FireServer(s.id, nil, s.key)
		Placer.stop()
	end
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "DecorPlacerGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 7
	gui.Enabled = false
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 0.97)
	bar.Size = UDim2.fromScale(0.5, 0.15)
	bar.BackgroundColor3 = Theme.Pergament
	bar.Parent = gui
	C.corner(bar, 0.2)
	C.stroke(bar, Theme.Auriu, 2)
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(330, 84)
	cons.MaxSize = Vector2.new(640, 120)
	cons.Parent = bar
	hint = C.label(bar, "", UDim2.fromScale(0.94, 0.32), UDim2.fromScale(0.03, 0.08), Theme.Cerneala, Theme.FontText)
	type Def = { name: string, key: string, color: Color3, fn: () -> () }
	local defs: { Def } = {
		{ name = "Confirm", key = "decor_btn_put", color = Theme.Salvie, fn = confirm },
		{ name = "Rotate", key = "decor_btn_rotate", color = Theme.Cupru, fn = rotate },
		{ name = "Store", key = "decor_btn_store", color = Theme.Stejar, fn = store },
		{ name = "Sell", key = "decor_btn_sell", color = Theme.Cupru, fn = sell },
		{ name = "Cancel", key = "decor_btn_cancel", color = Theme.PiatraInchisa, fn = Placer.stop },
	}
	for i, b in defs do
		local btn = C.button(bar, Locale.t(b.key), UDim2.fromScale(0.18, 0.4), UDim2.fromScale(0.11 + (i - 1) * 0.195, 0.7), b.fn, b.color)
		btn.Name = b.name
		buttons[b.name] = btn
	end
	gui.Parent = player:WaitForChild("PlayerGui")
end

function Placer.Init()
	buildGui()
	RunService.RenderStepped:Connect(update)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not state or processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			pointer = nil
			confirm()
		elseif input.UserInputType == Enum.UserInputType.Touch then
			-- pe telefon atingerea muta fantoma; pui cu ✔ (in Aranjeaza, atingerea alege obiectul)
			pointer = Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
			if state and not state.id then
				confirm()
			end
		elseif input.KeyCode == Enum.KeyCode.R then
			rotate()
		elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.Escape then
			Placer.stop()
		end
	end)
	player.CharacterRemoving:Connect(function()
		if state then
			Placer.stop()
		end
	end)
end

return Placer
