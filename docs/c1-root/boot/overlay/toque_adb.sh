#!/system/bin/sh
# Runs once per boot as root, from Magisk's overlay.d.
BIN=${0%/*}
KEYS=$BIN/toque_adb_keys
ADB_KEYS=/data/misc/adb/adb_keys
log() { echo "toque_adb: $*" > /dev/kmsg; }

mkdir -p /data/misc/adb
[ -e "$ADB_KEYS" ] || : > "$ADB_KEYS"
if [ -s "$KEYS" ]; then
  while IFS= read -r k; do
    [ -n "$k" ] || continue
    grep -qxF "$k" "$ADB_KEYS" 2>/dev/null || echo "$k" >> "$ADB_KEYS"
  done < "$KEYS"
  chown system:shell "$ADB_KEYS" 2>/dev/null
  chmod 0640 "$ADB_KEYS" 2>/dev/null
  restorecon "$ADB_KEYS" 2>/dev/null
  log "adb key(s) installed"
fi

setprop service.adb.tcp.port 5555
stop adbd 2>/dev/null
start adbd
log "adbd restarted with tcp port 5555"

# Magisk: allow adb's shell user (uid 2000) to run su (policy 2 = allow, until 0 = forever)
"$BIN/magisk" --sqlite "REPLACE INTO policies (uid,policy,until,logging,notification) VALUES(2000,2,0,1,0)" \
  && log "su granted to adb shell" || log "could not write Magisk policy"
