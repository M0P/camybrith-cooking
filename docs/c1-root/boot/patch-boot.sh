#!/usr/bin/env bash
# Patch a stock boot.img with Magisk + the Toque root helper, entirely on this Linux host.
# Native x86_64 magiskboot, armeabi-v7a Magisk payload (the C1 userspace is 32-bit).
#
#   patch-boot.sh <stock-boot.img> <out-boot.img>
#
# Nothing is flashed here.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
APK=${MAGISK_APK:?set MAGISK_APK to a Magisk v31.1 APK}
IN=$(readlink -f "${1:?stock boot.img}"); OUT=$(readlink -f "${2:?output boot.img}")
# The C1 has no 'cache' partition (Android 10 dynamic partitions) and /data is plaintext,
# so leave PREINITDEVICE unset: magiskinit then skips the pre-init mount instead of aborting.
PREINITDEVICE=${PREINITDEVICE:-}
PAYLOAD_ABI=armeabi-v7a

[ -s "$APK" ] || { echo "missing Magisk APK: $APK" >&2; exit 1; }
[ "$(head -c 8 "$IN")" = "ANDROID!" ] || { echo "$IN is not an Android boot image" >&2; exit 1; }

W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
unzip -oq "$APK" assets/boot_patch.sh assets/util_functions.sh \
  "lib/x86_64/libmagiskboot.so" "lib/$PAYLOAD_ABI/libmagiskinit.so" \
  "lib/$PAYLOAD_ABI/libmagisk.so" "lib/$PAYLOAD_ABI/libinit-ld.so" \
  "lib/$PAYLOAD_ABI/libbusybox.so" -d "$W/x"
cp "$W/x/assets/boot_patch.sh" "$W/x/assets/util_functions.sh" "$W/"
cp "$W/x/lib/x86_64/libmagiskboot.so" "$W/magiskboot"
for b in magiskinit magisk init-ld; do cp "$W/x/lib/$PAYLOAD_ABI/lib$b.so" "$W/$b"; done
cp "$W/x/lib/$PAYLOAD_ABI/libbusybox.so" "$W/magisk-busybox"
cp "$HERE"/overlay/* "$W/"
cp "$HERE/overlay.list" "$W/"
cp "$IN" "$W/boot.img"
chmod 755 "$W"/*.sh "$W/magiskboot" "$W/magiskinit" "$W/magisk" "$W/init-ld" "$W/magisk-busybox"

# boot_patch.sh outside Android: needs dos2unix on PATH and an OUTFD for ui_print.
mkdir -p "$W/bin"
printf '#!/bin/sh\nexec sed "s/\\r$//"\n' > "$W/bin/dos2unix"; chmod 755 "$W/bin/dos2unix"

( cd "$W" && PATH="$W/bin:$PATH" OUTFD=1 PREINITDEVICE="$PREINITDEVICE" \
    KEEPVERITY=true KEEPFORCEENCRYPT=true sh boot_patch.sh "$W/boot.img" >"$W/patch.log" 2>&1 ) || {
  echo "boot_patch.sh failed:" >&2; tail -30 "$W/patch.log" >&2; exit 1; }
[ -s "$W/new-boot.img" ] || { echo "no new-boot.img"; tail -30 "$W/patch.log" >&2; exit 1; }

# Re-pack with our overlay.d entries (same idea as glassworks patch-ramdisk.sh).
cd "$W"
./magiskboot unpack new-boot.img >/dev/null
set --
while read -r m p f; do
  [ -n "$m" ] || continue
  [ -f "$f" ] || { echo "missing overlay file: $f" >&2; exit 1; }
  set -- "$@" "add $m $p $f"
done < overlay.list
[ $# -gt 0 ] || { echo "overlay.list empty" >&2; exit 1; }
./magiskboot cpio ramdisk.cpio \
  "mkdir 0750 overlay.d" "mkdir 0750 overlay.d/sbin" "$@" >/dev/null
./magiskboot repack new-boot.img "$OUT" >/dev/null
./magiskboot cleanup >/dev/null 2>&1 || true

echo "patched: $OUT ($(wc -c < "$OUT") bytes, original $(wc -c < "$IN"))"
sha256sum "$IN" "$OUT"
