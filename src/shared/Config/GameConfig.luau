--!strict
-- Valori generale de echilibrare
return {
	DataVersion = 1,
	DataStoreName = "ArtisanCellar_v1",
	AutoSaveInterval = 60,
	SessionLockTimeout = 30 * 60, -- dupa acest timp un lock "mort" e preluat
	SessionLockRetries = 5,
	SessionLockRetryDelay = 3,
	MaxOfflineSeconds = 24 * 60 * 60, -- maturarea offline e plafonata
	OfflineSpeed = 1, -- multiplicator viteza maturare cat esti offline

	StartingMoney = 50,
	StartingBases = { StrawberryJam = 3, Pickles = 1 } :: { [string]: number },

	-- Pivnita / rafturi
	SlotsPerShelf = 4,
	StartingShelves = 2,
	MaxShelves = 8,
	ShelfUpgradeCost = function(nivel: number): number
		return math.floor(250 * (2.6 ^ (nivel - 1)))
	end,

	-- Maturare
	AgingTickInterval = 1,
	SparkleThreshold = 0.9, -- peste 90% produsul pulseaza si scanteiaza

	-- Crestere vizuala: produsul porneste de la aceasta fractie din marime
	GrowthStart = 0.82,

	-- Anunt pe tot serverul de la acest multiplicator de mutatii in sus
	AnnounceMultiplier = 20,

	-- Vanzare
	SellMultiplier = 1,

	-- Interactiune
	MaxInteractDistance = 14,
	VisitTeleportOffset = Vector3.new(0, 4, 10),
}
