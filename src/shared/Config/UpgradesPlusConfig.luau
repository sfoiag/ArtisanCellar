--!strict
-- Sisteme noi pentru cheltuit bani: microclimat, spiridusi, teme, capcane si ranguri.
-- Preturile sunt verificate cu sim/economy.py (ritm, amortizare, surse de bani).
local Types = require(script.Parent.Parent.Types)
type UpgradeDef = Types.UpgradeDef
type RankDef = Types.RankDef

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
		pret = 75000,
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
		pret = 50000,
		bonusViteza = 0.15,
	},
	{
		id = "LanternGuard",
		nume = "Gnom cu Felinar",
		numeEn = "Lantern Gnome",
		descriere = "Stă de pază și alungă singur hoții.",
		descriereEn = "Stands guard and chases thieves away on its own.",
		pret = 250000,
		alungaHoti = true,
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
		pret = 100000,
	},
	{
		id = "WhiteMarble",
		nume = "Marmură Albă",
		numeEn = "White Marble",
		descriere = "Marmură lustruită cu fire de aur.",
		descriereEn = "Polished marble with threads of gold.",
		pret = 500000,
	},
	{
		id = "VolcanicObsidian",
		nume = "Obsidian Vulcanic",
		numeEn = "Volcanic Obsidian",
		descriere = "Piatră neagră cu vine de lavă.",
		descriereEn = "Black stone veined with lava.",
		pret = 2500000,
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
	},
	{
		id = "BeeHive",
		nume = "Stup de Albine",
		numeEn = "Bee Hive",
		descriere = "Albinele alungă hoții după 3 secunde.",
		descriereEn = "Bees chase thieves out after 3 seconds.",
		pret = 35000,
		durata = 3,
		alungaHoti = true,
	},
}

-- Rangul cere si banii castigati in total, si numarul de retete descoperite
local Ranks: { RankDef } = {
	{ id = "Ucenic", nume = "Ucenic", numeEn = "Apprentice", castig = 0, retete = 0 },
	{ id = "Calator", nume = "Călător", numeEn = "Journeyman", castig = 5000, retete = 4 },
	{ id = "Artizan", nume = "Artizan", numeEn = "Artisan", castig = 50000, retete = 5 },
	{ id = "Maestru", nume = "Maestru", numeEn = "Master", castig = 500000, retete = 6 },
	{ id = "AlchimistRegal", nume = "Alchimist Regal", numeEn = "Royal Alchemist", castig = 5000000, retete = 7 },
	{ id = "Legenda", nume = "Legendă Artizanală", numeEn = "Artisan Legend", castig = 25000000, retete = 8 },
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
	Traps = Traps,
	TrapsById = index(Traps),
	Ranks = Ranks,
}
