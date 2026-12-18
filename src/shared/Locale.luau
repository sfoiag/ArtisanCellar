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
local BoardsConfig = require(Config.BoardsConfig)
local UpgradesPlusConfig = require(Config.UpgradesPlusConfig)
local MonetizationConfig = require(Config.MonetizationConfig)
local DecorConfig = require(Config.DecorConfig)

export type Lang = string -- "ro" | "en"

local STRINGS: { [string]: { ro: string, en: string } } = {
	-- HUD
	hint_place = { ro = "<i>Alege o bază, apoi click pe un raft · Q = anulează</i>", en = "<i>Pick a base, then click a shelf · Q = cancel</i>" },
	hint_place_touch = { ro = "<i>Alege o bază, apoi atinge un raft</i>", en = "<i>Pick a base, then tap a shelf</i>" },
	side_journal = { ro = "Jurnal", en = "Journal" },
	side_recipes = { ro = "Rețete", en = "Recipes" },
	side_shop = { ro = "Caravana", en = "Caravan" },
	side_neighbors = { ro = "Vecini", en = "Neighbors" },

	-- Etichete produse
	label_ready = { ro = "<b>Gata de recoltat ✨</b>", en = "<b>Ready to harvest ✨</b>" },
	giant_tag = { ro = "Uriaș x{scale}", en = "Giant x{scale}" },

	-- Card recompensa
	card_title = { ro = "Recoltă!", en = "Harvest!" },
	card_value = { ro = "Valoare: <b>{value}</b> 💰", en = "Value: <b>{value}</b> 💰" },

	-- Ferestre
	win_inventory = { ro = "Jurnal · Inventar", en = "Journal · Inventory" },
	win_recipes = { ro = "Cartea de Rețete", en = "Book of Recipes" },
	win_shop = { ro = "Marfa Caravanei", en = "Caravan Goods" },
	win_neighbors = { ro = "Vecinii de Pivniță", en = "Cellar Neighbors" },
	tab_bases = { ro = "Baze", en = "Bases" },
	tab_products = { ro = "Produse", en = "Products" },
	tab_tools = { ro = "Unelte", en = "Tools" },
	tab_recipes = { ro = "Rețete", en = "Recipes" },
	tab_mutations = { ro = "Mutații", en = "Mutations" },
	no_bases = { ro = "<i>Nu ai baze. Treci pe la Magazin!</i>", en = "<i>No bases left. Visit the Shop!</i>" },
	base_line = { ro = "x{count} · maturare {time}", en = "x{count} · aging {time}" },
	btn_place = { ro = "Plasează", en = "Place" },
	products_head = { ro = "{count} produse · total <b>{total}</b> 💰", en = "{count} products · total <b>{total}</b> 💰" },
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
	recipe_info = { ro = "{rarity} · {time}\n~{value} 💰", en = "{rarity} · {time}\n~{value} 💰" },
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
	trade_money = { ro = "bani 💰", en = "coins 💰" },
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
	prompt_unlock_UpperGallery = { ro = "Deblochează Galeria", en = "Unlock the Gallery" },
	prompt_unlock_DeepBasement = { ro = "Deblochează Crama", en = "Unlock the Deep Cellar" },
	floor_dir = { ro = "{arrow}  {upgrade}  {arrow}", en = "{arrow}  {upgrade}  {arrow}" },
	floor_sign = { ro = "<b>{upgrade}</b>\n{cost} bani", en = "<b>{upgrade}</b>\n{cost} coins" },
	win_floor = { ro = "Un etaj nou", en = "A New Floor" },
	tab_floors = { ro = "🏠 Etaje", en = "🏠 Floors" },
	tab_decor = { ro = "🛋️ Decor", en = "🛋️ Decor" },
	win_decor_slot = { ro = "Unde îl așezi?", en = "Where does it go?" },
	decor_choose = { ro = "✋ Mută", en = "✋ Move" },
	decor_arrange_hint = { ro = "Dă clic pe un obiect de decor ca să-l muți.", en = "Click a decor piece to move it." },
	decor_place_hint_floor = { ro = "{decor}: alege un loc pe podea · R rotește", en = "{decor}: pick a spot on the floor · R rotates" },
	decor_place_hint_rug = { ro = "{decor}: întinde-l pe podea · R rotește", en = "{decor}: lay it on the floor · R rotates" },
	decor_place_hint_wall = { ro = "{decor}: arată spre un perete", en = "{decor}: point at a wall" },
	decor_place_hint_ceiling = { ro = "{decor}: alege locul de sub tavan · R rotește", en = "{decor}: pick a spot under the ceiling · R rotates" },
	decor_btn_put = { ro = "✔ Pune", en = "✔ Place" },
	decor_btn_rotate = { ro = "↻ Rotește", en = "↻ Rotate" },
	decor_btn_store = { ro = "📦 Cufăr", en = "📦 Store" },
	decor_btn_cancel = { ro = "✖ Renunță", en = "✖ Cancel" },
	decor_btn_sell = { ro = "💰 Vinde", en = "💰 Sell" },
	decor_sell = { ro = "💰 Vinde {n}", en = "💰 Sell {n}" },
	decor_sell_sure = { ro = "Sigur? ✔", en = "Sure? ✔" },
	n_decor_sold = { ro = "Ai vândut {decor} cu {n} bani.", en = "You sold {decor} for {n} coins." },
	n_decor_pick = { ro = "{decor} e al tău! Alege unde îl pui.", en = "{decor} is yours! Choose where it goes." },
	n_decor_bad_spot = { ro = "Acolo nu se poate pune.", en = "It can't go there." },
	n_decor_path = { ro = "Lasă drumul spre uși liber.", en = "Keep the way to the doors clear." },
	n_decor_ceiling = { ro = "Aici nu e tavan potrivit deasupra.", en = "There's no fitting ceiling above." },
	n_decor_wall = { ro = "Trebuie pus lângă un perete.", en = "It needs to stand against a wall." },
	n_decor_taken = { ro = "Locul e ocupat.", en = "That spot is taken." },
	n_decor_full = { ro = "Ai deja {n} obiecte așezate.", en = "You already have {n} pieces placed." },
	decor_place = { ro = "📍 Așază", en = "📍 Place" },
	decor_stored = { ro = "În cufăr", en = "In storage" },
	decor_at = { ro = "📍 {zone}", en = "📍 {zone}" },
	decor_here = { ro = "Pune aici", en = "Put here" },
	decor_swap = { ro = "Schimbă", en = "Swap" },
	decor_is_here = { ro = "✔ E aici", en = "✔ It's here" },
	decor_free = { ro = "Loc liber", en = "Free spot" },
	decor_taken = { ro = "Acum: {decor}", en = "Now: {decor}" },
	decor_locked = { ro = "🔒 Deblochează etajul", en = "🔒 Unlock the floor" },
	decor_remove = { ro = "📦 Scoate", en = "📦 Store" },
	decor_owned = { ro = "Ai {n} · {p} așezate", en = "You own {n} · {p} placed" },
	decor_spare = { ro = "Ai {n} · în cufăr: {s}", en = "You own {n} · in storage: {s}" },
	n_decor_max = { ro = "Ai deja {n} bucăți din acesta.", en = "You already own {n} of these." },
	decor_kind_floor = { ro = "Stă pe podea", en = "Stands on the floor" },
	decor_kind_rug = { ro = "Se întinde pe podea", en = "Lies on the floor" },
	decor_kind_wall = { ro = "Stă lângă perete", en = "Goes against a wall" },
	decor_kind_ceiling = { ro = "Atârnă sus", en = "Hangs up high" },
	zone_main_front = { ro = "Pivniță · lângă intrare", en = "Cellar · by the door" },
	zone_main_back = { ro = "Pivniță · lângă șemineu", en = "Cellar · by the fireplace" },
	zone_main_left = { ro = "Pivniță · peretele stâng", en = "Cellar · left wall" },
	zone_main_right = { ro = "Pivniță · peretele drept", en = "Cellar · right wall" },
	zone_gallery = { ro = "Galeria de Degustare", en = "Tasting Gallery" },
	zone_deep = { ro = "Crama Adâncă", en = "Deep Cellar" },
	n_decor_bought = { ro = "{decor} e acum în pivnița ta!", en = "{decor} is now in your cellar!" },
	n_decor_stored = { ro = "{decor} e în cufăr: toate locurile potrivite sunt ocupate.", en = "{decor} is in storage: all matching spots are taken." },
	floor_shelves = { ro = "+2 rafturi ({n} locuri)", en = "+2 shelves ({n} slots)" },
	floor_UpperGallery = { ro = "Lumină naturală și loc pentru platoul tău", en = "Daylight and a spot for your board" },
	floor_DeepBasement = { ro = "+10% viteză, doar pentru ce stă în cramă", en = "+10% speed, only for what ages down here" },
	btn_unlock_floor = { ro = "Deblochează · {price} 💰", en = "Unlock · {price} 💰" },
	floor_missing = { ro = "Îți mai trebuie {n} 💰", en = "You need {n} 💰 more" },
	floor_back = { ro = "Mai târziu", en = "Not now" },
	n_floor_bought = { ro = "{upgrade} e deschisă! Scările sunt în colțul din spate.", en = "{upgrade} is open! The stairs are in the back corner." },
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

	-- Caravana
	caravan_title = { ro = "Caravana sosește în", en = "Caravan arrives in" },
	caravan_here = { ro = "Marfă nouă la Caravană!", en = "Fresh goods at the Caravan!" },
	caravan_sign = { ro = "Caravana", en = "The Caravan" },
	prompt_shop = { ro = "Vezi marfa", en = "Browse goods" },
	btn_restock = { ro = "Reîmprospătează", en = "Refresh stock" },
	restock_hint = { ro = "Prețul se dublează, apoi revine la fiecare Caravană.", en = "The price doubles, then resets with every Caravan." },
	tab_climate = { ro = "🔥 Microclimat", en = "🔥 Microclimate" },
	tab_spirits = { ro = "🏮 Spirite & Capcane", en = "🏮 Spirits & Traps" },
	tab_themes = { ro = "🎨 Tematici", en = "🎨 Themes" },
	extra_owned = { ro = "✔ Cumpărat", en = "✔ Owned" },
	extra_active = { ro = "✔ Activă", en = "✔ Active" },
	extra_use = { ro = "Folosește", en = "Use" },
	theme_preview = { ro = "👁 Încearcă", en = "👁 Try it" },
	theme_preview_stop = { ro = "✖ Oprește", en = "✖ Stop" },
	theme_preview_bar = { ro = "👁 {theme} · {n}s", en = "👁 {theme} · {n}s" },
	n_preview_wait = { ro = "Poți încerca altă temă în {n}s.", en = "You can try another theme in {n}s." },
	rank_recipes = { ro = "Rețete lipsă: {n}", en = "Recipes left: {n}" },
	n_restocked = { ro = "Caravana a scos altă marfă!", en = "The Caravan brought out fresh goods!" },
	n_scroll = { ro = "Pergamentul ascundea rețeta: {item}!", en = "The scroll held a recipe: {item}!" },
	n_shop_locked = { ro = "Taie întâi Moștenirea Maestrului!", en = "Slice the Master's Heirloom first!" },

	-- Primul minut
	guide_go = { ro = "Moștenirea Maestrului te așteaptă!", en = "The Master's Heirloom awaits!" },
	guide_slice = { ro = "E gata! Atinge roata ca s-o tai", en = "It's ready! Tap the wheel to slice it" },
	drop_bonus = { ro = "Darul Maestrului", en = "The Master's Gift" },

	-- Taiere
	slice_hint = { ro = "Oprește acul în zona aurie!", en = "Stop the needle in the gold!" },
	slice_perfect = { ro = "TĂIETURĂ DE MAESTRU!", en = "MASTER SLICE!" },
	slice_near = { ro = "Atât de aproape!", en = "So close!" },
	slice_ok = { ro = "Tăietură bună", en = "Good slice" },
	card_perfect = { ro = "Tăietură de Maestru x{mult}", en = "Master Slice x{mult}" },

	-- Usa, mostre, matura
	prompt_unlock = { ro = "Descuie (+35% viteză)", en = "Unlock (+35% speed)" },
	prompt_lock = { ro = "Încuie ușa", en = "Lock the door" },
	prompt_door = { ro = "Ușa pivniței", en = "Cellar door" },
	prompt_steal = { ro = "Ciupește o mostră", en = "Sneak a sample" },
	door_open_sign = { ro = "Deschis", en = "Open" },
	door_locked_sign = { ro = "Încuiat", en = "Locked" },
	plot_free = { ro = "Pivniță liberă", en = "Empty cellar" },
	btn_broom = { ro = "Mătura!", en = "Broom!" },
	n_door_open = { ro = "Ușă descuiată: +35% viteză, dar păzește bunătățile!", en = "Door unlocked: +35% speed, but guard your goods!" },
	n_door_locked = { ro = "Ușă încuiată. Totul e în siguranță.", en = "Door locked. Everything is safe." },
	n_door_wait = { ro = "Poți încuia din nou în {n}s.", en = "You can lock again in {n}s." },
	n_thief = { ro = "{name} îți gustă din bunătăți! Pune mâna pe mătură!", en = "{name} is tasting your goods! Grab the broom!" },
	n_thief_done = { ro = "{name} a ciupit o mostră din {item}.", en = "{name} took a sample of your {item}." },
	n_stole = { ro = "Ai ciupit o mostră: +{n} bani", en = "You took a sample: +{n} coins" },
	n_whacked = { ro = "{name} te-a dat afară cu mătura!", en = "{name} swept you out with the broom!" },
	n_whack_ok = { ro = "L-ai dat afară pe {name}!", en = "You swept {name} out!" },
	n_banned = { ro = "Nu ești binevenit aici încă {n}s.", en = "You're not welcome here for {n}s." },

	n_butter = { ro = "Ai alunecat pe unt!", en = "You slipped on butter!" },
	n_butter_ok = { ro = "{name} a alunecat pe unt!", en = "{name} slipped on the butter!" },
	n_bees = { ro = "Ai supărat albinele! Fugi!", en = "You upset the bees! Run!" },
	n_bees_ok = { ro = "Albinele îl aleargă pe {name}!", en = "The bees are after {name}!" },
	n_bees_out = { ro = "Albinele te-au dat afară!", en = "The bees chased you out!" },
	n_bees_out_ok = { ro = "Albinele l-au dat afară pe {name}!", en = "The bees chased {name} out!" },
	n_guard = { ro = "Gnomul cu Felinar te-a dat afară!", en = "The Lantern Gnome threw you out!" },
	n_guard_ok = { ro = "Gnomul cu Felinar l-a dat afară pe {name}!", en = "The Lantern Gnome threw {name} out!" },

	-- Ranguri si imbunatatiri
	rank_title = { ro = "{rank}", en = "{rank}" },
	rank_title_vip = { ro = "👑 [PATRON] {rank}", en = "👑 [PATRON] {rank}" },
	n_rank_up = { ro = "Rang nou: {rank}!", en = "New rank: {rank}!" },
	ann_rank = { ro = "{name} a ajuns {rank}!", en = "{name} is now a {rank}!" },
	n_upgrade_bought = { ro = "{upgrade} e acum în pivnița ta!", en = "{upgrade} is now in your cellar!" },

	-- Cumparaturi cu Robux ({price} = simbolul si pretul)
	btn_reroll_robux = { ro = "Reroll ({price})", en = "Reroll ({price})" },
	btn_finish = { ro = "Finalizează ({price})", en = "Finish now ({price})" },
	btn_breeze = { ro = "Cheamă Briza ({price})", en = "Call the Breeze ({price})" },
	breeze_more = { ro = "{time} · +2 min ({price})", en = "{time} · +2 min ({price})" },
	price_free = { ro = "gratis", en = "free" },
	robux_owned = { ro = "✔ Al tău", en = "✔ Yours" },
	win_odds = { ro = "Șanse la Reroll", en = "Reroll Odds" },
	odds_info = { ro = "Stocul tău se schimbă pe loc. Fiecare marfă are șansa ei, separat de celelalte. Orice cantitate din interval e la fel de probabilă.", en = "Your stock changes at once. Each good has its own separate chance. Every amount in the range is equally likely." },
	odds_line = { ro = "Apare {yes}% · nu apare {no}%", en = "In stock {yes}% · not in stock {no}%" },
	odds_one = { ro = "1 buc.", en = "1 pc" },
	odds_range = { ro = "{min}-{max} buc.", en = "{min}-{max} pcs" },
	ann_breeze = { ro = "<b>{name}</b> a adus Briza Caldă!", en = "<b>{name}</b> brought the Warm Breeze!" },
	n_breeze_max = { ro = "Briza e deja la maximul de 10 minute.", en = "The breeze is already at its 10 minute maximum." },
	n_robux_thanks = { ro = "Mulțumim! {robux}", en = "Thank you! {robux}" },
	n_robux_token = { ro = "{robux}: păstrat, data viitoare e gratis!", en = "{robux}: saved, your next one is free!" },
	n_robux_soon = { ro = "Disponibil în curând.", en = "Coming soon." },
	n_robux_region = { ro = "Nu e disponibil în regiunea ta.", en = "Not available in your region." },

	-- Piedestalul de muzeu
	showcase = { ro = "Piedestalul de Onoare", en = "Showcase Pedestal" },
	showcase_put = { ro = "Expune cel mai valoros produs", en = "Display your most valuable product" },
	showcase_take = { ro = "Ia produsul înapoi", en = "Take it back" },
	showcase_name = { ro = "Comoara lui {name}", en = "{name}'s Treasure" },
	showcase_value = { ro = "{item} · {value} 💰", en = "{item} · {value} 💰" },
	n_showcase_empty = { ro = "Recoltează întâi un produs, apoi expune-l aici.", en = "Harvest a product first, then display it here." },
	n_showcase_on = { ro = "{item} e expus. De aici nu poate fi furat!", en = "{item} is on display. Nobody can steal it here!" },
	n_showcase_off = { ro = "{item} e înapoi în jurnal.", en = "{item} is back in your journal." },

	-- Platouri (comenzi speciale)
	side_boards = { ro = "Platouri", en = "Boards" },
	win_boards = { ro = "Comenzi de Platouri", en = "Charcuterie Orders" },
	prompt_board = { ro = "Pregătește un platou", en = "Prepare a board" },
	btn_craft = { ro = "Servește!", en = "Serve!" },
	btn_reroll = { ro = "Alta", en = "Swap" },
	board_bonus = { ro = "Bonus platou x{mult}", en = "Board bonus x{mult}" },
	board_collect = { ro = "Mai ai de recoltat", en = "Keep harvesting" },
	board_done = { ro = "Platou servit!", en = "Board served!" },
	n_board_missing = { ro = "Îți mai lipsesc produse pentru platoul ăsta.", en = "You're still missing products for this board." },
	n_board_wait = { ro = "Poți schimba altă comandă în {n} min.", en = "You can swap another order in {n} min." },
	ann_board = { ro = "<b>{name}</b> a servit: {board}!", en = "<b>{name}</b> served the {board}!" },

	-- Noroc la mutatii
	luck_low = { ro = "Aerul din pivniță e liniștit.", en = "The cellar air is calm." },
	luck_mid = { ro = "Se simte ceva în aer…", en = "Something is in the air…" },
	luck_high = { ro = "Pivnița foșnește de magie…", en = "The cellar hums with magic…" },
	luck_info = { ro = "Mutațiile apar când vor ele. Răbdarea ajută.", en = "Mutations come when they please. Patience helps." },
	n_luck = { ro = "Nicio mutație de data asta. Norocul tău crește: +{n}%", en = "No mutation this time. Your luck grows: +{n}%" },

	-- Anunturi pe server
	ann_mutation = { ro = "<b>{name}</b> a recoltat {item} {mut} (x{mult})!", en = "<b>{name}</b> harvested a {mut} {item} (x{mult})!" },
	dev_title = { ro = "Test", en = "Test" },
	dev_all = { ro = "🎁 Tot (îmbunătățiri, etaje, decor)", en = "🎁 Everything (upgrades, floors, decor)" },
	dev_ready = { ro = "⏩ Termină maturarea", en = "⏩ Finish aging" },
	ann_caravan = { ro = "🐪 <b>{name}</b> a scos {item} în Caravana sa!", en = "🐪 <b>{name}</b> pulled {item} into their Caravan!" },
	n_caravan_rare = { ro = "✨ {item} a apărut în Caravana ta! Cumpăr-o până pleacă.", en = "✨ {item} is in your Caravan now! Buy it before it leaves." },
	n_reroll_max = { ro = "Caravana nu mai are marfă de schimbat. Revino la următoarea sosire.", en = "The Caravan has nothing left to swap. Come back next arrival." },
	n_reroll_share = { ro = "Prea scump acum: o reîmprospătare nu poate lua mai mult de jumătate din banii tăi.", en = "Too pricey right now: a refresh can't take more than half your coins." },
	reroll_wait = { ro = "Așteaptă {s}s", en = "Wait {s}s" },
	reroll_max = { ro = "Revino la următoarea Caravană", en = "Back next Caravan" },
	n_caravan_luck = { ro = "Nimic mitic de data asta… dar norocul tău la Caravană a crescut 🍀", en = "Nothing mythic this time… but your Caravan luck went up 🍀" },
	ann_recipe = { ro = "<b>{name}</b> a găsit o Rețetă Pierdută: {item}!", en = "<b>{name}</b> found a Lost Recipe: {item}!" },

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
	elseif kind == "board" then
		return BoardsConfig.ById[id]
	elseif kind == "upgrade" then
		return UpgradesPlusConfig.MicroclimateById[id] or UpgradesPlusConfig.SpiritsById[id] or UpgradesPlusConfig.TrapsById[id] or UpgradesPlusConfig.ThemesById[id] or UpgradesPlusConfig.FloorsById[id]
	elseif kind == "decor" then
		return DecorConfig.ById[id]
	elseif kind == "robux" then
		return MonetizationConfig.ById[id]
	elseif kind == "rank" then
		for _, r in UpgradesPlusConfig.Ranks do
			if r.id == id then
				return r
			end
		end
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
