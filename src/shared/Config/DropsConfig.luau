--!strict
-- Drop-uri rare la recoltare (sansele se inmultesc cu bonusDrop al uneltei)
return {
	List = {
		{
			id = "MiezChihlimbar",
			nume = "Miez de Chihlimbar",
			sansa = 0.06,
			-- bonus in bani = valoarea produsului * multiplicator
			multiplicatorValoare = 2,
			culoare = Color3.fromHex("FFB43C"),
		},
		{
			id = "MiezAur",
			nume = "Miez de Aur",
			sansa = 0.015,
			multiplicatorValoare = 6,
			culoare = Color3.fromHex("FFD95A"),
		},
		{
			id = "RetetaPierduta",
			nume = "Rețetă Pierdută",
			sansa = 0.05,
			multiplicatorValoare = 0,
			culoare = Color3.fromHex("FAF0DC"),
		},
		{
			id = "FragmentUnealta",
			nume = "Fragment de Unealtă",
			sansa = 0.12,
			multiplicatorValoare = 0,
			culoare = Color3.fromHex("C87D55"),
		},
	},
	MaxDropChance = 0.75,
}
