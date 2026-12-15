--!strict
local Types = require(script.Parent.Parent.Types)
type ToolDef = Types.ToolDef

local list: { ToolDef } = {
	{
		id = "CutitMaslin",
		nume = "Cuțit de Lemn",
		numeEn = "Wooden Knife",
		descriereEn = "A simple, trusty knife. Every artisan starts here.",
		descriere = "Un cuțit simplu și de încredere. Orice artizan începe cu el.",
		pret = 0,
		fragmenteNecesare = 0,
		bonusValoare = 1,
		bonusDrop = 1,
		culoare = Color3.fromHex("A67B4F"),
	},
	{
		id = "CiocanCupru",
		nume = "Ciocan de Cupru",
		numeEn = "Copper Hammer",
		descriereEn = "+25% value and better luck at every harvest.",
		descriere = "+25% valoare și noroc mai mare la fiecare recoltă.",
		pret = 2500,
		fragmenteNecesare = 5,
		bonusValoare = 1.25,
		bonusDrop = 1.5,
		culoare = Color3.fromHex("C87D55"),
	},
	{
		id = "DaltaRunica",
		nume = "Daltă de Aur",
		numeEn = "Golden Chisel",
		descriereEn = "+60% value and the best luck for rare finds.",
		descriere = "+60% valoare și cel mai mare noroc la comori rare.",
		pret = 40000,
		fragmenteNecesare = 15,
		bonusValoare = 1.6,
		bonusDrop = 2.5,
		culoare = Color3.fromHex("7FD1C7"),
	},
}

local byId: { [string]: ToolDef } = {}
for _, t in list do
	byId[t.id] = t
end

return {
	List = list,
	ById = byId,
	Default = "CutitMaslin",
	-- Unealta speciala: o are fiecare proprietar, doar in propria pivnita
	Broom = { id = "Matura", nume = "Mătură de Nuiele", numeEn = "Twig Broom", culoare = Color3.fromHex("B98B4E") },
}
