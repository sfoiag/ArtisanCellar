--!strict
-- Tablourile din pivnita: naturi moarte celebre cu branzeturi si platouri (domeniu public).
-- Imaginile sunt in assets/paintings. `imagine` gol = se vede peisajul pictat din cod.
export type Painting = { nume: string, autor: string, imagine: string, latime: number, inaltime: number }

return {
	-- deasupra semineului
	Semineu = {
		nume = "Natură moartă cu fructe, nuci și brânză",
		autor = "Floris van Dyck, 1613",
		imagine = "",
		latime = 5.2,
		inaltime = 3.34,
	} :: Painting,
	-- de o parte si de alta a usii
	IntrareStanga = {
		nume = "Natură moartă cu brânzeturi, anghinare și cireșe",
		autor = "Clara Peeters, cca. 1625",
		imagine = "",
		latime = 4.4,
		inaltime = 3.15,
	} :: Painting,
	IntrareDreapta = {
		nume = "Brânză, șuncă și pâine",
		autor = "Alexander Adriaenssen, sec. XVII",
		imagine = "",
		latime = 4.4,
		inaltime = 3.15,
	} :: Painting,
}
