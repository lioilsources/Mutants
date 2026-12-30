# Hra mezi telefony (fáze 3 – síť)

Nahrazuje a rozvádí fázi 3 z [`00-PLAN_MUTANT.md`](00-PLAN_MUTANT.md). Zadání (Olin, 2026-12-30):
„Hra mezi telefony na stejné wifi, bez účtů a serverů“ a k tomu lokální propojení
přes MultipeerConnectivity, i když funguje jen mezi zařízeními Apple.

## 1. Cíl
- 2–5 telefonů u jednoho stolu hraje jednoho mutanta. Každý má na displeji svou ruku a společný kotlík.
- Bez účtů, bez serveru, bez internetu. Nic neopouští místní síť.
- Připojení do 10 sekund: jeden ťukne „Hostovat“, ostatní vidí jeho stůl v seznamu a ťuknou „Přidat se“.
- Volná místa u stolu hrají boti jako dosud, takže hra funguje i ve dvou.

## 2. Dva transporty za jedním rozhraním

| | **LanTransport** (základ) | **MpcTransport** (doplněk) |
|---|---|---|
| Technologie | mDNS/Bonjour + TCP (WebSocket) | MultipeerConnectivity |
| Zařízení | iPhone, iPad, Android, macOS, navzájem | jen iPhone, iPad, Mac |
| Potřebuje společnou Wi-Fi | ano | ne, použije Bluetooth a přímou Wi-Fi mezi telefony |
| Kdy se hodí | doma, škola, smíšená parta iOS + Android | na výletě, ve vlaku, na Wi-Fi, která telefony izoluje |

- Host inzeruje přes všechny transporty, které zařízení umí. Klient vidí jeden sloučený seznam stolů;
  stejný stůl nalezený dvakrát se ukáže jednou (párování podle `hostId`).
- Ve smíšené partě (iOS + Android) hrají všichni přes LAN. Bez společné Wi-Fi lze hrát jen
  mezi zařízeními Apple; appka to v lobby řekne větou, ne chybou.
- Android ↔ Android bez Wi-Fi (Google Nearby Connections) do této fáze nepatří: chce Bluetooth
  a polohová oprávnění. Nechat jako možnost S6.

### LanTransport
- Služba `_mutant._tcp`, TXT záznam: `hostId`, jméno stolu, verze protokolu, počet volných míst.
- Host otevře WebSocket server na náhodném volném portu (`dart:io`), klient se připojí podle mDNS.
- Kandidát na mDNS: balíček `bonsoir` (iOS, Android, macOS). Ověřit v S2, než se na něm postaví lobby.
- **Záloha bez mDNS:** host ukáže QR kód s adresou, portem a kódem stolu. Některé domácí routery a hotelové
  sítě multicast blokují. Když síť izoluje klienty úplně, LAN nepůjde a appka nabídne MPC (Apple).
- Kód stolu (4 znaky) brání tomu, aby se někdo na stejné Wi-Fi připojil omylem.

### MpcTransport
- Vlastní Swift platform channel, nebo hotový plugin, pokud bude udržovaný. Rozhodnout v S4.
- Stejná služba a stejné zprávy, jen jiná cesta. Žádná herní logika v Swiftu.

## 3. Protokol
- JSON zprávy, jedna zpráva = jeden WebSocket frame. Kodek pro `Command`, pohled hráče a `GameEvent`
  patří do `mutant_core`, aby šel testovat bez Flutteru.
- **Host je autorita**, stejně jako dnes `GameHost`: běží na něm hodiny, inkubátor, doutnáky Událostí i boti.
  Klient posílá jen `Command` a kreslí optimisticky.
- Klient dostává jen svůj pohled: ruce ostatních hráčů po síti neposílat.
- **Handshake:** `protocolVersion` + hash decku. Když nesedí, klient ukáže „Aktualizuj Mutant“ a nepřipojí se.
- Časová okna (chycení karty, fúze) počítá host podle svého času. Klient posílá svůj odhad zpoždění;
  tolerance se nastaví podle měření v S3, ne odhadem.

## 4. Lobby a odpojení
- Obrazovky: „Hrát spolu“ → Hostovat / Přidat se → čekárna se jmény a avatary → Start (jen host).
- Jméno hráče se uloží v telefonu, nikam se neposílá mimo stůl.
- **Klient vypadne** (hovor, zamčený displej): místo mu 60 s drží bot, po návratu dostane aktuální stav.
  Klient se pozná podle náhodného id uloženého v telefonu.
- **Host vypadne:** hra skončí, rozpracovaný mutant se nedokončí. Převzetí hosta jiným telefonem v této
  fázi neděláme.
- Vylíhnutý mutant se uloží do bestiáře **všem** u stolu, i těm, kteří se vrátí až během líhnutí.

## 5. Oprávnění a soukromí
- iOS: `NSLocalNetworkUsageDescription` (česky, jednou větou proč) a `NSBonjourServices` = `_mutant._tcp`.
  Systém se zeptá při prvním hledání; appka předem ukáže, na co se bude ptát. Po odmítnutí nabídnout
  cestu do Nastavení.
- macOS: entitlements `network.server` a `network.client`.
- Android: `INTERNET`, `CHANGE_WIFI_MULTICAST_STATE` (multicast lock jen během hledání). Poloha se nežádá.
- `docs/privacy.html`: doplnit, že hra po místní síti posílá jen herní data mezi telefony u stolu a nic
  jinam. Štítky App Privacy a Data safety to nemění.

## 6. Architektura
- `GameHost` (`app/lib/host/`) se rozdělí na `HostSession` a `ClientSession` za rozhraním `Transport`
  podle vzoru Kittens (`app/lib/transport/transport.dart` v KittenCards). Puppet mode běží dál přes
  `LoopbackTransport`.
- Vrstva transportu nezná typy Mutanta (posílá bajty a id hráče), aby šla později vytáhnout do
  `cardkit` i pro Kittens. Vytahovat až po S4, ne dřív.

## 7. Milníky
- [ ] **S1 – rozdělení hosta:** kodek v `mutant_core`, `HostSession`/`ClientSession`, `LoopbackTransport`.
      Hotovo, když projdou dnešní testy a puppet mode se chová stejně.
- [ ] **S2 – LAN:** mDNS + WebSocket, lobby, kód stolu, QR záloha. Hotovo, když hraje Android + iPhone.
- [ ] **S3 – spolehlivost:** handshake verzí, návrat po výpadku, bestiář všem, `LatencyInjector`
      0–300 ms a naladěná okna. Hotovo, když tři telefony odehrají 10 mutantů bez ztráty stavu.
- [ ] **S4 – MultipeerConnectivity:** `MpcTransport`, sloučený seznam stolů. Hotovo, když dva iPhony
      hrají s vypnutou Wi-Fi sítí (Wi-Fi a Bluetooth zapnuté).
- [ ] **S5 – vydání:** texty a screenshot „Hrajte spolu“ v obchodech, privacy, verze 0.3.0.
- [ ] **S6 – možnost:** Android ↔ Android bez Wi-Fi přes Nearby Connections. Jen na rozhodnutí.

## 8. Testy
- Kodek: každá zpráva tam a zpět; neznámé pole se ignoruje, jiná verze protokolu se odmítne.
- `HostSession` s falešným transportem: výpadek uprostřed předání, návrat během líhnutí, plný stůl.
- Skutečné sockety na localhostu v `flutter test`, bez telefonu.
- Android emulátor + macOS appka na jednom stroji. **iOS simulátory jen na MacBooku**, handoffem.
- MPC jen na fyzických zařízeních Apple; simulátor ho ověří jen částečně.
- Ruční playtest: domácí Wi-Fi, hotspot z telefonu, Wi-Fi s izolací klientů, bez Wi-Fi (Apple).

## 9. Rizika
| Riziko | Co s ním |
|---|---|
| Router blokuje multicast | QR kód, hotspot z jednoho telefonu |
| iOS odmítnuté oprávnění místní sítě | vysvětlení předem, odkaz do Nastavení |
| Krátká okna (chycení) jsou po síti nefér | okna počítá host, ladění v S3 |
| Telefon hosta usne | během hry nezhasínat displej, varovat při přechodu na pozadí |
