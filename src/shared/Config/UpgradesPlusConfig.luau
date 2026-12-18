--!strict
-- Sisteme noi pentru cheltuit bani: microclimat, spiridusi, teme, capcane si ranguri.
-- Preturile sunt verificate cu sim/economy.py (ritm, amortizare, surse de bani).
local Types = require(script.Parent.Parent.Types)
type UpgradeDef = Types.UpgradeDef
type RankDef = Types.RankDef

local h = Color3.fromHex
local M = Enum.Material

local Microclimate: { UpgradeDef } = {
	{
		id = "Hearth",
		nume = "Vatră cu Jar",
		numeEn = "Ember Hearth",
		descriere = "Căldură blândă: totul se maturează cu 20% mai repede.",
		descriereEn = "Gentle warmth: everything ages 20% faster.",
		pret = 2500,
		bonusViteza = 0.2,
	},
	{
		id = "MossFountain",
		nume = "Fântână cu Mușchi",
		numeEn = "Mossy Fountain",
		descriere = "În Ceață Umedă ai șansă dublă la Mucegai Albastru.",
		descriereEn = "Doubles your Blue Mold chance during Damp Fog.",
		pret = 15000,
		eveniment = "Umiditate",
		multiplicatorSansa = 2,
	},
	{
		id = "CopperChimes",
		nume = "Clopoței de Cupru",
		numeEn = "Copper Chimes",
		descriere = "În Curent Rece ai șansă dublă la Înghețat.",
		descriereEn = "Doubles your Frozen chance during Cold Draft.",
		pret = 120000,
		eveniment = "CurentRece",
		multiplicatorSansa = 2,
	},
}

local Spirits: { UpgradeDef } = {
	{
		id = "SootDuster",
		nume = "Spiriduș de Funingine",
		numeEn = "Soot Sprite",
		descriere = "Are grijă de rafturi: maturare cu 15% mai rapidă.",
		descriereEn = "Tends your shelves: everything ages 15% faster.",
		pret = 60000,
		bonusViteza = 0.15,
	},
	{
		id = "LanternGuard",
		nume = "Gnom cu Felinar",
		numeEn = "Lantern Gnome",
		descriere = "Alungă singur un hoț, apoi se odihnește 90 de secunde.",
		descriereEn = "Chases a thief out on its own, then rests for 90 seconds.",
		pret = 1500000,
		alungaHoti = true,
		reincarcare = 90,
	},
}

local Themes: { UpgradeDef } = {
	{
		id = "DefaultStone",
		nume = "Pivnița Clasică",
		numeEn = "Classic Cellar",
		descriere = "Cărămidă, nuc și alamă.",
		descriereEn = "Brick, walnut and brass.",
		pret = 0,
	},
	{
		id = "EnchantedForest",
		nume = "Pădurea Fermecată",
		numeEn = "Enchanted Forest",
		descriere = "Mușchi, rădăcini și lumini calde.",
		descriereEn = "Moss, roots and warm lights.",
		pret = 400000,
		aspect = {
			Pereti = { culoare = h("66755A"), material = M.Cobblestone },
			Bolta = { culoare = h("4C5A45"), material = M.Slate },
			Podea = { culoare = h("6B5A3E"), material = M.WoodPlanks },
			Panouri = { culoare = h("4A4A2E"), material = M.Wood },
			Insertii = { culoare = h("4A4A2E"), material = M.Wood },
			PanouriDeschise = { culoare = h("5E6B42"), material = M.Grass },
			Cadre = { culoare = h("3C3322"), material = M.Wood },
		},
	},
	{
		id = "WhiteMarble",
		nume = "Marmură Albă",
		numeEn = "White Marble",
		descriere = "Marmură lustruită cu fire de aur.",
		descriereEn = "Polished marble with threads of gold.",
		pret = 4000000,
		aspect = {
			Pereti = { culoare = h("EDE8DE"), material = M.Marble },
			Bolta = { culoare = h("DCD5C8"), material = M.Marble },
			Podea = { culoare = h("D8CFC0"), material = M.Marble },
			Panouri = { culoare = h("E6DFD2"), material = M.Marble },
			Insertii = { culoare = h("E6DFD2"), material = M.Marble },
			PanouriDeschise = { culoare = h("F4EFE6"), material = M.Marble },
			Cadre = { culoare = h("C9BEAA"), material = M.Marble },
			Accent = { culoare = h("E0B55A"), material = M.Metal },
		},
	},
	{
		id = "VolcanicObsidian",
		nume = "Obsidian Vulcanic",
		numeEn = "Volcanic Obsidian",
		descriere = "Piatră neagră cu vine de lavă.",
		descriereEn = "Black stone veined with lava.",
		pret = 20000000,
		aspect = {
			Pereti = { culoare = h("433C4C"), material = M.Basalt },
			Bolta = { culoare = h("37313F"), material = M.Basalt },
			Podea = { culoare = h("3B3544"), material = M.Slate },
			Panouri = { culoare = h("2E2934"), material = M.Basalt },
			Insertii = { culoare = h("FF7A3A"), material = M.CrackedLava },
			PanouriDeschise = { culoare = h("26222B"), material = M.Basalt },
			Cadre = { culoare = h("18151C"), material = M.Slate },
			Accent = { culoare = h("FF7A35"), material = M.Neon },
		},
	},
	{
		id = "RoyalManor",
		nume = "Conac Regal",
		numeEn = "Royal Manor",
		descriere = "Podea de marmură, candelabru uriaș, rame aurii și steaguri regale.",
		descriereEn = "Marble floor, a grand chandelier, gold frames and royal banners.",
		pret = 0,
		gamepass = "Theme_RoyalManor",
		aspect = {
			Pereti = { culoare = h("7A2233"), material = M.Fabric },
			Bolta = { culoare = h("D2C5AA"), material = M.Plaster },
			Podea = { culoare = h("DDD1BB"), material = M.Marble },
			Panouri = { culoare = h("CDBFA3"), material = M.SmoothPlastic },
			Insertii = { culoare = h("D6CAB0"), material = M.SmoothPlastic },
			PanouriDeschise = { culoare = h("D9AE4E"), material = M.Metal },
			Cadre = { culoare = h("C9BB9E"), material = M.Marble },
			Accent = { culoare = h("E0B55A"), material = M.Metal },
		},
	},
	{
		id = "NightGarden",
		nume = "Grădina de Noapte",
		numeEn = "Night Garden",
		descriere = "Cer înstelat, iederă luminoasă, felinare plutitoare și licurici.",
		descriereEn = "Starry sky, glowing ivy, floating lanterns and fireflies.",
		pret = 0,
		gamepass = "Theme_NightGarden",
		aspect = {
			Pereti = { culoare = h("35506A"), material = M.Cobblestone },
			Bolta = { culoare = h("1D2A4D"), material = M.SmoothPlastic },
			Podea = { culoare = h("4A5A4C"), material = M.Cobblestone },
			Panouri = { culoare = h("2C4636"), material = M.Wood },
			Insertii = { culoare = h("41694A"), material = M.Grass },
			PanouriDeschise = { culoare = h("3A5A42"), material = M.Wood },
			Cadre = { culoare = h("2A3A48"), material = M.Wood },
			Accent = { culoare = h("8FB8D8"), material = M.Metal },
		},
		lumina = { flacara = h("8CCBFF"), lumina = h("A9CDFF") },
	},
}

local Traps: { UpgradeDef } = {
	{
		id = "ButterFloor",
		nume = "Podea cu Unt",
		numeEn = "Butter Floor",
		descriere = "Hoții alunecă 2 secunde.",
		descriereEn = "Thieves slip for 2 seconds.",
		pret = 5000,
		durata = 2,
		reincarcare = 20,
	},
	{
		id = "BeeHive",
		nume = "Stup de Albine",
		numeEn = "Bee Hive",
		descriere = "Albinele alungă un hoț după 3 secunde. Revin în stup după un minut.",
		descriereEn = "Bees chase a thief out after 3 seconds. They are ready again after a minute.",
		pret = 35000,
		durata = 3,
		alungaHoti = true,
		reincarcare = 60,
	},
}

-- Etaje: rafturi in plus (indicii continua dupa cele 8 de la parter)
local Floors: { UpgradeDef } = {
	{
		id = "UpperGallery",
		nume = "Galeria de Degustare",
		numeEn = "Tasting Gallery",
		descriere = "Un etaj luminos pe culmea dealului, cu ferestre arcuite.",
		descriereEn = "A bright floor on top of the hill, with arched windows.",
		pret = 150000,
		camp = "upperGallery",
		rafturi = { 9, 10 },
	},
	{
		id = "DeepBasement",
		nume = "Crama Adâncă",
		numeEn = "Deep Cellar",
		descriere = "Subsol răcoros de piatră: ce stă aici se maturează cu 10% mai repede.",
		descriereEn = "A cool stone basement: everything down here ages 10% faster.",
		pret = 400000,
		camp = "basement",
		rafturi = { 11, 12 },
		bonusViteza = 0.1, -- doar pentru produsele de aici
	},
}

-- Rangul cere si banii castigati in total, si numarul de retete descoperite
local Ranks: { RankDef } = {
	{ id = "Ucenic", nume = "Ucenic", numeEn = "Apprentice", castig = 0, retete = 0 },
	{ id = "Calator", nume = "Călător", numeEn = "Journeyman", castig = 5000, retete = 4 },
	{ id = "Artizan", nume = "Artizan", numeEn = "Artisan", castig = 50000, retete = 5 },
	{ id = "Maestru", nume = "Maestru", numeEn = "Master", castig = 1000000, retete = 6 },
	{ id = "AlchimistRegal", nume = "Alchimist Regal", numeEn = "Royal Alchemist", castig = 15000000, retete = 7 },
	{ id = "Legenda", nume = "Legendă Artizanală", numeEn = "Artisan Legend", castig = 100000000, retete = 8 },
}

local function index(list: { UpgradeDef }): { [string]: UpgradeDef }
	local out: { [string]: UpgradeDef } = {}
	for _, d in list do
		out[d.id] = d
	end
	return out
end

return {
	Microclimate = Microclimate,
	MicroclimateById = index(Microclimate),
	Spirits = Spirits,
	SpiritsById = index(Spirits),
	Themes = Themes,
	ThemesById = index(Themes),
	DefaultTheme = "DefaultStone",
	-- previzualizarea unei teme: cat dureaza si cat astepti pana la urmatoarea (secunde)
	ThemePreview = { durata = 20, pauza = 8 },
	Traps = Traps,
	TrapsById = index(Traps),
	Floors = Floors,
	FloorsById = index(Floors),
	Ranks = Ranks,
	AnnounceRank = 4, -- de la Maestru in sus, promovarea e anuntata pe tot serverul
}
