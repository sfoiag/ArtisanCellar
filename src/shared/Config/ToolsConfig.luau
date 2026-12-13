--!strict
local Types = require(script.Parent.Parent.Types)
type ToolDef = Types.ToolDef

local list: { ToolDef } = {
	{
		id = "CutitMaslin",
		nume = "Cuțit din Lemn de Măslin",
		numeEn = "Olivewood Knife",
		descriereEn = "Warm in the palm, it cuts wax like butter.",
		descriere = "Cald în palmă, taie ceara ca pe unt.",
		pret = 0,
		fragmenteNecesare = 0,
		bonusValoare = 1,
		bonusDrop = 1,
		culoare = Color3.fromHex("A67B4F"),
	},
	{
		id = "CiocanCupru",
		nume = "Ciocan de Cupru Bătut",
		numeEn = "Hammered Copper Mallet",
		descriereEn = "Every tap rings like a little bell. Draws more out of every product.",
		descriere = "Fiecare lovitură sună ca un clopoțel. Scoate mai mult din fiecare produs.",
		pret = 2500,
		fragmenteNecesare = 5,
		bonusValoare = 1.25,
		bonusDrop = 1.5,
		culoare = Color3.fromHex("C87D55"),
	},
	{
		id = "DaltaRunica",
		nume = "Daltă Runică de Maestru",
		numeEn = "Master's Runic Chisel",
		descriereEn = "Its runes light up when they sense a hidden treasure.",
		descriere = "Runele ei se aprind când simt o comoară ascunsă.",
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
}
