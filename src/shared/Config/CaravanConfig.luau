--!strict
-- Caravana: ciclu global sincronizat cu ceasul (acelasi pe toate serverele).
return {
	Interval = 5 * 60,
	Warning = 20, -- ultimele secunde: pulsatie + ticait

	-- Reimprospatarea stocului: costul creste cu 50% la fiecare folosire (rotunjit la 50) si revine la inceput
	-- la urmatorul ciclu. Ca banii sa nu se toace din impuls: o pauza intre reimprospatari, cel mult
	-- RerollMax pe ciclu si niciodata mai mult de RerollMaxShare din banii jucatorului pe una singura.
	RerollBase = 500,
	RerollGrowth = 1.5,
	RerollCost = function(count: number): number
		return math.floor(500 * 1.5 ^ count / 50 + 0.5) * 50
	end,
	RerollCooldown = 4,
	RerollMax = 10,
	RerollMaxShare = 0.5,

	-- Noroc la reimprospatare (doar cu bani): fiecare reimprospatare fara o baza rara adauga putin la
	-- sansa bazelor rare; cand una apare, norocul revine la 0 si tot serverul afla. Robux-ul ramane cu
	-- sansele afisate in fereastra "Sanse".
	Luck = {
		rarities = { Mitic = true },
		step = 0.02, -- +2 puncte procentuale la fiecare reimprospatare fara noroc
		max = 0.2,
	},

	-- Pergament Sigilat: deschide la intamplare o reteta nedescoperita (cel mult unul pe stoc)
	Scroll = {
		id = "PergamentSigilat",
		nume = "Pergament Sigilat",
		numeEn = "Sealed Scroll",
		descriere = "Ascunde o rețetă pe care nu o ai încă.",
		descriereEn = "Hides a recipe you don't have yet.",
		sansaMagazin = 0.12,
		-- pretul creste cu numarul de retete deja stiute
		pret = function(recipes: number): number
			return if recipes <= 5 then 2500 elseif recipes == 6 then 8000 else 25000
		end,
	},
}
