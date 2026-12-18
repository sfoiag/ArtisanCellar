--!strict
-- Tipuri partajate pentru Artisan Cellar

export type Rarity = "Comun" | "Rar" | "Epic" | "Legendar" | "Mitic"

export type ItemBase = {
	id: string,
	nume: string,
	descriere: string,
	numeEn: string,
	descriereEn: string,
	timpMaturare: number, -- secunde
	pretCumparare: number,
	valoareBaza: number,
	raritate: Rarity,
	forma: "Roata" | "Borcan" | "Sticla" | "Butoi",
	culoare: Color3,
	culoareSecundara: Color3,
	culoareAccent: Color3,
	marime: Vector3,
	stocMagazin: { min: number, max: number },
	sansaMagazin: number, -- 0..1, sansa sa apara la restock
}

-- DecorConfig: obiect si cheie. at = asezare libera { x, y, z, rotatie in grade, inaltimea tavanului }
-- in spatiul local al pivnitei (cheia e atunci "F<n>"); fara at, cheia e un loc fix vechi.
export type DecorPlacement = { id: string, slot: string, at: { number }? }

export type PlacedItem = {
	uid: string,
	itemId: string,
	raftIndex: number,
	slotIndex: number,
	timestampPlasare: number,
	progres: number, -- secunde efective de maturare acumulate (tine cont de Briza)
	mutatii: { string },
	marimeMultiplicator: number,
	valoareMul: number?, -- scade cand ti se fura mostre
	hasBeenSampled: boolean?, -- s-a furat deja o mostra (cel mult una per produs)
	blocat: boolean?, -- nu se matureaza singur (mostenirea din primul minut)
}

export type FinishedProduct = {
	uid: string,
	itemId: string,
	mutatii: { string },
	marimeMultiplicator: number,
	valoare: number,
	timestamp: number,
}

export type FinishedItem = FinishedProduct

export type PlayerData = {
	versiune: number,
	bani: number,
	inventarBaze: { [string]: number },
	inventarProduseFinite: { FinishedProduct },
	unelte: { [string]: boolean },
	uneltaEchipata: string,
	fragmenteUnelte: number,
	reteteDeblocate: { [string]: boolean },
	nivelPivnita: number,
	plasate: { PlacedItem },
	statistici: { recoltari: number, mutatiiGasite: { [string]: boolean }, baniTotal: number, platouri: number },
	lastLogoutTimestamp: number,
	hookFacut: boolean, -- a trecut de primul minut ghidat
	caravana: { ciclu: number, cumparat: { [string]: number }, noroc: number? }, -- noroc: bonusul folosit la ultima reimprospatare
	norocCaravana: number, -- CaravanConfig.Luck: creste la reimprospatari fara baze rare
	norocMutatie: number, -- bonus adunat cat timp nu primesti mutatii (0.5 = +50% sansa)
	comenzi: { string }, -- platourile comandate acum
	comandaSchimb: number, -- cand a fost schimbata ultima data o comanda
	ultimulPlatou: string, -- expus pe masa din pivnita ("" = niciunul)
	muzicaOprita: boolean,
	microclimateItems: { string }, -- id-uri din UpgradesPlusConfig
	spiritsHired: { string },
	cellarTheme: string,
	unlockedThemes: { string },
	unlockedFloors: { basement: boolean, upperGallery: boolean },
	ownedDecor: { string }, -- DecorConfig
	placedDecor: { DecorPlacement },
	showcaseItem: FinishedItem?,
	showcaseItem2: FinishedItem?, -- al doilea piedestal (Patron VIP)
	activeTraps: { string },
	shopRerollCount: number,
	robuxReroll: number, -- reimprospatari cu Robux in ciclul curent (nu scumpesc varianta pe bani)
	jetoane: { [string]: number }, -- cumparaturi platite care n-au putut fi folosite: gratis data viitoare
	achizitii: { string }, -- PurchaseId-uri deja acordate (nu ajung la client)
	lifetimeEarned: number, -- bani castigati in total (fara schimburi); conteaza la rang
}

export type UpgradeDef = {
	id: string,
	nume: string,
	descriere: string,
	numeEn: string,
	descriereEn: string,
	pret: number,
	bonusViteza: number?, -- se aduna cu celelalte bonusuri
	eveniment: string?, -- evenimentul in care se aplica multiplicatorSansa
	multiplicatorSansa: number?,
	alungaHoti: boolean?,
	durata: number?, -- secunde
	reincarcare: number?, -- secunde de pauza intre doua declansari
	camp: string?, -- etaje: campul din unlockedFloors
	rafturi: { number }?, -- etaje: indicii rafturilor de acolo
	gamepass: string?, -- teme: se obtine doar prin pass-ul din MonetizationConfig
	lumina: { flacara: Color3, lumina: Color3 }?, -- teme: culoarea felinarelor
	aspect: { [string]: { culoare: Color3, material: Enum.Material } }?, -- teme: zona pivnitei -> infatisare
}

export type RankDef = { id: string, nume: string, numeEn: string, castig: number, retete: number }

export type MutationDef = {
	id: string,
	nume: string,
	descriere: string,
	numeEn: string,
	descriereEn: string,
	multiplicator: number,
	eveniment: string?, -- id eveniment care o poate declansa
	sansaPeTick: number, -- sansa per produs per tick in timpul evenimentului
	culoare: Color3,
	stralucire: number,
}

export type ToolDef = {
	id: string,
	nume: string,
	descriere: string,
	numeEn: string,
	descriereEn: string,
	pret: number,
	fragmenteNecesare: number,
	bonusValoare: number, -- multiplicator aplicat valorii la recoltare
	bonusDrop: number, -- multiplicator aplicat sanselor de drop
	culoare: Color3,
}

export type EnvironmentEventDef = {
	id: string,
	nume: string,
	descriere: string,
	numeEn: string,
	descriereEn: string,
	pondere: number,
	multiplicatorViteza: number,
	mutatie: string?,
	culoareCeata: Color3,
	densitateCeata: number,
}

export type HarvestResult = {
	uid: string,
	itemId: string,
	valoare: number,
	mutatii: { string },
	marimeMultiplicator: number,
	drops: { { tip: string, valoare: number?, itemId: string? } },
	perfect: boolean,
}

return {}
