--!strict
-- Usa descuiata (+35% viteza) vs. furtisag de mostre, si matura de nuiele.
return {
	OpenSpeedBonus = 1.35,
	MinProgress = 0.8, -- de la ce maturare se poate fura o mostra
	HoldSeconds = 4,
	StealDistance = 9,
	StealFraction = 0.25, -- hotul primeste 25% din valoare
	ValueLoss = 0.15, -- produsul pierde 15%
	MaxSamples = 2, -- mostre maxime per produs
	ThiefCooldown = 60, -- secunde intre mostre din acelasi produs, per hot
	RelockDelay = 15, -- usa nu poate fi incuiata imediat dupa descuiere
	BroomCooldown = 0.8,
	BroomRange = 9,
	RagdollTime = 1.4,
	Knockback = 46,
	BanSeconds = 60,
}
