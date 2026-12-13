--!strict
-- Localizare RO / EN. Limba se alege automat dupa limba Roblox a jucatorului
-- (Player.LocaleId: "ro-ro" => romana, orice altceva => engleza).
--
-- Locale.t(key, args?, lang?)  -> text tradus; placeholdere {nume}
--   args.item / args.mut / args.tool / args.event / args.drop = id-uri din config,
--   traduse automat in nume localizate.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Config = script.Parent.Config
local ItemsConfig = require(Config.ItemsConfig)
local MutationsConfig = require(Config.MutationsConfig)
local ToolsConfig = require(Config.ToolsConfig)
local EnvironmentConfig = require(Config.EnvironmentConfig)
local DropsConfig = require(Config.DropsConfig)

export type Lang = string -- "ro" | "en"

local STRINGS: { [string]: { ro: string, en: string } } = {
	-- HUD
	hint_place = { ro = "<i>Alege o bază, apoi click pe un raft · Q = anulează</i>", en = "<i>Pick a base, then click a shelf · Q = cancel</i>" },
	side_journal = { ro = "Jurnal", en = "Journal" },
	side_recipes = { ro = "Rețete", en = "Recipes" },
	side_shop = { ro = "Magazin", en = "Shop" },
	side_neighbors = { ro = "Vecini", en = "Neighbors" },

	-- Etichete produse
	label_ready = { ro = "<b>Gata de recoltat ✨</b>", en = "<b>Ready to harvest ✨</b>" },
	giant_tag = { ro = "Uriaș x{scale}", en = "Giant x{scale}" },

	-- Card recompensa
	card_title = { ro = "Recoltă!", en = "Harvest!" },
	card_value = { ro = "Valoare: <b>{value}</b> 🪙", en = "Value: <b>{value}</b> 🪙" },

	-- Ferestre
	win_inventory = { ro = "Jurnal · Inventar", en = "Journal · Inventory" },
	win_recipes = { ro = "Cartea de Rețete", en = "Book of Recipes" },
	win_shop = { ro = "Magazinul Satului", en = "Village Shop" },
	win_neighbors = { ro = "Vecinii de Pivniță", en = "Cellar Neighbors" },
	tab_bases = { ro = "Baze", en = "Bases" },
	tab_products = { ro = "Produse", en = "Products" },
	tab_tools = { ro = "Unelte", en = "Tools" },
	tab_recipes = { ro = "Rețete", en = "Recipes" },
	tab_mutations = { ro = "Mutații", en = "Mutations" },
	no_bases = { ro = "<i>Nu ai baze. Treci pe la Magazin!</i>", en = "<i>No bases left. Visit the Shop!</i>" },
	base_line = { ro = "x{count} · maturare {time}", en = "x{count} · aging {time}" },
	btn_place = { ro = "Plasează", en = "Place" },
	products_head = { ro = "{count} produse · total <b>{total}</b> 🪙", en = "{count} products · total <b>{total}</b> 🪙" },
	btn_sell_all = { ro = "Vinde tot", en = "Sell all" },
	btn_sell = { ro = "Vinde", en = "Sell" },
	classic = { ro = "<i>clasic</i>", en = "<i>classic</i>" },
	fragments_head = { ro = "Fragmente de unealtă: <b>{count}</b> ⚙", en = "Tool fragments: <b>{count}</b> ⚙" },
	tool_stats = { ro = "{desc}\nValoare x{value} · Noroc x{luck}", en = "{desc}\nValue x{value} · Luck x{luck}" },
	equipped = { ro = "✔ Echipată", en = "✔ Equipped" },
	btn_equip = { ro = "Echipează", en = "Equip" },
	btn_forge = { ro = "Forjează ({count}⚙)", en = "Forge ({count}⚙)" },
	unknown = { ro = "???", en = "???" },
	giant_desc = { ro = "Uneori, produsele cresc neobișnuit de mari.", en = "Sometimes, products grow unusually large." },
	giant_mult = { ro = "x{min}–{max} mărime", en = "x{min}–{max} size" },
	undiscovered = { ro = "<i>Nedescoperită încă…</i>", en = "<i>Not yet discovered…</i>" },
	recipe_info = { ro = "{rarity} · {time}\n~{value} 🪙", en = "{rarity} · {time}\n~{value} 🪙" },
	lost_recipe = { ro = "<i>Rețetă pierdută…</i>", en = "<i>Lost recipe…</i>" },
	restock_in = { ro = "Aprovizionare nouă în {time}", en = "New stock in {time}" },
	unknown_recipe_item = { ro = "??? (rețetă necunoscută)", en = "??? (unknown recipe)" },
	shop_line = { ro = "Stoc: {stock} · maturare {time} · valoare ~{value}", en = "Stock: {stock} · aging {time} · value ~{value}" },
	sold_out = { ro = "Epuizat", en = "Sold out" },
	my_cellar = { ro = "Pivnița mea", en = "My cellar" },
	btn_home = { ro = "Acasă 🏠", en = "Home 🏠" },
	alone = { ro = "<i>Ești singur pe server deocamdată.</i>", en = "<i>You're alone on this server for now.</i>" },
	btn_visit = { ro = "Vizitează", en = "Visit" },
	btn_trade = { ro = "Schimb 🤝", en = "Trade 🤝" },

	-- Trading UI
	trade_title = { ro = "Schimb între artizani", en = "Artisan Trade" },
	trade_mine = { ro = "Oferta ta (click = scoate):", en = "Your offer (click = remove):" },
	trade_theirs = { ro = "{name} oferă:", en = "{name} offers:" },
	trade_avail = { ro = "Produsele tale (click = adaugă):", en = "Your products (click = add):" },
	trade_money = { ro = "bani 🪙", en = "coins 🪙" },
	trade_lock = { ro = "Blochează 🔒", en = "Lock 🔒" },
	trade_unlock = { ro = "Deblochează", en = "Unlock" },
	trade_accept = { ro = "Acceptă ✔", en = "Accept ✔" },
	trade_retract = { ro = "Retrage", en = "Retract" },
	trade_cancel = { ro = "Anulează", en = "Cancel" },
	trade_countdown = { ro = "Schimbul se face în <b>{n}</b>… (poți încă anula)", en = "Trading in <b>{n}</b>… (you can still cancel)" },
	trade_waiting = { ro = "Aștepți confirmarea celuilalt…", en = "Waiting for the other artisan…" },
	trade_both_locked = { ro = "Ambele oferte blocate. Verifică și acceptă!", en = "Both offers locked. Check and accept!" },
	trade_status = { ro = "Tu: {me} · {name}: {them}", en = "You: {me} · {name}: {them}" },
	trade_locked = { ro = "🔒 blocat", en = "🔒 locked" },
	trade_editing = { ro = "editezi", en = "editing" },
	trade_they_edit = { ro = "editează", en = "editing" },
	invite_text = { ro = "<b>{name}</b> vrea să facă un schimb cu tine", en = "<b>{name}</b> wants to trade with you" },
	btn_accept = { ro = "Acceptă", en = "Accept" },
	btn_decline = { ro = "Refuză", en = "Decline" },

	-- Pivnita (semne 3D)
	shelf_n = { ro = "Raft {n}", en = "Shelf {n}" },
	new_shelf_sign = { ro = "<b>Raft nou</b>\n{cost} bani", en = "<b>New shelf</b>\n{cost} coins" },
	prompt_build_shelf = { ro = "Construiește raft", en = "Build shelf" },
	prompt_cost = { ro = "{cost} bani", en = "{cost} coins" },
	cellar_of = { ro = "Pivnița lui {name}", en = "{name}'s Cellar" },

	-- Notificari server
	n_no_base = { ro = "Nu mai ai {item}.", en = "You're out of {item}." },
	n_get_closer = { ro = "Apropie-te de raft.", en = "Get closer to the shelf." },
	n_giant = { ro = "✨ {mut}! (x{scale})", en = "✨ {mut}! (x{scale})" },
	n_shelves_full = { ro = "Pivnița ta e deja plină de rafturi!", en = "Your cellar is already full of shelves!" },
	n_need_money = { ro = "Îți mai trebuie {n} bani.", en = "You need {n} more coins." },
	n_new_shelf = { ro = "Un raft nou miroase a lemn proaspăt!", en = "A new shelf, smelling of fresh wood!" },
	n_mutation = { ro = "✨ {mut}! ({n} produse, x{mult})", en = "✨ {mut}! ({n} products, x{mult})" },
	n_not_ready = { ro = "Încă nu e gata. Răbdare de artizan!", en = "Not ready yet. Artisan patience!" },
	n_unknown_recipe = { ro = "Nu cunoști încă rețeta asta.", en = "You don't know this recipe yet." },
	n_sold_out = { ro = "Stoc epuizat. Revino la următoarea aprovizionare!", en = "Sold out. Come back at the next restock!" },
	n_no_money = { ro = "Nu ai destui bani.", en = "Not enough coins." },
	n_sold = { ro = "Vândut pentru {n} bani", en = "Sold for {n} coins" },
	n_sold_all = { ro = "Ai vândut tot pentru {n} bani!", en = "Sold everything for {n} coins!" },
	n_tool_bought = { ro = "{tool} e a ta!", en = "{tool} is yours!" },
	n_need_fragments = { ro = "Îți trebuie {n} fragmente.", en = "You need {n} fragments." },
	n_tool_forged = { ro = "Ai forjat {tool}!", en = "You forged {tool}!" },
	n_trade_cancelled = { ro = "Schimbul a fost anulat.", en = "The trade was cancelled." },
	n_trade_no_money = { ro = "Schimb anulat: bani insuficienți.", en = "Trade cancelled: not enough coins." },
	n_trade_changed = { ro = "Schimb anulat: produsele s-au schimbat.", en = "Trade cancelled: the products changed." },
	n_trade_ok = { ro = "Schimb reușit! 🤝", en = "Trade complete! 🤝" },
	n_trade_cancel_by = { ro = "{name} a anulat schimbul.", en = "{name} cancelled the trade." },
	n_trade_unavailable = { ro = "Jucătorul nu e disponibil pentru schimb.", en = "That player can't trade right now." },
	n_trade_sent = { ro = "Cerere trimisă către {name}", en = "Trade request sent to {name}" },
	n_trade_expired = { ro = "Cererea a expirat.", en = "The request expired." },
	n_trade_declined = { ro = "{name} a refuzat schimbul.", en = "{name} declined the trade." },
	n_trade_left = { ro = "Celălalt jucător a plecat.", en = "The other player left." },
	kick_locked = { ro = "Datele tale sunt încă deschise pe alt server. Încearcă din nou în câteva secunde.", en = "Your data is still open on another server. Please try again in a few seconds." },

	-- Raritati
	rarity_Comun = { ro = "Comun", en = "Common" },
	rarity_Rar = { ro = "Rar", en = "Rare" },
	rarity_Epic = { ro = "Epic", en = "Epic" },
	rarity_Legendar = { ro = "Legendar", en = "Legendary" },
	rarity_Mitic = { ro = "Mitic", en = "Mythic" },
}

local Locale = {}

function Locale.langOf(player: Player?): Lang
	local p = player or (if RunService:IsClient() then Players.LocalPlayer else nil)
	local id = if p then string.lower(p.LocaleId) else "en"
	return if string.sub(id, 1, 2) == "ro" then "ro" else "en"
end

local function pick(ro: string?, en: string?, lang: Lang): string
	if lang == "en" and en and en ~= "" then
		return en
	end
	return ro or en or ""
end

-- Nume / descriere localizate pentru orice definitie din config (nume/numeEn, descriere/descriereEn)
function Locale.name(def: any, lang: Lang?): string
	if not def then
		return "?"
	end
	return pick(def.nume, def.numeEn, lang or Locale.langOf())
end

function Locale.desc(def: any, lang: Lang?): string
	if not def then
		return ""
	end
	return pick(def.descriere, def.descriereEn, lang or Locale.langOf())
end

local function lookupDef(kind: string, id: string): any
	if kind == "item" then
		return ItemsConfig.ById[id]
	elseif kind == "mut" then
		if id == MutationsConfig.Gigant.id then
			return MutationsConfig.Gigant
		end
		return MutationsConfig.ById[id]
	elseif kind == "tool" then
		return ToolsConfig.ById[id]
	elseif kind == "event" then
		return EnvironmentConfig.ById[id]
	elseif kind == "drop" then
		for _, d in DropsConfig.List do
			if d.id == id then
				return d
			end
		end
	end
	return nil
end

function Locale.t(key: string, args: { [string]: any }?, lang: Lang?): string
	local l = lang or Locale.langOf()
	local entry = STRINGS[key]
	local text = if entry then entry[l] else key
	if args then
		text = string.gsub(text, "{(%w+)}", function(k: string): string
			local v = args[k]
			if v == nil then
				return "{" .. k .. "}"
			end
			if type(v) == "string" then
				local def = lookupDef(k, v)
				if def then
					return Locale.name(def, l)
				end
			end
			return tostring(v)
		end)
	end
	return text
end

function Locale.rarity(r: string, lang: Lang?): string
	return Locale.t("rarity_" .. r, nil, lang)
end

return Locale
