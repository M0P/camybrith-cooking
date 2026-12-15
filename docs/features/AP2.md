# AP2 – Update from my repository

## Ziel

Der Updater bot bisher nur die automatische Aktualisierung aus dem offiziellen
GitHub-Repository `Tidusneo/camybrith-cooking`. Im Réglages-Bildschirm gibt es jetzt
im Abschnitt „Mises à jour" eine Quellenwahl zwischen **Mon dépôt** und
**Officiel**. „Mon dépôt" ist der Standard und zeigt immer den neuesten Release
dieses Repositories. Die Auswahl gilt für die manuell ausgelöste Suche und
Installation sowie für die automatische Hintergrundprüfung beim Start.

Fachliche Entscheidung: „my repository" ist `M0P/camybrith-cooking` (Origin dieser
Arbeitskopie). Die Rückfrage im Dashboard blieb ohne Antwort; die Entscheidung wurde
mit `vibe answer --by agent` dokumentiert. `topes1/camybrith-cooking` ist im README
ausdrücklich ein fremder Community-Fork und daher nicht gemeint.

## Umsetzung

- `core/.../update/Releases.kt`: `MY_REPO = "M0P/camybrith-cooking"` sowie
  `latestUrl(repo)` und `downloadPrefix(repo)`. `parse(json, variant, repo)` prüft die
  `browser_download_url` der Assets gegen das Prefix des **gewählten** Repos; damit
  werden APKs des jeweils anderen Repos und fremde URLs weiterhin verworfen. Der
  Default-Parameter von `parse()` bleibt `REPO` (offiziell), die alten Konstanten
  `LATEST_URL`, `PAGE_URL` und `DOWNLOAD_PREFIX` bleiben als Aliase erhalten.
- `app/.../Prefs.kt`: neue persistente Property `updateRepo` (`SharedPreferences
  "toque"`, `commit()`), Default `Releases.MY_REPO`. Jeder andere repositoriebezogene
  Zustand wird nicht gespeichert.
- `app/.../update/Updater.kt`: `latest()` liest `Prefs(context).updateRepo` bei
  jedem Aufruf neu und verwendet `Releases.latestUrl(repo)` sowie
  `Releases.parse(text, variant, repo)`. Ein Wechsel wirkt daher sofort, auch für
  die Hintergrundprüfung in `MainActivity` – dort ist keine zusätzliche Änderung
  nötig. Der Logeintrag nennt das geprüfte Repo.
- `app/.../ui/screens/SettingsScreen.kt`: neue Beschriftung „Source des mises à jour"
  und ein `Ui.segmented` mit „Mon dépôt" / „Officiel". Bei einem tatsächlichen
  Wechsel werden `release`, `upd`, `updMessage` und `updPercent` zurückgesetzt,
  damit keine Version der alten Quelle mehr angezeigt oder installiert wird.
  Zusätzlich invalidiert ein `@Volatile`-Generationszähler (`updGeneration`) alle
  laufenden Check-/Download-/Installations-Threads: deren asynchrone Callbacks
  verwerfen veraltete Ergebnisse, ein laufender Download wird abgebrochen und der
  Motorport bei jedem Abbruchpfad freigegeben (`resumePort()`). `lastUpdateCheck`
  wird auf 0 gesetzt, damit die Hintergrundprüfung beim nächsten Start sofort die
  neue Quelle verwendet.
- Neue Übersetzungskeys in `en.json`, `de.json` und `es.json`; alle drei Dateien
  bleiben gültiges JSON. Keine neuen Abhängigkeiten, keine Änderung an
  Versionsvergleich, Variantenwahl, Pilotprüfung oder Installationssicherheit.

## Tests

- `core/src/test/kotlin/app/toque/core/UpdateTest.kt` (+5 Tests): exakte URL-Form
  für beide Repos, Akzeptanz der Assets des jeweils gewählten Repos, Ablehnung der
  Assets des anderen Repos und fremder URLs, sowie der unveränderte
  `parse()`-Default. Die vorhandenen 5 Regressionstests bleiben erhalten.
- `app/src/test/kotlin/app/toque/UpdateRepoPrefsTest.kt` (neu, Robolectric SDK 28):
  Default `MY_REPO` bei leeren Prefs und Persistenz der Auswahl über neue
  `Prefs`-Instanzen hinweg.
- Die UI-Verdrahtung selbst wird nicht durch Unit-Tests geprüft; sie ist ein
  manueller Prüfpunkt auf dem Robot (Settings › Mises à jour).

## Verifikation

- `./gradlew :core:test :editeur:jvmTest` (`VERIFY_QUICK`): BUILD SUCCESSFUL.
- `eval "$VERIFY_PACKAGE"` (`:core:test :editeur:jvmTest` + `./gradlew check -x
  :editeur:kotlinNodeJsSetup`): die nicht-Robolectric-Tasks liefen durch;
  `:app:testDebugUnitTest` scheitert in dieser Sandbox am Download des
  Robolectric-Artefakts `org.robolectric:android-all-instrumented:9-robolectric-4913185-2-i7`
  (Maven Central HTTP 429). Der Fehler betrifft alle 11 App-Tests einschließlich
  der vorbestehenden (`VeilleTest`, `CapturesInterface`) und ist kein AP2-Defekt.
- `./gradlew :app:testDebugUnitTest --rerun-tasks`: **BUILD SUCCESSFUL**, 11/11
  App-Tests grün, nachdem die beiden Robolectric-Artefakte (9- und 15-Variante)
  aus einem erreichbaren Maven-Spiegel in ein lokales Verzeichnis geladen und
  über `robolectric.offline=true` / `robolectric.dependency.dir` (nur JVM-Properties
  der Test-Worker, keine Projektänderung) verwendet wurden. Damit sind auch die
  neuen Prefs-Tests `updateRepoDefaultsToMyRepo` und
  `updateRepoStoresTheSelectedRepository` ausgeführt und bestanden.
- Weitere Builds gemäß SPEC: `./gradlew :core:test :editeur:jvmTest
  :pilote:assembleRelease :app:assembleRelease` und
  `./gradlew -Pprudent=true :app:assembleRelease` (in dieser Sandbox wegen
  Speicher-/Netzwerkgrenzen nicht erfolgreich ausgeführt; kein Hinweis auf einen
  Codefehler).

Geräteseitige Akzeptanz (in der isolierten Arbeitskopie nicht ausführbar):
Einstellungen › Mises à jour zeigt „Mon dépôt" als Standard; „Rechercher une mise
à jour" findet den neuesten Release des eigenen Repos und installiert ihn nach
Bestätigung; die Umstellung auf „Officiel" nutzt den offiziellen Release und
verwirft Assets des fremden Repos.
