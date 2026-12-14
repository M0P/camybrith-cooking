# camybrith-cooking — Produktspezifikation

<!-- vibe-guide:generated -->
Status: Entwurf aus dem Projektassistenten. Offene Abschnitte sind mit „Noch offen“ markiert.
Sprache: Deutsch

## Product goal

Camybrith Cooking aims to give owners of the Lidl Monsieur Cuisine Smart (SKMS 1200 A1) a free, modern, offline-capable way to cook with their robot, replacing the stock app while keeping the official recipes. The documented benefit is practical everyday use: find recipes easily, follow them step by step with built-in weighing, and bring in your own.

## Audience and use

Camybrith Cooking is used by owners of the Lidl Monsieur Cuisine Smart (SKMS 1200 A1), described in the docs as beginners, with Connect/C1 owners as a secondary audience; other personas and professional use are UNKNOWN. Typical tasks are everyday cooking at the robot: finding recipes, following steps with built-in weighing, importing one's own recipes, and manual cooking/scale. The place of use is the home kitchen — on the robot's tablet, offline and on a trusted home network.

## Functional scope

- **Recipe library** — ~1,700 Monsieur Cuisine recipes, nightly/on-demand sync, photos, ratings, reviews.
- **Search & discovery** — typo/accent/plural-tolerant search, ingredient search, filters, favorites.
- **Guided cooking** — step-by-step instructions with built-in weighing; auto-pause when the lid opens.
- **Manual cooking** — time/temperature/speed via the knob, steam, sauté, knead, Turbo, sous-vide, scale.
- **Own recipes** — JSON import with settings conversion, QR-code web editor, and link/text import (Cookomix, Yummix).
- **Offline & customizable** — no account, server or Internet; themes, sounds, logo, name/icon; FR/EN/ES, German voice since 1.5.
- **Integrations & safety** — read-only MQTT state export to Home Assistant; stock limits, pre-start checks, separate motor pilot, board-side motor stop.

## Out of scope

- Not official Lidl software: no Lidl code, recipes, firmware or files are shipped; the stock app is replaced, not the firmware.
- No cloud dependency or remote control: offline by design, no account or subscription; Home Assistant is read-only.
- No automatic cooking flow: nothing restarts after a pause and weighing steps are confirmed manually.
- No universal device or rooting guarantee: validated on one Smart model/version only; Connect experimental, C1 limited; rooting risks the warranty and is at the user's own risk.
- UNKNOWN: professional use, other robot models/brands, cloud sync, voice control, and any support or warranty commitment are not documented.

## Target environment

- **Primary runtime** — Android app on the rooted tablet of the Lidl/SilverCrest Monsieur Cuisine Smart (SKMS 1200 A1), replacing the stock app and driving motor, heating and scale over the robot's serial port. Verified reference unit (11/2026): Android 8.1.0, build V01.00.83 (06/2022), firmware 3090; newer A1 units on V01.00.95 appear locked.
- **Android setup** — two APKs: interface (`app.toque`) plus a separate motor pilot (`app.toque.pilote`); minSdk 23, targetSdk 28. On Android 8.1 the interface needs AOT compilation ("rapide") or the JIT crashes it; a fully interpreted "prudente" build is the fallback.
- **Install/host** — rooting (Magisk) needs a Windows PC, USB-A↔USB-A cable, small Torx screwdriver, home Wi-Fi and 2–3 h; afterwards install, updates, sounds and logo run over Wi-Fi from Windows/Ubuntu/Mac/Linux. Lidl system updates must be refused (they remove root).
- **Offline/local only** — no server, account or Internet; home kitchen on a trusted home network. Home Assistant state export is read-only MQTT; the web recipe editor is local-only, launched by the app and reached via QR code, off by default.
- **Secondary targets** — Connect (SKMC 1200, Android 6): experimental, never tried on real hardware; Smart C1 (Allwinner R818): drivable since 1.5.0, no rooting method yet.

## Quality and acceptance

A change is done and good when it passes the documented checks and stays faithful to the reference behaviour:

- Build/tests: `./gradlew :core:test :editeur:jvmTest :pilote:assembleRelease :app:assembleRelease` and `-Pprudent=true :app:assembleRelease` must pass; CI runs these before release. Coverage thresholds, lint, approval process: UNKNOWN.
- Protocol fidelity: 403 stock-app 2.20.2.2 commands reproduced byte-for-byte; SmartControllerTest, 22 cases with SmartSimBoard.
- Safety: stock speed/time/Turbo limits kept; lid/error/freshness checks before start; dead base stops all; alerts persist; no auto-restart; separate motor pilot; board watchdog ~4 s. Mandatory tests per safety change: UNKNOWN.
- Hardware: verified only on SKMS 1200 A1 (Android 8.1.0, build V01.00.83, firmware 3090). V01.00.95 locked; Connect experimental; C1 drivable, no root method.
- Install acceptance: size-checked backup before writes; "Image prête"/"C'est fini"; 5-step real-motor test; on failure power off, Demo, ticket.

## Locked decisions

_Noch offen – im Projektassistenten ergänzen._

## Open questions

_Noch offen – im Projektassistenten ergänzen._
