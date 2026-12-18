--!strict
-- Ferestre tip pagina de jurnal de artizan: Inventar, Carte de Retete, Magazin, Vizite, Trading.
-- Clientul doar afiseaza si trimite intentii; serverul valideaza tot.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared.Theme)
local Remotes = require(Shared.Remotes)
local ItemsConfig = require(Shared.Config.ItemsConfig)
local ToolsConfig = require(Shared.Config.ToolsConfig)
local MutationsConfig = require(Shared.Config.MutationsConfig)
local BoardsConfig = require(Shared.Config.BoardsConfig)
local CaravanConfig = require(Shared.Config.CaravanConfig)
local RankMath = require(Shared.Modules.RankMath)
local BoardMath = require(Shared.Modules.BoardMath)
local Types = require(Shared.Types)
local Locale = require(Shared.Locale)

local C = require(script.Parent.Components)
local Layout = require(script.Parent.Layout)
local HUD = require(script.Parent.HUD)
local BoardReveal = require(script.Parent.BoardReveal)
local Robux = require(script.Parent.Robux)
local ClientState = require(script.Parent.Parent.Controllers.ClientState)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)

type PlayerData = Types.PlayerData
type FinishedProduct = Types.FinishedProduct

local player = Players.LocalPlayer

local Windows = {
	open = nil :: any,
	close = nil :: any,
	register = nil :: any,
	refresh = nil :: any,
	bodyHeight = nil :: any,
	rows = nil :: any,
	grid = nil :: any,
	card = nil :: any,
	smallButton = nil :: any,
}

local gui: ScreenGui
local window: Frame
local titleLbl: TextLabel
local tabsBar: Frame
local windowRatio: UIAspectRatioConstraint
local body: ScrollingFrame
local current: string? = nil
local currentTab: string? = nil
local shopStock: { [string]: number } = {}
local nextRestock = 0
local shopRerolls = 0
local rerollReadyAt = 0 -- pauza dintre reimprospatari, aceeasi ca pe server (CaravanConfig.RerollCooldown)
local closeBtn: TextButton
local DENSE = 1.4 -- pe telefon randurile sunt mai inalte, ca butoanele sa ramana usor de atins
local tradeState: any = nil
local tradeWin: Frame
local inviteFrame: Frame

------------------------------------------------------------------
-- Layout in ScrollingFrame (doar scale): randuri / grila
------------------------------------------------------------------
local function clearBody()
	for _, ch in body:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	body.CanvasPosition = Vector2.zero
end

-- rowFrac = inaltimea unui rand ca fractie din inaltimea ferestrei (CanvasSize se raporteaza la
-- parintele listei, nu la lista); continutul care incape nu se deruleaza
local function rows(n: number, rowFrac: number): (number) -> (UDim2, UDim2)
	if Layout.touch() then
		rowFrac *= DENSE
	end
	local k = math.max(body.Size.Y.Scale, n * rowFrac)
	body.CanvasSize = UDim2.fromScale(0, k)
	return function(i: number)
		local h = rowFrac / k
		return UDim2.fromScale(0.97, h * 0.9), UDim2.fromScale(0.015, (i - 1) * h + h * 0.05)
	end
end

local function grid(n: number, cols: number, cellFrac: number): (number) -> (UDim2, UDim2)
	local rowsCount = math.ceil(n / cols)
	local k = math.max(body.Size.Y.Scale, rowsCount * cellFrac)
	body.CanvasSize = UDim2.fromScale(0, k)
	return function(i: number)
		local r = (i - 1) // cols
		local c = (i - 1) % cols
		local h = cellFrac / k
		return UDim2.fromScale(1 / cols * 0.92, h * 0.92), UDim2.fromScale(c / cols + 0.04 / cols, r * h + h * 0.04)
	end
end

local function card(size: UDim2, pos: UDim2): Frame
	local f = Instance.new("Frame")
	f.Size = size
	f.Position = pos
	f.BackgroundColor3 = Theme.Pergament
	f.ZIndex = 3
	f.Parent = body
	C.corner(f, 0.12)
	C.stroke(f, Theme.Stejar, 1.5, 0.2)
	C.gradient(f, Color3.fromHex("FFF9EC"), Theme.PergamentInchis)
	return f
end

local function smallButton(parent: Instance, text: string, size: UDim2, pos: UDim2, onClick: () -> (), color: Color3?): TextButton
	local b = C.button(parent, text, size, pos, onClick, color)
	b.AnchorPoint = Vector2.zero
	return b
end

------------------------------------------------------------------
-- Pagini
------------------------------------------------------------------
-- title / tabs sunt chei de localizare
type Page = { title: string, tabs: { string }?, render: (tab: string?) -> () }
local pages: { [string]: Page } = {}

-- Inaltimea listei, ca fractie din fereastra
function Windows.bodyHeight(): number
	return body.Size.Y.Scale
end

-- Ferestre definite in alte module (ex: CellarExtrasUI)
function Windows.register(name: string, page: Page)
	pages[name] = page
end
Windows.rows, Windows.grid, Windows.card, Windows.smallButton = rows, grid, card, smallButton

local function render()
	if not current then
		return
	end
	local page = pages[current]
	clearBody()
	page.render(currentTab)
end

Windows.refresh = render

-- INVENTAR
pages.Inventar = {
	title = "win_inventory",
	tabs = { "tab_bases", "tab_products", "tab_tools" },
	render = function(tab)
		local d = ClientState.data
		if not d then
			return
		end
		if tab == "tab_bases" then
			local list = {}
			for _, item in ItemsConfig.List do
				if (d.inventarBaze[item.id] or 0) > 0 then
					table.insert(list, item)
				end
			end
			local at = rows(math.max(#list, 1), 0.2)
			if #list == 0 then
				C.label(body, Locale.t("no_bases"), UDim2.fromScale(0.9, 0.15), UDim2.fromScale(0.05, 0.05), Theme.Stejar, Theme.FontText)
			end
			for i, item in list do
				local s, p = at(i)
				local f = card(s, p)
				HUD.viewport(f, item.id, UDim2.fromScale(0.16, 0.9), UDim2.fromScale(0.01, 0.05))
				C.label(f, Locale.name(item), UDim2.fromScale(0.5, 0.4), UDim2.fromScale(0.19, 0.08), ItemsConfig.RarityColors[item.raritate]).TextXAlignment = Enum.TextXAlignment.Left
				C.label(f, Locale.t("base_line", { count = d.inventarBaze[item.id], time = C.formatTime(item.timpMaturare) }), UDim2.fromScale(0.5, 0.3), UDim2.fromScale(0.19, 0.55), Theme.Cerneala, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
				smallButton(f, Locale.t("btn_place"), UDim2.fromScale(0.24, 0.6), UDim2.fromScale(0.73, 0.2), function()
					ClientState.select(item.id)
					Windows.close()
				end, Theme.Salvie)
			end
		elseif tab == "tab_products" then
			local prods = d.inventarProduseFinite
			local at = rows(#prods + 1, 0.2)
			local total = 0
			for _, pr in prods do
				total += pr.valoare
			end
			local head = card(at(1))
			C.label(head, Locale.t("products_head", { count = #prods, total = C.formatMoney(total) }), UDim2.fromScale(0.6, 0.6), UDim2.fromScale(0.03, 0.2), Theme.Cerneala, Theme.Font).TextXAlignment = Enum.TextXAlignment.Left
			if #prods > 0 then
				smallButton(head, Locale.t("btn_sell_all"), UDim2.fromScale(0.28, 0.6), UDim2.fromScale(0.69, 0.2), function()
					Remotes.event("SellAll"):FireServer()
				end, Theme.Cupru)
			end
			for i, pr in prods do
				local def = ItemsConfig.ById[pr.itemId]
				if not def then
					continue
				end
				local f = card(at(i + 1))
				HUD.viewport(f, pr.itemId, UDim2.fromScale(0.16, 0.9), UDim2.fromScale(0.01, 0.05))
				C.label(f, Locale.name(def), UDim2.fromScale(0.52, 0.38), UDim2.fromScale(0.19, 0.06), ItemsConfig.RarityColors[def.raritate]).TextXAlignment = Enum.TextXAlignment.Left
				local tags = {}
				if pr.marimeMultiplicator >= MutationsConfig.Gigant.scalaMin then
					table.insert(tags, Locale.t("giant_tag", { scale = pr.marimeMultiplicator }))
				end
				for _, m in pr.mutatii do
					local md = MutationsConfig.ById[m]
					if md then
						table.insert(tags, Locale.name(md))
					end
				end
				C.label(f, if #tags > 0 then table.concat(tags, " · ") else Locale.t("classic"), UDim2.fromScale(0.52, 0.26), UDim2.fromScale(0.19, 0.45), Theme.Salvie, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
				C.label(f, C.formatMoney(pr.valoare) .. " 💰", UDim2.fromScale(0.3, 0.24), UDim2.fromScale(0.19, 0.72), Theme.Cupru, Theme.Font).TextXAlignment = Enum.TextXAlignment.Left
				smallButton(f, Locale.t("btn_sell"), UDim2.fromScale(0.22, 0.55), UDim2.fromScale(0.75, 0.22), function()
					Remotes.event("SellProduct"):FireServer(pr.uid)
				end, Theme.Cupru)
			end
		else -- Unelte
			local at = rows(#ToolsConfig.List + 1, 0.24)
			local head = card(at(1))
			C.label(head, Locale.t("fragments_head", { count = d.fragmenteUnelte }), UDim2.fromScale(0.9, 0.6), UDim2.fromScale(0.05, 0.2), Theme.Cerneala, Theme.Font)
			for i, t in ToolsConfig.List do
				local f = card(at(i + 1))
				local swatch = Instance.new("Frame")
				swatch.Size = UDim2.fromScale(0.1, 0.7)
				swatch.Position = UDim2.fromScale(0.03, 0.15)
				swatch.BackgroundColor3 = t.culoare
				swatch.ZIndex = 4
				swatch.Parent = f
				C.corner(swatch, 0.3)
				C.stroke(swatch, Theme.StejarInchis, 2)
				C.aspect(swatch, 1)
				C.label(f, Locale.name(t), UDim2.fromScale(0.5, 0.34), UDim2.fromScale(0.15, 0.06), Theme.Cerneala).TextXAlignment = Enum.TextXAlignment.Left
				C.label(f, Locale.t("tool_stats", { desc = Locale.desc(t), value = t.bonusValoare, luck = t.bonusDrop }), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.15, 0.44), Theme.Stejar, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
				if d.unelte[t.id] then
					if d.uneltaEchipata == t.id then
						C.label(f, Locale.t("equipped"), UDim2.fromScale(0.28, 0.4), UDim2.fromScale(0.69, 0.3), Theme.Salvie)
					else
						smallButton(f, Locale.t("btn_equip"), UDim2.fromScale(0.28, 0.5), UDim2.fromScale(0.69, 0.25), function()
							Remotes.event("EquipTool"):FireServer(t.id)
						end, Theme.Salvie)
					end
				else
					smallButton(f, `{C.formatMoney(t.pret)} 💰`, UDim2.fromScale(0.28, 0.4), UDim2.fromScale(0.69, 0.08), function()
						Remotes.event("BuyTool"):FireServer(t.id)
					end, Theme.Cupru)
					if t.fragmenteNecesare > 0 then
						smallButton(f, Locale.t("btn_forge", { count = t.fragmenteNecesare }), UDim2.fromScale(0.28, 0.4), UDim2.fromScale(0.69, 0.52), function()
							Remotes.event("CraftTool"):FireServer(t.id)
						end, Theme.Stejar)
					end
				end
			end
		end
	end,
}

-- CARTE DE RETETE (siluete pentru ce nu ai descoperit)
pages.Retete = {
	title = "win_recipes",
	tabs = { "tab_recipes", "tab_mutations" },
	render = function(tab)
		local d = ClientState.data
		if not d then
			return
		end
		if tab == "tab_mutations" then
			local list = { MutationsConfig.Gigant :: any }
			for _, m in MutationsConfig.List do
				table.insert(list, m)
			end
			local at = rows(#list + 1, 0.22)
			local head = card(at(1))
			C.label(head, Locale.t(if d.norocMutatie >= 0.3 then "luck_high" elseif d.norocMutatie >= 0.1 then "luck_mid" else "luck_low"), UDim2.fromScale(0.9, 0.36), UDim2.fromScale(0.05, 0.12), Theme.Cupru, Theme.Font)
			C.label(head, Locale.t("luck_info"), UDim2.fromScale(0.9, 0.3), UDim2.fromScale(0.05, 0.54), Theme.Stejar, Theme.FontText)
			for i, m in list do
				local known = d.statistici.mutatiiGasite[m.id] == true
				local f = card(at(i + 1))
				local orb = Instance.new("Frame")
				orb.Size = UDim2.fromScale(0.12, 0.7)
				orb.Position = UDim2.fromScale(0.03, 0.15)
				orb.BackgroundColor3 = if known then m.culoare else Theme.StejarInchis
				orb.ZIndex = 4
				orb.Parent = f
				C.corner(orb, 0.5)
				C.aspect(orb, 1)
				C.label(f, if known then Locale.name(m) else Locale.t("unknown"), UDim2.fromScale(0.7, 0.36), UDim2.fromScale(0.18, 0.08), Theme.Cerneala).TextXAlignment = Enum.TextXAlignment.Left
				local desc = if m.descriere then Locale.desc(m) else Locale.t("giant_desc")
				local mult = if m.multiplicator then `x{m.multiplicator}` else Locale.t("giant_mult", { min = MutationsConfig.Gigant.scalaMin, max = MutationsConfig.Gigant.scalaMax })
				C.label(f, if known then `{desc} ({mult})` else Locale.t("undiscovered"), UDim2.fromScale(0.78, 0.46), UDim2.fromScale(0.18, 0.48), Theme.Stejar, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
			end
			return
		end
		local at = grid(#ItemsConfig.List, 3, 0.42)
		for i, item in ipairs(ItemsConfig.List) do
			local known = d.reteteDeblocate[item.id] == true
			local f = card(at(i))
			local vp = HUD.viewport(f, item.id, UDim2.fromScale(0.8, 0.55), UDim2.fromScale(0.1, 0.04))
			if not known then
				-- silueta
				vp.Ambient = Color3.new(0, 0, 0)
				vp.LightColor = Color3.new(0, 0, 0)
				vp.ImageColor3 = Theme.StejarInchis
			end
			C.label(f, if known then Locale.name(item) else Locale.t("unknown"), UDim2.fromScale(0.9, 0.16), UDim2.fromScale(0.05, 0.6), if known then ItemsConfig.RarityColors[item.raritate] else Theme.Stejar)
			C.label(f, if known then Locale.t("recipe_info", { rarity = Locale.rarity(item.raritate), time = C.formatTime(item.timpMaturare), value = C.formatMoney(item.valoareBaza) }) else Locale.t("lost_recipe"), UDim2.fromScale(0.9, 0.2), UDim2.fromScale(0.05, 0.77), Theme.Cerneala, Theme.FontText)
		end
	end,
}

-- MAGAZIN
pages.Magazin = {
	title = "win_shop",
	render = function()
		local d = ClientState.data
		if not d then
			return
		end
		local list = {}
		for _, item in ItemsConfig.List do
			if shopStock[item.id] ~= nil then
				table.insert(list, item)
			end
		end
		local scroll = CaravanConfig.Scroll
		local hasScroll = shopStock[scroll.id] ~= nil and RankMath.recipes(d) < #ItemsConfig.List
		local offset = if hasScroll then 2 else 1
		local at = rows(#list + offset, 0.2)
		local head = card(at(1))
		local paid = Robux.canReroll()
		local textW = if paid then 0.4 else 0.54
		local timer = C.label(head, "", UDim2.fromScale(textW, 0.42), UDim2.fromScale(0.03, 0.12), Theme.Cerneala, Theme.Font)
		timer.TextXAlignment = Enum.TextXAlignment.Left
		C.label(head, Locale.t("restock_hint"), UDim2.fromScale(textW, 0.28), UDim2.fromScale(0.03, 0.58), Theme.Stejar, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
		local cost = CaravanConfig.RerollCost(shopRerolls)
		local maxed = shopRerolls >= CaravanConfig.RerollMax
		local affordable = d.bani >= cost and cost <= d.bani * CaravanConfig.RerollMaxShare
		local label = if maxed then Locale.t("reroll_max") else `🔄 {Locale.t("btn_restock")}\n{C.formatMoney(cost)} 💰`
		local btn = smallButton(head, label, UDim2.fromScale(if paid then 0.27 else 0.36, 0.74), UDim2.fromScale(if paid then 0.445 else 0.61, 0.13), function()
			if maxed or os.clock() < rerollReadyAt then
				return
			end
			if affordable then
				rerollReadyAt = os.clock() + CaravanConfig.RerollCooldown
			end
			Remotes.event("RerollShop"):FireServer()
		end, if affordable and not maxed then Theme.Cupru else Theme.PiatraInchisa)
		-- pauza: butonul numara inapoi, apoi revine la pret
		if not maxed and os.clock() < rerollReadyAt then
			local color = btn.BackgroundColor3
			btn.BackgroundColor3 = Theme.PiatraInchisa
			task.spawn(function()
				while btn.Parent and os.clock() < rerollReadyAt do
					btn.Text = "⏳ " .. Locale.t("reroll_wait", { s = math.ceil(rerollReadyAt - os.clock()) })
					task.wait(0.25)
				end
				if btn.Parent then
					btn.Text, btn.BackgroundColor3 = label, color
				end
			end)
		end
		if paid then
			-- intai sansele, apoi plata
			smallButton(head, Locale.t("btn_reroll_robux", { price = Robux.price("CaravanRerollRobux") }), UDim2.fromScale(0.245, 0.74), UDim2.fromScale(0.735, 0.13), function()
				Windows.open("Sanse")
			end, Theme.Salvie)
		end
		if hasScroll then
			local f = card(at(2))
			C.stroke(f, Theme.Auriu, 2.5)
			C.label(f, "📜", UDim2.fromScale(0.14, 0.72), UDim2.fromScale(0.02, 0.14), Theme.Cerneala, Theme.Font)
			C.label(f, Locale.name(scroll), UDim2.fromScale(0.5, 0.38), UDim2.fromScale(0.19, 0.1), ItemsConfig.RarityColors.Epic).TextXAlignment = Enum.TextXAlignment.Left
			C.label(f, Locale.desc(scroll), UDim2.fromScale(0.52, 0.28), UDim2.fromScale(0.19, 0.54), Theme.Stejar, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
			local price = scroll.pret(RankMath.recipes(d))
			if shopStock[scroll.id] > 0 then
				smallButton(f, `{C.formatMoney(price)} 💰`, UDim2.fromScale(0.24, 0.6), UDim2.fromScale(0.73, 0.2), function()
					Remotes.event("BuyItem"):FireServer(scroll.id)
				end, if d.bani >= price then Theme.Salvie else Theme.PiatraInchisa)
			else
				C.label(f, Locale.t("sold_out"), UDim2.fromScale(0.24, 0.4), UDim2.fromScale(0.73, 0.3), Theme.Stejar)
			end
		end
		task.spawn(function()
			while timer.Parent do
				timer.Text = Locale.t("restock_in", { time = C.formatTime(nextRestock - workspace:GetServerTimeNow()) })
				task.wait(1)
			end
		end)
		for i, item in list do
			local known = d.reteteDeblocate[item.id] == true
			local stock = shopStock[item.id] or 0
			local f = card(at(i + offset))
			local vp = HUD.viewport(f, item.id, UDim2.fromScale(0.16, 0.9), UDim2.fromScale(0.01, 0.05))
			if not known then
				vp.Ambient = Color3.new(0, 0, 0)
				vp.LightColor = Color3.new(0, 0, 0)
			end
			C.label(f, if known then Locale.name(item) else Locale.t("unknown_recipe_item"), UDim2.fromScale(0.5, 0.38), UDim2.fromScale(0.19, 0.06), ItemsConfig.RarityColors[item.raritate]).TextXAlignment = Enum.TextXAlignment.Left
			C.label(f, Locale.t("shop_line", { stock = stock, time = C.formatTime(item.timpMaturare), value = C.formatMoney(item.valoareBaza) }), UDim2.fromScale(0.52, 0.28), UDim2.fromScale(0.19, 0.5), Theme.Stejar, Theme.FontText).TextXAlignment = Enum.TextXAlignment.Left
			if known and stock > 0 then
				smallButton(f, `{C.formatMoney(item.pretCumparare)} 💰`, UDim2.fromScale(0.24, 0.55), UDim2.fromScale(0.73, 0.22), function()
					Remotes.event("BuyItem"):FireServer(item.id)
				end, if d.bani >= item.pretCumparare then Theme.Salvie else Theme.PiatraInchisa)
			else
				C.label(f, if known then Locale.t("sold_out") else "🔒", UDim2.fromScale(0.24, 0.4), UDim2.fromScale(0.73, 0.3), Theme.Stejar)
			end
		end
	end,
}

-- COMENZI DE PLATOURI
local BOARD_VELVET: { [string]: { Color3 } } = {
	Comun = { Color3.fromHex("7A5A3C"), Color3.fromHex("4A3322") },
	Rar = { Color3.fromHex("3F6B52"), Color3.fromHex("1F3A2C") },
	Epic = { Color3.fromHex("54406E"), Color3.fromHex("2B2040") },
	Legendar = { Color3.fromHex("6E2E2A"), Color3.fromHex("35141A") },
	Mitic = { Color3.fromHex("2F3A55"), Color3.fromHex("12151F") },
}

pages.Platouri = {
	title = "win_boards",
	render = function()
		local d = ClientState.data
		if not d then
			return
		end
		local at = rows(#d.comenzi, 0.49)
		for i, id in d.comenzi do
			local board = BoardsConfig.ById[id]
			if not board then
				continue
			end
			local chosen, have = BoardMath.pick(d.inventarProduseFinite, board)
			local f = card(at(i))
			-- platoul 3D pe catifea
			local velvet = Instance.new("Frame")
			velvet.Size = UDim2.fromScale(0.4, 0.88)
			velvet.Position = UDim2.fromScale(0.015, 0.06)
			velvet.BackgroundColor3 = Color3.new(1, 1, 1)
			velvet.ZIndex = 4
			velvet.Parent = f
			C.corner(velvet, 0.08)
			C.stroke(velvet, Theme.Auriu, 2)
			local v = BOARD_VELVET[board.raritate]
			C.gradient(velvet, v[1], v[2])
			BoardReveal.viewport(velvet, id, UDim2.fromScale(1, 0.94), UDim2.fromScale(0, 0.03))

			local function left(text: string, w: number, h: number, x: number, y: number, color: Color3, font: Enum.Font): TextLabel
				local l = C.label(f, text, UDim2.fromScale(w, h), UDim2.fromScale(x, y), color, font)
				l.TextXAlignment = Enum.TextXAlignment.Left
				return l
			end
			left(Locale.name(board), 0.4, 0.15, 0.435, 0.06, ItemsConfig.RarityColors[board.raritate], Theme.Font)
			left(`<i>{Locale.desc(board)}</i>`, 0.54, 0.1, 0.435, 0.215, Theme.Stejar, Theme.FontText)
			local tag = C.label(f, Locale.rarity(board.raritate), UDim2.fromScale(0.13, 0.11), UDim2.fromScale(0.855, 0.08), Theme.Pergament, Theme.Font)
			tag.BackgroundTransparency = 0
			tag.BackgroundColor3 = ItemsConfig.RarityColors[board.raritate]
			C.corner(tag, 0.5)
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0.1, 0)
			pad.PaddingRight = UDim.new(0.1, 0)
			pad.PaddingTop = UDim.new(0.08, 0)
			pad.PaddingBottom = UDim.new(0.08, 0)
			pad.Parent = tag

			-- ingrediente
			for k, ing in board.ingrediente do
				local count = math.min(have[ing.item] or 0, ing.n)
				local ok = count >= ing.n
				local chip = Instance.new("Frame")
				chip.Size = UDim2.fromScale(0.128, 0.34)
				chip.Position = UDim2.fromScale(0.435 + (k - 1) * 0.138, 0.345)
				chip.BackgroundColor3 = if ok then Color3.fromHex("DDE6C8") else Theme.PergamentInchis
				chip.ZIndex = 4
				chip.Parent = f
				C.corner(chip, 0.14)
				C.stroke(chip, if ok then Theme.Salvie else Theme.Stejar, 2, if ok then 0 else 0.5)
				HUD.viewport(chip, ing.item, UDim2.fromScale(0.9, 0.64), UDim2.fromScale(0.05, 0.02))
				C.label(chip, `{count}/{ing.n}`, UDim2.fromScale(0.9, 0.3), UDim2.fromScale(0.05, 0.67), if ok then Theme.Salvie else Theme.Cupru, Theme.Font).ZIndex = 6
			end

			local pay = if chosen then BoardMath.reward(chosen, board) else BoardMath.baseReward(board)
			left(`{if chosen then "" else "~"}{C.formatMoney(pay)} 💰`, 0.25, 0.13, 0.435, 0.72, Theme.Cerneala, Theme.Font)
			left(Locale.t("board_bonus", { mult = BoardMath.multiplier(board) }), 0.24, 0.08, 0.435, 0.855, Theme.Salvie, Theme.Font)
			if chosen then
				smallButton(f, Locale.t("btn_craft"), UDim2.fromScale(0.19, 0.21), UDim2.fromScale(0.79, 0.725), function()
					Windows.close()
					Remotes.event("CraftBoard"):FireServer(i)
				end, Theme.Salvie)
			else
				C.label(f, Locale.t("board_collect"), UDim2.fromScale(0.19, 0.1), UDim2.fromScale(0.79, 0.78), Theme.Stejar, Theme.FontText)
			end
			smallButton(f, Locale.t("btn_reroll"), UDim2.fromScale(0.095, 0.21), UDim2.fromScale(0.685, 0.725), function()
				Remotes.event("RerollBoard"):FireServer(i)
			end, Theme.Stejar)
		end
	end,
}

-- VIZITE & SCHIMBURI
pages.Vizite = {
	title = "win_neighbors",
	render = function()
		local others = {}
		for _, p in Players:GetPlayers() do
			if p ~= player then
				table.insert(others, p)
			end
		end
		local at = rows(#others + 1, 0.2)
		local head = card(at(1))
		C.label(head, Locale.t("my_cellar"), UDim2.fromScale(0.5, 0.6), UDim2.fromScale(0.04, 0.2), Theme.Cerneala).TextXAlignment = Enum.TextXAlignment.Left
		smallButton(head, Locale.t("btn_home"), UDim2.fromScale(0.26, 0.6), UDim2.fromScale(0.71, 0.2), function()
			Remotes.event("VisitCellar"):FireServer(player.UserId)
			Windows.close()
		end, Theme.Salvie)
		if #others == 0 then
			C.label(body, Locale.t("alone"), UDim2.fromScale(0.9, 0.12), UDim2.fromScale(0.05, 0.3), Theme.Stejar, Theme.FontText)
		end
		for i, p in others do
			local f = card(at(i + 1))
			C.label(f, p.DisplayName, UDim2.fromScale(0.4, 0.6), UDim2.fromScale(0.04, 0.2), Theme.Cerneala).TextXAlignment = Enum.TextXAlignment.Left
			smallButton(f, Locale.t("btn_visit"), UDim2.fromScale(0.24, 0.6), UDim2.fromScale(0.46, 0.2), function()
				Remotes.event("VisitCellar"):FireServer(p.UserId)
				Windows.close()
			end, Theme.Stejar)
			smallButton(f, Locale.t("btn_trade"), UDim2.fromScale(0.24, 0.6), UDim2.fromScale(0.73, 0.2), function()
				Remotes.event("TradeRequest"):FireServer(p.UserId)
			end, Theme.Cupru)
		end
	end,
}

------------------------------------------------------------------
-- Deschidere / inchidere
------------------------------------------------------------------
local function buildTabs()
	for _, ch in tabsBar:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local page = current and pages[current]
	if not page or not page.tabs then
		tabsBar.Visible = false
		return
	end
	tabsBar.Visible = true
	local n = #page.tabs
	for i, name in page.tabs do
		local active = name == currentTab
		local b = C.button(tabsBar, Locale.t(name), UDim2.fromScale(1 / n * 0.9, 0.9), UDim2.fromScale((i - 0.5) / n, 0.5), function()
			currentTab = name
			buildTabs()
			render()
		end, if active then Theme.Cupru else Theme.Stejar)
		b.ZIndex = 5
	end
end

-- Pe telefon fereastra ocupa aproape tot ecranul, cu butoane mai mari
local function arrange()
	local touch = Layout.touch()
	local tabs = current ~= nil and pages[current].tabs ~= nil
	window.Size = if touch then UDim2.fromScale(0.9, 0.96) else UDim2.fromScale(0.56, 0.78)
	windowRatio.AspectRatio = if touch then 2.1 else 1.25
	titleLbl.Size = UDim2.fromScale(0.7, if touch then 0.1 else 0.08)
	C.resize(closeBtn, if touch then UDim2.fromScale(0.07, 0.14) else UDim2.fromScale(0.07, 0.08))
	closeBtn.Position = if touch then UDim2.fromScale(0.95, 0.095) else UDim2.fromScale(0.93, 0.07)
	tabsBar.Size = UDim2.fromScale(0.8, if touch then 0.13 else 0.075)
	tabsBar.Position = UDim2.fromScale(0.1, if touch then 0.15 else 0.125)
	local top = if touch then (if tabs then 0.3 else 0.17) elseif tabs then 0.22 else 0.14
	body.Position = UDim2.fromScale(0.04, top)
	body.Size = UDim2.fromScale(0.92, 0.96 - top)
end

function Windows.open(name: string, tab: string?)
	if current == name then
		Windows.close()
		return
	end
	local page = pages[name]
	if not page then
		return
	end
	local d = ClientState.data
	if (name == "Magazin" or name == "Platouri" or name == "Pivnita" or name == "Etaj") and d and not d.hookFacut then
		ClientState.notify(Locale.t("n_shop_locked"), "info")
		return
	end
	current = name
	currentTab = tab or (if page.tabs then page.tabs[1] else nil)
	titleLbl.Text = Locale.t(page.title)
	arrange()
	buildTabs()
	render()
	C.popIn(window, true)
end

function Windows.close()
	if not current then
		return
	end
	current = nil
	C.popOut(window)
end

------------------------------------------------------------------
-- Trading UI
------------------------------------------------------------------
local tradeRefs: { [string]: any } = {}

local function renderTrade()
	local st = tradeState
	if not st then
		if tradeWin.Visible then
			C.popOut(tradeWin)
		end
		return
	end
	if not tradeWin.Visible then
		C.popIn(tradeWin, true)
	end
	local me = if st.a.userId == player.UserId then st.a else st.b
	local them = if me == st.a then st.b else st.a
	tradeRefs.themTitle.Text = Locale.t("trade_theirs", { name = them.name })

	local function fill(col: Frame, side: any, clickable: boolean)
		for _, ch in col:GetChildren() do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local y = 0
		for _, pr in side.items do
			local def = ItemsConfig.ById[pr.itemId]
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromScale(0.96, 0.11)
			b.Position = UDim2.fromScale(0.02, y)
			b.BackgroundColor3 = Theme.Pergament
			b.AutoButtonColor = false
			b.Text = `{if def then Locale.name(def) else pr.itemId} · {C.formatMoney(pr.valoare)}💰`
			b.TextScaled = true
			b.Font = Theme.FontText
			b.TextColor3 = Theme.Cerneala
			b.ZIndex = 12
			b.Parent = col
			C.corner(b, 0.2)
			C.stroke(b, Theme.Stejar, 1)
			if clickable then
				b.Activated:Connect(function()
					Remotes.event("TradeAction"):FireServer("removeItem", pr.uid)
				end)
			end
			y += 0.12
		end
		C.label(col, `+ {C.formatMoney(side.bani)} 💰`, UDim2.fromScale(0.9, 0.1), UDim2.fromScale(0.05, math.min(y, 0.88)), Theme.Cupru, Theme.Font).ZIndex = 12
	end
	fill(tradeRefs.mine, me, true)
	fill(tradeRefs.theirs, them, false)

	-- produsele mele disponibile
	local avail = tradeRefs.avail :: Frame
	for _, ch in avail:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local offered = {}
	for _, pr in me.items do
		offered[pr.uid] = true
	end
	local d = ClientState.data
	local x = 0
	if d then
		for _, pr in d.inventarProduseFinite do
			if offered[pr.uid] or x >= 8 then
				continue
			end
			local b = Instance.new("TextButton")
			b.Size = UDim2.fromScale(0.118, 0.9)
			b.Position = UDim2.fromScale(0.005 + x * 0.124, 0.05)
			b.BackgroundColor3 = Theme.Pergament
			b.Text = ""
			b.ZIndex = 12
			b.Parent = avail
			C.corner(b, 0.15)
			C.stroke(b, Theme.Stejar, 1)
			local vp = HUD.viewport(b, pr.itemId, UDim2.fromScale(0.9, 0.9), UDim2.fromScale(0.05, 0.05))
			vp.ZIndex = 13
			b.Activated:Connect(function()
				Remotes.event("TradeAction"):FireServer("addItem", pr.uid)
			end)
			x += 1
		end
	end

	local status: string
	if st.countdownEnd then
		status = Locale.t("trade_countdown", { n = math.max(0, math.ceil(st.countdownEnd - workspace:GetServerTimeNow())) })
		task.spawn(function()
			local endAt = st.countdownEnd
			while tradeState == st and endAt do
				local left = endAt - workspace:GetServerTimeNow()
				if left <= 0 then
					break
				end
				tradeRefs.status.Text = Locale.t("trade_countdown", { n = math.ceil(left) })
				task.wait(0.1)
			end
		end)
	elseif me.locked and them.locked then
		status = if me.accepted then Locale.t("trade_waiting") else Locale.t("trade_both_locked")
	else
		status = Locale.t("trade_status", {
			me = if me.locked then Locale.t("trade_locked") else Locale.t("trade_editing"),
			name = them.name,
			them = if them.locked then Locale.t("trade_locked") else Locale.t("trade_they_edit"),
		})
	end
	tradeRefs.status.Text = status
	tradeRefs.lock.Text = if me.locked then Locale.t("trade_unlock") else Locale.t("trade_lock")
	tradeRefs.accept.Text = if me.accepted then Locale.t("trade_retract") else Locale.t("trade_accept")
	tradeRefs.accept.BackgroundColor3 = if me.locked and them.locked then Theme.Salvie else Theme.PiatraInchisa
end

local function buildTradeWindow()
	tradeWin = C.parchment(gui, "Trade", UDim2.fromScale(0.62, 0.7), UDim2.fromScale(0.5, 0.5), 1.5)
	tradeWin.Visible = false
	tradeWin.ZIndex = 10
	C.label(tradeWin, Locale.t("trade_title"), UDim2.fromScale(0.6, 0.08), UDim2.fromScale(0.2, 0.03), Theme.Cerneala).ZIndex = 11
	C.label(tradeWin, Locale.t("trade_mine"), UDim2.fromScale(0.44, 0.05), UDim2.fromScale(0.04, 0.12), Theme.Stejar, Theme.FontText).ZIndex = 11
	local themTitle = C.label(tradeWin, "", UDim2.fromScale(0.44, 0.05), UDim2.fromScale(0.52, 0.12), Theme.Stejar, Theme.FontText)
	themTitle.ZIndex = 11
	local function column(x: number): Frame
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(0.44, 0.42)
		f.Position = UDim2.fromScale(x, 0.18)
		f.BackgroundColor3 = Theme.PergamentInchis
		f.ZIndex = 11
		f.Parent = tradeWin
		C.corner(f, 0.05)
		C.stroke(f, Theme.Stejar, 1.5)
		return f
	end
	local mine = column(0.04)
	local theirs = column(0.52)
	C.label(tradeWin, Locale.t("trade_avail"), UDim2.fromScale(0.5, 0.04), UDim2.fromScale(0.04, 0.62), Theme.Stejar, Theme.FontText).ZIndex = 11
	local avail = Instance.new("Frame")
	avail.Size = UDim2.fromScale(0.92, 0.11)
	avail.Position = UDim2.fromScale(0.04, 0.67)
	avail.BackgroundTransparency = 1
	avail.ZIndex = 11
	avail.Parent = tradeWin

	local money = Instance.new("TextBox")
	money.Size = UDim2.fromScale(0.2, 0.07)
	money.Position = UDim2.fromScale(0.04, 0.8)
	money.BackgroundColor3 = Theme.Pergament
	money.PlaceholderText = Locale.t("trade_money")
	money.Text = ""
	money.TextScaled = true
	money.Font = Theme.Font
	money.TextColor3 = Theme.Cerneala
	money.ZIndex = 12
	money.Parent = tradeWin
	C.corner(money, 0.25)
	C.stroke(money, Theme.Stejar, 1.5)
	money.FocusLost:Connect(function()
		local n = tonumber(money.Text)
		if n then
			Remotes.event("TradeAction"):FireServer("setMoney", n)
		end
	end)

	local function btn(text: string, x: number, action: string, color: Color3): TextButton
		local b = C.button(tradeWin, text, UDim2.fromScale(0.2, 0.08), UDim2.fromScale(x, 0.84), function()
			Remotes.event("TradeAction"):FireServer(action)
		end, color)
		b.ZIndex = 12
		return b
	end
	local lock = btn(Locale.t("trade_lock"), 0.38, "lock", Theme.Stejar)
	local accept = C.button(tradeWin, Locale.t("trade_accept"), UDim2.fromScale(0.2, 0.08), UDim2.fromScale(0.6, 0.84), function()
		if tradeState then
			local me = if tradeState.a.userId == player.UserId then tradeState.a else tradeState.b
			Remotes.event("TradeAction"):FireServer(if me.accepted then "unaccept" else "accept")
		end
	end, Theme.Salvie)
	accept.ZIndex = 12
	btn(Locale.t("trade_cancel"), 0.82, "cancel", Color3.fromHex("9C4A3A"))
	local status = C.label(tradeWin, "", UDim2.fromScale(0.9, 0.05), UDim2.fromScale(0.05, 0.93), Theme.Cupru, Theme.FontText)
	status.ZIndex = 11
	tradeRefs = { mine = mine, theirs = theirs, avail = avail, status = status, lock = lock, accept = accept, themTitle = themTitle }
end

local function buildInvite()
	inviteFrame = C.parchment(gui, "TradeInvite", UDim2.fromScale(0.3, 0.16), UDim2.fromScale(0.5, 0.25), 3)
	inviteFrame.Visible = false
	inviteFrame.ZIndex = 15
end

local function showInvite(fromUserId: number, fromName: string)
	for _, ch in inviteFrame:GetChildren() do
		if ch:IsA("TextLabel") or ch:IsA("TextButton") then
			ch:Destroy()
		end
	end
	C.label(inviteFrame, Locale.t("invite_text", { name = fromName }), UDim2.fromScale(0.9, 0.4), UDim2.fromScale(0.05, 0.08), Theme.Cerneala, Theme.FontText).ZIndex = 16
	local function respond(acc: boolean)
		Remotes.event("TradeRespond"):FireServer(fromUserId, acc)
		C.popOut(inviteFrame)
	end
	C.button(inviteFrame, Locale.t("btn_accept"), UDim2.fromScale(0.36, 0.34), UDim2.fromScale(0.3, 0.72), function()
		respond(true)
	end, Theme.Salvie).ZIndex = 16
	C.button(inviteFrame, Locale.t("btn_decline"), UDim2.fromScale(0.36, 0.34), UDim2.fromScale(0.7, 0.72), function()
		respond(false)
	end, Color3.fromHex("9C4A3A")).ZIndex = 16
	C.popIn(inviteFrame)
	SoundController.play("Event")
	task.delay(25, function()
		if inviteFrame.Visible then
			C.popOut(inviteFrame)
		end
	end)
end

------------------------------------------------------------------
function Windows.Init()
	gui = Instance.new("ScreenGui")
	gui.Name = "ArtisanWindows"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")

	window = C.parchment(gui, "Journal", UDim2.fromScale(0.56, 0.72), UDim2.fromScale(0.5, 0.5), 1.25)
	window.Visible = false
	-- cotor de jurnal (spine) in stanga
	local spine = Instance.new("Frame")
	spine.Size = UDim2.fromScale(0.035, 1)
	spine.Position = UDim2.fromScale(-0.02, 0)
	spine.BackgroundColor3 = Theme.Stejar
	spine.ZIndex = 1
	spine.Parent = window
	C.corner(spine, 0.4)
	C.stroke(spine, Theme.StejarInchis, 2)

	titleLbl = C.label(window, "", UDim2.fromScale(0.7, 0.08), UDim2.fromScale(0.15, 0.03), Theme.Cerneala, Theme.FontScris)
	windowRatio = window:FindFirstChildOfClass("UIAspectRatioConstraint") :: UIAspectRatioConstraint
	closeBtn = C.button(window, "X", UDim2.fromScale(0.07, 0.08), UDim2.fromScale(0.93, 0.07), Windows.close, Color3.fromHex("9C4A3A"))

	tabsBar = Instance.new("Frame")
	tabsBar.BackgroundTransparency = 1
	tabsBar.Size = UDim2.fromScale(0.8, 0.07)
	tabsBar.Position = UDim2.fromScale(0.1, 0.12)
	tabsBar.ZIndex = 4
	tabsBar.Parent = window

	body = Instance.new("ScrollingFrame")
	body.Size = UDim2.fromScale(0.92, 0.74)
	body.Position = UDim2.fromScale(0.04, 0.22)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.ScrollBarImageColor3 = Theme.Stejar
	body.CanvasSize = UDim2.fromScale(0, 1)
	body.ZIndex = 3
	body.Parent = window

	buildTradeWindow()
	buildInvite()
end

function Windows.Start()
	HUD.addSideButton(Locale.t("side_journal"), "📖", 1, function()
		Windows.open("Inventar")
	end)
	HUD.addSideButton(Locale.t("side_recipes"), "📜", 2, function()
		Windows.open("Retete")
	end)
	HUD.addSideButton(Locale.t("side_shop"), "🧺", 3, function()
		Windows.open("Magazin")
	end)
	HUD.addSideButton(Locale.t("side_boards"), "🍇", 4, function()
		Windows.open("Platouri")
	end)
	HUD.addSideButton(Locale.t("side_neighbors"), "🏡", 6, function()
		Windows.open("Vizite")
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt.Name == "BoardPrompt" and current ~= "Platouri" then
			Windows.open("Platouri")
		end
	end)

	Layout.Changed:Connect(function()
		if current then
			arrange()
			render()
		end
	end)
	ClientState.DataChanged:Connect(function()
		if current then
			local pos = body.CanvasPosition
			render()
			body.CanvasPosition = pos
		end
		if tradeState then
			renderTrade()
		end
	end)
	Remotes.event("ShopSync").OnClientEvent:Connect(function(stock: { [string]: number }, nr: number, rerolls: number)
		shopStock = stock
		shopRerolls = rerolls
		nextRestock = nr
		if current == "Magazin" then
			render()
		end
	end)
	Remotes.event("TradeInvite").OnClientEvent:Connect(showInvite)
	Remotes.event("TradeUpdate").OnClientEvent:Connect(function(st: any)
		tradeState = st
		renderTrade()
	end)
	Players.PlayerAdded:Connect(function()
		if current == "Vizite" then
			render()
		end
	end)
	Players.PlayerRemoving:Connect(function()
		if current == "Vizite" then
			task.defer(render)
		end
	end)
end

return Windows
