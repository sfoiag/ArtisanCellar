# PROIECT ROBLOX: ARTISAN CELLAR (PIVNITA ARTIZANALĂ) — VARIANTA FINALĂ
**Viziune:** Un joc cozy-viral inspirat din *Grow a Garden* și *Steal a Brainrot*, cu estetică vizuală **Studio Ghibli** (caldă, magică, vie, plină de detalii atmosferice) și bucle psihologice de retenție și dopamină optimizate pentru publicul Roblox.

---

## 0. REGULI STRICTE DE EXECUTIE SI ECONOMIE DE TOKENI (OBLIGATORIU)
Trebuie să respecți aceste reguli pe toată durata implementării:
1. **Consum minim de tokeni:**
   - Nu afișa fișiere întregi în chat; scrie și editează direct fișierele pe disc.
   - Răspunde ultra-concis (maxim 3-5 rânduri per etapă) confirmând ce ai implementat și verificat. Fără introduceri sau rezumate lungi.
   - Nu citi fișiere irelevante pentru task-ul curent.
   - Execută toate task-urile dintr-o FAZĂ în bloc, rulează `selene src/` pentru a prinde orice eroare de sintaxă/tip, apoi fă `git commit` și oprește-te scurt pentru confirmare (sau continuă dacă utilizatorul a cerut rulare continuă).
   - După fiecare task finalizat, bifează `[x]` direct în acest fișier (`CLAUDE.md`) pentru continuitate între sesiuni.
2. **Standarde Tehnice Roblox (Luau):**
   - Arhitectură **Rojo** (`src/shared`, `src/server`, `src/client`). Folosește `--!strict` în toate scripturile.
   - **Zero Exploit-uri:** Clientul doar trimite intenții (`RemoteEvent`/`RemoteFunction`) și randează efecte vizuale. Serverul validează și calculează toate timerele, șansele, prețurile și tranzacțiile.
   - Toate valorile de echilibrare stau exclusiv în `src/shared/Config/`.

---

## 1. PRIMUL MINUTE HOOK (RETENȚIE IMEDIATĂ LA INTRARE)
Pe Roblox, primele 60 de secunde decid dacă jucătorul rămâne sau iese. Implementează acest flux obligatoriu la prima conectare (`FirstTimeJoin`):
1. **Spawn Direct în Acțiune:** Jucătorul se spawnează chiar în pragul propriei pivnițe boltite, luminată cald. Pe raftul central îl așteaptă deja **"Moștenirea Maestrului (Roata de Cașcaval Auriu)"** maturată la **95%**, înconjurată de fire de praf aurii și o rază de lumină.
2. **Ghidaj Vizual Fără Text Plictisitor:** O săgeată luminoasă subtilă pe podea și un indicator pulsatoriu îl ghidează spre raft (5 secunde de mers). Când ajunge, timerul atinge 100% cu un sunet cristalin.
3. **Prima Tăiere Garantată cu Dopamină:** Jucătorul taie roata folosind mini-jocul de precizie (zona aurie este mărită la 40% la prima tăiere ca să reușească ușor), declanșând un efect spectaculos de *Mucegai Nobil Azuriu*, primind instant **250 Bani**, prima **Rețetă Pierdută** și deblocând magazinul Caravanei chiar când timerul global se apropie de următorul drop.

---

## 2. GRAFICĂ SENZAȚIONALĂ & ATMOFERĂ "STUDIO GHIBLI COZY"
Fără hărți goale sau blocuri gri. Construiește din cod un mediu care arată ca un film de animație:
1. **Iluminare & Post-Procesare (`src/server/Services/AtmosphereService.luau`):**
   - Setează `Lighting.Technology = Enum.Technology.Future`, `Brightness = 2.2`, `Ambient = Color3.fromRGB(70, 58, 48)`, `OutdoorAmbient = Color3.fromRGB(95, 110, 130)`.
   - Adaugă `ColorCorrectionEffect` (tonuri calde, saturație `+0.15`, contrast `+0.08`), `BloomEffect` (`Intensity = 0.45`, `Threshold = 1.05` — face mutațiile să strălucească feeric) și `SunRaysEffect` pentru exteriorul pivniței (o pajiște verde cu felinare și drum de piatră unde oprește Caravana).
2. **Construcție Procedurală Detaliată (`src/server/Services/CellarBuilder.luau`):**
   - **Pivnița:** Arcadă din piatră de râu (`Cobblestone`/`Slate` cu variații de nuanță), grinzi masive din lemn de stejar (`WoodPlanks`), pete de mușchi verde-salvie pe colțuri (`Grass` material), felinare suspendate cu lanțuri care se leagănă ușor (sinusoidal) și emit lumină caldă (`#FFB76B`) + scântei/praf auriu în aer (`ParticleEmitter`).
   - **Produsele:** Nu simple cuburi! Construiește modele multi-part: roți de cașcaval cu crustă de ceară roșie/galbenă și felie decupată, butoaie de stejar cu cercuri de cupru, borcane de sticlă (`Glass`) cu miere strălucitoare și fagure în interior.
3. **Fizică Elastică & Animații Organice (`src/shared/Modules/Spring.luau`):**
   - Implementează un solver matematic **Damped Spring** (arc amortizat).
   - Orice obiect plasat pe raft cade ușor și face *squish & bounce* elastic. Produsele gata de recoltat „respiră” ușor și emit scântei. Orice buton UI reacționează elastic la hover/click.
4. **UI Artizanal Stil Jurnal:**
   - Panouri din pergament crem (`#FAF0DC`), chenare duble din lemn închis (`#3D2516`) și auriu (`#E0A952`), colțuri rotunjite, umbre moi, font `FredokaOne`/`GothamBold`, 100% responsive (`UDim2.fromScale` + `UIAspectRatioConstraint`).

---

## 3. MECANICI DE DOPAMINĂ & VIRAL LOOP
1. **Countdown Permanent 05:00 — Sosirea Caravanei (`CaravanService.luau` & `CaravanHUD.luau`):**
   - Banner elegant sus-centru pe ecran cu timer sincronizat global (`os.time() % 300`, ciclu de 5 minute).
   - În ultimele 20 de secunde, timerul pulsează auriu cu sunet de ticăit/clopoțel. La `00:00`, Caravana își reîmprospătează stocul (Comune, Rare, Mitice în stoc limitat de 1 bucată) și declanșează o explozie de particule pe UI.
2. **Risc vs. Recompensă: "Ușă Descuiată (+35% Viteză) vs. Furtișag" (`CellarSecurityService.luau`):**
   - La intrarea în pivniță există un felinar-comutator: **Încuiat (Roșu - 100% Sigur)** sau **Descuiat (Verde - +35% Viteză de Maturare)**.
   - Când e descuiat, alți jucători pot intra și pot folosi `ProximityPrompt` (4 secunde) pe un produs maturat >80% pentru a „Ciupi o Mostră” (fură 25% din valoare în bani, scăzând 15% din valoarea produsului fără a-l distruge).
   - Proprietarul primește alertă instant („Cineva îți gustă din bunătăți!”) și are o **Mătură de Nuiele** cu care poate lovi intrusul, aruncându-l afară din pivniță cu ragdoll comic și cooldown de 60s.
3. **Mini-Joc Tăiere Perfectă — Near-Miss (`SliceMinigame.luau`):**
   - La recoltare, apare timp de 1.2s un arc de cerc cu un indicator rapid și o zonă aurie (15%). Nimerirea zonei aurii oferă **"TĂIETURĂ DE MAESTRU"** (`1.5x` valoare + `2x` șansă de drop rar + hitstop de 0.12s și sunet de cristal).
4. **Server-Wide Flex (`GlobalAnnouncement.luau`):**
   - Orice produs cu multiplicator >= 20x sau orice Rețetă Pierdută găsită trimite un banner animat tuturor jucătorilor de pe server.

---

## 4. PLAN DE IMPLEMENTARE PE FAZE (EXECUTĂ ÎN ORDINE)

### FAZA 0: Verificare Mediu Windows & Structură Rojo
- [x] **0.1** Verifică și instalează automat dacă lipsesc: `git` (`winget`), `rokit` (manager unelte Roblox), `rojo` și `selene` (linter Luau). Verifică dacă Roblox Studio există în `%LOCALAPPDATA%\Roblox\Versions`.
- [x] **0.2** Creează `default.project.json`, `.gitignore` și structura `src/shared/Config`, `src/shared/Modules`, `src/server/Services`, `src/client/Controllers`, `src/client/UI`.
- [x] **0.3** Rulează `git commit -m "chore: setup environment and project structure"`.

### FAZA 1: Configurații, Spring Physics & DataStore cu Offline Progress
- [x] **1.1** Creează `src/shared/Types.luau` și `src/shared/Modules/Spring.luau` (fizică elastică pentru UI și obiecte 3D).
- [x] **1.2** Creează `src/shared/Config/ItemsConfig.luau` (8 baze de maturare de la 30s la 12h, cu modele vizuale și culori definite), `MutationsConfig.luau` (*Mucegai Nobil Azuriu* 5x, *Cristalizat de Peșteră* 10x, *Bioluminiscent Soot-Spirit* 25x, *Cosmic de Lună* 50x, *Gigant Artizanal* scalare 1.6x–2.8x) și `ToolsConfig.luau` (*Cuțit din Lemn de Măslin*, *Ciocan de Cupru*, *Daltă Runică*, plus *Mătura de Nuiele*).
- [x] **1.3** Creează `src/server/Services/DataService.luau` cu salvare sigură (`DataStoreService`), auto-save la 60s, `BindToClose`, gestionare `FirstTimeJoin` (Hook-ul inițial) și calculul maturării offline via `os.time()`.
- [x] **1.4** Rulează `selene src/` și `git commit -m "feat: core configs, spring physics and offline datastore"`.

### FAZA 2: Lumea Cozy, Pivnița Procedurală & First-Minute Hook
- [x] **2.1** Creează `AtmosphereService.luau` și `CellarBuilder.luau` (generează zona centrală cu piațeta Caravanei + până la 8 pivnițe boltite din piatră, lemn, mușchi, felinare oscilante și particule aurii).
- [x] **2.2** Creează `AgingService.luau` și `PlacementController.luau` (preview ghost pe sloturi, plasare cu bounce elastic, creștere vizuală în timp, etichetă pergament `BillboardGui` și executarea automată a Hook-ului de 95% pentru jucătorii noi).
- [x] **2.3** Rulează `selene src/` și `git commit -m "feat: procedural ghibli cellar, atmosphere and first-minute hook"`.

### FAZA 3: Evenimente de Mediu & Mutații Dinamice
- [x] **3.1** Creează `EnvironmentService.luau` (cicluri la 5–7 min cu *Briză Caldă* +25% viteză, *Val de Umiditate*, *Curent Rece de Munte*, *Spori Bioluminiscenți* și *Eclipsă Subterană*) și `MutationVisuals.luau` (particule orbitale, cristale crescute pe produs, materiale `Neon`/`Glass`, `PointLight`).
- [x] **3.2** Rulează `selene src/` și `git commit -m "feat: dynamic cellar weather events and mutation visuals"`.

### FAZA 4: Caravana (Countdown 5:00), Recoltare Near-Miss & Furtișag/Mătură
- [x] **4.1** Creează `CaravanService.luau` și `CaravanHUD.luau` (countdown global 05:00 sus pe ecran, pulsare elastică în ultimele 20s, stoc limitat cu rarități, sunet de clopoțel).
- [x] **4.2** Creează `HarvestService.luau`, `SliceMinigame.luau` (mini-joc tăiere perfectă cu zonă aurie), `HarvestFX.luau` (spargere fizică în bucăți + card recompensă) și `GlobalAnnouncement.luau` (banner server-wide pentru mutații rare).
- [x] **4.3** Creează `CellarSecurityService.luau` (comutator Ușă Deschisă +35% viteză vs. Încuiată, acțiune Furtișag de Mostră și lovitura cu Mătura de Nuiele cu knockback).
- [x] **4.4** Rulează `selene src/` și `git commit -m "feat: 5-min caravan drop, slice minigame and open-cellar risk mechanic"`.

### FAZA 5: UI Complet (Jurnal Rețete, Inventar, Trading) & Polish Final
- [x] **5.1** Creează interfețele complete stil jurnal în `src/client/UI/`: HUD principal (Bani, Buton Inventar, Buton Carte de Rețete cu siluete de descoperit, Buton Vizitare Pivnițe, Buton Trading), Magazin Caravana, Fereastră Upgrade Rafturi/Unelte.
- [x] **5.2** Creează `TradeService.luau` și UI-ul de Trading securizat (dublă confirmare `Lock` + `Accept` cu countdown 3s anti-scam + transfer atomic).
- [x] **5.3** Creează `SoundController.luau` (sunete ambientale cozy, clopoțel caravană, sunet lemn/cristal cu variație de `PlaybackSpeed` 0.92–1.08 ca să nu fie repetitive).
- [x] **5.4** Rulează verificarea finală `selene src/`, testează toate conexiunile RemoteEvent/RemoteFunction să nu existe erori la runtime și fă `git commit -m "feat: complete UI, secure trading, audio polish and release-ready build"`.

---

## DECIZII CONFIRMATE DE UTILIZATOR (au prioritate față de textul de mai sus)
- **Pivnița rămâne "Old Money"** (cărămidă, nuc, alamă) cu lumini fixe, care nu pâlpâie; exteriorul e sat Ghibli. Felinarele de afară se leagănă doar decorativ, fără lumină atașată.
- **Iteme ușor de înțeles**, fără alcool (Dulceață de Căpșuni, Castraveți Murați, Cheddar, Miere de Flori, Sirop de Arțar, Oțet Balsamic, Parmezan, Roată cu Trufe), cu nume simple pentru mutații, evenimente și unelte.
- **Joc bilingv RO/EN**: orice text nou merge în `src/shared/Locale.luau`.
- **Rulare continuă**: fără oprire între faze; branch separat, merge local în `main`, push.
- **Platouri (charcuterie)**: comenzi speciale din produse existente, plătite după raritate (`BoardsConfig`, `BoardService`).
- **Muzică**: calmă pe fundal, intensă la furt pentru hoț și păgubit (`MusicConfig`).
- **Noroc la mutații**: șansa crește puțin cât timp jucătorul nu primește mutații și revine la 0 când primește una (`MutationsConfig.Luck`).
- **Viteză de maturare**: toate bonusurile se adună (`SpeedMath`). Un produs poate fi furat o singură dată. Banii se câștigă doar prin `DataService.earn`.
- **Îmbunătățiri 3D** (`UpgradesPlusConfig`): obiectele se construiesc în `PropsBuilder`; după orice schimbare în date se apelează `CellarService.refreshUpgrades`. Spiridușul, albinele și gnomul sunt animate în `SpiritController`, impacturile în `VFX`. Capcanele au pauză (`reincarcare`), ca ușa descuiată să rămână un risc. Cumpărarea se face din fereastra „Pivnița mea” (`CellarExtrasUI` → `ExtrasService`, care validează tot).
- **Norocul la mutații nu se arată ca procent**, doar ca atmosferă (`luck_low/mid/high`), ca să rămână surpriza.
- **Caravana**: reîmprospătarea costă 500 × 1,5^n (rotunjit la 50) și revine la fiecare ciclu; are pauză de 4 s, cel mult 10 pe ciclu și nu poate lua mai mult de jumătate din banii jucătorului (`CaravanConfig.Reroll*`); stocul personal iese din ciclu + jucător + n, deci reintrarea nu-l schimbă. Pergamentul Sigilat dă o rețetă nedescoperită (`CaravanConfig.Scroll`).
- **Ranguri**: `RankMath` (comun), `RankService` (titlu deasupra numelui), `RankBarHUD`.
- **Telefon**: aranjarea trece prin `UI/Layout.luau` (`Layout.bind`); machetele aprobate sunt în `design/`.
- **Tablouri**: naturi moarte din domeniul public (`PaintingsConfig`, surse în `assets/paintings/SURSE.md`).
- **HUD**: cronometrul Caravanei stă dreapta-jos (pe telefon dreapta-sus); sus-centru apar doar evenimentele, temporar.
- **Robux** (`MonetizationConfig`, `MonetizationService`): nu se vând bani, noroc, mutații sau protecție la furt. `PurchaseId` și recompensa stau în același profil, iar chitanța se confirmă doar după salvare; ce nu poate fi acordat devine jeton gratuit (`jetoane`). Pass-urile deținute sunt atribute puse de server (`Pass_<id>`). `robuxId = 0` = buton ascuns în joc, cumpărare simulată în Studio.
- **Reroll-ul cu Robux** e obiect aleatoriu plătit: șansele se arată înainte de plată (fereastra „Sanse”) și nu se vinde unde `PolicyService` îl interzice. Orice schimbare de șanse se face doar în `ItemsConfig`/`CaravanConfig`, de unde citește și fereastra.
- **Briza chemată** merge în paralel cu evenimentele (nu oprește unul rar) și nu se adună cu briza naturală, ci o prelungește (maximum 10 minute).
- **Comenzi de test, doar în Studio**: panoul 🛠️ „Test” din stânga (`DevPanel` → `DevCommand`). Într-un loc nepublicat chatul Roblox nu pornește; când locul e publicat merg și în chat (`TextChatCommand`): `/tot`, `/tema WhiteMarble`, `/event Umiditate`, `/bani 5000`, `/gata`. În jocul publicat nu există.
- **Noroc la Caravană** (`CaravanConfig.Luck`): fiecare reîmprospătare cu bani fără o bază mitică adaugă +2 puncte la șansa ei (maximum +20); când apare, norocul revine la 0 și tot serverul primește anunț. Reîmprospătarea cu Robux păstrează exact șansele afișate.
- **Etaje** (`UpgradesPlusConfig.Floors`): Galeria de Degustare (rafturi 9–10) și Crama Adâncă (rafturi 11–12, +10% viteză doar acolo, `SpeedMath.shelfBonus`). Construcția e în `FloorsBuilder`, limitele camerelor în `CellarSpace` (comun client/server: „în pivniță” înseamnă toate nivelurile deblocate). După orice schimbare în `unlockedFloors` se apelează `CellarService.refreshFloors` și `rebuildShelves`.
- **Peretele din spate**: deasupra ușilor scărilor stă câte o plăcuță de nuc cu numele etajului și ▲/▼ (`doorSign`); fântâna și căminul sunt la (±8, −31.5), ca drumul spre uși să rămână liber; în Crama Adâncă, de o parte și de alta a arcului, peretele ușii e îmbrăcat în riflaj de cabană (șipci de nuc, plintă, cornișă, baghetă de alamă) cu stâlpi la fiecare 4,2 studs, simetrici față de mijlocul camerei (fără tablouri).
- **Decor** (`DecorConfig`, `DecorService`, `DecorBuilder`, `DecorUI`, `DecorPlacer`, `Modules/DecorSpot`): 9 obiecte doar de frumusețe, cumpărate în oricâte bucăți (`MaxCopies`); bucata cumpărată intră în cufăr și jucătorul alege singur locul (nimic nu se pune automat). Așezarea e liberă, oriunde în pivniță și pe etajele deschise: fantomă verde/roșie, R rotește (`RotateStep`), ✋ Mută / 📦 Cufăr. `DecorSpot` (comun client/server) verifică podeaua, peretele din spate, tavanul, să nu intre în rafturi/piedestale/îmbunătățiri/alt decor și să lase liber drumul spre uși (`KeepOut`); maximum `MaxPlaced` bucăți așezate. Orice bucată se poate vinde (din cufăr de pe card, sau una așezată din ✋ Mută → 💰 Vinde, cu dublu clic de confirmare) pe `SellShare` din preț; banii vin ca restituire, nu prin `DataService.earn`, ca să nu crească rangul. Asezările libere stau în `placedDecor` cu `at = {x, y, z, rot, top}` și cheie `F<n>`; locurile fixe vechi rămân doar pentru date vechi.
- **Teme pe etaje și încercare**: tema se aplică și în Galerie și în Cramă (`CellarBuilder.themeFloors`, plus particule de atmosferă), iar orice temă se poate încerca 👁 din „Pivnița mea” (`PreviewTheme`, `UpgradesPlusConfig.ThemePreview`: durată și pauză; schimbarea temei în timpul încercării nu prelungește timpul).
- **Tăietura perfectă**: acul se mișcă dus-întors cu aceeași viteză (`SliceConfig.SweepTime`) și taie singur abia după `SliceConfig.Duration` (10 s).
- Fără suprafețe coplanare (z-fighting). Ferestrele cu liste nu se rotesc la animație (Roblox nu mai decupează conținutul).

## VERIFICARE
- `check.ps1` = luau-lsp + selene.
- `test.project.json` + `test/` = auto-test în Play (hook, tăiere, caravană, ușă, furtișag, mătură, vizită, evenimente, platouri, noroc, muzică); scrie `[TEST]` în Output. Nu intră în jocul final.
- `sim/economy.py` = simularea economiei (citește prețurile din Config); se rulează la orice schimbare de prețuri.
- `LANSARE.md` = pașii de publicare pe Roblox.

## SKILL-URI INSTALATE (`.claude/skills/`, de pe roclicks.gg)
- `roblox-vfx` (efecte), `roblox-ui-maker` (interfețe), `roblox-game-pipeline` (echilibrare, QA, lansare, actualizări). Nu sunt în git.
- **Regulile din acest fișier au prioritate față de skill-uri.** Nu se aplică aici: stilul „stud” implicit, meshlab pentru tot, interdicția emoji-urilor și interdicția de a rula playtest (auto-testul rămâne). Stilul rămâne Old Money + sat Ghibli, iar codul se scrie prin Rojo, nu direct în Studio.
- Python pentru scripturile lor: `.claude/venv/Scripts/python.exe` (numpy + pillow); Chrome: variabila `CHROME` = `C:/Program Files/Google/Chrome/Application/chrome.exe`.
