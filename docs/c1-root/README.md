# Rooting the SKMS 1200 C1 (R818/A133) — files behind a working unit

This folder answers the request in
[Tidusneo/camybrith-cooking#1](https://github.com/Tidusneo/camybrith-cooking/issues/1#issuecomment-7465413313)
for the U-Boot patches, the pyusb unlock script and the `overlay.d` files.

**Device:** Lidl Monsieur Cuisine Smart **SKMS 1200 C1**, Allwinner **R818/A133**,
Android 10 (SDK 29), 32-bit userspace (`armeabi-v7a`), build
`CVTE_V2.7.9_20230613_SW0801K`, serial port `/dev/ttyS2`.

**State reached on 2026-12-05/06:** bootloader unlocked
(`ro.boot.flash.locked=0`, `ro.boot.verifiedbootstate=orange`), Magisk 31.1 in
the boot ramdisk, Wi-Fi ADB on port 5555, original app updated to 2.22.0.1, and
Camybrith 1.5.2 installed as its replacement (same package `app.toque`, so only
one of the two is active at a time).

## What is in here, and what is not

| Requested | Status |
|---|---|
| `overlay.d` files | **Included**, exactly as they went into the boot image (`boot/`). The ADB key is a placeholder — see below. |
| U-Boot patches | **Not ours.** No C1-specific U-Boot change was needed. The unit booted the unmodified Glassworks Aqara S1 Plus build; exact sources, release assets and checksums are in [`uboot-notes.md`](uboot-notes.md). |
| pyusb unlock script | **Included** as [`unlock/stock-oem-unlock.py`](unlock/stock-oem-unlock.py), a cleaned-up version of the unlock call. The file we had prepared lived in `/tmp` and was lost; the unlock itself ran as an inline call of the same transport. [`unlock-notes.md`](unlock-notes.md) has the full procedure and the replies recorded during the working run. |

Everything in `boot/` was run on a real C1. The boot patch script and the
overlay files are the tested ones; the only change is that the hard-coded
Magisk APK path became a required `MAGISK_APK` variable. The unlock script is
the one reconstructed file; its provenance is stated in `unlock-notes.md`.

## Layout

```
boot/
  patch-boot.sh              Magisk-patch a stock boot.img on a Linux host
  overlay.list               mode, ramdisk path, source file
  overlay/
    toque.rc                 init service + Magisk busybox setup
    toque_adb.sh             adb key, TCP 5555, su for uid 2000
    toque_adb_keys.example   placeholder for your own adb public key
unlock/
  stock-oem-unlock.py        `oem unlock` over the Glassworks pyusb transport
uboot-notes.md               which U-Boot, which patches, checksums
unlock-notes.md              unlock procedure, evidence, caveats
```

The files are copied flat into `boot/overlay/` because `patch-boot.sh` copies
that directory; `overlay.list` puts them at these ramdisk paths:

| Source | Ramdisk path | Mode |
|---|---|---|
| `overlay/toque.rc` | `overlay.d/toque.rc` | `0644` |
| `overlay/toque_adb.sh` | `overlay.d/sbin/toque_adb.sh` | `0700` |
| `overlay/toque_adb_keys` | `overlay.d/sbin/toque_adb_keys` | `0600` |
| `magisk-busybox` (extracted from the Magisk APK by the script) | `overlay.d/sbin/magisk-busybox` | `0700` |

## Using the overlay

1. Copy the example key and paste **your own** `~/.android/adbkey.pub`
   (one line):

   ```sh
   cp boot/overlay/toque_adb_keys.example boot/overlay/toque_adb_keys
   vi boot/overlay/toque_adb_keys
   ```

2. Patch your own stock `boot.img` dump (never one from another unit):

   ```sh
   MAGISK_APK=/path/to/Magisk-v31.1.apk \
     boot/patch-boot.sh /path/to/stock-boot.img /path/to/toque-boot.img
   ```

   The script runs Magisk's `boot_patch.sh` with `KEEPVERITY=true`,
   `KEEPFORCEENCRYPT=true` and an **empty** `PREINITDEVICE`. On this ROM the
   pre-init mount is skipped instead of aborting; a `cache` partition exists
   but is not used for it. It then adds `overlay.d` to the ramdisk with
   `magiskboot` and prints the SHA256 of input and output.

3. Flash `toque-boot.img`, set the `vbmeta` flags to `3` if they are not
   already, read both back and compare before rebooting. Our flow flashed and
   verified through U-Boot fastboot from FEL (see `uboot-notes.md`); the stock
   fastboot is the same unconfigured gadget described in `unlock-notes.md`, so
   plan for a read-back either way.

## Why the overlay is needed

- `toque.rc` copies Magisk's busybox to `/data/adb/magisk/busybox` before
  `post-fs-data`. Without that, magiskd logs `Magisk environment incomplete`
  and loads no modules. It also defines a `oneshot` init service that runs
  `toque_adb.sh` at `sys.boot_completed=1` as root (`u:r:su:s0`).
- `toque_adb.sh` appends the key from `overlay.d/sbin/toque_adb_keys` to
  `/data/misc/adb/adb_keys`, sets `service.adb.tcp.port=5555`, restarts `adbd`
  and writes a permanent Magisk `su` policy for UID 2000 (`adb shell`).
  Adjust or delete that last step if you do not want passwordless root over
  ADB.
- TCP ADB on 5555 is convenient on a kitchen appliance and is a deliberate
  trade-off. Do not expose it to an untrusted network. The app-specific su
  grants (Camybrith UIDs) were added later on the device, not in this overlay.

## What we did **not** include

- Device-specific images: `boot.img`, `vbmeta.img`, the full partition dump.
  They identify the unit and are not interchangeable.
- The Magisk APK; use the official v31.1 release.
- A byte-identical copy of the script prepared at the time. It was a throwaway
  in `/tmp` and was never the code that actually ran; `unlock/stock-oem-unlock.py`
  is a cleaned-up version of the call with the same transport and the same
  single command, and `unlock-notes.md` records what the working run printed.
- The second and third Magisk modules used later for the motor
  (`toque_vendor_whitelist`, `toque_rx_stub`) and the backlight
  (`toque_screen_off`); they are unrelated to getting root.

## Verification data from the working unit

| Item | Value |
|---|---|
| Stock boot image | dumped twice over FEL fastboot, compared with `cmp` |
| Boot patch host | Linux x86_64 `magiskboot`, `armeabi-v7a` Magisk payload |
| Magisk | 31.1 (`31.1:MAGISK:R`, versionCode 31100) |
| Result | `su -c id` → `uid=0`, `context=u:r:su:s0`; modules load |
| Unlocked state | `ro.boot.flash.locked=0`, `ro.boot.verifiedbootstate=orange` |
| Unlock reply (recorded) | `oem unlock: OKAY Unlock device successfully!`; `getvar:unlocked` → `not supported`, `secure: yes` |
| Side effect | userdata wiped; Android ran first-boot setup again |

SHA256 of the code files in this folder:

| File | SHA256 |
|---|---|
| `boot/patch-boot.sh` | `163e6c90598363aa1e13b73a4dbd5af068997976df21b67b43ea130dc0b3507c` |
| `boot/overlay.list` | `7bf7fa40167b4a48be5eb1e8100bf472764b4089bfead2b7533bcc557670657a` |
| `boot/overlay/toque.rc` | `f19e70d2a6c5106831be758824d2e99facf08cc1edde028245151f6495519a09` |
| `boot/overlay/toque_adb.sh` | `2217691e877c405399ae13ebefd1885baef8fc3c16aa85cf47e38ed8c623300e` |
| `boot/overlay/toque_adb_keys.example` | `2346b42f5c419a9d8a20ffbfab54b41ee462593e3542312110c90888ad330ea5` |
| `unlock/stock-oem-unlock.py` | `aa6db621a72036fb3bbf97f978393e8069c7e0014d5d5f189efd2c7877d53829` |

`toque.rc`, `toque_adb.sh` and `overlay.list` are byte-identical to the copies
that went into the working boot image. `patch-boot.sh` differs only in the
`MAGISK_APK` default (now a required variable).

## License

The files written by us (`boot/patch-boot.sh`, `boot/overlay/*`,
`unlock/stock-oem-unlock.py`, the two notes) are released under the
repository's MIT license. The referenced U-Boot source and patches remain
GPL-2.0+ from their upstream project; they are linked, not relicensed here.
`unlock/stock-oem-unlock.py` imports Glassworks' `fastboot-usb.py` at runtime
and does not redistribute it.
