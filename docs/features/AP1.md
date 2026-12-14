# AP1 – Veille sans module Magisk

## Ziel

Der Bildschirm wird nach dem konfigurierten Inaktivitätsintervall (`screenSleepMin`)
nicht mehr durch ein externes Magisk-Modul (`toque_screen_off`) ausgeschaltet. Die App
fordert stattdessen direkt den Android-Sleep an (`input keyevent 223` via `RootShell`).
Panel, Backlight und Composition schaltet Android selbst ab: es wird **nicht** mehr
`dispdbg blank 1` oder irgendwohin unter `/sys/kernel/debug` geschrieben.

## Umsetzung

- `MainActivity.sleepScreen()` ruft den injizierbaren `requestDeviceSleep()`.
  Standard ist `RootShell.run("input keyevent 223", 5000).ok`. Nur bei Erfolg wird
  `sleeping = true` gesetzt und `[veille] écran éteint après <N> min` journalisiert.
  Bei Ablehnung wird `[veille] demande de veille refusée` geloggt und die App bleibt
  wach – es gibt keinen Rückfall auf das alte Fake-Sleep (schwarzes Overlay,
  `screenBrightness = 0`), das den schwarzen Panel-Defekt verursacht hat.
  Im Erfolgsfall gilt weiterhin die Einstellung „Molette pendant la veille"
  (`knobStandby`: veilleuse/eteint); `wakeScreen()` stoppt das Knopflicht beim
  Aufwecken.
- Die Idle-Zeit läuft über `SystemClock.elapsedRealtime()` (`lastActivityUptime`)
  statt über die Wanduhr. Ein NTP-Sprung kann den Timer nicht mehr auslösen.
  `screenSleepMin`, die `keepAwake`-Regel (cuisson / alerte / turbo) und der 10-s-Takt
  bleiben unverändert; die Prüfung ist als `checkSleep()` öffentlich zugänglich.
- `onStop()` weckt nur noch, wenn die App wach ist (`!sleeping`), und bewahrt die
  bisherige Journalzeile `[veille] activité : appli en arrière-plan` sowie den
  `isChangingConfigurations`-Schutz. Während Android schläft, bleibt `sleeping` true.
- `onStart()` ist der verlässliche Wake-Hook: Der Knopfdruck, der Android aufweckt,
  erreicht die Activity nicht. Bei `sleeping` ruft sie `wakeScreen("reprise")` und
  schreibt `[veille] réveil : reprise`. `wakeScreen()` räumt `sleeping`, die
  Knopfbeleuchtung und den Aktivitäts-Zeitstempel auf.

Alle `[veille]`-Journalzeilen bleiben zu Diagnosezwecken erhalten; niemand parst sie.

## Tests

`app/src/test/kotlin/app/toque/VeilleTest.kt` (Robolectric SDK 28, NATIVE-Grafik)
deckt Success/Failure des Sleep-Requests, `onStop()` während Sleep, `onStart()` als
Wake-Hook, elapsedRealtime statt Wanduhr, den 5-Minuten-Timeout und den unveränderten
`onStop()`-Log bei wacher App ab. Der Sleep-Request wird in den Tests injiziert, es
wird nie `su` aufgerufen. `Captures.activity()` macht den `ActivityController`
darüber hinaus als `controller` verfügbar.

## Verifikation

- `./gradlew -Pprudent=true :app:testDebugUnitTest --tests "app.toque.VeilleTest"`
- Bestehende Tests (`./gradlew :app:testDebugUnitTest`) bleiben grün.

Geräteseitige Akzeptanz (nicht in dieser isolierten Arbeitskopie ausführbar):
nach dem Timeout `mWakefulness=Asleep`, GPIO 115 `lo`, `mScreenState=OFF`, kein
`dispdbg`-Write; Knopfdruck führt zu `[veille] réveil : reprise` und normal
gerenderter UI. Das Magisk-Modul `/data/adb/modules/toque_screen_off` wird nicht
neu installiert.
