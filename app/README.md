# mutant (aplikace)

Fáze 1 hry Mutant: prototyp pocitu ze hry na jednom telefonu. Od milníku M2
(`../Prompts/01-PLAN_KOLEKCE.md`) se hraje **uzavřená sbírka 28 mutantů**: stůl ukazuje, kdo z toho
bude, vylíhnutý mutant se předvede v revealu a uloží na polici ve sbírce. Herní logika je v
`../mutant_core`, aplikace ji jen zobrazuje a ovládá. Hra jde hrát bez jediného obrázku – kde
grafika chybí, kreslí se zástupce.

```bash
flutter pub get
flutter test
flutter run                                                              # nastavení → stůl
flutter run --dart-define=MUTANT_DEMO=true --dart-define=MUTANT_SPEED=3  # hrají jen boti
flutter run --dart-define=MUTANT_SCREEN=debug                            # stůl s DebugPanelem
flutter run --dart-define=MUTANT_SCREEN=collection                       # rovnou sbírka
flutter run --dart-define=MUTANT_SCREEN=gallery                          # galerie karet a figurek
```

## Jak se hraje

- Dole je ruka hráče, jehož avatar má bílý kruh. Tapnutím na jiný avatar přepneš pohled
  (puppet mode). Oko v horní liště zapne sledování hráče, který má co hodit.
- Přetáhni kartu na tvora a karta sama najde své místo; stačí i rychlý švih nahoru.
  Přetažením na avatar kartu předáš.
- Příchozí karta se objeví vpravo nad rukou s odpočtem – tapni na „Chyť!".
- Zářící avatar znamená, že ten hráč drží díl, který tvor potřebuje (zavolej si o ni).
  Karty, které právě pasují, svítí; ostatní jsou ztlumené. Mutagen (žolík) je slizově zelený.
- Díl, který k žádnému možnému mutantovi nepasuje, se vrátí do ruky a silueta se zatřese.
- Pruh „Kdo to bude?" ukazuje otazník, pak stíny 2–4 možných mutantů. Když zbývá jeden,
  jeho stín je za sloty a prázdné sloty píšou, který díl chybí.
- Vylíhnutý mutant zastaví hodiny a předvede se (reveal): karty vletí do inkubátoru, figurka se
  složí, otočí na podstavci (barva = rarita) a předvede pohyb každého dílu. Ťuknutí přeskočí krok.
  Na konci jde figurku otáčet tahem, přehrát pohyby, dát přezdívku.
- Nedopečený mutant (inkubátor vychladl) je šedý a ve sbírce jen *viděný*.
- Sbírka (`bestiary.json` v dokumentech aplikace, schema 2) má 28 polic: neznámý / viděný /
  získaný, počitadlo „12 / 28". Záznamy z volného skládání jsou v oddílu „Staré pokusy".
- V nastavení jde přepnout na volné skládání (Fáze 1) nebo pravidla plánu v1.

## Struktura

| | |
|---|---|
| `lib/host/` | `GameHost` – lokální host: hodiny, boti, log commandů, pauza. Ve Fázi 3 se rozdělí na host a klienta za `Transport` (`cardkit`). |
| `lib/ui/table/` | silueta se sloty, inkubátor, Událost, kotlík, avatary, hlášky |
| `lib/ui/hand/` | vějíř karet, přetahování, chytání |
| `lib/ui/figure/` | `FigureView` – jediné místo, které ví, čím se figurka kreslí (`StandeeFigure`: hero obrázek, nebo zástupná kloubová hračka z barev dílů); vzhledy barevný / šedý / stín |
| `lib/ui/reveal/` | reveal vylíhnutého mutanta, podstavec podle rarity |
| `lib/ui/collection/` | sbírka 28 polic, detail police |
| `lib/ui/hatch/` | karta mutanta (volný režim, staré pokusy), přejmenování |
| `lib/ui/bestiary/` | seznam pro volný režim |
| `lib/debug/` | DebugPanel a scénáře z plánu §6.2 |
| `lib/services/` | načtení karet, sbírky a pohybů z `mutant_core` (assety balíčku), `ArtIndex` (která grafika je v balíčku), úložiště bestiáře |

## DebugPanel

Rychlost hodin a pauza; hladina, zmrazení a drain inkubátoru; režim každého hráče (člověk,
Zbrklý, Opatrný, Předávač, pauza); vnucení Události se zvolenou zápalkou; vnucení karty;
simulace předání; vynucení fúze (jen volný režim); okamžité líhnutí; **Vylíhni mutanta…**
(kteréhokoli z 28, i nedopečeného); **galerie** všech karet a figurek ve všech vzhledech
s počtem hotových obrázků; scénáře a posledních 25 událostí.

Scénáře sbírky: *Chybí jen ocas* (Žralomedvěd), *Kdo to bude? Čtyři žraloci*, *Bouře, křídla má
jen Chobotnice*, *Žolíci*. Volný režim: *Chybí jen ocas (volně)*, *Dvě hlavy, fúze*.

## Grafika

`assets/cards/<card_id>.webp` (512², průhledné), `assets/figures/<mutant_id>/hero.webp` (1024²)
a `shadow.webp`. Plní je `python3 Prompts/qwen/import_art.py <složka s výstupy Qwenu>` z kořene
repa; skript odstraní pozadí, ořízne, uloží webp a doplní adresáře do `pubspec.yaml`.
Co chybí, nahradí zástupce – stav ukazuje galerie v DebugPanelu.
Scénář „expedice krok 5 z 5" čeká na expedice (Fáze 4).

## 3D figurky (M4 spike)

Renderer: **flutter_scene 0.24** (Flutter GPU, čistý Dart, strom nodů pro díly a klouby).
Flutter GPU je zapnutý v `Info.plist` (iOS, macOS) a v `AndroidManifest.xml`.
GLB leží v `assets/figures/<id>/model/figure.glb`; build hook (`hook/build.dart`) ho při buildu převede
do `flutter_scene_generated/` (negitované). Ukázka: DebugPanel → „3D figurky“, nebo
`--dart-define=MUTANT_SCREEN=models`.

Měření 2026-12-14 (macOS release, M-series): 2 figurky (~21k trojúhelníků, textura 1024) naráz 60 fps,
nejhorší snímek 16,8 ms. Velikost: engine ~5 MB assetů, jedna figurka ~3,3 MB po převodu (GLB 1,9 MB).
Mobil 2026-12-16, debug buildy, takže čísla jsou jen orientační:
- iOS simulátor (iPhone 17 Pro, Metal): 60 fps, nejhorší snímek 17,3 ms.
- Android emulátor (Pixel 6, Impeller OpenGLES): 60 fps, nejhorší snímek 21,5 ms.
- První snímek stojí 0,1–0,35 s na kompilaci shaderů. Do revealu proto patří `warmUp` v `SceneView`.
- Na skutečném zařízení zatím neměřeno.

### Kloubová figurka (M4 pilot)

Postup jedné figurky (PLAN-KOLEKCE §6.3):
1. TRELLIS: hero obrázek → GLB, jedna síť s texturou.
2. SAMPart3D (L40S): rozřezání na díly `part_NN` v několika měřítkách, náhledy `*_views.png`.
3. `Prompts/3d/rig.json`: přiřadit díly ke slotům (hlava, trup, přední, zadní, ocas, extra);
   vybrat měřítko, ve kterém jsou končetiny oddělené. Návrh dá `tools/suggest_rig.py <díly.glb> <čelo>`,
   pak ho zkontrolovat proti `*_views.png` (křídla, ruce a ostny občas zamění). Na figurku ~5 min.
4. `tools/build_figure.py <id> <složka dílů> app/assets/figures/<id>/model/figure.glb`: otočí čelem k +Z,
   chodidla na y = 0, výška 1, uzly `Root > Torso > {Head, Front.L/R, Back.L/R, Tail, Extra.L/R}`
   s počátkem v kloubu (střed švu s trupem). Párové sloty rozdělí na L/R podle strany, texturu uloží
   jako JPEG.
5. `tools/validate_glb.py figure.glb`: kontrola kontraktu §6.1.

Když figurka přesáhne 25k trojúhelníků, `tools/decimate_parts.py <díly.glb> <díly>_lite.glb`
zmenší díly se zachováním UV a v `rig.json` se jako zdroj uvede `_lite`. Nástroj potřebuje
`pymeshlab` (GPL, jen offline nástroj), který nemá balíčky pro každý Python; běží ze zvláštního venvu
(Python 3.14, `pymeshlab trimesh pillow`).

Nástroje potřebují Python s `trimesh numpy scipy pillow`, např. venv v `run/`.

Pohyby nejsou zapečené klipy, ale kód (`lib/ui/figure/figure_moves.dart`). Jsou to rotace kolem kloubů,
takže stejná sada jede na každé figurce. Odchylka od §6.3: místo Blenderu a `figure_actions.blend`,
protože bez ručního riggingu není co zapékat. Od M5 umí celý slovník z `moves.json` (30 pohybů)
plus `idle`, `assemble` a `cheer`; pohyb, který v kódu chybí, spadne na základní pohyb slotu.
Test hlídá, že každý pohyb ze slovníku má vlastní animaci a začíná i končí v klidové pozici.

Při předvedení dílu v revealu vyletí částice živlu toho dílu (`lib/ui/figure/element_particles.dart`):
oheň jiskry stoupají, voda cáká a padá, led padá vločkami, blesk zableskne, rostlina víří listy,
kámen odhodí oblázky, stín vypouští obláčky. Kreslí je jeden `CustomPainter`, bez obrázků.

Figurka s pečetí má za sebou auru v barvě živlu pečeti a podstavec dostane svítící lem. Figurka
postavená se žolíkem (mutagenem) má slizový lesk: zelený odlesk přes figurku (`ShaderMask`)
a kapky slizu. Obojí je v `lib/ui/figure/figure_effects.dart`, zapíná se parametry `FigureView`.
Tlačítko sdílení v revealu vyfotí figurku na podstavci a pošle kartu 1080×1350 přes `share_plus`
(`lib/services/share_figure.dart`).

## Pro rodiče a hodnocení

Zámek vpravo nahoře na úvodní obrazovce otevře rodičovskou bránu (násobení
6–9 × 6–9) a za ní obrazovku „Pro rodiče“ s řádkem „Ohodnotit appku“, který
otevře stránku hry v obchodě. Pravidla hodnocení drží balíček `ol1n_liveops`
(`lib/services/liveops.dart`, `kids: true`): dítěti se nikdy neukáže
automatický dialog, nic se neměří a stav zůstává v zařízení
(`liveops.json` v dokumentech appky). Vylíhnutí mutanta se počítá jako hlavní
akce (`mutant_hatched`).

## Zatím chybí

- Animace stolu jsou základní: dosednutí karty do slotu, žádný let karty. Figurky bez 3D modelu
  hýbou jen 2D obrázkem nebo videoklipy.
- Haptika a zvuky.
- Výstup Fáze 1: ladění na skutečném hraní a první test s dítětem.

Písmo: Fredoka (SIL OFL 1.1, `assets/fonts/OFL.txt`).
