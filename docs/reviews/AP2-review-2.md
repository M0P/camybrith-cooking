# AP2 Review Runde 2 – Nachprüfung der Funde M1 / m3

## Zusammenfassung

Der Fix ist vollständig und korrekt umgesetzt. M1 (Repo-Wechsel während laufender
Operation) ist durch einen `@Volatile`-Generationszähler abgesichert; m3 ist
umgesetzt. Keine neuen Regressionen oder Blocker. **0 Critical / 0 High /
0 Medium / 2 Minor (nicht blockend).**

## Prüfpunkte

1. **Generationsbasierte Absicherung – PASS.** `updGeneration`
   (`SettingsScreen.kt:65`, `@Volatile`) wird beim tatsächlichen Wechsel vor allen
   State-Änderungen inkrementiert (`:325`). `checkUpdate()` festhalten bei `:692`,
   `installUpdate()` bei `:727`. Jeder asynchrone Callback prüft dagegen:
   Check-Erfolg `:699`, Failure `:707`, Exception `:713`; Confirm `:735`. Ein
   veralteter `Release` kann danach weder UI-State überschreiben (`:699-703`)
   noch wird `download()`/`install()` mit der alten Quelle fortgesetzt
   (`:747-750`, `:758-761`, `:766-769`).

2. **Asynchrone Pfade und Port-Cleanup – PASS.** Abgedeckt:
   `suspendPort`-Callback (`:737-740`, resume bei Verwerfung), Download-Progress
   (`:752` wirft `UpdateCancelled`, `:754` State-Guard), nach dem Download
   (`:758`, `:762-765`), vor `install()` (`:766`), sowie alle Catch-Pfade
   (`:771-784`) mit bedingungslosem `resumePort()` bei veralteter Generation.
   `updateFailed()` (`:790-796`) ruft `resumePort()` zentral auf. Keine doppelten
   Resumes, kein Port-Leak erkannt. Lediglich ein theoretisches TOCTOU-Fenster
   zwischen `:766` (Prüfung) und `:770` (`install()`) von wenigen Instruktionen —
   praktisch nicht auslösbar und nicht actionbar.

3. **m3 – PASS.** `a.prefs.lastUpdateCheck = 0L` bei `:327`, innerhalb des
   `if (repo != a.prefs.updateRepo)`-Blocks (`:323`), also nur bei echtem Wechsel.
   Die Hintergrundprüfung (`MainActivity.kt:271`) läuft damit beim nächsten Start
   sofort wieder.

4. **Regressionen – keine.** `git status --short` zeigt gegenüber Runde 1 keine
   neuen Codeänderungen; nur `docs/reviews/AP2-review-1.md` und der unveränderte
   `.gradle-scratch/`-Rest kamen hinzu. Kompilierbarkeit durch geliefertes
   `:app:compileDebugKotlin` BUILD SUCCESSFUL belegt. Die vorbestehenden 5
   Core-Tests und 11 App-Tests bleiben laut Evidenz grün.

## Suggestions (optional, blockieren nicht)

- **Dokumentationslücke:** `docs/features/AP2.md:33-36` beschreibt weiterhin nur
  den State-Reset, nicht aber den neuen Generationsabbruch und das
  `lastUpdateCheck = 0L` (`:327`). Der "Verifikation"-Teil (`:62-68`) wurde
  aktualisiert; der Umsetzungsteil sollte ergänzt werden.
- **Vorbestehender, nicht vom Fix betroffener Pfad:**
  `SettingsScreen.kt:339` (`Updater.onInstallError = { updateFailed(it) }`) ist
  nicht generationsbasiert geschützt. Er ist in der Root-Installationsroute
  (`Updater.install()` nutzt `pm install -r`) nicht aktiv und führt allenfalls zu
  einer veralteten Fehlermeldung, nicht zu einem Download aus der alten Quelle —
  kein Blocker.

## Evidenz / Grenzen

Gelieferte Check-Ausgaben (nicht von mir nachvollzogen):
`:app:testDebugUnitTest --rerun-tasks` BUILD SUCCESSFUL 11/11 inkl.
`UpdateRepoPrefsTest` 2/2, `:core:test --rerun-tasks` 10/10, kombinierter Lauf
BUILD SUCCESSFUL (nur 1 Task ausgeführt, 76 up-to-date — frische Evidenz kommt
aus den `--rerun-tasks`-Läufen), `:app:compileDebugKotlin` BUILD SUCCESSFUL.
Ich habe keine Tests ausgeführt und nichts geändert (read-only). Release-Builds
bleiben in dieser Sandbox nicht ausführbar (Umweltgrenze); `.gradle-scratch/`
wird laut Coordinator vor dem Commit entfernt. Die UI-Verdrahtung bleibt ein
manueller Geräte-Prüfpunkt (`docs/features/AP2.md:75-79`).

Verdict: PASS
