# Handoff: screenshoty a grafika do obchodů (MacBook)

Pro první vydání Mutants (v0.2.1) do App Storu a Google Play. Screenshoty dělá MacBook
na simulátoru (`shared/stores.md`, Média). M2 je pak nahraje do obchodů.

## Build
- `main` na tagu `v0.2.1` nebo novějším, release nebo profile build (debug ukazuje banner).
- Hra je zatím jen česky. Obě sady (cs, en) mají stejné snímky české hry a liší se jen popiskem.
- Žádný ladicí panel ani ladicí překryvy ve snímku.

## Co natočit
Pořadí je pořadí v obchodě. První tři nesou hlavní akci.

| # | Scéna | Popisek cs | Popisek en |
|---|---|---|---|
| 01 | Stůl uprostřed hry: karty v ruce, kotlík se skládajícím se tvorem | Skládej mutanty z karet | Build mutants from cards |
| 02 | Reveal: 3D figurka na podstavci s částicemi živlu | Odhal jeho 3D figurku | Reveal its 3D figure |
| 03 | Bestiář: sbírka s několika získanými figurkami | Posbírej všech 28 | Collect all 28 |
| 04 | Figurka předvádí pohyb (detail ve sbírce) | Každý tvor má pohyby | Every creature can move |
| 05 | Figurka s pečetí (aura) nebo se slizem žolíka | Vzácné pečeti a sliz | Rare seals and slime |
| 06 | Úvodní obrazovka s výběrem hráčů a botů | Hraj s kamarády-boty | Play with bot friends |

Popisek nejvýš 5 slov, jeden styl pro celou sadu, barvy z tématu appky (`app/lib/theme.dart`,
písmo Fredoka). Popisek nahoře, pod ním snímek obrazovky.

## Rozměry
- iPhone 6,9″: 1320 × 2868, na výšku.
- iPad 13″: 2064 × 2752, na výšku (appka podporuje iPad).
- Play telefon: 1080 × 1920, na výšku (poměr nejvýš 2 : 1, proto ne rozměr iPhonu).
- Play feature graphic: 1024 × 500, bez textu u okrajů. Námět: několik figurek vedle kotlíku,
  název „Mutant“. Jedna verze pro oba jazyky.

## Kam uložit
```
store/screenshots/ios-iphone/{cs,en}/01.png … 06.png
store/screenshots/ios-ipad/{cs,en}/01.png … 06.png
store/screenshots/android-phone/{cs,en}/01.png … 06.png
store/graphics/feature.png
```
PNG bez průhlednosti. Jeden PR do `lioilsources/Mutants`, název „Screenshoty do obchodů“.

## Hotovo, když
PR se všemi soubory je otevřený a M2 (session Mutants-M2) dostane jeho odkaz. Nahrání do ASC a Play
a odeslání do review dělá M2.
