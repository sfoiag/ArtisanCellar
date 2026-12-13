--!strict
local Types = require(script.Parent.Parent.Types)
type ItemBase = Types.ItemBase

local function rgb(h: string): Color3
	return Color3.fromHex(h)
end

local list: { ItemBase } = {
	{
		id = "CasNuc",
		nume = "Caș Proaspăt în Frunză de Nuc",
		descriere = "Caș dulce, înfășurat în frunze proaspete de nuc. Gata cât ai bea un ceai.",
		timpMaturare = 30,
		pretCumparare = 10,
		valoareBaza = 18,
		raritate = "Comun",
		forma = "Pachet",
		culoare = rgb("F4EBD0"),
		culoareSecundara = rgb("5E7A3A"),
		marime = Vector3.new(1.4, 0.9, 1.4),
		stocMagazin = { min = 6, max = 12 },
		sansaMagazin = 1,
	},
	{
		id = "BurdufBrad",
		nume = "Brânză de Burduf în Scoarță de Brad",
		descriere = "Brânză frământată, închisă în scoarță aromată de brad.",
		timpMaturare = 5 * 60,
		pretCumparare = 60,
		valoareBaza = 140,
		raritate = "Comun",
		forma = "Butoi",
		culoare = rgb("EADCB4"),
		culoareSecundara = rgb("7A5232"),
		marime = Vector3.new(1.3, 1.6, 1.3),
		stocMagazin = { min = 3, max = 8 },
		sansaMagazin = 0.9,
	},
	{
		id = "MiereSalcam",
		nume = "Miere de Salcâm cu Fagure",
		descriere = "Miere limpede ca lumina dimineții, cu o bucată de fagure înăuntru.",
		timpMaturare = 15 * 60,
		pretCumparare = 220,
		valoareBaza = 560,
		raritate = "Rar",
		forma = "Borcan",
		culoare = rgb("FFB43C"),
		culoareSecundara = rgb("C87D55"),
		marime = Vector3.new(1.1, 1.5, 1.1),
		stocMagazin = { min = 2, max = 5 },
		sansaMagazin = 0.7,
	},
	{
		id = "KombuchaSoc",
		nume = "Kombucha cu Flori de Soc",
		descriere = "Băutură vie, înspumată, cu parfum de flori de soc culese la apus.",
		timpMaturare = 45 * 60,
		pretCumparare = 700,
		valoareBaza = 1900,
		raritate = "Epic",
		forma = "Sticla",
		culoare = rgb("E8D27A"),
		culoareSecundara = rgb("586F55"),
		marime = Vector3.new(0.9, 2, 0.9),
		stocMagazin = { min = 1, max = 4 },
		sansaMagazin = 0.5,
	},
	{
		id = "BalsamicCires",
		nume = "Oțet Balsamic în Butoi de Cireș",
		descriere = "Picături întunecate, dulci-acrișoare, odihnite în lemn de cireș.",
		timpMaturare = 3 * 60 * 60,
		pretCumparare = 3200,
		valoareBaza = 9800,
		raritate = "Legendar",
		forma = "Butoi",
		culoare = rgb("4A2216"),
		culoareSecundara = rgb("8B3A2B"),
		marime = Vector3.new(1.6, 1.8, 1.6),
		stocMagazin = { min = 1, max = 2 },
		sansaMagazin = 0.3,
	},
	{
		id = "ParmezanNobil",
		nume = "Roata de Parmezan Nobil",
		descriere = "O roată uriașă, răbdătoare, care cântă încet când o bați cu degetul.",
		timpMaturare = 12 * 60 * 60,
		pretCumparare = 15000,
		valoareBaza = 52000,
		raritate = "Mitic",
		forma = "Roata",
		culoare = rgb("F2C861"),
		culoareSecundara = rgb("C89A3C"),
		marime = Vector3.new(2.2, 1, 2.2),
		stocMagazin = { min = 1, max = 1 },
		sansaMagazin = 0.12,
	},
	{
		id = "TelemeaSare",
		nume = "Telemea în Saramură de Izvor",
		descriere = "Cuburi albe, sărate ușor, în apă rece de izvor de munte.",
		timpMaturare = 2 * 60,
		pretCumparare = 30,
		valoareBaza = 62,
		raritate = "Comun",
		forma = "Borcan",
		culoare = rgb("FFFFF2"),
		culoareSecundara = rgb("9FC7D4"),
		marime = Vector3.new(1.2, 1.3, 1.2),
		stocMagazin = { min = 4, max = 10 },
		sansaMagazin = 0.95,
	},
	{
		id = "CidruGutui",
		nume = "Cidru de Gutui Pădurețe",
		descriere = "Gutui sălbatice, lăsate să fermenteze sub privirea bufnițelor.",
		timpMaturare = 90 * 60,
		pretCumparare = 1500,
		valoareBaza = 4300,
		raritate = "Epic",
		forma = "Sticla",
		culoare = rgb("F6D36B"),
		culoareSecundara = rgb("6E472B"),
		marime = Vector3.new(0.9, 2.1, 0.9),
		stocMagazin = { min = 1, max = 3 },
		sansaMagazin = 0.4,
	},
}

local byId: { [string]: ItemBase } = {}
for _, item in list do
	byId[item.id] = item
end

-- Retete deblocate de la inceput (restul vin din "Retete Pierdute")
local starterRecipes = { "CasNuc", "TelemeaSare", "BurdufBrad" }

return {
	List = list,
	ById = byId,
	StarterRecipes = starterRecipes,
	-- Culori pe raritate pentru etichete
	RarityColors = {
		Comun = Color3.fromHex("8A6A4A"),
		Rar = Color3.fromHex("4F7A5A"),
		Epic = Color3.fromHex("6A4C8C"),
		Legendar = Color3.fromHex("C87D55"),
		Mitic = Color3.fromHex("D4A537"),
	} :: { [string]: Color3 },
}
