--!strict
local Types = require(script.Parent.Parent.Types)
type MutationDef = Types.MutationDef

local list: { MutationDef } = {
	{
		id = "MucegaiAzuriu",
		nume = "Mucegai Nobil Azuriu",
		numeEn = "Noble Azure Mold",
		descriereEn = "Fine blue-green veins, delicate as lace, smelling of the forest after rain.",
		descriere = "Vene albastre-verzui, fine ca dantela, care miros a pădure după ploaie.",
		multiplicator = 5,
		eveniment = "Umiditate",
		sansaPeTick = 0.012,
		culoare = Color3.fromHex("4FA3B8"),
		stralucire = 0.6,
	},
	{
		id = "Cristalizat",
		nume = "Cristalizat de Peșteră",
		numeEn = "Cave Crystallized",
		descriereEn = "Cold crystals slowly grow on the rind, sparkling like winter stars.",
		descriere = "Cristale reci cresc încet pe coajă, sclipind ca stelele de iarnă.",
		multiplicator = 10,
		eveniment = "CurentRece",
		sansaPeTick = 0.008,
		culoare = Color3.fromHex("BDE8FF"),
		stralucire = 1,
	},
	{
		id = "Bioluminiscent",
		nume = "Bioluminiscent Soot-Spirit",
		numeEn = "Bioluminescent Soot-Spirit",
		descriereEn = "Tiny spirits of light have nested inside and refuse to leave.",
		descriere = "Mici spirite de lumină s-au cuibărit înăuntru și refuză să plece.",
		multiplicator = 25,
		eveniment = "Spori",
		sansaPeTick = 0.006,
		culoare = Color3.fromHex("B8FF8A"),
		stralucire = 2,
	},
}

local byId: { [string]: MutationDef } = {}
for _, m in list do
	byId[m.id] = m
end

return {
	List = list,
	ById = byId,
	-- Interval pentru tick-ul de mutatie (secunde)
	TickInterval = 5,
	-- Gigant Artizanal: se ruleaza la plasare
	Gigant = {
		id = "Gigant",
		nume = "Gigant Artizanal",
		numeEn = "Artisan Giant",
		sansa = 0.06,
		scalaMin = 1.6,
		scalaMax = 2.8,
		culoare = Color3.fromHex("FFB76B"),
	},
	-- Marime normala (fara gigant): variatie organica mica
	MarimeNormalaMin = 0.9,
	MarimeNormalaMax = 1.15,
	-- Valoarea scaleaza cu marimea la aceasta putere
	ExponentMarime = 1.5,
	-- Maxim mutatii de eveniment pe un produs
	MaxMutatii = 3,
	-- Cumulare: "aditiv" => 1 + suma(m - 1); "multiplicativ" => produs(m)
	Cumulare = "aditiv",
}
