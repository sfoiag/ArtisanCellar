--!strict
-- Decor (doar de frumusete, fara bonusuri): se cumpara cate bucati vrei si fiecare se aseaza liber,
-- oriunde in pivnita sau pe etajele deschise (Modules/DecorSpot verifica locul: podea, perete, tavan,
-- fara sa intre in rafturi, piedestale, imbunatatiri sau in drumul spre usi).
-- Locurile fixe de mai jos raman doar pentru datele vechi (asezari facute inainte de asezarea libera).
-- Coordonate: spatiul local al pivnitei (CellarSpace); y = podeaua nivelului.
local Types = require(script.Parent.Parent.Types)

export type DecorDef = {
	id: string,
	nume: string,
	numeEn: string,
	descriere: string,
	descriereEn: string,
	pret: number,
	fel: string, -- "floor" | "rug" | "wall" | "ceiling"
	emoji: string,
}

export type DecorSlot = {
	id: string,
	fel: string,
	camp: string?, -- etajul cerut (campul din unlockedFloors); nil = pivnita
	cf: CFrame, -- la podea; fata obiectului spre -Z local
	top: number, -- cat e pana la tavan, de la podea
	zona: string, -- cheie de localizare
}

local _ = Types

local List: { DecorDef } = {
	{
		id = "PersianRug",
		nume = "Covor Persan",
		numeEn = "Persian Rug",
		descriere = "Roșu-auriu, cu ciucuri. Moale sub mese și fotolii.",
		descriereEn = "Red and gold, with tassels. Soft under tables and chairs.",
		pret = 1500,
		fel = "rug",
		emoji = "🧶",
	},
	{
		id = "VintageGlobe",
		nume = "Glob de Alamă",
		numeEn = "Brass Globe",
		descriere = "Un glob vechi care se rotește încet pe piciorul lui.",
		descriereEn = "An old globe that slowly turns on its stand.",
		pret = 4000,
		fel = "floor",
		emoji = "🌍",
	},
	{
		id = "RecipeBookshelf",
		nume = "Biblioteca de Rețete",
		numeEn = "Recipe Bookcase",
		descriere = "Cărți colorate, borcane mici și o lumânare aprinsă.",
		descriereEn = "Colorful books, little jars and a lit candle.",
		pret = 8000,
		fel = "wall",
		emoji = "📚",
	},
	{
		id = "TastingTable",
		nume = "Masă de Gustare",
		numeEn = "Tasting Table",
		descriere = "Masă rotundă cu platou de brânzeturi și pahare cu suc.",
		descriereEn = "Round table with a cheese board and glasses of juice.",
		pret = 12000,
		fel = "floor",
		emoji = "🧀",
	},
	{
		id = "Chandelier",
		nume = "Candelabru Mic",
		numeEn = "Small Chandelier",
		descriere = "Alamă lustruită și lumânări cu lumină caldă.",
		descriereEn = "Polished brass and candles with a warm glow.",
		pret = 20000,
		fel = "ceiling",
		emoji = "🕯️",
	},
	{
		id = "GlowingIvy",
		nume = "Iederă Luminoasă",
		numeEn = "Glowing Ivy",
		descriere = "Iederă care urcă pe zid, cu flori ce strălucesc încet.",
		descriereEn = "Ivy climbing the wall, with softly glowing flowers.",
		pret = 35000,
		fel = "wall",
		emoji = "🌿",
	},
	{
		id = "GrandfatherClock",
		nume = "Ceas cu Pendul",
		numeEn = "Grandfather Clock",
		descriere = "Ceas înalt de nuc; pendulul se leagănă tot timpul.",
		descriereEn = "A tall walnut clock with an ever-swinging pendulum.",
		pret = 60000,
		fel = "wall",
		emoji = "🕰️",
	},
	{
		id = "FloatingLanterns",
		nume = "Felinare Plutitoare",
		numeEn = "Floating Lanterns",
		descriere = "Felinare de hârtie care plutesc singure, cu lumină caldă.",
		descriereEn = "Paper lanterns that float on their own, glowing warmly.",
		pret = 120000,
		fel = "ceiling",
		emoji = "🏮",
	},
	{
		id = "Fireplace",
		nume = "Sobă cu Foc",
		numeEn = "Cozy Stove",
		descriere = "Sobă rotundă de fontă, cu foc viu și fum care se ridică.",
		descriereEn = "A round iron stove with a lively fire and curling smoke.",
		pret = 250000,
		fel = "floor",
		emoji = "🔥",
	},
}

local ById: { [string]: DecorDef } = {}
for _, d in List do
	ById[d.id] = d
end

local Y_UP, Y_DOWN = 22.4, -19
local turnL, turnR = CFrame.Angles(0, math.rad(-90), 0), CFrame.Angles(0, math.rad(90), 0)
local back = CFrame.Angles(0, math.pi, 0)

local Slots: { DecorSlot } = {
	-- pivnita
	{ id = "MainFloorFront", fel = "floor", cf = CFrame.new(0, 0, 21.5), top = 17, zona = "zone_main_front" },
	{ id = "MainFloorBack", fel = "floor", cf = CFrame.new(0, 0, -21), top = 17, zona = "zone_main_back" },
	{ id = "MainRugFront", fel = "rug", cf = CFrame.new(0, 0, 21.5), top = 17, zona = "zone_main_front" },
	{ id = "MainRugBack", fel = "rug", cf = CFrame.new(0, 0, -21), top = 17, zona = "zone_main_back" },
	{ id = "MainWallLeft", fel = "wall", cf = CFrame.new(-16.55, 0, -34.6) * turnL, top = 10, zona = "zone_main_left" },
	{ id = "MainWallRight", fel = "wall", cf = CFrame.new(16.55, 0, -34.6) * turnR, top = 10, zona = "zone_main_right" },
	{ id = "MainCeilingFront", fel = "ceiling", cf = CFrame.new(0, 0, 25.5), top = 16.6, zona = "zone_main_front" },
	{ id = "MainCeilingBack", fel = "ceiling", cf = CFrame.new(0, 0, -24.5), top = 16.6, zona = "zone_main_back" },
	-- Galeria
	{ id = "GalleryFloorLeft", fel = "floor", camp = "upperGallery", cf = CFrame.new(-7.5, Y_UP, -15.5), top = 9.9, zona = "zone_gallery" },
	{ id = "GalleryFloorRight", fel = "floor", camp = "upperGallery", cf = CFrame.new(7.5, Y_UP, -15.5), top = 9.9, zona = "zone_gallery" },
	{ id = "GalleryWallLeft", fel = "wall", camp = "upperGallery", cf = CFrame.new(-5.75, Y_UP, -41.95) * back, top = 10.6, zona = "zone_gallery" },
	{ id = "GalleryWallRight", fel = "wall", camp = "upperGallery", cf = CFrame.new(7, Y_UP, -41.95) * back, top = 10.6, zona = "zone_gallery" },
	{ id = "GalleryCeiling", fel = "ceiling", camp = "upperGallery", cf = CFrame.new(0, Y_UP, -15), top = 9.6, zona = "zone_gallery" },
	-- Crama
	{ id = "DeepFloor", fel = "floor", camp = "basement", cf = CFrame.new(10, Y_DOWN, -14.5), top = 13.4, zona = "zone_deep" },
	{ id = "DeepRug", fel = "rug", camp = "basement", cf = CFrame.new(10, Y_DOWN, -14.5), top = 13.4, zona = "zone_deep" },
	{ id = "DeepWall", fel = "wall", camp = "basement", cf = CFrame.new(15.7, Y_DOWN, -40.5) * back, top = 10.2, zona = "zone_deep" },
	{ id = "DeepCeiling", fel = "ceiling", camp = "basement", cf = CFrame.new(10, Y_DOWN, -33), top = 13.4, zona = "zone_deep" },
}

local SlotsById: { [string]: DecorSlot } = {}
for _, s in Slots do
	SlotsById[s.id] = s
end

-- Unde nu se poate pune nimic: drumul de la intrare si gurile scarilor (camp = nivelul)
local KeepOut = {
	{ camp = "main", x0 = -4.5, x1 = 4.5, z0 = 35.5, z1 = 41 },
	{ camp = "main", x0 = 9.5, x1 = 18, z0 = -41, z1 = -36.5 },
	{ camp = "main", x0 = -18, x1 = -9.5, z0 = -41, z1 = -36.5 },
	{ camp = "upperGallery", x0 = -15, x1 = -8.5, z0 = -43, z1 = -37.5 },
	{ camp = "basement", x0 = 6.5, x1 = 13.5, z0 = -42, z1 = -37 },
}

return {
	List = List,
	ById = ById,
	Slots = Slots,
	SlotsById = SlotsById,
	Y_UP = Y_UP,
	Y_DOWN = Y_DOWN,
	KeepOut = KeepOut,
	SellShare = 0.5, -- cat primesti inapoi cand vinzi o bucata (din pretul ei); e o restituire, nu un castig
	RotateStep = 45, -- grade la fiecare apasare pe "Roteste"
	MaxPlaced = 40, -- bucati asezate in toata pivnita (performanta)
	MaxCopies = 99, -- bucati din acelasi obiect (doar ca datele sa nu creasca la nesfarsit)
}
