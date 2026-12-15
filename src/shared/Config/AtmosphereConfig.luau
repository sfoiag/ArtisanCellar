--!strict
-- Doua ambiante, amestecate lin pe client: pivnita (doar lumini fixe) si satul la apus.
return {
	ClockTime = 16.6,
	LoadingTime = 4, -- secunde de ecran de titlu dupa aparitia personajului
	BlendSpeed = 1.6,
	Interior = {
		Brightness = 0,
		Ambient = Color3.fromHex("3B2E26"),
		OutdoorAmbient = Color3.fromHex("3B2E26"),
		ExposureCompensation = 0.35,
		Saturation = -0.04,
	},
	Exterior = {
		Brightness = 2.2,
		Ambient = Color3.fromRGB(70, 58, 48),
		OutdoorAmbient = Color3.fromRGB(95, 110, 130),
		ExposureCompensation = 0,
		Saturation = 0.15,
	},
}
