#!/system/bin/sh
# KriZygisk: Safe resetprop for OnePlus (opt-in, OFF by default).
#
#   sh safe-resetprop.sh boot            once per boot, from the service stage (via spoof-props.sh)
#   sh safe-resetprop.sh dry-run         preview per key, never writes
#   sh safe-resetprop.sh apply --confirm explicit manual apply (the switch must be on)
#   sh safe-resetprop.sh status          print the last status snapshot
#
# What it may write is fixed here and nowhere else: a key + exact value allowlist. Nothing is
# read from spoof.prop or any other editable file except the on/off switch, and the switch
# is honoured only as one exact line `safe_resetprop=1` in config.prop. No eval, no `sh -c`,
# no value from a file ever reaches resetprop.
#
# Gates, all fail-closed (zero writes when any of them does not pass):
#   - the switch is on (boot and apply; dry-run previews either way);
#   - at least two read-only system signals agree the device is a OnePlus, none disagrees
#     (an override this script could make is never one of the signals);
#   - sys.boot_completed=1 (the boot run waits a bounded time, then gives up with no writes);
#   - resetprop is present and every value reads back the same through getprop.
# Per key: an absent property is never created (skipped_absent), a correct one is never
# rewritten (already_ok), every write is read back (applied / error).
#
# This is not a root, Zygisk, bootloader or attestation hiding feature. It touches no
# ro.boot.*, verified-boot, vbmeta, warranty, OEM unlock, build identity or persist.* key,
# and never generates a vbmeta digest.

WORK_DIR="${SRP_WORK_DIR:-@WORK_DIRECTORY@}"
CONFIG="$WORK_DIR/config.prop"
STATUS="$WORK_DIR/safe-resetprop.status"
BOOT_MARK="$WORK_DIR/safe-resetprop.boot"
LOCK="$WORK_DIR/safe-resetprop.lock"
BOOT_ID_FILE="${SRP_PROC:-/proc}/sys/kernel/random/boot_id"
BOOT_WAIT_MAX="${SRP_BOOT_WAIT:-120}"
CONFIG_MAX=524288

# The allowlist: key, exact value, and whether the key may only be touched when it exists
# (all of them: an absent key is never created).
ALLOW="ro.debuggable=0 ro.secure=1 ro.adb.secure=1 ro.force.debuggable=0"

ACTION="${1:-status}"

case "$BOOT_WAIT_MAX" in ''|*[!0-9]*) BOOT_WAIT_MAX=120 ;; esac

find_resetprop() {
  if command -v resetprop >/dev/null 2>&1; then RP="resetprop"; RP_SUB=""
  elif [ -x /data/adb/ksu/bin/resetprop ]; then RP="/data/adb/ksu/bin/resetprop"; RP_SUB=""
  elif [ -x /data/adb/ap/bin/resetprop ]; then RP="/data/adb/ap/bin/resetprop"; RP_SUB=""
  elif [ -x /data/adb/magisk/magisk ]; then RP="/data/adb/magisk/magisk"; RP_SUB="resetprop"
  else RP=""; return 1
  fi
  return 0
}

# rp_get KEY -> prints the value; non-zero when the property does not exist.
rp_get() {
  if [ -n "$RP_SUB" ]; then "$RP" "$RP_SUB" "$1" 2>/dev/null; else "$RP" "$1" 2>/dev/null; fi
}
# rp_set KEY VALUE (KEY and VALUE come from $ALLOW only)
rp_set() {
  if [ -n "$RP_SUB" ]; then "$RP" "$RP_SUB" -n "$1" "$2" >/dev/null 2>&1; else "$RP" -n "$1" "$2" >/dev/null 2>&1; fi
}
gp() { getprop "$1" 2>/dev/null; }

# The switch: on only for exactly one `safe_resetprop=` line, equal to 1, in a sane file.
switch_on() {
  [ -f "$CONFIG" ] || return 1
  sz=$(wc -c < "$CONFIG" 2>/dev/null | tr -cd '0-9')
  [ -n "$sz" ] && [ "$sz" -le "$CONFIG_MAX" ] || return 1
  nonul=$(tr -d '\000' < "$CONFIG" | wc -c | tr -cd '0-9')
  [ "$nonul" = "$sz" ] || return 1
  n=$(grep -c '^safe_resetprop=' "$CONFIG" 2>/dev/null)
  [ "$n" = 1 ] || return 1
  grep -qx 'safe_resetprop=1' "$CONFIG"
}

lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# Device gate: prints oneplus | unsupported_device | unknown | conflicting.
device_gate() {
  yes=0; no=0
  for k in ro.product.manufacturer ro.product.brand ro.product.vendor.manufacturer ro.product.vendor.brand; do
    v=$(lc "$(gp "$k")")
    case "$v" in
      '') ;;
      oneplus) yes=$((yes + 1)) ;;
      *) no=$((no + 1)) ;;
    esac
  done
  if [ "$yes" -ge 2 ] && [ "$no" -eq 0 ]; then echo oneplus
  elif [ "$yes" -ge 1 ] && [ "$no" -ge 1 ]; then echo conflicting
  elif [ "$yes" -eq 0 ] && [ "$no" -ge 1 ]; then echo unsupported_device
  else echo unknown
  fi
}

boot_id() { tr -cd '0-9a-f-' < "$BOOT_ID_FILE" 2>/dev/null | cut -c1-40; }

write_status() {
  tmp="$STATUS.tmp.$$"
  {
    echo "schema=1"
    echo "state=$1"
    echo "action=$ACTION"
    echo "device=$DEVICE"
    echo "compat=untested"
    echo "applied=$N_APPLIED"
    echo "already_ok=$N_OK"
    echo "skipped_absent=$N_ABSENT"
    echo "would_set=$N_WOULD"
    echo "errors=$N_ERR"
    echo "legacy_spoof_prop=$LEGACY"
    printf '%s' "$KEYS"
  } > "$tmp" 2>/dev/null && mv -f "$tmp" "$STATUS" 2>/dev/null
  rm -f "$tmp" 2>/dev/null
  chmod 0644 "$STATUS" 2>/dev/null
  return 0
}

N_APPLIED=0; N_OK=0; N_ABSENT=0; N_WOULD=0; N_ERR=0; KEYS=""; DEVICE=unchecked
LEGACY=absent; [ -e "$WORK_DIR/spoof.prop" ] && LEGACY=present_not_applied

finish() { write_status "$1"; release; exit 0; }

release() { [ -n "$HELD" ] && rm -rf "$LOCK" 2>/dev/null; HELD=""; }

acquire() {
  if mkdir "$LOCK" 2>/dev/null; then echo $$ > "$LOCK/pid"; HELD=1; return 0; fi
  old=$(tr -cd '0-9' < "$LOCK/pid" 2>/dev/null)
  if [ -n "$old" ] && [ -d "/proc/$old" ]; then return 1; fi
  rm -rf "$LOCK" 2>/dev/null
  mkdir "$LOCK" 2>/dev/null || return 1
  echo $$ > "$LOCK/pid"; HELD=1; return 0
}

case "$ACTION" in
  status) [ -f "$STATUS" ] && cat "$STATUS"; exit 0 ;;
  boot|dry-run) ;;
  apply) [ "$2" = "--confirm" ] || { echo "apply needs --confirm" >&2; exit 2; } ;;
  *) echo "usage: $0 boot|dry-run|apply --confirm|status" >&2; exit 2 ;;
esac

[ -d "$WORK_DIR" ] || exit 0
HELD=""
acquire || { write_status busy; exit 0; }

# Switch first: an OFF boot run does nothing else at all (no waiting, no reading).
if [ "$ACTION" != dry-run ] && ! switch_on; then finish off; fi

if [ "$ACTION" = boot ]; then
  bid=$(boot_id)
  if [ -n "$bid" ] && [ -f "$BOOT_MARK" ] && [ "$(cat "$BOOT_MARK" 2>/dev/null)" = "$bid" ]; then
    # This boot was handled already (a repeated stage callback): nothing to do.
    release; exit 0
  fi
fi

find_resetprop || finish error_no_resetprop

DEVICE=$(device_gate)
[ "$DEVICE" = oneplus ] || finish "$DEVICE"

waited=0
while [ "$(gp sys.boot_completed)" != 1 ]; do
  if [ "$ACTION" != boot ] || [ "$waited" -ge "$BOOT_WAIT_MAX" ]; then finish waiting_boot; fi
  sleep 1
  waited=$((waited + 1))
done
[ "$ACTION" = boot ] && [ -n "$bid" ] && { echo "$bid" > "$BOOT_MARK" 2>/dev/null; }

for pair in $ALLOW; do
  key=${pair%%=*}; want=${pair#*=}
  if ! cur=$(rp_get "$key"); then
    N_ABSENT=$((N_ABSENT + 1)); KEYS="${KEYS}key.$key=skipped_absent
"; continue
  fi
  # Two readers must agree before anything is decided.
  if [ "$cur" != "$(gp "$key")" ]; then
    N_ERR=$((N_ERR + 1)); KEYS="${KEYS}key.$key=error_read_mismatch
"; continue
  fi
  if [ -z "$cur" ]; then
    N_ABSENT=$((N_ABSENT + 1)); KEYS="${KEYS}key.$key=skipped_absent
"; continue
  fi
  if [ "$cur" = "$want" ]; then
    N_OK=$((N_OK + 1)); KEYS="${KEYS}key.$key=already_ok
"; continue
  fi
  if [ "$ACTION" = dry-run ]; then
    N_WOULD=$((N_WOULD + 1)); KEYS="${KEYS}key.$key=would_set:$want
"; continue
  fi
  if rp_set "$key" "$want" && [ "$(rp_get "$key")" = "$want" ]; then
    N_APPLIED=$((N_APPLIED + 1)); KEYS="${KEYS}key.$key=applied:$want
"
  else
    N_ERR=$((N_ERR + 1)); KEYS="${KEYS}key.$key=error_write
"
  fi
done

if [ "$ACTION" = dry-run ]; then finish dry_run; fi
if [ "$N_ERR" -gt 0 ] && [ "$N_APPLIED" -gt 0 ]; then finish partial; fi
if [ "$N_ERR" -gt 0 ]; then finish error; fi
if [ "$N_APPLIED" -gt 0 ]; then finish applied; fi
finish already_ok
