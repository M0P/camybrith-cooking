# Bootloader unlock — procedure and script

**State on the working unit (read back after the unlock):**

```
ro.boot.flash.locked=0
ro.boot.verifiedbootstate=orange
ro.oem_unlock_supported=1
sys.oem_unlock_allowed=1
```

The unlock was done once, on 2026-12-05. The script we had prepared for it
lived in `/tmp` and was lost with the temporary directory; the unlock itself
ran as an inline call of the same transport. The procedure below and the
success line are taken from the session log of that run, and
[`unlock/stock-oem-unlock.py`](unlock/stock-oem-unlock.py) is a cleaned-up,
self-contained version of that call.

## Prerequisites

- **"OEM unlocking"** enabled in Android's developer options. USB debugging is
  on from the factory. Without the switch the bootloader answers
  `FAIL ability is 0. Permission denied for this command!`.
- `pyusb` and a local copy of Glassworks' `fastboot-usb.py`:
  <https://github.com/GlassworksHQ/glassworks/blob/8c556f13b09c7ca79f82c24c714866f266accae9/frames/aqara-s1-plus/tools/fel/fastboot-usb.py>
- A backup of the boot chain. The unlock itself does not flash anything, but
  everything after it does.
- **The unlock wiped userdata on this unit.** After the reboot Android started
  in first-boot setup again; recipes and logins on the device were gone.

## Route into the stock bootloader

The C1's USB port is host-only, and ADB is off in the stock recovery, so the
recovery was reached through the bootloader control block (BCB) in `misc`:

1. RAM-boot Glassworks' U-Boot over FEL and flash `misc` with
   `command = "boot-recovery"`, the rest of the 16 MiB partition as before
   (`status` zero, `recovery` empty so the menu appears instead of a command).
2. `fastboot reboot` from the RAM U-Boot. The stock recovery starts.
3. In the recovery menu, choose **"Reboot to bootloader"** (the unit's touch
   panel works here). The device re-enumerates as `1f3a:1010`, the stock
   Allwinner fastboot.

The platform `fastboot` CLI cannot talk to that gadget; see "Why pyusb" below.

## What the two attempts looked like

First attempt, before the OEM switch was on:

```
getvar:version  -> getvar: FAIL :secure mode,fastboot limited used
getvar:unlocked -> getvar: FAIL :secure mode,fastboot limited used
oem unlock      -> FAIL ability is 0. Permission denied for this command!
```

`flashing get_unlock_ability`, `flashing unlock` and `oem device-info` answer
`FAIL fastboot oem operation fail: unknown cmd`; `oem unlock-go` is gated by the
same ability flag. So: boot stock Android, enable "OEM unlocking", and go back
into the bootloader the same way.

Second attempt, switch on:

```
oem unlock: OKAY Unlock device successfully!
unlocked: not supported
secure: yes
version: 0.5
```

`unlocked: not supported` is expected: this U-Boot does not implement that
`getvar`. The state is visible after boot instead
(`ro.boot.flash.locked=0`, `ro.boot.verifiedbootstate=orange`).

## The script

```sh
pip install pyusb
FASTBOOT_USB=/path/to/fastboot-usb.py python3 unlock/stock-oem-unlock.py unlock
```

`stock-oem-unlock.py` imports `fastboot-usb.py` unchanged and replaces its
command filter with one that additionally allows exactly `oem unlock`
(`getvar`, `boot`, `reboot` stay allowed). Nothing else goes on the wire. It
tries `getvar` for `version`, `secure` and `unlocked`, then sends `oem unlock`
once, prints the reply, waits 3 s and reads `unlocked` and `secure` back. The
reads are informational only — this fastboot refuses `getvar`, so the script
must not depend on them, and it does not.

Modes: `status` (read only), `unlock` (the one destructive command), `reboot`
(leave fastboot).

## Why pyusb instead of `fastboot`

The stock U-Boot gadget does not behave like a normal fastboot device:

- it enumerates **unconfigured**, so the host must send `SET_CONFIGURATION`
  first, which resets the bulk data toggles on both sides;
- on macOS, the platform fastboot clears both pipes on open, the stock gadget
  ignores `CLEAR_FEATURE`, and the next packet can be dropped as a duplicate;
- a lost command hangs, and a lost data packet leaves `download` short of its
  count, so `OKAY` never arrives.

Glassworks' `fastboot-usb.py` implements exactly this transport.

## Verification of the included script

The unit is already unlocked, so the published file could not be re-run
against a locked C1. What was checked on the host, against a stub that behaves
like `fastboot-usb.py` (refuses `getvar`, enforces the command filter):

| Case | Expected | Result |
|---|---|---|
| `status`, `getvar` refused | prints the FAIL text, exit 0 | as expected |
| `unlock`, device accepts | `oem unlock: OKAYUnlock device successfully!`, exit 0 | as expected |
| `unlock`, switch off | `FAIL ability is 0…` plus the hint, exit 1 | as expected |
| `unlock`, no reply | "no reply in 120 s", exit 0 | as expected |
| filter | `flash:*` still refused | as expected |
| wrong/missing `FASTBOOT_USB` | clear error, exit 1 | as expected |

The included script differs from the file written at the time in two ways: that
one took the repo path as a constant, and its `unlock` mode read
`getvar:unlocked` before sending — which would have failed on this unit. The
included version tolerates that and continues, which is what the working inline
call did.

## If it goes wrong

`oem unlock` is destructive and `fastboot-usb.py` can also RAM-boot images. Test
on a unit whose data you can lose, with a verified backup of the boot chain.
The unlock command itself writes no partition. The route to the bootloader does:
it puts the BCB into `misc`, which is restored from the backup afterwards.
