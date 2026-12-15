--!strict
-- Mini-jocul de taiere perfecta. Serverul decide rezultatul.
return {
	LeadIn = 0.45, -- "pregateste-te" inainte sa porneasca acul
	Duration = 1.2,
	Sweeps = 2, -- cate treceri face acul in Duration
	Segments = 40, -- rezolutia arcului (zona aurie e aliniata la segmente)
	GoldenZone = 0.15,
	FirstGoldenZone = 0.4,
	NearMiss = 0.07, -- cat de aproape de zona inseamna "atat de aproape!"
	ValueBonus = 1.5,
	LuckBonus = 2,
	Hitstop = 0.12,
	LatencyGrace = 1, -- toleranta de retea acceptata de server (secunde)
}
