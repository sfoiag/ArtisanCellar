# Lansare pe Roblox

1. Deschide `ArtisanCellar.rbxl` în Roblox Studio, apoi **File → Publish to Roblox → Create new experience**.
2. În **Game Settings → Security** activează **Enable Studio Access to API Services**. Dă Play, strânge câțiva bani, oprește, dă din nou Play: banii trebuie să rămână.
3. Pe [create.roblox.com](https://create.roblox.com) → jocul tău:
   - limita de jucători pe server: **8** (satul are 8 pivnițe);
   - dispozitive: calculator, telefon, tabletă (pe consolă și VR nu a fost testat);
   - completează chestionarul de conținut (Maturity & Compliance). Fără alcool sau sânge. Declară **cumpărăturile cu Robux** și **obiectele aleatorii plătite** (Reroll-ul Caravanei; șansele sunt afișate în joc). Există umor fizic ușor (mătura);
   - icoană (512×512) și imagini de prezentare (1920×1080), făcute din capturi reale din joc.
4. Testează pe telefon și cu un prieten (furt, mătură, schimb) cât timp jocul e încă privat.
5. Treci jocul pe **Public**.

## Robux: pass-uri și produse
Până au ID-uri, butoanele sunt ascunse în jocul publicat (în Studio merg, simulat).
1. create.roblox.com → jocul tău → **Monetization → Passes**: creează `VIP Patron` (199), `Royal Manor` (149), `Night Garden` (149).
2. **Monetization → Developer Products**: `Summon Warm Breeze` (39), `Caravan Restock` (29), `Instant Finish` de 15, 29 și 49. Lasă `Caravan Restock` **nelistat** în Store, ca șansele să fie văzute înainte de plată.
3. Copiază fiecare ID în `robuxId` din `src/shared/Config/MonetizationConfig.luau`, reconstruiește și publică din nou.
4. În Studio, cu ID-urile puse, cumpărarea de probă nu costă Robux. Cumpără, ieși și intră: pass-ul rămâne, produsul nu se acordă de două ori.

## Titlu și descriere
**Artisan Cellar**

> Age cheese, jams and honey in your own cozy cellar! 🧀
> 🔪 Stop the needle in the gold for a Master Slice
> 🍇 Serve fancy charcuterie boards for big bonuses
> ✨ Catch rare mutations, up to Cosmic x50
> 🧺 Fresh goods at the Caravan every 5 minutes
> 🧹 Unlock your door to age faster... but keep your broom ready!

## La fiecare actualizare
`rojo build -o ArtisanCellar.rbxl`, deschide fișierul, apoi **File → Publish to Roblox As…** și alege jocul existent. Progresul jucătorilor se păstrează.

## Muzică
Piesele vin din biblioteca APM publicată oficial pe Roblox. Lista e în `src/shared/Config/MusicConfig.luau`.
