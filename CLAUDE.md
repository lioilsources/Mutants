# Mutants

## Účel
Kooperativní mobilní karetní hra pro děti (aplikace „Mutant“, `com.ol1n.mutant`): hráči společně házejí karty s částmi zvířat do kotlíku, líhnou mutanty a plní sbírku 28 figurek (3D, kloubové). Nikdo neprohrává. Dětská appka: bez měření, hodnocení jen v rodičovské zóně (`ol1n_liveops`).

## Build a test (gate = CI)
```
cd mutant_core && dart pub get && dart analyze && dart test
dart run mutant_core:sim --players 3 --creatures 200 --seed 1     # kalibrace pravidel
cd ../app && flutter pub get && flutter analyze --no-fatal-infos && flutter test
flutter run --dart-define=MUTANT_DEMO=true --dart-define=MUTANT_SPEED=3   # partie s boty
```
CI (`.github/workflows/ci.yml`) navíc staví Android debug APK a iOS simulátor; release workflows jdou na tag `v*`.

## Mapa
- `mutant_core/` — herní logika v čistém Dartu: `src/model` (karty, sbírka, stav), `src/engine` (příkazy, události), `src/rules` (kandidáti, hazard, předávání, vzácnost), `src/bots`, `src/sim`; `assets/collection.json` (recepty 28 mutantů), `moves.json`
- `app/lib/host/` — lokální host (`local_host.dart`, `seat.dart`); `app/lib/ui/` — stůl, ruka, líhnutí, reveal, sbírka, bestiář, rodičovská zóna; `ui/figure/` — `glb_figure.dart` (flutter_scene), `clip_figure.dart` (video záloha), `figure_moves.dart` (30 pohybů v kódu), částice živlů
- `app/lib/debug/` — DebugPanel, galerie, model screen; `app/lib/services/` — bestiář, liveops, sdílení obrázku
- `app/assets/figures/<mutant>/` — `figure.glb` a klipy
- `Prompts/` — plány 00 (hra), 01 (sbírka a milníky M1–M6), 02/03 (Qwen, Wan/LTX; generované), 04 (screenshoty), 05 (síť), `HANDOFF.md`
- `tools/` — `build_figure.py`, `suggest_rig.py`, `decimate_parts.py`, `validate_glb.py`, `store_shots/`; `store/listing/` (cs, en); `docs/` — web a `release.md`

## Invarianty
- Engine je čistý Dart: žádné hodiny ani `dart:math` Random, náhoda jen z `Rng` ve stavu.
- Appka je hratelná bez jediného obrázku; každý vizuál má zástupce.
- `Prompts/02-QWEN_IMAGE_PROMPTS.md`, `03-WAN_LTX_ANIMACE.md` a `batch*.jsonl` jsou generované: upravuj `Prompts/qwen/bible.json` a `Prompts/video/motion.json`, pak `python3 Prompts/qwen/build_prompts.py` a `python3 Prompts/video/build_video_prompts.py`. Po změně receptů v `collection.json` spusť oba.
- Po milníku aktualizuj README a odškrtni položky v plánu.
- Dětská appka: žádná telemetrie; hodnocení jen za rodičovskou bránou.

## Kam dál
- Stav a pořadí práce: `Prompts/01-PLAN_KOLEKCE.md` §7, `Prompts/05-PLAN_SIT.md` §7; `Prompts/HANDOFF.md` je ze 23. 11. a zastaralý
- Vydání: `docs/release.md`, skill `release-flutter`; screenshoty: `Prompts/04-SCREENSHOTS_HANDOFF.md` (dělá MacBook)
