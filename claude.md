# PROIECT ROBLOX: ARTISAN CELLAR (PIVNITA ARTIZANALĂ)
**Stil Artistic:** Studio Ghibli Cozy x Grow a Garden (cald, organic, viu, fermecător, tactil).

---

## 1. REGULI STRICTE DE EXECUTIE SI OPTIMIZARE TOKENI (OBLIGATORIU)
1. **Economie maximă de tokeni:**
   - Nu afișa fișiere întregi în chat dacă doar ai modificat câteva linii; editează direct fișierele pe disc.
   - Răspunde ultra-concis (maxim 3-5 rânduri per pas) confirmând ce ai creat/verificat și treci la următorul task. Fără introduceri sau rezumate inutile.
   - Nu citi fișiere de care nu ai nevoie în task-ul curent.
   - Execută task-urile grupate logic pe sub-faze, apoi oprește-te la finalul fiecărei FAZE pentru confirmare și `git commit`.
2. **Arhitectură Roblox Modernă (Luau):**
   - Folosește strict **Rojo** (`src/server`, `src/client`, `src/shared`). Nu genera fișiere `.rbxl` binare manual.
   - Adaugă `--!strict` în toate scripturile Luau.
   - **Securitate Anti-Exploit:** Clientul NU calculează timere, prețuri, șanse de mutație sau drop-uri. Clientul doar trimite intenția (`RemoteEvent`/`RemoteFunction`), Serverul validează și execută totul.
   - Toate valorile de echilibrare (timpi, prețuri, multiplicatori, șanse) stau exclusiv în `src/shared/Config/`, niciodată hardcodate în logică.
3. **Gestionarea Progresului:**
   - După fiecare task finalizat, marchează-l cu `[x]` direct în acest fișier (`CLAUDE.md`).

---

## 2. SKILL-URI DE DESIGN & ANIMAȚIE: "STUDIO GHIBLI COZY" (FĂRĂ DESIGN BASIC)
Nu folosi UI-uri plate, gri sau animații liniare (`Linear`). Aplică aceste tehnici în tot codul vizual:

1. **Motor de Fizică Elastică (Spring Physics Module - `src/shared/Modules/Spring.luau`):**
   - Creează un modul ușor de tip **Hooke's Law Damped Spring** (arc amortizat) pentru toate animațiile UI și 3D.
   - **Animații 3D „Vii” (Idle & Interaction):**
     - Când o roată de cașcaval sau un borcan este plasat pe raft, cade ușor de sus și face un *squish & bounce* elastic (`Scale` X/Z crește 15%, Y scade 15%, apoi revine oscilând).
     - Produsele aflate aproape de 100% maturare pulsează subtil (respirație organică ușoară) și emit scântei calde.
     - La recoltare, obiectul se umflă rapid cu 20% înainte să se spargă în bucăți de ceară/lemn cu fizică reală (`Debris` + impuls radial).
2. **Paletă Cromatică & Atmosferă Ghibli (Lighting & Environment):**
   - **Culori dominante:** Lemn de stejar cald (`#6E472B`), piatră de râu cu accente de mușchi verde-salvie (`#586F55`), lumină de lumânare/felinar (`#FFB76B`), crem pergament (`#FAF0DC`), accente de cupru (`#C87D55`) și albastru-cer de noapte pentru umbre (`#2B3A4A`).
   - **Lighting (`src/server/Services/AtmosphereService.luau`):**
     - Configurează `Lighting` cu `Technology = Enum.Technology.Future` (sau `ShadowMap`), `ColorCorrectionEffect` (ușor saturație caldă +0.12, contrast +0.05), `BloomEffect` (intensitate 0.4, threshold 1.1 pentru a face mutațiile să strălucească magic, ca spiritele din *Spirited Away*) și `Atmosphere` cu ceață subtilă caldă în depărtare.
     - Adaugă fire de praf aurii (`ParticleEmitter` lent, `Drag = 2`, transparență în fade-in/fade-out) care plutesc leneș în razele de lumină din pivniță.
3. **UI Artizanal & Tactil (Fără ferestre standard Roblox):**
   - Ferestrele UI arată ca pagini dintr-un **jurnal de alchimist/artizan** sau etichete de lemn agățate cu sfoară: fundal pergament (`#FAF0DC`), chenar dublu (`UIStroke` maro închis `#3D2516` + chenar interior auriu subtil), colțuri rotunjite (`UICorner`), umbre moi (`ImageLabel` shadow în spate).
   - Folosește exclusiv `UDim2.fromScale` + `UIAspectRatioConstraint`.
   - Fiecare buton are feedback tactil cu modulul `Spring`: se mărește 6% la hover cu o ușoară înclinare (`Rotation = 2` grade) și se apasă la click.

---

## 3. FAZA 0: VERIFICARE MEDIU ȘI INSTALARE UNELTE (WINDOWS)
Execută verificările în terminal pe acest laptop Windows și instalează automat ce lipsește:
- [x] **0.1 Verificare Git:** Rulează `git --version`. Dacă lipsește, instalează via `winget install --id Git.Git -e --source winget`.
- [x] **0.2 Verificare Manager Pachete Roblox:** Verifică `rokit`, `aftman` sau `foreman`. Dacă lipsește, instalează **Rokit** (via `winget` sau scriptul oficial PowerShell) și inițializează `rokit.toml`.
- [x] **0.3 Instalare Rojo & Selene:** Instalează `rojo` și `selene` (linter Luau pentru detectarea erorilor fără a consuma tokeni pe debugging).
- [x] **0.4 Verificare Roblox Studio:** Verifică existența în `%LOCALAPPDATA%\Roblox\Versions`. Dacă lipsește, anunță utilizatorul.
- [x] **0.5 Structură Proiect:** Creează `default.project.json`, `.gitignore` și folderele `src/shared/Config`, `src/shared/Modules`, `src/server/Services`, `src/client/Controllers`, `src/client/UI`.
*(Oprește-te aici, fă `git commit -m "chore: setup environment and studio ghibli project structure"` și confirmă).*

---

## 4. TASK-URI DE IMPLEMENTARE

### FAZA 1: Fundație, Modul Spring & Sistem Salvare Offline
- [x] **1.1 Tipuri (`src/shared/Types.luau`):** Definește structurile pentru `ItemBase`, `PlacedItem` (uid, itemId, raftIndex, slotIndex, timestampPlasare, mutatii, marimeMultiplicator), `PlayerData` (bani, inventarBaze, inventarProduseFinite, unelte, reteteDeblocate, nivelPivnita, lastLogoutTimestamp).
- [x] **1.2 Modul Animații Spring (`src/shared/Modules/Spring.luau`):** Implementează un solver matematic rapid pentru animații elastice pe numere, `Vector3`, `UDim2` și `Color3`.
- [x] **1.3 Configurații Bogate (`src/shared/Config/`):**
  - `ItemsConfig.luau`: 6+ baze tematice (*Caș Proaspăt în Frunză de Nuc* - 30s, *Brânză de Burduf în Scoarță de Brad* - 5m, *Miere de Salcâm cu Fagure* - 15m, *Kombucha cu Flori de Soc* - 45m, *Oțet Balsamic în Butoi de Cireș* - 3h, *Roata de Parmezan Nobil* - 12h).
  - `MutationsConfig.luau`: *Mucegai Nobil Azuriu* (5x, la Val de Umiditate), *Cristalizat de Peșteră* (10x, la Curent Rece), *Bioluminiscent Soot-Spirit* (25x, la Spori Magici — particule plutitoare ca spiritele Ghibli), *Gigant Artizanal* (scalare 1.6x–2.8x cu fizică squish).
  - `ToolsConfig.luau`: *Cuțit din Lemn de Măslin*, *Ciocan de Cupru Batut*, *Daltă Runică de Maestru*.
- [x] **1.4 Salvare & Progres Offline (`src/server/Services/DataService.luau`):** `DataStoreService` cu session locking, auto-save la 60s, `BindToClose` și calculul maturării offline bazat pe `os.time()`.

### FAZA 2: Pivnița Cozy Procedurală & Interacțiune Tactilă
- [x] **2.1 Atmosferă & Pivniță (`src/server/Services/CellarService.luau` & `AtmosphereService.luau`):**
  - Generează o pivniță boltită caldă din piatră și grinzi de lemn, cu felinare calde oscilante, fire de praf aurii în aer și rafturi de lemn compartimentate (extensibile).
- [x] **2.2 Plasare cu Animație Elastică (`src/server/Services/AgingService.luau` & `src/client/Controllers/PlacementController.luau`):**
  - Preview semi-transparent („ghost”) pe slotul vizat înainte de plasare.
  - La plasare: animație de cădere + *bounce* elastic din modulul `Spring`, sunet cald de lemn (`PlaySound`).
  - `BillboardGui` stil etichetă de pergament deasupra produsului (apare elegant doar când te apropii sau e gata de recoltat, pentru a păstra ecranul curat).

### FAZA 3: Evenimente de Mediu Magice (Mutații Dinamice)
- [x] **3.1 Sistem Evenimente (`src/server/Services/EnvironmentService.luau`):**
  - La fiecare 5–8 minute, activează un eveniment atmosferic pentru 2 minute:
    - *Briză Caldă de Vară* (accelerează maturarea cu 25%)
    - *Val de Umiditate din Pădure* (ceață verde-albăstruie + șansă Mucegai Nobil)
    - *Curent Rece de Munte* (cristale de gheață plutitoare + șansă Cristalizat)
    - *Spori Bioluminiscenți* (eveniment rar — luminițe plutitoare stil Ghibli + șansă mutație 25x)
- [x] **3.2 Efecte Vizuale pe Produse (`src/client/Controllers/MutationVisuals.luau`):**
  - Transformă vizual produsele mutate (strălucire interioară, cristale crescute procedural pe roata de brânză, particule orbitale).

### FAZA 4: Recoltare cu Unelte & Dropuri Rare
- [x] **4.1 Sistem Deschidere (`src/server/Services/HarvestService.luau`):**
  - La 100% maturare, jucătorul folosește unealta echipată. Serverul calculează valoarea finală și face roll pentru dropuri rare (*Miez de Chihlimbar/Aur*, *Rețetă Pierdută*, *Fragment de Unealtă*).
- [x] **4.2 Spectacol Vizual la Recoltare (`src/client/Controllers/HarvestFX.luau`):**
  - Camera shake subtil, animație elastică de umflare + spargere în bucăți fizice, particule strălucitoare și un card de recompensă stil pergament care sare jucăuș pe ecran.

### FAZA 5: UI Artizanal, Magazin, Vizitare & Trading Securizat
- [x] **5.1 UI Jurnal & Magazin (`src/client/UI/`):**
  - Meniu Inventar, Carte de Rețete (colecție cu siluete pentru ce nu ai descoperit încă) și Magazin cu restock la 5 minute.
- [x] **5.2 Vizitare Pivnițe & Trading (`src/server/Services/TradeService.luau`):**
  - Buton rapid de vizitare a pivnițelor altor jucători de pe server.
  - Sistem de Trading securizat cu dublă confirmare (`Lock` + `Accept` cu countdown de 3 secunde anti-scam) și salvare atomică.

### FAZA 6: Polish Final & Verificare Calitate
- [x] **6.1 Sunete Ambientale & Linting:** Adaugă sunete subtile pentru interacțiuni UI/lemn/cristal, rulează `selene src/` și rezolvă orice warning.

### FAZA 7: Redesign "Old Money Cozy" & Stabilitate
- [x] **7.1 Iteme clare:** produse ușor de înțeles, fără alcool (Dulceață de Căpșuni, Castraveți Murați, Cheddar, Miere de Flori, Sirop de Arțar, Oțet Balsamic, Parmezan, Roată cu Trufe); nume simple pentru mutații, evenimente, unelte, drop-uri (RO/EN).
- [x] **7.2 Modele produse detaliate:** borcane cu conținut vizibil prin sticlă, etichete, capace cu pânză; roți de brânză cu felie tăiată; sticle; butoiaș pe suport.
- [x] **7.3 Eticheta de deasupra produsului:** fără CanvasGroup (cauza cartonașului gol), text clar + bară de progres.
- [x] **7.4 Pivniță Old Money:** boltă din cărămidă cu nervuri de nuc, lambriuri cu panouri, pilaștri, parchet + covor persan, șemineu de marmură cu tablou, fotolii Chesterfield, candelabre de alamă, aplice, rafturi-dulap cu cornișă și plăcuțe de alamă. Zero suprafețe coplanare (fără z-fighting).
- [x] **7.5 Lumini stabile:** lumini statice (fără legănare/pâlpâire), puține umbre, fără lumini pe produse.
- [x] **7.6 Mod previzualizare Studio + test vizual automat.**
