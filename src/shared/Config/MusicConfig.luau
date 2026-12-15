--!strict
-- Muzica din biblioteca APM publicata oficial pe Roblox (folosibila in orice joc de pe platforma).
return {
	FadeSeconds = 2.5,
	FadeInDanger = 0.5, -- jaful trebuie sa se simta imediat
	Calm = {
		{ name = "Warming Heart", id = "rbxassetid://1847048736", volume = 0.3 },
		{ name = "Warm Hearts", id = "rbxassetid://1838051216", volume = 0.3 },
		{ name = "Relaxed Scene", id = "rbxassetid://1848354536", volume = 0.3 },
		{ name = "Morning", id = "rbxassetid://1848334652", volume = 0.3 },
		{ name = "Lo-fi Chill", id = "rbxassetid://9043887091", volume = 0.24 },
	},
	Danger = { name = "Roof Pursuit", id = "rbxassetid://1837362990", volume = 0.4 },
	-- cat tine muzica de jaf dupa fiecare moment (secunde)
	HoldTail = 8,
	StealTail = 12,
	WhackTail = 2.5,
}
