## Code-Review AP1 – Unabhängige Prüfung (Runde 1)

**Zusammenfassung:** Der vollständige Change-Set (4 Dateien) wurde zeilenweise gegen die Ausgangsversion geprüft. Alle sieben Prüfkriterien sind im Wesentlichen erfüllt und durch Tests abgedeckt. Ein Befund mittlerer Schwere (Regressionsrisiko im Knopflicht) sowie zwei nicht-blockierende Hinweise bleiben.

**Befunde:** Critical 0 · High 0 · Medium 1 · Minor 2

### Prüfkriterien

| # | Kriterium | Status | Nachweis |
|---|---|---|---|
| 1 | Sleep via Android, injizierbar, kein Fake-Sleep | **PASS** | `MainActivity.kt:70` (`var requestDeviceSleep = { RootShell.run("input keyevent 223", 5000).ok }`), `:104-112` (nur bei Erfolg `sleeping=true` + Log; Fehler → `demande de veille refusée`, kein Fallback). `RootShell.Result.ok` := `code == 0` (`RootSerial.kt:10-12`). Kein `dispdbg`, `/sys/kernel/debug`, Journal-Coupling, Watchdog oder disable-Marker im Änderungsset (Repo-weite Suche). *Abstriche siehe Befund 1.* |
| 2 | Monotone Zeit | **PASS** | Import `:8`; Initializer `:71`, `keepAwake` `:92`, `noteActivity` `:97`, `checkSleep` `:93` alles `SystemClock.elapsedRealtime()`. Die weiteren `currentTimeMillis()`-Aufrufe (`:119` Log-Drosselung, `:267-268` Update-Check, `:537` Knob-Debounce) gehören nicht zum Idle-Timer. |
| 3 | `onStop()` | **PASS** | `MainActivity.kt:382`: `if (!sleeping && !isChangingConfigurations) wakeScreen("appli en arrière-plan")`. |
| 4 | `onStart()` | **PASS** | `MainActivity.kt:310-315`: `preparing`-Early-Return, dann `super.onStart()`, dann `if (sleeping) wakeScreen("reprise")`. |
| 5 | Journalzeilen | **PASS** | `MainActivity.kt:111` (`écran éteint après N min`), `:122` (`réveil : …` / `activité : …`). `Logbook.kt:26` erzeugt das Präfix `[veille]`. Alle drei Zeilen werden in `VeilleTest.kt:49,94,143` explizit behauptet. |
| 6 | Tests (7 Fälle, Injektion, Captures) | **PASS** | `VeilleTest.kt:40,52,70,83,97,119,134` = genau 7 Fälle, 1:1 zur Ticketliste. Jeder Test setzt `requestDeviceSleep` über `activityWithSleep` (`:30-38`), nie `su`. `Captures.kt:39,49` exponiert `controller` ohne Verhaltensänderung für bestehende Aufrufer. Keine neue Dependency (Robolectric 4.14.1 unverändert), kein Manifest-Touch. |
| 7 | Doku | **PASS** | `docs/features/AP1.md:13-29` beschreibt genau die implementierte Logik (inkl. Fehlerpfad, elapsedRealtime, onStop/onStart, `[veille]`-Zeilen); `:42-51` nennt die passenden Checks und grenzt Hardwareprüfung korrekt ab. |

### Erforderliche Korrektur

**Medium – `app/src/main/kotlin/app/toque/ui/MainActivity.kt:104-112` (`sleepScreen()`):** Beim Ersetzen des Fake-Sleep-Blocks wurde auch die Knopflicht-Steuerung entfernt, die im Baseline (Zeilen 96-99) im Erfolgsfall lief:

```kotlin
when (prefs.knobStandby) {
    "veilleuse" -> KnobLight.start(KnobLight.NIGHT_LEVEL)
    "eteint" -> KnobLight.start(0)
}
```

*Folge:* Die Einstellung „Molette pendant la veille" ist weiterhin in der UI sichtbar (`SettingsScreen.kt:118-122`) und in `Prefs.kt:180-183` gespeichert, wird aber nirgends mehr angewendet (Repo-weite Suche nach `knobStandby` findet nur Prefs + Settings). Der Ring bleibt während des Android-Sleeps in seiner letzten Farbe/Intensität leuchten; die Option „Éteinte" ist funktionslos. Das betrifft genau die „veille"-Funktion, die dieses Ticket ändert.

*Korrektur:* Den `when (prefs.knobStandby)`-Block im Erfolgszweig von `sleepScreen()` wiederherstellen. `wakeScreen()` ruft bereits `KnobLight.stop()` (`MainActivity.kt:126`), der Fortsetzungsweg bleibt also intakt. Alternativ die Einstellung aus UI/Prefs entfernen – dann aber bewusst und dokumentiert.

### Optionale Hinweise (nicht blockierend)

- **Minor – `MainActivity.kt:88-94,104-112`:** `checkSleep()` läuft über den Main-Handler; der Default-`requestDeviceSleep()` ruft `RootShell.run(..., 5000)` synchron auf und blockiert damit den UI-Thread bis zu 5 s (potenzieller ANR). Vorschlag: Sleep-Request auf einen Hintergrundthread verlagern, Callback auf `main` zurückposten – bei unverändertem Default-Ausdruck.
- **Minor – `MainActivity.kt:106-109`:** Im Fehlerfall wird `lastActivityUptime` nicht aufgefrischt, daher ruft `checkSleep()` alle 10 s erneut `requestDeviceSleep()` auf und schreibt erneut `[veille] demande de veille refusée`. Auf Geräten ohne Root führt das zu Dauer-Root-Aufrufen und Journal-Spam. Vorschlag: Timestamp zurücksetzen oder Backoff.

### Prüfumfang / Grenzen

- `git diff`/Shell waren in dieser Subagent-Sitzung berechtigungsseitig verweigert. Der Change-Set wurde stattdessen aus der vom Orchestrator genannten Dateiliste und dem zeilenweisen Vergleich mit `<worktree>-baseline` (Commit-Ausgangszustand, ohne `.git`) rekonstruiert; beide geänderten Bestandsdateien und beide neuen Dateien wurden vollständig gelesen. Es wurde **kein** `git diff` ausgeführt.
- Ich habe **keine** Tests ausgeführt (read-only). Die Exit-0-Ergebnisse (VeilleTest 7/7, `:app:testDebugUnitTest` Captures 2/2, `:core:test`, `:editeur:jvmTest`, beide `assembleRelease`, `check -x :editeur:kotlinNodeJsSetup`) sind als vom Orchestrator gegebene Werte übernommen, nicht selbst verifiziert.
- Geräteseitige Kriterien (`mWakefulness=Asleep`, GPIO 115 `lo`, `mScreenState=OFF`, kein Modul) sind in dieser Arbeitskopie nicht prüfbar und werden in `AP1.md:47-51` zutreffend als Geräteakzeptanz ausgewiesen.

Verdict: CHANGES REQUIRED
