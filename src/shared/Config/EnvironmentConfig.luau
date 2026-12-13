--!strict
local Types = require(script.Parent.Parent.Types)
type EnvironmentEventDef = Types.EnvironmentEventDef

local list: { EnvironmentEventDef } = {
	{
		id = "Briza",
		nume = "Briză Caldă de Vară",
		descriere = "Un vânt cald coboară scările. Totul se maturează cu 25% mai repede.",
		pondere = 40,
		multiplicatorViteza = 1.25,
		mutatie = nil,
		culoareCeata = Color3.fromHex("FFD9A0"),
		densitateCeata = 0.25,
	},
	{
		id = "Umiditate",
		nume = "Val de Umiditate din Pădure",
		descriere = "O ceață verde-albăstruie se strecoară printre rafturi...",
		pondere = 30,
		multiplicatorViteza = 1,
		mutatie = "MucegaiAzuriu",
		culoareCeata = Color3.fromHex("6FA8A0"),
		densitateCeata = 0.5,
	},
	{
		id = "CurentRece",
		nume = "Curent Rece de Munte",
		descriere = "Respirația muntelui aduce cristale de gheață plutitoare.",
		pondere = 22,
		multiplicatorViteza = 1,
		mutatie = "Cristalizat",
		culoareCeata = Color3.fromHex("BFD8F0"),
		densitateCeata = 0.4,
	},
	{
		id = "Spori",
		nume = "Spori Bioluminiscenți",
		descriere = "Mici luminițe se trezesc din colțuri și dansează prin aer!",
		pondere = 8,
		multiplicatorViteza = 1,
		mutatie = "Bioluminiscent",
		culoareCeata = Color3.fromHex("2E4A3A"),
		densitateCeata = 0.45,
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
	IntervalMax = 8 * 60,
	Duration = 2 * 60,
}
