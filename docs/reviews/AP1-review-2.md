## Nachprüfung AP1 (Fokus: wiederhergestellter `knobStandby`-Block)

### Zusammenfassung
Der monierte Medium-Befund aus dem ersten Review ist behoben. Der `knobStandby`-Block ist ausschließlich im Erfolgszweig von `sleepScreen()` wiederhergestellt; der Fehlerpfad ist unverändert. Alle übrigen Kriterien bleiben erfüllt. **Keine Befunde** (Critical 0, High 0, Medium 0, Minor 0).

### Prüfpunkte

1. **`knobStandby`-Block / Fehlerpfad — PASS**
   - `app/src/main/kotlin/app/toque/ui/MainActivity.kt:104-116`: `when (prefs.knobStandby)` (`:112-115`, `veilleuse → NIGHT_LEVEL`, `eteint → 0`) steht direkt nach `sleeping = true` (`:110`) und dem Log `[veille] écran éteint après …` (`:111`) — also nur im Erfolgszweig.
   - Fehlerpfad `:106-109` unverändert: bei `!requestDeviceSleep()` → Log `[veille] demande de veille refusée`, `return` ohne `sleeping = true`, ohne Helligkeitsänderung und ohne Knopflicht-Aktion. Verhaltensbeweis durch `VeilleTest.demandeRefuseeLaisseEveilleSansFauxSommeil` (`:53-68`): `assertFalse(sleeping)`, kein `écran éteint`, `demande de veille refusée` vorhanden, Brightness unverändert und nicht `0f`.
   - Kein Fallback auf Fake-Sleep: keine Treffer für `sleepView`, `dispdbg`, `lastActivityMs`, `screenBrightness = 0` mehr in `MainActivity.kt`.

2. **Übrige Kriterien — PASS**
   - Android-Sleep: `requestDeviceSleep` (`:70`) mit `RootShell.run("input keyevent 223", 5000).ok`, injizierbar; `sleepScreen()` ruft genau einmal (Test `:41-50` prüft `calls == 1`).
   - Monotone Uhr: `SystemClock.elapsedRealtime()` in Initialisierung (`:71`), `keepAwake` (`:92`), `noteActivity()` (`:97`) und Timer (`:93`); Tests `:98-117` (Wallclock-Sprung) und `:120-132` (5 Minuten) decken das ab.
   - Lifecycle: `onStart()` ruft `if (sleeping) wakeScreen("reprise")` (`:319`); `onStop()` nutzt `if (!sleeping && !isChangingConfigurations) wakeScreen("appli en arrière-plan")` (`:386`). Tests `:71-95` und `:135-144`.
   - Journalzeilen: `[veille] écran éteint après …`, `[veille] réveil : reprise`, `[veille] activité : …`, `[veille] demande de veille refusée` alle vorhanden und in Tests assertiert.
   - 7 Tests in `VeilleTest.kt` (`:40, 52, 70, 83, 97, 119, 134`), `Captures.kt:39/49-50` stellt `controller` bereit.
   - Keine neuen Dependencies / Manifest-Änderungen: `app/build.gradle.kts` und `app/src/main/AndroidManifest.xml` sind identisch zur Baseline.

3. **Dokumentation — PASS**
   - `docs/features/AP1.md:19-21` (neue Datei gegenüber Baseline) erwähnt explizit „Molette pendant la veille" / `knobStandby` (veilleuse/eteint) im Erfolgsfall sowie `wakeScreen()`-Stop des Knopflichts. Konsistent mit Code und `wakeScreen()`.

4. **Neue Probleme durch die Wiederherstellung — keine**
   - `KnobLight.stop()` bleibt in `wakeScreen()` erhalten (`MainActivity.kt:130`). `KnobLight.start()`/`stop()` sind über `dimmed` abgesichert (`KnobLight.kt:48-58`), daher kein doppelter Start und saubere Rücksetzung beim Aufwecken. `onStart()` ruft `wakeScreen()` vor `refreshKnob()` (`:319` vor `:327`), sodass das Nachtlicht nicht durch die Farbanzeige überschrieben wird.

### Verifikationsnachweis / Grenzen
Übernommene (nicht von mir erneut ausgeführte) Check-Ergebnisse: `:app:testDebugUnitTest --tests app.toque.VeilleTest -Pprudent=true` Exit 0, 7/0/0; vollständige `:app:testDebugUnitTest` Exit 0 (CapturesInterface 2/0/0, VeilleTest 7/0/0); `:core:test`, `:editeur:jvmTest`, `assembleRelease` (prudent) und `check -x :editeur:kotlinNodeJsSetup` bereits Exit 0 — vom Knopflicht-Block nicht berührt.

Einschränkung: In dieser Review-Session standen keine Git-Befehle zur Verfügung; der Change Set wurde daher gegen die Baseline-Kopie des Startzustands (`<worktree>-baseline`) sowie durch direkte Dateilesung geprüft, nicht per `git diff 6d43e8f`. Die Check-Ergebnisse wurden als gegeben übernommen und nicht selbst nachgeführt.

Verdict: PASS
