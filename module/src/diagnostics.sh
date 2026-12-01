#!/system/bin/sh
# KriZygisk diagnostics.
#
#   diagnostics.sh capture         post-fs-data: keep evidence of the previous boot when it
#                                  ended badly (did not complete, or Zygote/system_server crashed)
#   diagnostics.sh boot-completed  mark this boot as completed
#   diagnostics.sh guard           post-fs-data, after capture: exit 0 when this boot must run
#                                  without Zygisk (boot guard / safe mode), 1 otherwise
#   diagnostics.sh safe-now        exit 0 when this boot runs in safe mode (later boot stages)
#   diagnostics.sh guard-clear     leave safe mode; KriZygisk starts again after a reboot
#   diagnostics.sh status          human-readable status (the Action button)
#   diagnostics.sh export          build a report archive in /sdcard/Download (on request only)
#
# Everything stays under /data/adb/krizygisk/diag (root only, 0700). Nothing runs in the
# background and nothing is sent anywhere. Previous-boot evidence keeps only tombstones of
# Zygote and system_server, never those of other apps. config.prop is exported without the
# exclusion list (package names).

# The KZ_* overrides exist for the host tests (module/test/diagnostics/run.sh) only.
WORK_DIR="${KZ_WORK_DIR:-@WORK_DIRECTORY@}"
DIAG_ROOT="${KZ_DIAG_ROOT:-/data/adb/krizygisk}"
DIAG="$DIAG_ROOT/diag"
TOMBSTONES="${KZ_TOMBSTONES:-/data/tombstones}"
PSTORE="${KZ_PSTORE:-/sys/fs/pstore}"
BOOT_ID_FILE="${KZ_BOOT_ID_FILE:-/proc/sys/kernel/random/boot_id}"
MODULES_DIR="${KZ_MODULES_DIR:-/data/adb/modules}"
DOWNLOAD_DIR="${KZ_DOWNLOAD_DIR:-/sdcard/Download}"
STATE="$DIAG/boot.state"
PREV="$DIAG/prev_boot"
MAX_PSTORE_BYTES=2097152
# Boot guard: after this many boots in a row that ran KriZygisk and never completed, the next
# boot starts without Zygisk (safe mode) and stays so until the user tries again or reinstalls.
# It acts before the root manager's own bootloop protection disables the whole module, keeps
# the evidence of the failed boots and says why. boot_guard=0 in config.prop turns it off.
SAFE="$DIAG_ROOT/safe_mode"
GUARD_LIMIT=2
MODULE_PROP="${KZ_MODULE_PROP:-${0%/*}/module.prop}"

boot_id() { cat "$BOOT_ID_FILE" 2>/dev/null; }

prepare() {
  mkdir -p "$DIAG" || return 1
  chmod 0700 "$DIAG_ROOT" "$DIAG" 2>/dev/null
  return 0
}

state_get() { sed -n "s/^$1=//p" "$STATE" 2>/dev/null | head -n1; }

# Tombstones of Zygote / system_server written after the previous boot started.
zygote_tombstones() {
  [ -f "$STATE" ] || return 0
  for t in "$TOMBSTONES"/tombstone_[0-9]*; do
    case "$t" in *.pb) continue ;; esac
    [ -f "$t" ] || continue
    [ -n "$(find "$t" -prune -newer "$STATE" 2>/dev/null)" ] || continue
    if grep -qE '>>> (zygote|zygote64|system_server) <<<' "$t" 2>/dev/null; then
      echo "$t"
    fi
  done
}

write_state() {
  { echo "boot_id=$1"; echo "completed=$2"; echo "failed=$3"; echo "active=$4"; } > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
}

capture() {
  prepare || return 0
  now_id=$(boot_id)
  prev_id=$(state_get boot_id)
  failed=$(state_get failed)
  case "$failed" in ''|*[!0-9]*) failed=0 ;; esac
  if [ "$prev_id" = "$now_id" ]; then
    return 0
  fi
  if [ -n "$prev_id" ]; then
    completed=$(state_get completed)
    # Only boots that ran KriZygisk count against it; a safe-mode boot that also failed is
    # not its doing.
    if [ "$completed" = "1" ]; then
      failed=0
    elif [ "$(state_get active)" != "0" ]; then
      failed=$((failed + 1))
    fi
    tombs=$(zygote_tombstones)
    if [ "$completed" != "1" ] || [ -n "$tombs" ]; then
      rm -rf "$PREV.new" && mkdir -p "$PREV.new"
      {
        echo "boot_id=$prev_id"
        echo "completed=${completed:-0}"
        echo "captured_at=$(date +%s)"
      } > "$PREV.new/summary.txt"
      for t in $tombs; do
        cp "$t" "$PREV.new/" 2>/dev/null
      done
      if [ "$completed" != "1" ]; then
        for p in "$PSTORE"/console-ramoops* "$PSTORE"/pmsg-ramoops*; do
          [ -f "$p" ] && head -c "$MAX_PSTORE_BYTES" "$p" > "$PREV.new/${p##*/}" 2>/dev/null
        done
      fi
      rm -rf "$PREV" && mv "$PREV.new" "$PREV"
      chmod -R go-rwx "$PREV" 2>/dev/null
    fi
  fi
  write_state "$now_id" 0 "$failed" 1
}

boot_completed() {
  prepare || return 0
  [ "$(state_get boot_id)" = "$(boot_id)" ] || return 0
  write_state "$(boot_id)" 1 0 "$(state_get active)"
}

guard_status() {
  { echo "schema=1"; echo "state=$1"; echo "failed_boots=$2"; echo "limit=$GUARD_LIMIT"; } > "$WORK_DIR/boot_guard.status.tmp" 2>/dev/null \
    && mv "$WORK_DIR/boot_guard.status.tmp" "$WORK_DIR/boot_guard.status" 2>/dev/null
}

# The card and the runtime status say safe mode until the monitor writes them again. The block
# names Monitor so the monitor's parser strips it on the next normal start.
mark_safe() {
  card="[🟠 KriZygisk · 🛰️ Monitor ⏸ · 🛟 Safe mode: $1 boots did not complete]"
  if [ -f "$MODULE_PROP" ]; then
    sed "s/^description=.*/description=$card/" "$MODULE_PROP" > "$MODULE_PROP.tmp" 2>/dev/null \
      && cat "$MODULE_PROP.tmp" > "$MODULE_PROP"
    rm -f "$MODULE_PROP.tmp"
  fi
  rp="$WORK_DIR/module.prop"
  if [ -f "$rp" ]; then
    sed -e "s/^description=.*/description=$card/" -e 's/^monitor_status=.*/monitor_status=stopped/' \
        -e 's/^\(zygote_[a-z0-9_]*_status\)=.*/\1=not_injected/' -e 's/^\(daemon_[a-z0-9_]*_status\)=.*/\1=stopped/' \
        "$rp" > "$rp.tmp" 2>/dev/null && mv "$rp.tmp" "$rp"
  fi
}

guard() {
  prepare || return 1
  [ "$(state_get boot_id)" = "$(boot_id)" ] || return 1
  failed=$(state_get failed)
  case "$failed" in ''|*[!0-9]*) failed=0 ;; esac
  if [ ! -f "$SAFE" ]; then
    if grep -qx 'boot_guard=0' "$WORK_DIR/config.prop" 2>/dev/null || [ "$failed" -lt "$GUARD_LIMIT" ]; then
      guard_status armed "$failed"
      return 1
    fi
    { echo "failed_boots=$failed"; echo "since=$(date +%s)"; } > "$SAFE"
  fi
  n=$(sed -n 's/^failed_boots=//p' "$SAFE" 2>/dev/null | head -n1)
  write_state "$(boot_id)" 0 "$failed" 0
  guard_status safe "${n:-$failed}"
  mark_safe "${n:-$failed}"
  return 0
}

safe_now() {
  [ "$(state_get boot_id)" = "$(boot_id)" ] && [ "$(state_get active)" = "0" ]
}

guard_clear() {
  prepare || return 1
  rm -f "$SAFE"
  if [ -f "$STATE" ]; then
    write_state "$(state_get boot_id)" "$(state_get completed)" 0 "$(state_get active)"
  fi
  guard_status armed 0
  echo "Safe mode cleared: KriZygisk starts again after the next reboot."
}

value() { sed -n "s/^$2=//p" "$1" 2>/dev/null | head -n1; }

status() {
  echo "KriZygisk $(sed -n 's/^version=//p' "${0%/*}/module.prop" 2>/dev/null)"
  desc=$(sed -n 's/^description=//p' "$WORK_DIR/module.prop" 2>/dev/null)
  [ -n "$desc" ] && echo "$desc"
  echo
  if [ -f "$SAFE" ]; then
    n=$(sed -n 's/^failed_boots=//p' "$SAFE" 2>/dev/null | head -n1)
    echo "SAFE MODE: Zygisk is off because ${n:-$GUARD_LIMIT} boots in a row did not complete."
    echo "The evidence is kept (export a report). To try again: WebUI > Try again, or"
    echo "reinstall KriZygisk, then reboot."
    echo
  fi
  mm=$(cat "$WORK_DIR/monitor_mode" 2>/dev/null)
  [ -n "$mm" ] && echo "Zygote caught by: $mm"
  kh="$WORK_DIR/kernel_hiding.status"
  if [ -f "$kh" ]; then
    owner=$(value "$kh" unmount_owner)
    ver=$(value "$kh" susfs_version)
    echo "Unmounting: $owner${ver:+ (SUSFS $ver)}"
  fi
  cp="$WORK_DIR/crash_protection.status"
  if [ "$(value "$cp" enabled)" = "0" ]; then
    echo "Crash protection: off"
  else
    sus=$(sed -n 's/^suspended=//p' "$cp" 2>/dev/null | tr '\n' ' ')
    echo "Crash protection: on${sus:+, suspended until reboot: $sus}"
  fi
  ms="$WORK_DIR/modules.status"
  if [ -f "$ms" ]; then
    echo
    echo "Modules ($(value "$ms" reporter)):"
    sed -n 's/^module=\(.*\)|\(.*\)$/  \1: \2/p' "$ms"
  fi
  if [ -f "$PREV/summary.txt" ]; then
    echo
    n=0
    for f in "$PREV"/*; do
      [ -f "$f" ] && [ "${f##*/}" != summary.txt ] && n=$((n + 1))
    done
    echo "Previous boot evidence kept: $n file(s), completed=$(value "$PREV/summary.txt" completed)"
  fi
  echo
  echo "Recent log:"
  recent=$(logcat -d -v brief -t 3000 2>/dev/null | grep -iE 'zygisk' | tail -n 20)
  if [ -n "$recent" ]; then
    echo "$recent"
  else
    # KriZygisk logs at boot and on events only, so a log buffer that has turned over since
    # holds none of its lines. Say so instead of printing an empty section.
    echo "  (no KriZygisk lines left in the log buffer; it has turned over since boot."
    echo "   'Log to dmesg' keeps the key events in the kernel log.)"
  fi
  kernel=$(dmesg 2>/dev/null | grep 'krizygisk: ' | tail -n 10)
  if [ -n "$kernel" ]; then
    echo
    echo "Kernel log (key events):"
    echo "$kernel"
  fi
}

export_report() {
  prepare || exit 1
  stamp=$(date +%Y%m%d-%H%M%S)
  dest_dir="$DOWNLOAD_DIR"
  [ -d "$dest_dir" ] || dest_dir=/data/media/0/Download
  out="$dest_dir/KriZygisk-report-$stamp.tar.gz"
  tmp="$DIAG/report-$stamp"
  rm -rf "$tmp" && mkdir -p "$tmp" || exit 1
  status > "$tmp/status.txt" 2>&1
  for f in kernel_hiding.status crash_protection.status modules.status watcher.status safe-resetprop.status module.prop zn_modules_state monitor_mode boot_guard.status; do
    [ -f "$WORK_DIR/$f" ] && cp "$WORK_DIR/$f" "$tmp/" 2>/dev/null
  done
  grep -v '^exclude_apps=' "$WORK_DIR/config.prop" > "$tmp/config.prop" 2>/dev/null
  for d in "$MODULES_DIR"/*; do
    [ -d "$d/zygisk" ] || [ -f "$d/zn_modules.txt" ] || continue
    st=enabled
    [ -f "$d/disable" ] && st=disabled
    echo "${d##*/} $st"
  done > "$tmp/zygisk-modules.txt"
  {
    echo "android=$(getprop ro.build.version.release) sdk=$(getprop ro.build.version.sdk)"
    echo "kernel=$(uname -r)"
    echo "abi=$(getprop ro.product.cpu.abi)"
  } > "$tmp/system.txt"
  logcat -d -v threadtime -t 20000 2>/dev/null | grep -iE 'zygisk' | tail -n 1000 > "$tmp/logcat.txt"
  # Key events mirrored with 'Log to dmesg' outlive the log buffer; only KriZygisk's own lines.
  dmesg 2>/dev/null | grep 'krizygisk: ' | tail -n 200 > "$tmp/dmesg.txt"
  [ -s "$tmp/dmesg.txt" ] || rm -f "$tmp/dmesg.txt"
  [ -d "$PREV" ] && cp -r "$PREV" "$tmp/prev_boot" 2>/dev/null
  if tar -czf "$out" -C "$DIAG" "report-$stamp" 2>/dev/null; then
    rm -rf "$tmp"
    echo "$out"
  else
    rm -rf "$tmp"
    exit 1
  fi
}

case "$1" in
  capture) capture ;;
  boot-completed) boot_completed ;;
  status) status ;;
  export) export_report ;;
  guard) guard ;;
  safe-now) safe_now ;;
  guard-clear) guard_clear ;;
  *) echo "usage: diagnostics.sh capture|boot-completed|guard|safe-now|guard-clear|status|export" >&2; exit 2 ;;
esac
