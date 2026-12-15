--!strict
-- Comenzi speciale de platouri (charcuterie boards), facute din produse finite existente.
-- Plata = suma valorilor produselor x (BaseMultiplier + bonusul de raritate al fiecarui produs).
export type Ingredient = { item: string, n: number }
export type BoardDef = {
	id: string,
	nume: string,
	numeEn: string,
	descriere: string,
	descriereEn: string,
	raritate: string,
	ingrediente: { Ingredient },
}

local list: { BoardDef } = {
	{
		id = "Snack",
		nume = "Platou de Gustare",
		numeEn = "Snack Board",
		descriere = "Câte puțin din toate, pentru pofta dintre mese.",
		descriereEn = "A little of everything, for between meals.",
		raritate = "Comun",
		ingrediente = { { item = "StrawberryJam", n = 1 }, { item = "Pickles", n = 1 }, { item = "Cheddar", n = 1 } },
	},
	{
		id = "Picnic",
		nume = "Platou de Picnic",
		numeEn = "Picnic Board",
		descriere = "Dulce și sărat, numai bun pe o pătură în pajiște.",
		descriereEn = "Sweet and savory, made for a blanket in the meadow.",
		raritate = "Comun",
		ingrediente = { { item = "StrawberryJam", n = 2 }, { item = "Cheddar", n = 1 } },
	},
	{
		id = "Rustic",
		nume = "Platou Rustic",
		numeEn = "Rustic Board",
		descriere = "Simplu și crocant, ca la țară.",
		descriereEn = "Simple and crunchy, straight from the farm.",
		raritate = "Comun",
		ingrediente = { { item = "Pickles", n = 2 }, { item = "Cheddar", n = 1 } },
	},
	{
		id = "Family",
		nume = "Platou de Familie",
		numeEn = "Family Board",
		descriere = "Destul pentru toată masa de duminică.",
		descriereEn = "Enough for the whole Sunday table.",
		raritate = "Comun",
		ingrediente = { { item = "StrawberryJam", n = 2 }, { item = "Pickles", n = 1 }, { item = "Cheddar", n = 2 } },
	},
	{
		id = "Golden",
		nume = "Platou Auriu",
		numeEn = "Golden Board",
		descriere = "Miere caldă peste brânză maturată.",
		descriereEn = "Warm honey over aged cheese.",
		raritate = "Rar",
		ingrediente = { { item = "Honey", n = 1 }, { item = "Cheddar", n = 1 }, { item = "StrawberryJam", n = 1 } },
	},
	{
		id = "Autumn",
		nume = "Platou de Toamnă",
		numeEn = "Autumn Board",
		descriere = "Arțar, miere și brânză, ca o seară de octombrie.",
		descriereEn = "Maple, honey and cheese, like an October evening.",
		raritate = "Epic",
		ingrediente = { { item = "MapleSyrup", n = 1 }, { item = "Honey", n = 1 }, { item = "Cheddar", n = 1 } },
	},
	{
		id = "SweetSour",
		nume = "Platou Dulce-Acrișor",
		numeEn = "Sweet & Tangy Board",
		descriere = "Contraste curajoase, pentru gusturi alese.",
		descriereEn = "Bold contrasts for refined tastes.",
		raritate = "Epic",
		ingrediente = { { item = "Balsamic", n = 1 }, { item = "Honey", n = 1 }, { item = "Pickles", n = 1 } },
	},
	{
		id = "Italian",
		nume = "Platou Italian",
		numeEn = "Italian Board",
		descriere = "Parmezan cu câteva picături de oțet balsamic.",
		descriereEn = "Parmesan with a few drops of balsamic.",
		raritate = "Legendar",
		ingrediente = { { item = "Parmesan", n = 1 }, { item = "Balsamic", n = 1 }, { item = "Pickles", n = 1 } },
	},
	{
		id = "Manor",
		nume = "Platoul Conacului",
		numeEn = "Manor Board",
		descriere = "Servit doar la cinele importante de la conac.",
		descriereEn = "Served only at the manor's grandest dinners.",
		raritate = "Legendar",
		ingrediente = { { item = "Parmesan", n = 1 }, { item = "MapleSyrup", n = 1 }, { item = "Honey", n = 1 }, { item = "StrawberryJam", n = 1 } },
	},
	{
		id = "Royal",
		nume = "Platou Regal",
		numeEn = "Royal Board",
		descriere = "Capodopera pivniței: trufe, parmezan și miere.",
		descriereEn = "The cellar's masterpiece: truffle, parmesan and honey.",
		raritate = "Mitic",
		ingrediente = { { item = "TruffleWheel", n = 1 }, { item = "Parmesan", n = 1 }, { item = "Balsamic", n = 1 }, { item = "Honey", n = 1 } },
	},
}

local byId: { [string]: BoardDef } = {}
for _, b in list do
	byId[b.id] = b
end

return {
	List = list,
	ById = byId,
	ActiveOrders = 3,
	RerollCooldown = 5 * 60, -- secunde intre schimbarile gratuite de comanda
	BaseMultiplier = 1.35,
	RarityBonus = { Comun = 0.05, Rar = 0.15, Epic = 0.25, Legendar = 0.4, Mitic = 0.6 } :: { [string]: number },
	AnnounceRarities = { Legendar = true, Mitic = true } :: { [string]: boolean },
}
