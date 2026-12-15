--!strict
local Types = require(script.Parent.Parent.Types)
type MutationDef = Types.MutationDef

local list: { MutationDef } = {
	{
		id = "MucegaiAzuriu",
		nume = "Mucegai Albastru",
		numeEn = "Blue Mold",
		descriereEn = "Fine blue veins, like the most prized cheeses.",
		descriere = "Vene fine albastre, ca la cele mai prețioase brânzeturi.",
		multiplicator = 5,
		eveniment = "Umiditate",
		sansaPeTick = 0.012,
		culoare = Color3.fromHex("4FA3B8"),
		stralucire = 0.6,
	},
	{
		id = "Cristalizat",
		nume = "Înghețat",
		numeEn = "Frozen",
		descriereEn = "Sparkling ice crystals grow on the surface.",
		descriere = "Cristale de gheață strălucitoare cresc pe suprafață.",
		multiplicator = 10,
		eveniment = "CurentRece",
		sansaPeTick = 0.008,
		culoare = Color3.fromHex("BDE8FF"),
		stralucire = 1,
	},
	{
		id = "Bioluminiscent",
		nume = "Luminos",
		numeEn = "Glowing",
		descriereEn = "Tiny glowing spirits have made it their home.",
		descriere = "Mici spirite de lumină s-au mutat înăuntru.",
		multiplicator = 25,
		eveniment = "Spori",
		sansaPeTick = 0.006,
		culoare = Color3.fromHex("B8FF8A"),
		stralucire = 2,
	},
	{
		id = "Cosmic",
		nume = "Cosmic",
		numeEn = "Cosmic",
		descriereEn = "A slice of the night sky, with stars circling around it.",
		descriere = "O bucată din cerul nopții, cu stele care se rotesc în jur.",
		multiplicator = 50,
		eveniment = "Eclipsa",
		sansaPeTick = 0.004,
		culoare = Color3.fromHex("8E7BFF"),
		stralucire = 2.5,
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
	-- Noroc adunat: cat timp nu primesti mutatii, sansele cresc putin cate putin (relativ la
	-- sansa de baza) si revin la normal cand primesti una
	Luck = {
		PerHarvest = 0.01, -- produs recoltat fara nicio mutatie
		PerEvent = 0.05, -- eveniment de mutatie din care nu ai primit nimic
		Max = 0.5, -- cel mult +50%
		-- mutatiile mari raman mereu la sansa de baza, ca sa fie cu adevarat rare
		Excluded = { Bioluminiscent = true, Cosmic = true } :: { [string]: boolean },
	},
	-- Gigant Artizanal: se ruleaza la plasare
	Gigant = {
		id = "Gigant",
		nume = "Uriaș",
		numeEn = "Giant",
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
