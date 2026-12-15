--!strict
local Types = require(script.Parent.Parent.Types)
type EnvironmentEventDef = Types.EnvironmentEventDef

local list: { EnvironmentEventDef } = {
	{
		id = "Briza",
		nume = "Briză Caldă",
		numeEn = "Warm Breeze",
		descriereEn = "Everything ages 25% faster!",
		descriere = "Totul se maturează cu 25% mai repede!",
		pondere = 40,
		multiplicatorViteza = 1.25,
		mutatie = nil,
		culoareCeata = Color3.fromHex("FFD9A0"),
		densitateCeata = 0.2,
	},
	{
		id = "Umiditate",
		nume = "Ceață Umedă",
		numeEn = "Damp Fog",
		descriereEn = "Chance of Blue Mold (x5) on your products!",
		descriere = "Șansă de Mucegai Albastru (x5) pe produse!",
		pondere = 30,
		multiplicatorViteza = 1,
		mutatie = "MucegaiAzuriu",
		culoareCeata = Color3.fromHex("6FA8A0"),
		densitateCeata = 0.32,
	},
	{
		id = "CurentRece",
		nume = "Curent Rece",
		numeEn = "Cold Draft",
		descriereEn = "Chance of Frozen (x10) on your products!",
		descriere = "Șansă de Înghețat (x10) pe produse!",
		pondere = 22,
		multiplicatorViteza = 1,
		mutatie = "Cristalizat",
		culoareCeata = Color3.fromHex("BFD8F0"),
		densitateCeata = 0.28,
	},
	{
		id = "Spori",
		nume = "Spori Luminoși",
		numeEn = "Glowing Spores",
		descriereEn = "Rare event! Chance of Glowing (x25) on your products!",
		descriere = "Eveniment rar! Șansă de Luminos (x25) pe produse!",
		pondere = 8,
		multiplicatorViteza = 1,
		mutatie = "Bioluminiscent",
		culoareCeata = Color3.fromHex("2E4A3A"),
		densitateCeata = 0.3,
	},
	{
		id = "Eclipsa",
		nume = "Eclipsă",
		numeEn = "Eclipse",
		descriereEn = "The rarest event! Chance of Cosmic (x50) on your products!",
		descriere = "Cel mai rar eveniment! Șansă de Cosmic (x50) pe produse!",
		pondere = 3,
		multiplicatorViteza = 1,
		mutatie = "Cosmic",
		culoareCeata = Color3.fromHex("3A2E5C"),
		densitateCeata = 0.3,
	},
}

local byId: { [string]: EnvironmentEventDef } = {}
for _, e in list do
	byId[e.id] = e
end

return {
	List = list,
	ById = byId,
	IntervalMin = 5 * 60,
	IntervalMax = 7 * 60,
	Duration = 2 * 60,
}
