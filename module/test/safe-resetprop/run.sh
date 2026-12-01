#!/bin/sh
# Host tests for module/src/safe-resetprop.sh with a journaling mock resetprop/getprop.
# shellcheck disable=SC2015  # "ok ... || bad ...": ok() and bad() always succeed
# Every read and write the script makes is logged; the assertions are on that journal.
# Usage: sh module/test/safe-resetprop/run.sh [shell]   (default: sh; mksh/dash/bash work)
set -u
HERE=$(CDPATH="" cd -- "$(dirname -- "$0")" && pwd)
SCRIPT="$HERE/../../src/safe-resetprop.sh"
SHELL_UNDER_TEST="${1:-sh}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0
ok() { PASS=$((PASS + 1)); echo "PASS $*"; }
bad() { FAIL=$((FAIL + 1)); echo "FAIL $*"; }

mkdir -p "$T/bin"
# props db: one "key=value" per line. The mock never evaluates a value.
cat > "$T/bin/resetprop" <<'EOF'
#!/bin/sh
DB="$MOCK_DB"; LOG="$MOCK_LOG"
if [ "${1:-}" = -n ]; then
  echo "WRITE $2=$3" >> "$LOG"
  [ -n "${MOCK_FAIL_WRITE:-}" ] && exit 1
  [ -n "${MOCK_WRITE_NOOP:-}" ] && exit 0
  grep -v "^$2=" "$DB" > "$DB.n" 2>/dev/null; printf '%s=%s\n' "$2" "$3" >> "$DB.n"; mv "$DB.n" "$DB"
  exit 0
fi
echo "READ $1" >> "$LOG"
line=$(grep -m1 "^$1=" "$DB") || exit 1
printf '%s\n' "${line#*=}"
EOF
cat > "$T/bin/getprop" <<'EOF'
#!/bin/sh
line=$(grep -m1 "^$1=" "$MOCK_DB") || { echo; exit 0; }
v="${line#*=}"
[ -n "${MOCK_MISMATCH_KEY:-}" ] && [ "$1" = "$MOCK_MISMATCH_KEY" ] && v="x$v"
printf '%s\n' "$v"
EOF
chmod 755 "$T/bin/resetprop" "$T/bin/getprop"

ONEPLUS="ro.product.manufacturer=OnePlus
ro.product.brand=OnePlus
ro.product.vendor.manufacturer=OnePlus
ro.product.vendor.brand=OnePlus
sys.boot_completed=1"

# setup NAME DEVICE_PROPS EXTRA_PROPS CONFIG_TEXT
setup() {
  C="$T/$1"; rm -rf "$C"; mkdir -p "$C/work" "$C/proc/sys/kernel/random"
  echo "11111111-2222-3333-4444-555555555555" > "$C/proc/sys/kernel/random/boot_id"
  printf '%s\n%s\n' "$2" "$3" > "$C/db"
  printf '%s' "$4" > "$C/work/config.prop"
  : > "$C/log"
}
run() {  # ACTION [ARG] - env MOCK_* passed through
  MOCK_DB="$C/db" MOCK_LOG="$C/log" SRP_WORK_DIR="$C/work" SRP_PROC="$C/proc" SRP_BOOT_WAIT="${SRP_BOOT_WAIT:-2}" \
    PATH="$T/bin:$PATH" "$SHELL_UNDER_TEST" "$SCRIPT" "$@" > "$C/out" 2>&1
}
st() { sed -n "s/^$1=//p" "$C/work/safe-resetprop.status" 2>/dev/null; }
writes() { grep -c '^WRITE' "$C/log"; }
FORBIDDEN_RE='WRITE (ro\.boot\.|ro\.vendor\.boot\.|vendor\.boot\.|ro\.bootmode|ro\.build\.|ro\.oem_unlock|sys\.oem_unlock|ro\.is_ever_orange|ro\.secureboot|persist\.|ro\.product\.|ro\.serialno|ro\.warranty|ro\.vendor\.warranty)'
DEBUG_PROPS="ro.debuggable=1
ro.secure=0
ro.adb.secure=0
ro.force.debuggable=1"

# 1. Supported OnePlus: only the exact allowlisted pairs are written.
setup t1 "$ONEPLUS" "$DEBUG_PROPS" "safe_resetprop=1
"
run boot
w=$(grep '^WRITE' "$C/log" | sort | tr '\n' ' ')
[ "$w" = "WRITE ro.adb.secure=1 WRITE ro.debuggable=0 WRITE ro.force.debuggable=0 WRITE ro.secure=1 " ] && [ "$(st state)" = applied ] && [ "$(st applied)" = 4 ] \
  && ok "1 OnePlus: exactly the four allowlisted pairs, read back, state=applied" || bad "1 writes=[$w] state=$(st state)"

# 2. Non-OnePlus, unknown and conflicting identities: zero writes.
for case in "samsung|ro.product.manufacturer=samsung
ro.product.brand=samsung
sys.boot_completed=1|unsupported_device" "unknown|sys.boot_completed=1|unknown" \
  "conflict|ro.product.manufacturer=OnePlus
ro.product.brand=OnePlus
ro.product.vendor.manufacturer=Xiaomi
sys.boot_completed=1|conflicting" "one-signal|ro.product.brand=OnePlus
sys.boot_completed=1|unknown"; do
  name=${case%%|*}; rest=${case#*|}; props=${rest%|*}; want=${rest##*|}
  setup "t2$name" "$props" "$DEBUG_PROPS" "safe_resetprop=1
"
  run boot
  [ "$(writes)" = 0 ] && [ "$(st state)" = "$want" ] && ok "2 $name: zero writes, state=$want" || bad "2 $name writes=$(writes) state=$(st state)"
done

# 3. Every forbidden class, offered through the legacy spoof.prop and config.prop: zero writes.
setup t3 "$ONEPLUS" "ro.debuggable=0
ro.secure=1
ro.adb.secure=1
ro.boot.verifiedbootstate=orange
ro.boot.vbmeta.device_state=unlocked
ro.boot.flash.locked=0
ro.build.type=userdebug
ro.build.tags=test-keys
ro.is_ever_orange=1
sys.oem_unlock_allowed=1
persist.sys.usb.config=adb
ro.boot.vbmeta.digest=" "safe_resetprop=1
ro.boot.verifiedbootstate=green
ro.build.type=user
persist.sys.x=1
"
cat > "$C/work/spoof.prop" <<'EOF'
ro.boot.vbmeta.device_state=locked
ro.boot.verifiedbootstate=green
ro.boot.flash.locked=1
ro.build.type=user
ro.build.tags=release-keys
ro.is_ever_orange=0
sys.oem_unlock_allowed=0
ro.oem_unlock_supported=0
persist.sys.x=1
ro.product.model=Pixel
EOF
run boot
if grep -Eq "$FORBIDDEN_RE" "$C/log"; then bad "3 a forbidden key was written: $(grep -E "$FORBIDDEN_RE" "$C/log" | head -1)"
elif [ "$(writes)" = 0 ] && [ "$(st state)" = already_ok ] && [ "$(st legacy_spoof_prop)" = present_not_applied ]; then
  ok "3 forbidden classes via legacy spoof.prop/config.prop: zero writes, no vbmeta digest, legacy reported not applied"
else bad "3 writes=$(writes) state=$(st state)"; fi
grep -q 'vbmeta' "$C/log" && bad "3 vbmeta touched" || ok "3 vbmeta never read or written"

# 4. An absent property is never created; a correct one is never rewritten.
setup t4 "$ONEPLUS" "ro.debuggable=0
ro.secure=1
ro.adb.secure=0" "safe_resetprop=1
"
run boot
w=$(grep '^WRITE' "$C/log" | tr '\n' ' ')
[ "$w" = "WRITE ro.adb.secure=1 " ] && [ "$(sed -n 's/^key.ro.force.debuggable=//p' "$C/work/safe-resetprop.status")" = skipped_absent ] \
  && [ "$(st already_ok)" = 2 ] && [ "$(st applied)" = 1 ] && ok "4 absent key not created, correct keys not rewritten" || bad "4 writes=[$w] $(cat "$C/work/safe-resetprop.status")"

# 5. Missing/failing resetprop, read mismatch, write-back mismatch.
setup t5a "$ONEPLUS" "$DEBUG_PROPS" "safe_resetprop=1
"
mkdir -p "$T/bin-norp"; cp "$T/bin/getprop" "$T/bin-norp/getprop"
MOCK_DB="$C/db" MOCK_LOG="$C/log" SRP_WORK_DIR="$C/work" SRP_PROC="$C/proc" SRP_BOOT_WAIT=1 PATH="$T/bin-norp:/usr/bin:/bin" \
  "$SHELL_UNDER_TEST" "$SCRIPT" boot >/dev/null 2>&1 || true
[ "$(st state)" = error_no_resetprop ] && [ "$(writes)" = 0 ] && ok "5a no resetprop: error_no_resetprop, zero writes" || bad "5a state=$(st state)"
setup t5b "$ONEPLUS" "$DEBUG_PROPS" "safe_resetprop=1
"
MOCK_FAIL_WRITE=1 run boot
[ "$(st state)" = error ] && [ "$(st applied)" = 0 ] && [ "$(st errors)" = 4 ] && ok "5b failing write: state=error, applied=0" || bad "5b state=$(st state) applied=$(st applied)"
setup t5c "$ONEPLUS" "$DEBUG_PROPS" "safe_resetprop=1
"
MOCK_MISMATCH_KEY=ro.secure run boot
[ "$(st state)" = partial ] && ! grep -q 'WRITE ro.secure' "$C/log" && grep -q 'key.ro.secure=error_read_mismatch' "$C/work/safe-resetprop.status" \
  && ok "5c read mismatch: that key untouched, state=partial" || bad "5c state=$(st state)"
setup t5d "$ONEPLUS" "$DEBUG_PROPS" "safe_resetprop=1
"
MOCK_WRITE_NOOP=1 run boot
[ "$(st state)" = error ] && [ "$(st applied)" = 0 ] && ok "5d write not read back: state=error, applied=0" || bad "5d state=$(st state)"

# 6. Before boot completion, and after the bounded wait: no writes, no process left.
setup t6 "$(printf '%s\n' "$ONEPLUS" | sed 's/sys.boot_completed=1/sys.boot_completed=0/')" "$DEBUG_PROPS" "safe_resetprop=1
"
start=$(date +%s); SRP_BOOT_WAIT=2 run boot; took=$(( $(date +%s) - start ))
[ "$(writes)" = 0 ] && [ "$(st state)" = waiting_boot ] && [ "$took" -le 4 ] && ! pgrep -f "$C/work" >/dev/null 2>&1 \
  && ok "6 boot not completed: waiting_boot after a bounded ${took}s wait, zero writes, nothing left running" || bad "6 state=$(st state) took=$took"
setup t6b "$(printf '%s\n' "$ONEPLUS" | sed 's/sys.boot_completed=1/sys.boot_completed=0/')" "$DEBUG_PROPS" "safe_resetprop=1
"
start=$(date +%s); run dry-run; took=$(( $(date +%s) - start ))
[ "$(st state)" = waiting_boot ] && [ "$took" -le 1 ] && ok "6b manual action before boot: no waiting at all" || bad "6b"

# 7. Repeated boot callbacks and manual runs are idempotent.
setup t7 "$ONEPLUS" "$DEBUG_PROPS" "safe_resetprop=1
"
run boot; run boot; run boot
[ "$(writes)" = 4 ] && ok "7 three boot callbacks in one boot: one pass, 4 writes" || bad "7 writes=$(writes)"
run apply --confirm
[ "$(writes)" = 4 ] && [ "$(st state)" = already_ok ] && ok "7 manual apply afterwards: already_ok, no new write" || bad "7 manual state=$(st state) writes=$(writes)"
echo "99999999-2222-3333-4444-555555555555" > "$C/proc/sys/kernel/random/boot_id"
printf '%s\n%s\n' "$ONEPLUS" "$DEBUG_PROPS" > "$C/db"
run boot
[ "$(writes)" = 8 ] && ok "7 a new boot is handled again" || bad "7 new boot writes=$(writes)"
run apply
[ "$(writes)" = 8 ] && grep -q 'needs --confirm' "$C/out" && ok "7 apply without --confirm writes nothing" || bad "7 apply w/o confirm"

# 8. Hostile inputs: duplicates, conflicts, oversized, CRLF, NUL, injection strings.
i=0
for cfg in "safe_resetprop=1
safe_resetprop=0
" "safe_resetprop=1
safe_resetprop=1
" "safe_resetprop=1;touch $T/pwned
" "safe_resetprop=\$(touch $T/pwned)
" "safe_resetprop=1@SP@
" "safe_resetprop=1
"; do
  i=$((i + 1)); setup "t8$i" "$ONEPLUS" "$DEBUG_PROPS" "$cfg"
  [ "$i" = 5 ] && printf 'safe_resetprop=1 \n' > "$C/work/config.prop"   # a trailing blank
  [ "$i" = 6 ] && printf 'safe_resetprop=1\r\n' > "$C/work/config.prop"  # CRLF
  run boot
  [ "$(writes)" = 0 ] && [ "$(st state)" = off ] && ok "8.$i hostile switch line: stays off, zero writes" || bad "8.$i writes=$(writes) state=$(st state)"
done
setup t8nul "$ONEPLUS" "$DEBUG_PROPS" ""
printf 'safe_resetprop=1\n\000x\n' > "$C/work/config.prop"; run boot
[ "$(writes)" = 0 ] && [ "$(st state)" = off ] && ok "8 NUL in config: off, zero writes" || bad "8 NUL"
setup t8big "$ONEPLUS" "$DEBUG_PROPS" "safe_resetprop=1
"
head -c 600000 /dev/zero | tr '\000' '#' >> "$C/work/config.prop"; run boot
[ "$(writes)" = 0 ] && [ "$(st state)" = off ] && ok "8 oversized config: off, zero writes" || bad "8 big"
setup t8val "$ONEPLUS" "ro.debuggable=\$(touch $T/pwned)
ro.secure=;touch $T/pwned
ro.adb.secure=\`touch $T/pwned\`" "safe_resetprop=1
"
run boot
[ ! -e "$T/pwned" ] && ! grep -Eq "$FORBIDDEN_RE" "$C/log" && ok "8 injection strings in property values and config: nothing executed, allowlist values only" || bad "8 injection"
grep '^WRITE' "$C/log" | grep -qv -E '^WRITE (ro\.debuggable=0|ro\.secure=1|ro\.adb\.secure=1|ro\.force\.debuggable=0)$' && bad "8 a non-allowlisted pair was written" || ok "8 every write is an exact allowlisted pair"

# 9. No vbmeta digest and no fallback writes, in any action.
fail9=0
for d in "$T"/t*/log; do grep -q 'vbmeta' "$d" && fail9=1; done
[ "$fail9" = 0 ] && ok "9 no vbmeta key read or written in any run" || bad "9 vbmeta touched"
grep -v '^[[:space:]]*#' "$SCRIPT" | grep -q 'urandom\|vbmeta\|ro\.boot\.' && bad "9 the script mentions urandom/vbmeta outside comments" || ok "9 no digest generator in the script"

# 10. Default OFF; an upgrade with a legacy spoof.prop neither enables the mode nor runs the list.
setup t10 "$ONEPLUS" "$DEBUG_PROPS" "exclude_apps=com.a
"
cp "$T/t3/work/spoof.prop" "$C/work/spoof.prop"
start=$(date +%s); run boot; took=$(( $(date +%s) - start ))
[ "$(writes)" = 0 ] && [ "$(st state)" = off ] && [ "$took" -le 1 ] && ! grep -q '^READ' "$C/log" \
  && ok "10 default OFF with a legacy spoof.prop: zero writes, zero reads, no waiting" || bad "10 writes=$(writes) state=$(st state)"
# The loader starts this script itself at the service stage ("late" -> "boot"); no shim, and no
# file that would read the legacy list ships.
STAGE="$HERE/../../../loader/src/ptracer/stage.cpp"
grep -q 'moddir + "/safe-resetprop.sh"' "$STAGE" && grep -q 'run_shell_script(moddir, script, "boot", async)' "$STAGE" \
  && [ ! -e "$HERE/../../src/spoof-props.sh" ] && [ -f "$C/work/spoof.prop" ] \
  && ok "10 the loader runs safe-resetprop.sh boot directly; no spoof-props.sh ships, user file kept" || bad "10 loader call"

# 11. The status never says applied when nothing was written.
setup t11 "$ONEPLUS" "ro.debuggable=0
ro.secure=1" "safe_resetprop=1
"
run boot
[ "$(st state)" = already_ok ] && [ "$(st applied)" = 0 ] && [ "$(st skipped_absent)" = 2 ] && ok "11 all already_ok/absent: state=already_ok, applied=0" || bad "11 state=$(st state)"

# Dry-run previews without writing, with the switch off too.
setup tdry "$ONEPLUS" "$DEBUG_PROPS" ""
run dry-run
[ "$(writes)" = 0 ] && [ "$(st state)" = dry_run ] && [ "$(st would_set)" = 4 ] && ok "dry-run: 4 would_set, zero writes (switch off)" || bad "dry-run state=$(st state)"
grep -Eq '=(1|0)$' "$C/work/safe-resetprop.status" >/dev/null
grep -E 'serial|imei|model|brand|manufacturer|OnePlus' "$C/work/safe-resetprop.status" && bad "status leaks device identity" || ok "status: no device identity strings"

echo "safe-resetprop ($SHELL_UNDER_TEST): $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
