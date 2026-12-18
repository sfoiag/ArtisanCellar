--!strict
-- Mini-jocul de taiere perfecta. Serverul decide rezultatul.
return {
	LeadIn = 0.45, -- "pregateste-te" inainte sa porneasca acul
	Duration = 10, -- secunde pana se taie singur (acul se misca dus-intors tot timpul)
	SweepTime = 0.6, -- secunde pentru o trecere a acului de la un capat la altul
	Segments = 40, -- rezolutia arcului (zona aurie e aliniata la segmente)
	GoldenZone = 0.15,
	FirstGoldenZone = 0.4,
	NearMiss = 0.07, -- cat de aproape de zona inseamna "atat de aproape!"
	ValueBonus = 1.5,
	LuckBonus = 2,
	Hitstop = 0.12,
	LatencyGrace = 1, -- toleranta de retea acceptata de server (secunde)
}
