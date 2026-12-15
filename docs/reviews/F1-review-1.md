# Review F1 – Version 1.5.5.1 + Release-Gate

## Zusammenfassung

Der geprüfte Patch ist im Worktree inhaltlich exakt umgesetzt: CHANGELOG, `app/build.gradle.kts`, `UpdateTest.kt` und `notes_version.sh` entsprechen den Hunks aus `camybrith-1551-code.patch`; `release.yml`, `pilote/build.gradle.kts` und `Releases.kt` sind unverändert gegenüber der Baseline. Die Versionswerte (82 = prudente, 81 = rapide, `1.5.5.1-*`) sind konsistent, der Workflow-Regex liefert `1.5.5.1`, die neue CHANGELOG-Sektion ist FR+EN vollständig und für `notes_version.sh` lesbar, und die drei neuen Tests sind fachlich korrekt. `.vibe/project.env` entspricht Zeile für Zeile dem tests-1551-Worktree und ist gitignored. Die neuen Release-Artefakte (82/`1.5.5.1-prudente`, `CN=Toque`) sowie die erfolgreichen Release-Builds sind in tests-1551 belegt; die F1-Baseline selbst enthält als letztes App-Release-Artefakt noch 81/`1.5.5.1-rapide`.

Einschränkung: Dieser Review-Session steht kein Shell-Tool zur Verfügung (nur read/grep/glob/execute ohne Dateisystem). `git diff`, Gradle und `bash outils/notes_version.sh` konnte ich daher nicht selbst ausführen; ich habe statisch geprüft und vorhandene Build-Artefakte/Logs ausgewertet.

## Prüfkriterien

| # | Kriterium | Ergebnis | Nachweis |
|---|---|---|---|
| 1 | Patch exakt/vollständig, keine Produktionslogik, keine Workflows, kein `pilote/build.gradle.kts` | PASS | Alle Hunks aus `camybrith-1551-code.patch` finden sich wörtlich in `CHANGELOG.md:5-24`, `app/build.gradle.kts:16-24`, `UpdateTest.kt:146-182`, `notes_version.sh:11`. `release.yml` Worktree vs. Baseline: 83 Zeilen identisch; `pilote/build.gradle.kts` (62 Zeilen) und `core/.../update/Releases.kt` (93 Zeilen) identisch mit der Baseline. Einziger zusätzlicher Inhalt: neu `docs/features/F1.md`, gitignored `.vibe/project.env`, Laufzeitdatei `TICKET-F1.json`. |
| 2 | Versionswerte konsistent, Kommentar, Workflow-Regex | PASS | `app/build.gradle.kts:22-24`: `prudent` → 82/`1.5.5.1-prudente`, sonst 81/`1.5.5.1-rapide`; Kommentar `:16-21` erklärt vierteiliges Schema und Tag `v1.5.5.1`. Regex `release.yml:29` unverändert; auf Zeile 24 matcht `else "` + `\K[0-9.]+` → `1.5.5.1` (bestätigt durch gespeicherten Shell-Output `sh_27ae10b3...out:1-2`). |
| 3 | CHANGELOG 1.5.5.1 vollständig, notes_version lesbar, M0P-Links | PASS | `CHANGELOG.md:5-23` enthält FR-Block (Titel + 3 Punkte), 🇬🇧 Marke und EN-Block (Titel + 3 Punkte). `notes_version.sh:8-14`: awk findet exakt `## 1.5.5.1`, Sektion nicht leer → Exit 0; gespeicherter Lauf belegt `exit=0`, M0P-Links und Sektionsausgabe (`sh_27ae10b3...out:3-25`). |
| 4 | 3 neue Tests fachlich korrekt, kein Workaround | PASS | `UpdateTest.kt:146-182`. `parts()`/`compare()` (`Releases.kt:39-52`) verarbeiten `1.5.5.1` als `[1,5,5,1]` → `isNewer` wahr, Umkehrung falsch; `variantOf` (`:55-56`) erkennt `-prudente`; `parse(json, variant, repo)` (`:67-91`) wählt `-rapide`/`-prudente`, `ours()` akzeptiert nur `M0P`-Links und liefert Pilot-Name/-URL. Reale Funktionen, keine Mocks. Lauf in F1: 13 Tests, 0 Failures (`core/build/test-results/test/TEST-app.toque.core.UpdateTest.xml:2`). |
| 5 | `.vibe/project.env` exakt übernommen, sonst unverändert, gitignored | PASS (mit Einschränkung) | `F1/.vibe/project.env:6` ist zeichengleich mit Ticket und `tests-1551/.vibe/project.env:6`; alle 24 Zeilen beider Dateien sind identisch. `.gitignore:36` enthält `.vibe/`. Ein Vorher-Stand der F1-Datei ist ohne Shell/History nicht prüfbar. |
| 6 | `docs/features/F1.md` beschreibt Change-Set und Verifikation | PASS (mit Hinweis) | `F1.md:14-28` listet die vier gepatchten Dateien mit Werten; `:30-43` die drei Tests; `:45-59` VERIFY_QUICK/PACKAGE/FULL, Regex und notes_version. `.vibe/project.env` wird nur unter Verifikation (`:49-54`), nicht unter „Umsetzung“ erwähnt. |
| 7 | Evidenz-Logs belegen die Checks | PASS (mit Einschränkung) | `camybrith-1551-final-verify.log:116` QUICK `BUILD SUCCESSFUL`, `:482-483` PACKAGE `BUILD SUCCESSFUL`; der RELEASE-Abschnitt endet `:543-554` mit FAILURE „Gradle build daemon has been stopped: stop command received“ – Ursache `gradle --stop`, kein Codefehler. `camybrith-1551-release-verify.log:197-198` RELEASE und `:344-346` RELEASE PRUDENT `BUILD SUCCESSFUL` + `ALL_OK`. Artefakt-Nachweise: 82/`1.5.5.1-prudente` in `tests-1551/app/build/outputs/apk/release/output-metadata.json:14-15`; Signatur `CN=Toque` in `sh_27ae78cf...out:1`. |

## Befunde

**F1-1 (Info) – F1-lokales Release-Artefakt ist die rapide Variante.** `app/build/outputs/apk/release/output-metadata.json:14-15` im F1-Worktree zeigt `versionCode 81` / `1.5.5.1-rapide`. Da `VERIFY_FULL` mit `-Pprudent=true` endet, wäre bei vollständigem F1-Durchlauf dort 82/`1.5.5.1-prudente` zu erwarten. Der prudente Release-Nachweis stammt damit ausschließlich aus tests-1551 (Artefakt und Log). Kein Fehler des Change-Sets, aber die F1-lokale Release-Gate-Evidenz ist nicht vollständig.

**F1-2 (Info) – `final-verify.log` endet mit FAILURE.** Der Eintrag `camybrith-1551-final-verify.log:543-554` stammt von einem `--stop`-Kommando („Daemon is stopping immediately“), nicht von einem Compile-/Testfehler. Er ist kein Widerspruch zu QUICK/PACKAGE SUCCESS; die Release-Builds sind separat in `camybrith-1551-release-verify.log` belegt.

**F1-3 (Info) – Evidence-Logs stammen aus tests-1551.** Beide Logs und die APK-Metadaten referenzieren `camybrith-cooking-tests-1551`, nicht den F1-Worktree. Die F1-Quellen sind identisch; im F1-Worktree selbst belegt nur das UpdateTest-XML (13/13) den Testlauf.

## Optionale Hinweise

- `docs/features/F1.md` könnte `.vibe/project.env` auch im Change-Set-Abschnitt („Umsetzung“) aufführen, nicht nur unter „Verifikation“ (`F1.md:14-28` vs. `:49-54`).
- `UpdateTest.kt:157` verwendet das Literal `"M0P/camybrith-cooking"` statt `Releases.MY_REPO`; bei einer Umbenennung des Repos bräche der Test unnötig.
- Die VersionCodes springen von 80/79 auf 82/81 (+2). Das entspricht exakt dem Ticket und hält prudente > rapide; ein Grund für den Sprung ist im Change-Set nicht dokumentiert.

Verdict: PASS
