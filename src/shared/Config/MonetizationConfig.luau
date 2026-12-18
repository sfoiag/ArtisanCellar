--!strict
-- Cumparaturi cu Robux. robuxId = ID-ul din Creator Hub (0 = inca necreat: in joc butonul e ascuns,
-- in Studio cumpararea e simulata). `pret` e doar afisat pana soseste pretul real de la Roblox.
export type RobuxDef = {
	id: string,
	robuxId: number,
	pret: number,
	nume: string,
	numeEn: string,
	descriere: string,
	descriereEn: string,
	tema: string?, -- pass: tema deblocata (UpgradesPlusConfig.Themes)
	panaLa: number?, -- saritura: timpul ramas maxim, in secunde
}

local Passes: { RobuxDef } = {
	{
		id = "VIP_Patron",
		robuxId = 2129230984,
		pret = 199,
		nume = "Patron VIP",
		numeEn = "VIP Patron",
		descriere = "Titlu auriu, firmă aurie la ușă, mătură aurie și al doilea piedestal.",
		descriereEn = "Golden title, golden door sign, golden broom and a second pedestal.",
	},
	{
		id = "Theme_RoyalManor",
		robuxId = 2129026990,
		pret = 149,
		nume = "Conac Regal",
		numeEn = "Royal Manor",
		descriere = "Tema exclusivă Conac Regal.",
		descriereEn = "The exclusive Royal Manor theme.",
		tema = "RoyalManor",
	},
	{
		id = "Theme_NightGarden",
		robuxId = 2131448922,
		pret = 149,
		nume = "Grădina de Noapte",
		numeEn = "Night Garden",
		descriere = "Tema exclusivă Grădina de Noapte.",
		descriereEn = "The exclusive Night Garden theme.",
		tema = "NightGarden",
	},
}

local Products: { RobuxDef } = {
	{
		id = "SummonWarmBreeze",
		robuxId = 3747726490,
		pret = 39,
		nume = "Cheamă Briza Caldă",
		numeEn = "Summon Warm Breeze",
		descriere = "Maturare cu 25% mai rapidă pentru tot serverul, 2 minute.",
		descriereEn = "25% faster ageing for the whole server, 2 minutes.",
	},
	{
		id = "CaravanRerollRobux",
		robuxId = 3747726676,
		pret = 29,
		nume = "Marfă nouă la Caravană",
		numeEn = "Caravan Restock",
		descriere = "Schimbă pe loc stocul tău la Caravană.",
		descriereEn = "Instantly changes your Caravan stock.",
	},
	{
		id = "SkipSmall",
		robuxId = 3747726898,
		pret = 15,
		nume = "Finalizare (până la 15 min)",
		numeEn = "Instant Finish (up to 15 min)",
		descriere = "Termină pe loc maturarea unui produs.",
		descriereEn = "Instantly finishes ageing one product.",
		panaLa = 15 * 60,
	},
	{
		id = "SkipMedium",
		robuxId = 3747727056,
		pret = 29,
		nume = "Finalizare (până la 2 ore)",
		numeEn = "Instant Finish (up to 2 h)",
		descriere = "Termină pe loc maturarea unui produs.",
		descriereEn = "Instantly finishes ageing one product.",
		panaLa = 2 * 60 * 60,
	},
	{
		id = "SkipLarge",
		robuxId = 3747727212,
		pret = 49,
		nume = "Finalizare (peste 2 ore)",
		numeEn = "Instant Finish (over 2 h)",
		descriere = "Termină pe loc maturarea unui produs.",
		descriereEn = "Instantly finishes ageing one product.",
		panaLa = math.huge,
	},
}

local ById: { [string]: RobuxDef } = {}
local skips: { RobuxDef } = {} -- de la cea mai ieftina la cea mai scumpa
for _, list in { Passes, Products } do
	for _, def in list do
		ById[def.id] = def
		if def.panaLa then
			table.insert(skips, def)
		end
	end
end

local Config = {
	Passes = Passes,
	Products = Products,
	ById = ById,
	Breeze = { eveniment = "Briza", durata = 2 * 60, maxim = 10 * 60 },
	MaxPurchaseIds = 200, -- cate cumparaturi tine minte profilul (contra acordarii duble)
}

-- Produsul potrivit pentru timpul ramas
function Config.skipFor(secondsLeft: number): RobuxDef
	for _, def in skips do
		if secondsLeft <= (def.panaLa or 0) then
			return def
		end
	end
	return skips[#skips]
end

-- Jetonul gratuit potrivit (de aceeasi marime sau mai mare), daca exista
function Config.freeSkip(tokens: { [string]: number }, key: string): string?
	local reached = false
	for _, def in skips do
		reached = reached or def.id == key
		if reached and (tokens[def.id] or 0) > 0 then
			return def.id
		end
	end
	return nil
end

return Config
