# Code-Review AP2 – "Update from my repository"

## Zusammenfassung

Der Änderungsset ist vollständig geprüft: 8 modifizierte Dateien, 2 neue Dateien
(`UpdateRepoPrefsTest.kt`, `docs/features/AP2.md`) sowie ein unbeabsichtigtes
Scratch-Verzeichnis. Die Kernlogik (Repo-Auswahl, URL-Erzeugung, Allowlist im
`parse()`, Default, Rückwärtskompatibilität, Übersetzungen) ist sauber und durch
Tests abgedeckt. **Ein definierter Fehler** bleibt: Ein Wechsel des Repos während
ein Hintergrund-Check oder ein Download läuft, invalidiert diesen nicht — ein
veralteter `Release` der alten Quelle kann danach noch angezeigt und installiert
werden. Das verletzt sowohl den Zustandsreset als auch die Zusage "keine Downloads
aus fremden Repos".

Funde: **0 Critical / 0 High / 1 Medium / 2 Minor (Suggestions)**.

## Prüfkriterien

| Kriterium | Status | Stelle | Evidenz |
|---|---|---|---|
| Korrektheit der Repo-Auswahl (inkl. Hintergrundcheck) | PASS (mit Einschränkung s. Fund M1) | `Releases.kt:25,30,33`; `Updater.kt:55-58`; `MainActivity.kt:275-276`; `SettingsScreen.kt:318-321` | `latest()` liest `Prefs(context).updateRepo` bei jedem Aufruf; Background-Check nutzt denselben Pfad; Segment mappt `Mon dépôt`→`MY_REPO`, `Officiel`→`REPO`. Core-Test `latestUrlAndDownloadPrefixFollowTheSelectedRepository` prüft exakte URLs. |
| Allowlist-Sicherheit (keine Downloads aus fremden Repos) | PASS für `parse()`; eingeschränkt durch M1 | `Releases.kt:65,86,89`; `UpdateTest.kt:111-129` | `ours(url, repo)` filtert gegen `downloadPrefix(repo)`; Tests weisen Assets des jeweils anderen Repos und `evil.example` zurück. Download in `Updater.kt:81-95` nutzt ausschließlich die gefilterten `apkUrl`/`pilotUrl`. |
| Default "Mon dépôt" | Implementierung PASS; Testausführung NOT VERIFIED | `Prefs.kt:146-149`; `SettingsScreen.kt:319-320`; `UpdateRepoPrefsTest.kt:26-29` | Getter liefert `Releases.MY_REPO` bei fehlendem Wert; initiale Segmentauswahl `indexOf` → 0. Der Dedizierungstest `updateRepoDefaultsToMyRepo` existiert, konnte aber in der gelieferten Evidenz nicht laufen (s. LIMITS). |
| Zustandsreset bei Wechsel | **NICHT ERFÜLLT (M1)** | `SettingsScreen.kt:322-328` vs. `:690-705`, `:727-738` | Sichtbarer Reset (`release`, `upd`, `updMessage`, `updPercent`, `renderUpdate()`) ist vorhanden; laufende Threads werden dadurch nicht abgebrochen oder entwertet. |
| Rückwärtskompatibilität | PASS | `Releases.kt:26,27,63,67`; `UpdateTest.kt:12-78,131-144` | `parse()`-Default bleibt `repo = REPO`; `LATEST_URL`/`PAGE_URL`/`DOWNLOAD_PREFIX` bleiben erhalten; alle 5 vorbestehenden Update-Tests unverändert und laut Evidenz grün. |
| Übersetzungen | PASS | `en.json`/`de.json`/`es.json` je +3 Keys; `SettingsScreen.kt:316,318` | Keys `Mon dépôt`, `Officiel`, `Source des mises à jour` in allen drei Dateien; JSON-Validität geprüft (OK); I18nTest laut Evidenz grün. |
| Testqualität | PASS (mit Einschränkung s. LIMITS) | `UpdateTest.kt:80-144`; `UpdateRepoPrefsTest.kt` | 5 neue Core-Tests mit konkreten `assertEquals`/`assertNull`-Assertions, keine Abschwächung alter Tests; 2 neue Robolectric-Prefs-Tests (nicht ausgeführt). |
| Keine ungewollten Änderungen | PASS mit Minor-Hinweis | `git status --short` | Nur die genannten Dateien geändert; `.gradle-scratch/` als untracked Artefakt vorhanden (s. m2). |

## Required fixes

### M1 (Medium) — Repo-Wechsel bricht laufende Check-/Download-Threads nicht ab

**Stelle:** `app/src/main/kotlin/app/toque/ui/screens/SettingsScreen.kt:318-330`
(Segment-Callback) im Zusammenspiel mit `:690-705` (`checkUpdate`) und
`:727-738` (`installUpdate`).

**Folge:** Der Callback setzt `release = null`, `upd = IDLE` usw., aber ein bereits
gestarteter `Thread` läuft weiter. Dessen
`view.post { release = r; upd = AVAILABLE …; if (upd == AVAILABLE) installUpdate() }`
(`:693-697`) überschreibt den Reset mit einem `Release`, der gegen die **alte**
Quelle geparst wurde. Besonders relevant beim Download (`:729`): Dort wird
`updater.download(r)` mit der zwischenzeitlich abgewählten `apkUrl` fortgesetzt.
Damit kann nach dem Wechsel noch ein APK aus dem nicht mehr gewählten Repo
heruntergeladen und (nach Bestätigung) installiert werden — im Widerspruch zur
Allowlist-Zusage der Tests (`UpdateTest.kt:111-123`) und zum geforderten
Zustandsreset. Auslöser ist ein normaler Tap auf das Segment während
"Recherche…"/"Téléchargement…"; der Download hat ein mehrsekündiges Zeitfenster.

**Korrekturvorschlag:** Beim Start von `checkUpdate()`/`installUpdate()` eine
Generationszahl (oder den damaligen `Prefs(context).updateRepo`) festhalten und in
jedem `view.post`-Callback die Aktion verwerfen, falls sich die Auswahl inzwischen
geändert hat (oder das UI-State-Object zurückgesetzt wurde). Zusätzlich das
Segment während `CHECKING`/`DOWNLOADING`/`INSTALLING` deaktivieren und/oder vor
`download(r)` die URLs erneut gegen das aktuell gewählte Repo validieren.

## Optional suggestions (kein Blocking)

- **m2 (Minor):** `./.gradle-scratch/` ist untracked und liegt im Worktree-Root
  (nicht in `.gitignore`). Vor dem Commit sicherstellen, dass es nicht mitgestagt
  wird; ggf. entfernen oder ignorieren. Kein Codefehler, sondern Artefakt der
  Verifikation.
- **m3 (Minor):** `MainActivity.kt:271` nutzt den 6-Stunden-Gate
  `lastUpdateCheck`, der beim Repo-Wechsel nicht zurückgesetzt wird. Nach einem
  Wechsel kann die automatische Hintergrundprüfung bis zu 6 Stunden verzögert die
  neue Quelle verwenden. Die manuelle Suche ist sofort korrekt; nur ein
  Latenz-Aspekt.

## Geprüfte Revision / Einschränkungen

- **Revision:** Worktree `camybrith-cooking-AP2-8qpyz_nu`, Branch `feature/vibe/ap2`,
  Startcommit `726fe1c`; Arbeitsbaum-Stand aller 11 relevanten Dateien (8
  modifiziert, 2 neu, 1 Scratch) mit `git diff 726fe1c`, `git status --short` und
  direkter Lektüre geprüft.
- **Eigene Prüfungen:** Keine. Ich habe ausschließlich gelesen (read-only Review);
  keine Tests ausgeführt und keine Dateien geändert.
- **Gelieferte Evidenz (nicht von mir nachvollzogen):**
  `./gradlew :core:test --rerun-tasks` BUILD SUCCESSFUL, `UpdateTest` 10/10,
  `I18nTest` grün; `VERIFY_QUICK` BUILD SUCCESSFUL; `VERIFY_PACKAGE` — alle
  Nicht-Robolectric-Tasks liefen, `:app:testDebugUnitTest` scheiterte ausschließlich
  beim Download von
  `org.robolectric:android-all-instrumented:9-robolectric-4913185-2-i7`
  (Maven Central 429), betroffen alle 11 App-Tests inkl. vorbestehender.
  JSON-Validität der drei Sprachdateien OK.
- **Nicht verifiziert:** Ausführung von `UpdateRepoPrefsTest.kt` (Default/Persistenz)
  konnte ich aus der gelieferten Evidenz nicht bestätigen; im Worktree und im
  Baseline-Verzeichnis fanden sich keine `TEST-*.xml`-Artefakte. Der erwähnte
  Aliyun-Mirror-Lauf im Hintergrund war zum Review-Zeitpunkt nicht beobachtbar.
  Die Korrektheit des Defaults/Persistenz ist daher nur durch Codeinspektion
  (`Prefs.kt:146-149`, Testquelltext) belegt.
- **Nicht ausführbar in dieser Sandbox:** `:pilote:assembleRelease`,
  `:app:assembleRelease`, `-Pprudent=true :app:assembleRelease`
  (Speicher-/Netzwerkgrenzen) — als Umgebungseinschränkung behandelt, nicht als
  Codefehler. UI-Verdrahtung bleibt laut `docs/features/AP2.md:50-51` ein
  manueller Geräte-Prüfpunkt.

Verdict: CHANGES REQUIRED
