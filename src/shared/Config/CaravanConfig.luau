--!strict
-- Caravana: ciclu global sincronizat cu ceasul (acelasi pe toate serverele).
return {
	Interval = 5 * 60,
	Warning = 20, -- ultimele secunde: pulsatie + ticait

	-- Reimprospatarea stocului: costul se dubleaza la fiecare folosire si revine la inceput la urmatorul ciclu
	RerollCost = function(count: number): number
		return 500 * 2 ^ count
	end,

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
