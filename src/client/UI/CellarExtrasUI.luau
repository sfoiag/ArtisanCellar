--!strict
-- "Pivnita mea": microclimat, spirite si capcane, decor (DecorUI), etaje, tematici. Clientul trimite doar id-ul;
-- pretul si ce detii se verifica in ExtrasService.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Types = require(Shared.Types)
local Remotes = require(Shared.Remotes)
local Locale = require(Shared.Locale)
local Config = require(Shared.Config.UpgradesPlusConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local GameConfig = require(Shared.Config.GameConfig)
local C = require(script.Parent.Components)
local HUD = require(script.Parent.HUD)
local Layout = require(script.Parent.Layout)
local Robux = require(script.Parent.Robux)
local Windows = require(script.Parent.Windows)
local DecorUI = require(script.Parent.DecorUI)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)
local SpiritController = require(script.Parent.Parent.Controllers.SpiritController)

type UpgradeDef = Types.UpgradeDef

local CellarExtrasUI = {}

local CLASSIC = { Color3.fromHex("A5654A"), Color3.fromHex("5A3322"), Color3.fromHex("7A4A2E") }

local function frame(parent: Instance, size: UDim2, pos: UDim2): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BorderSizePixel = 0
	f.ZIndex = 4
	f.Parent = parent
	return f
end

-- Obiectul 3D adevarat, pe catifea (modelele sunt puse de server in ReplicatedStorage)
local function preview(parent: Instance, def: UpgradeDef)
	C.gradient(parent, Color3.fromHex("6E2E2A"), Color3.fromHex("35141A"))
	local model: Model?
	if def.id == "SootDuster" then
		model = SpiritController.model()
	else
		local folder = ReplicatedStorage:FindFirstChild("UpgradeModels")
		local source = folder and folder:FindFirstChild(def.id)
		model = if source then source:Clone() :: Model else nil
	end
	if not model then
		return
	end
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.LightColor = Color3.fromHex("FFE3BC")
	vp.LightDirection = Vector3.new(0.6, -1.2, 1)
	vp.Ambient = Color3.fromHex("9A8872")
	vp.ZIndex = 5
	model.Parent = vp
	local cf, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 28
	local dir = model:GetPivot():VectorToWorldSpace(Vector3.new(0.45, if def.id == "ButterFloor" then 1.1 else 0.35, -1)).Unit
	cam.CFrame = CFrame.lookAt(cf.Position + dir * size.Magnitude * 2.05, cf.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
end

-- Perete / lemn / podea
local function swatch(parent: Frame, def: UpgradeDef)
	local a = def.aspect
	local colors = if a then { a.Pereti.culoare, (a.Accent or a.Panouri).culoare, a.Podea.culoare } else CLASSIC
	parent.ClipsDescendants = true
	for i, spec in { { 0, 0.5 }, { 0.5, 0.2 }, { 0.7, 0.3 } } do
		frame(parent, UDim2.fromScale(1, spec[2]), UDim2.fromScale(0, spec[1])).BackgroundColor3 = colors[i]
	end
end

-- Patron VIP: card lat, deasupra temelor
local function vipCard(size: UDim2, pos: UDim2)
	local def = MonetizationConfig.ById.VIP_Patron
	local f = Windows.card(size, pos)
	C.stroke(f, Theme.Auriu, 2.5)
	C.label(f, "👑", UDim2.fromScale(0.1, 0.76), UDim2.fromScale(0.02, 0.12), Theme.Cerneala, Theme.Font)
	local name = C.label(f, Locale.name(def), UDim2.fromScale(0.5, 0.4), UDim2.fromScale(0.14, 0.1), Color3.fromHex("A8741A"), Theme.Font)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local desc = C.label(f, Locale.desc(def), UDim2.fromScale(0.58, 0.34), UDim2.fromScale(0.14, 0.54), Theme.Stejar, Theme.FontText)
	desc.TextXAlignment = Enum.TextXAlignment.Left
	if Robux.owns(def.id) then
		C.label(f, Locale.t("robux_owned"), UDim2.fromScale(0.2, 0.4), UDim2.fromScale(0.77, 0.3), Theme.Salvie, Theme.Font)
	else
		Windows.smallButton(f, Robux.price(def.id), UDim2.fromScale(0.2, 0.6), UDim2.fromScale(0.77, 0.2), function()
			Robux.request(def.id)
		end, Theme.Cupru)
	end
end

-- Galeria (soare) si Crama (lumanare)
local function floorArt(art: Instance, def: UpgradeDef)
	local deep = def.camp == "basement"
	C.gradient(art, Color3.fromHex(if deep then "5C7285" else "FFE2A0"), Color3.fromHex(if deep then "26303C" else "C98A45"))
	C.label(art, if deep then "🕯️" else "☀️", UDim2.fromScale(0.7, 0.7), UDim2.fromScale(0.15, 0.15)).ZIndex = 6
end

-- Confirmarea de cumparare a unui etaj (deschisa de la usa sigilata sau din lista); tab = id-ul etajului
local function renderFloor(id: string?)
	local d = ClientState.data
	local def = if id then Config.FloorsById[id] else nil
	if not d or not def then
		return
	end
	local height = Windows.bodyHeight()
	local at = Windows.rows(1, if Layout.touch() then height / 1.4 else height)
	local f = Windows.card(at(1))
	local art = frame(f, UDim2.fromScale(0.26, 0.4), UDim2.fromScale(0.05, 0.07))
	C.aspect(art, 1)
	C.corner(art, 0.14)
	C.stroke(art, Theme.Auriu, 2.5)
	floorArt(art, def)
	local function line(text: string, x: number, y: number, hgt: number, color: Color3, font: Enum.Font)
		C.label(f, text, UDim2.fromScale(0.95 - x, hgt), UDim2.fromScale(x, y), color, font).TextXAlignment = Enum.TextXAlignment.Left
	end
	line(Locale.name(def), 0.34, 0.07, 0.14, Theme.Cerneala, Theme.Font)
	line(Locale.desc(def), 0.34, 0.24, 0.2, Theme.Stejar, Theme.FontText)
	line("🧀  " .. Locale.t("floor_shelves", { n = #(def.rafturi or {}) * GameConfig.SlotsPerShelf }), 0.06, 0.53, 0.085, Theme.Cerneala, Theme.FontText)
	line((if def.bonusViteza then "⏱️  " else "🌿  ") .. Locale.t("floor_" .. def.id), 0.06, 0.64, 0.085, Theme.Cerneala, Theme.FontText)
	if (d.unlockedFloors :: any)[def.camp] == true then
		C.label(f, Locale.t("extra_owned"), UDim2.fromScale(0.5, 0.12), UDim2.fromScale(0.25, 0.81), Theme.Salvie, Theme.Font)
		return
	end
	local rich = d.bani >= def.pret
	local text = if rich then Locale.t("btn_unlock_floor", { price = C.formatMoney(def.pret) }) else Locale.t("floor_missing", { n = C.formatMoney(math.ceil(def.pret - d.bani)) })
	Windows.smallButton(f, Locale.t("floor_back"), UDim2.fromScale(0.28, 0.16), UDim2.fromScale(0.06, 0.79), Windows.close, Theme.Stejar)
	Windows.smallButton(f, text, UDim2.fromScale(0.55, 0.16), UDim2.fromScale(0.39, 0.79), function()
		if rich then
			Remotes.event("BuyUpgrade"):FireServer(def.id)
			Windows.close()
		else
			ClientState.notify(Locale.t("n_no_money"), "error")
		end
	end, if rich then Theme.Salvie else Theme.PiatraInchisa)
end

local function render(tab: string?)
	local d = ClientState.data
	if not d then
		return
	end
	if tab == "tab_decor" then
		DecorUI.render()
		return
	end
	local list: { UpgradeDef } = {}
	local owned: { [string]: boolean } = {}
	for _, ids in { d.microclimateItems, d.spiritsHired, d.activeTraps, d.unlockedThemes } :: { { string } } do
		for _, id in ids do
			owned[id] = true
		end
	end
	local floors = tab == "tab_floors"
	if floors then
		list = Config.Floors
		for _, def in Config.Floors do
			owned[def.id] = (d.unlockedFloors :: any)[def.camp] == true
		end
	elseif tab == "tab_climate" then
		list = Config.Microclimate
	elseif tab == "tab_spirits" then
		list = table.clone(Config.Spirits)
		table.move(Config.Traps, 1, #Config.Traps, #list + 1, list)
	else
		for _, def in Config.Themes do
			if def.gamepass and Robux.owns(def.gamepass) then
				owned[def.id] = true
			end
			if not def.gamepass or owned[def.id] or Robux.enabled(def.gamepass) then
				table.insert(list, def)
			end
		end
	end
	local themes = tab == "tab_themes"
	local vip = themes and (Robux.owns("VIP_Patron") or Robux.enabled("VIP_Patron"))
	local first = if vip then 2 else 0 -- cardul VIP ocupa primul rand
	local touch = Layout.touch()
	local cols = touch or themes -- doua coloane
	-- totul incape fara derulare; pe telefon pe doua coloane
	local height = Windows.bodyHeight()
	local rowsCount = math.ceil((#list + first) / 2)
	local at = if cols then Windows.grid(#list + first, 2, height / (if touch then math.min(rowsCount, if themes then 3 else 2) else rowsCount)) else Windows.rows(#list, height / math.max(3, #list))
	if vip then
		local size, pos = at(1)
		vipCard(UDim2.fromScale(0.96, size.Y.Scale), UDim2.fromScale(0.02, pos.Y.Scale))
	end
	for i, def in list do
		local f = Windows.card(at(i + first))
		local art = frame(f, UDim2.fromScale(if cols then 0.23 else 0.17, 0.8), UDim2.fromScale(0.025, 0.1))
		C.aspect(art, 1)
		C.corner(art, 0.14)
		C.stroke(art, Theme.Auriu, 2)
		if themes then
			swatch(art, def)
		elseif floors then
			floorArt(art, def)
		else
			preview(art, def)
		end
		local x, w = if cols then 0.28 else 0.21, if cols then 0.36 else 0.46
		local name = C.label(f, Locale.name(def), UDim2.fromScale(w, if cols then 0.32 else 0.34), UDim2.fromScale(x, 0.1), Theme.Cerneala, Theme.Font)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local desc = C.label(f, Locale.desc(def), UDim2.fromScale(w, if cols then 0.46 else 0.4), UDim2.fromScale(x, if cols then 0.44 else 0.48), Theme.Stejar, Theme.FontText)
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextYAlignment = Enum.TextYAlignment.Top
		local size, pos = UDim2.fromScale(if cols then 0.32 else 0.28, if cols then 0.5 else 0.56), UDim2.fromScale(if cols then 0.66 else 0.7, if cols then 0.25 else 0.22)
		if themes and def.id ~= d.cellarTheme then
			-- buton de previzualizare sub cel de cumparare
			size, pos = UDim2.fromScale(0.32, 0.38), UDim2.fromScale(0.66, 0.1)
			local showing = Players.LocalPlayer:GetAttribute("ThemePreview") == def.id
			Windows.smallButton(f, Locale.t(if showing then "theme_preview_stop" else "theme_preview"), UDim2.fromScale(0.32, 0.36), UDim2.fromScale(0.66, 0.54), function()
				Remotes.event("PreviewTheme"):FireServer(if showing then "" else def.id)
				if not showing then
					Windows.close()
				end
			end, Theme.Stejar)
		end
		if def.id == d.cellarTheme or (owned[def.id] and not themes) then
			C.label(f, Locale.t(if themes then "extra_active" else "extra_owned"), UDim2.fromScale(size.X.Scale, 0.3), UDim2.fromScale(pos.X.Scale, 0.35), Theme.Salvie, Theme.Font)
		elseif owned[def.id] then
			Windows.smallButton(f, Locale.t("extra_use"), size, pos, function()
				Remotes.event("SetTheme"):FireServer(def.id)
			end, Theme.Cupru)
		elseif def.gamepass then
			local pass: string = def.gamepass
			Windows.smallButton(f, Robux.price(pass), size, pos, function()
				Robux.request(pass)
			end, Theme.Cupru)
		else
			Windows.smallButton(f, `{C.formatMoney(def.pret)} 💰`, size, pos, function()
				if floors then
					Windows.open("Etaj", def.id)
				else
					Remotes.event("BuyUpgrade"):FireServer(def.id)
				end
			end, if d.bani >= def.pret then Theme.Salvie else Theme.PiatraInchisa)
		end
	end
end

function CellarExtrasUI.Init()
	Windows.register("Pivnita", { title = "my_cellar", tabs = { "tab_climate", "tab_spirits", "tab_decor", "tab_floors", "tab_themes" }, render = render })
	Windows.register("Etaj", { title = "win_floor", render = renderFloor })
end

-- Banda de sus cat timp o tema e previzualizata: numele, secundele ramase si oprire
local function previewBanner()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "ThemePreviewGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.IgnoreGuiInset = false
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.fromScale(0.5, 0.075)
	bar.Size = UDim2.fromScale(0.36, 0.065)
	bar.BackgroundColor3 = Theme.Pergament
	bar.Visible = false
	bar.Parent = gui
	C.corner(bar, 0.4)
	C.stroke(bar, Theme.Auriu, 2)
	local cons = Instance.new("UISizeConstraint")
	cons.MinSize = Vector2.new(260, 40)
	cons.MaxSize = Vector2.new(560, 64)
	cons.Parent = bar
	local text = C.label(bar, "", UDim2.fromScale(0.72, 0.8), UDim2.fromScale(0.04, 0.1), Theme.Cerneala, Theme.Font)
	text.TextXAlignment = Enum.TextXAlignment.Left
	C.button(bar, Locale.t("theme_preview_stop"), UDim2.fromScale(0.2, 0.74), UDim2.fromScale(0.77, 0.13), function()
		Remotes.event("PreviewTheme"):FireServer("")
	end, Theme.Stejar)
	gui.Parent = player:WaitForChild("PlayerGui")
	local function update()
		local id = player:GetAttribute("ThemePreview")
		local endAt = player:GetAttribute("ThemePreviewEnd")
		bar.Visible = type(id) == "string" and type(endAt) == "number"
		if bar.Visible then
			local def = Config.ThemesById[id :: string]
			local left = math.max(0, math.ceil((endAt :: number) - workspace:GetServerTimeNow()))
			text.Text = Locale.t("theme_preview_bar", { theme = if def then Locale.name(def) else "", n = left })
		end
	end
	player:GetAttributeChangedSignal("ThemePreview"):Connect(function()
		update()
		Windows.refresh()
	end)
	task.spawn(function()
		while gui.Parent do
			update()
			task.wait(0.25)
		end
	end)
end

function CellarExtrasUI.Start()
	previewBanner()
	-- pass cumparat: cardurile se actualizeaza pe loc
	Players.LocalPlayer:GetAttributeChangedSignal("PaidRandomOk"):Connect(Windows.refresh)
	for _, def in MonetizationConfig.Passes do
		Players.LocalPlayer:GetAttributeChangedSignal("Pass_" .. def.id):Connect(Windows.refresh)
	end
	-- usile sigilate din pivnita deschid confirmarea
	local function hook(prompt: Instance)
		if prompt:IsA("ProximityPrompt") then
			prompt.Triggered:Connect(function(p: Player)
				if p == Players.LocalPlayer and not ClientState.busy then
					Windows.open("Etaj", prompt:GetAttribute("Floor") :: string)
				end
			end)
		end
	end
	CollectionService:GetInstanceAddedSignal("FloorPrompt"):Connect(hook)
	for _, prompt in CollectionService:GetTagged("FloorPrompt") do
		hook(prompt)
	end
	HUD.addSideButton(Locale.t("my_cellar"), "🏛️", 5, function()
		Windows.open("Pivnita")
	end)
end

return CellarExtrasUI
