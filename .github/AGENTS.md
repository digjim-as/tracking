# AGENTS.md – regler for kode, byg, deploy og vedligehold

Gælder for hele repoet `digjim-as/tracking` (DigJim Sporing/NFC). Alle ændringer – af mennesker
og af AI-agenten (Vibe Code) – følger reglerne her.

## 1. Hvad er dette repo

Statisk web-app på GitHub Pages: `https://digjim-as.github.io/tracking/`. Ingen server-side kode;
alt kører i browseren mod Supabase (Postgres + Auth + RPC). Databasen ligger **ikke** her.

## 2. App-struktur og roller

| Sti | App | Rolle |
|---|---|---|
| `index.html` | DigJim NFC – oversikt | Hovedside: ordreflyt (ERP-import/eksport, ordrer, forsendelser, hændelser) |
| `dashboard/` | DigJim Sporing | Dashboard: enheter, produksjonsordrer, kundeordrer, lager-status |
| `erp/` | DemoERP | ERP-simulator **kun til evaluering** (kunder, varer, ordrer, lager, innboks, faktura) |
| `id/` | Kundeside | Offentlig landingsside for NFC-brikker (`id/?id=<enhets-id>`) – anonym adgang |
| `admin/` | Admin (Flutter web) | Administration; kompileret build (`main.dart.js`) |
| `app/` | App (Flutter web) | Mobil-app-bygget; kompileret build – også grundlag for Android-APK |
| `flutter_app/` | Flutter-kilde (app) | Kilde-overlay til **DigJimNFC.apk** (lib, web, pubspec, manifest) |
| `flutter_admin/` | Flutter-kilde (admin) | Kilde-overlay til **DigJimAdmin.apk** |
| `scripts_flutter/` | Lokale bygge-scripts | Arkiv/reference: den tidligere manuelle byggeproces (Windows) |
| `data.js` | Datalag | **Alle** databasekald samles her (se regel 4) |
| `eksempler/` | CSV-eksempler | Import-eksempler til DemoERP |
| `.github/workflows/` | Deploy + drift | `deploy-pages.yml` (build/deploy), `build-apk.yml` (APK), `hold_vaagen.yml` (daglig RPC) |

## 3. App-virkemåde og logik

- Ordreflyt følger livscyklen: **produsert → på lager → plukket → sendt → levert/registrert**,
  med hændelser (`hendelser`) som sporbar log. Forretningsregler (fx "ordren må være ferdig
  plukket") håndhæves i databasen (RLS + databasefunktioner), ikke i UI'et.
- Kundesiden (`id/`) er den **eneste anonyme** flade: den må kun kalde `slaaOppEnhet` og
  `registrerGarantiSomKunde` – intet andet.
- Login deles på tværs af faner: fornyede tokens sendes via `BroadcastChannel`, fornyelse
  serialiseres med `navigator.locks`; session gemmes kun i `sessionStorage`.
- Detaljerede regler pr. funktion står som `Sikkerhed:`-kommentarer i `data.js`. **Disse SKAL
  genskabes, hvis datalaget skrives om** – de er repoets sikkerhedsdokumentation.

## 4. Datalag (`data.js`) – invariant

- Siderne kender **kun funktionerne i datalaget** og de objekter, de returnerer. Ingen side
  må kalde Supabase direkte (udenom `data.js`), kende tabel-/kolonnenavne eller bygge REST-URLs.
- Alle fejl kastes som `DataFeil` med **norsk** bruger-tekst; `e.avvist = true` betyder at en
  forretningsregel afviste handlingen (vises som besked, ikke som fejl).
- Ændres databasen (fx til Azure), skrives kun `data.js` om – UI'erne er urørte.

## 5. Design-konventioner

- Ren vanilla HTML/CSS/JS – ingen frameworks eller build-trin for websiderne (Flutter-apps er
  undtagelsen; deres builds kompileres og lægges ind som færdige filer).
- Fælles design-tokens via CSS `:root`-variabler (`--bg`, `--kort`, `--tekst`, `--svag`,
  `--linje`, `--aksent` `#1f5f8b`, `--aksent2` `#d9822b`, semantiske farver `--gron`, `--rod`,
  `--bla` m.fl.). Nye UI-elementer genbruger disse – ingen hardkodede farver.
- Lys tema, kort-layout, kompakte tabeller med statusfarver som i de eksisterende sider.
- **Brugertekster på norsk (nb)** – også fejlbeskeder. Kodekommentarer på dansk/norsk.
- Versionsnummeret vises i app-headeren (`v<yymmdd><x>`) og logges ved login.

## 6. Versionsregel

- Format: **`v<yymmdd><x>`** – fx `v261218a` – `x` = løbende bogstav (a, b, c, …) inden for
  samme dag.
- **Fælles versionsnummer i alle dele**: ved hver release bumpes **samme** version overalt –
  `index.html`, `dashboard/`, `data.js`, `flutter_app/lib/main.dart` (`appVersion`),
  `flutter_admin/lib/main.dart` (`appVersion`) og workflow-versionskommentarer – så alt
  viser fx `261218a` samtidig.
- Versionsbump sker i en **eigen PR før tagget**: bump-PR merges → tag `v<version>` pushes →
  `deploy-pages.yml` deployer websitet og `build-apk.yml` bygger APK'er + GitHub Release,
  alle med samme version.
- Appens UI-version kommer fra `appVersion`-konstanten (hardcodet, som web-siderne);
  `--build-name`/`--build-number` i workflowet sætter Android'ens skjulte versions-metadata
  (`versionCode` = løbende heltal der **aldrig** går baglæns).

## 7. Secrets og Supabase

- Supabase URL og publishable key står **aldrig hardcodet**: koden bruger placeholders
  `__SUPABASE_URL__` / `__SUPABASE_KEY__`; værdierne bor udelukkende i repo-secrets
  `SUPABASE_URL` og `SUPABASE_KEY`.
- `deploy-pages.yml` injicerer dem ved build og **fejler med det samme**, hvis et secret
  mangler eller er tomt. Workflow-filer bruger `${{ secrets... }}` direkte.
- **Ingen** service_role- eller `sb_secret_`-nøgler i repoet – nogensinde. Sikkerheden ligger
  i RLS i Supabase (en bruger ser/ændrer kun egne rækker) + regler i databasefunktioner.
- Nøglen er publishable og offentlig af design – den rotateres via Supabase-dashboardet, og
  kun secret'et opdateres (ingen kodeændring).

## 8. Byg og deploy

- Deploy sker **kun** via `deploy-pages.yml` (Pages-kilde = GitHub Actions).
- Hver merge til `main` → automatisk build (secrets injiceres) → deploy.
- Efter hver deploy verificeres det **deployede output** (live HTML-tjek af version + URL) –
  secrets kan ikke læses bagefter, så outputtet er det eneste bevis.
- APK'er og andre binære filer i **GitHub Releases**, aldrig i git.

## 9. APK (Android-apps)

- APK bygges **kun** via `build-apk.yml` – aldrig manuelt lokalt. De lokale scripts er
  arkiveret i `scripts_flutter/` som reference for den tidligere manuelle proces.
- **Kilde-overlay-modellen er invariant**: repoet indeholder kun `lib/`, `web/`,
  `pubspec.yaml` og `android/AndroidManifest.xml` pr. app (`flutter_app/`, `flutter_admin/`).
  Det fulde Flutter-projekt scaffoldes i workflowet (`flutter create --org no.digjim`) og
  overlayet kopieres ind – samme model som den tidligere lokale byggeproces.
- **applicationId er låst**: `no.digjim.digjim_nfc` (DigJimNFC.apk) og
  `no.digjim.digjim_nfc_admin` (DigJimAdmin.apk). Ændres et applicationId, kan APK'en
  **ikke** installeres som opdatering på brugernes telefoner – det er en ny app.
- **Triggers**: push af tag `v<yymmdd><x>` → build af begge APK'er + **GitHub Release**
  med dem vedhæftet · manuel workflow_dispatch (med `build_name`-input) → kun
  test-artefakter på run-siden, ingen release.
- **Version kobles automatisk på tagget**: `--build-name <yymmddx>` og
  `--build-number <yymmdd*10 + bogstav-indeks>` – garanterer at versionskoden altid stiger.
- **Signering**: pt. debug-nøgler (test-signerede, som de nuværende builds). Ægte
  release-signering kræver keystore i **GitHub Secrets** (base64) + `key.properties`
  genereret i workflowet – aldrig i repoet.
- Struktur-sammenhæng: ændringer i `flutter_app/`/`flutter_admin/`-koden er en app-ændring →
  versionsbump iflg. regel 6 i samme PR. Web-buildene i `app/` og `admin/` (brugt af Pages)
  genereres stadig lokalt indtil videre og bumpes samtidig.

## 10. Git-arbejdsgang

- **Aldri direkte push til `main`** – alt via en `vibe/<opgave>-<suffix>`-branch → PR →
  godkendelse → merge → automatisk deploy.
- Kun de filer, opgaven ændrer, committes – ingen unrelated ændringer, ingen `git add -A`.
- Force-push kun på egne PR-branches med `--force-with-lease`.
- Gammelt repo (`digjim-as/digjim-as.github.io`) røres ikke.

## 11. URL-konventioner

- Interne henvisninger bruger `/tracking/`-stien, fx
  `KUNDESIDE = "https://digjim-as.github.io/tracking/id/"`.
- Domænet `digjim-as.github.io` i brugerrette tekst er korrekt – det ændres ikke.
