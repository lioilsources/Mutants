# Vydání – TestFlight a Android

Release pipeline je převzatá z kitu Distribution (golden workflow). Appka je v `app/`, herní engine
v `mutant_core/`.

| | |
|---|---|
| název appky | **Mutant** |
| bundle id / applicationId | `com.ol1n.mutant` |
| složka v Distribution | `Apple/Mutants/`, `Android/Mutants/` (shodně s repem, `--app Mutants`) |

## Workflow

- `ci.yml` – při každém pushi: analyze + testy appky a navíc testy `mutant_core`
  (odchylka od golden), debug build Android a iOS.
- `release-ios.yml` – na tag `v*`: podepsaný build a upload do TestFlightu.
- `release-android.yml` – na tag `v*`: podepsaný APK/AAB do Firebase App Distribution a GitHub Release.
- `release-macos.yml` – na tag `v*`: release build (runner macos-26), nepodepsaný ZIP do GitHub Release. Při změně workflow ho PR jen sestaví, nic nevydá.

Tag a vydání verze řeší skill `release-flutter`.

## Ruční kroky (jednou)

1. **Apple Developer → Identifiers:** App ID `com.ol1n.mutant` (bez zvláštních capabilities).
2. **Apple Developer → Profiles:** App Store distribuční profil pro `com.ol1n.mutant` s firemním
   distribučním certifikátem. Stažený `*.mobileprovision` ulož do `Distribution/Apple/Mutants/`.
3. **App Store Connect → Apps → New App:** název „Mutant“ (pokud je obsazený, „Mutant – kolekce
   mutantů“), bundle id `com.ol1n.mutant`, primární jazyk čeština. Přes API záznam založit nejde.
4. **Android – upload keystore:** vytvoř `upload-keystore.jks` (alias podle zvyklosti kitu) a ulož ho do
   `Distribution/Android/Mutants/`, hesla do Bitwardenu.
5. **Firebase:** Android appka `com.ol1n.mutant` v projektu pro App Distribution, `google-services.json`
   do `Distribution/Android/Mutants/`.
6. **Google Play:** app `com.ol1n.mutant` ve firemním účtu – až bude první verze pro obchod.
7. **GitHub secrets:** spustí Olin jedním příkazem za všechny appky
   (`scripts/setup-gh-secrets.sh --repo lioilsources/Mutants --app Mutants --bundle-id com.ol1n.mutant`; bez `--bundle-id` skript hledá `com.ol1n.Mutants` v kitu Distribution).
   Nastaví podpis iOS, ASC API klíč, Android keystore a Firebase.

Potom stačí tag `v0.1.0` (nebo `workflow_dispatch`) a build se objeví v TestFlightu.
