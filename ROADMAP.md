# ROADMAP — Mutants

Kooperativní dětská karetní hra „Mutant“ (Flutter + čistě dartový engine `mutant_core`, 28 3D figurek)

Rozdíl mezi plánem a skutečným stavem k **31. 12. 2026**, ověřeno proti hlavní větvi repa. Co z repa ověřit nejde, je označené „neověřeno“.

## Stav

- Stav: aktivní (v0.2.3, M1–M5 hotové, obchody)
- Poslední commit 2026-12-30
- Sdílené balíčky: žádost o hodnocení; chybí Ol1n Pass, telemetrie

## Zbývá

- [ ] Místní multiplayer S1–S5 pro verzi 0.3.0: rozdělení hosta, LAN (mDNS+WebSocket), spolehlivost, MultipeerConnectivity, vydání; S6 Nearby jen na rozhodnutí (`Prompts/05-PLAN_SIT.md` §7, nic nezačato)
- [ ] M6 dotažení: zvuky pohybů (zatím vynechané) a video figurky ke sdílení (`Prompts/01-PLAN_KOLEKCE.md` §7)
- [ ] M5: projít pohyby očima na zařízení a doladit amplitudy; 3D reveal ve skutečné hře ověřit na zařízení (`Prompts/01-PLAN_KOLEKCE.md` §7 M4/M5)
- [ ] Ověřit grafiku: kontrolní seznam 28 figurek (díly z receptu, styl jedné řady) (`Prompts/02-QWEN_IMAGE_PROMPTS.md`) (neověřeno)
- [ ] Obchody: screenshoty a listing hotové, stav schválení a Play neověřen (`docs/release.md`, `store/listing/`) (neověřeno)
- [ ] Aktualizovat `Prompts/HANDOFF.md` (ze 23. 11., popisuje stav před M1)

## Údržba

Po milníku odškrtni hotové, doplň nové a oprav datum. Podrobnosti patří do plánů, tady je jen výtah.
