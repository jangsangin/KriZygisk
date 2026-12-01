#!/usr/bin/env bash
# Host test for module/src/diagnostics.sh, run under busybox ash (close to Android's sh).
# Fake /proc boot_id, tombstones, pstore and work dir; stubbed logcat/getprop/uname.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/../../src/diagnostics.sh"
SH="${SH:-busybox ash}"
T="$(mktemp -d "${TMPDIR:-/tmp}/kz_diag.XXXXXX")"
trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok() { if eval "$2"; then pass=$((pass+1)); else fail=$((fail+1)); echo "FAIL: $1"; fi; }

mkdir -p "$T/work" "$T/tomb" "$T/pstore" "$T/mods/modA/zygisk" "$T/mods/plain" "$T/dl" "$T/bin"
echo "id-1" > "$T/boot_id"
cat > "$T/bin/logcat" <<'X'
#!/bin/sh
echo "11-30 10:00:00.000 I/zygiskd64( 1): Welcome to KriZygisk"
echo "11-30 10:00:00.000 I/other( 2): unrelated"
X
cat > "$T/bin/getprop" <<'X'
#!/bin/sh
echo "fake-$1"
X
# dmesg prints whatever the test puts in $T/dmesg_out (nothing at first).
printf '#!/bin/sh\n[ -f "%s/dmesg_out" ] && cat "%s/dmesg_out"\nexit 0\n' "$T" "$T" > "$T/bin/dmesg"
chmod +x "$T/bin/logcat" "$T/bin/getprop" "$T/bin/dmesg"
export KZ_WORK_DIR="$T/work" KZ_DIAG_ROOT="$T/kz" KZ_TOMBSTONES="$T/tomb" KZ_PSTORE="$T/pstore" \
       KZ_BOOT_ID_FILE="$T/boot_id" KZ_MODULES_DIR="$T/mods" KZ_DOWNLOAD_DIR="$T/dl" PATH="$T/bin:$PATH"
run() { $SH "$SCRIPT" "$@"; }
D="$T/kz/diag"

# Boot 1: first capture creates the state, nothing to keep.
run capture
ok "state created" '[ "$(cat "$D/boot.state")" = "$(printf "boot_id=id-1\ncompleted=0")" ]'
ok "no previous evidence on first boot" '[ ! -d "$D/prev_boot" ]'
ok "diag dir is private" '[ "$(stat -c %a "$D")" = 700 ]'
# Boot 1 never completes; it leaves pstore and an app tombstone behind.
sleep 1
echo "console of boot 1" > "$T/pstore/console-ramoops-0"
printf 'pid: 1, tid: 1, name: x  >>> com.example.app <<<\n' > "$T/tomb/tombstone_00"
echo "id-2" > "$T/boot_id"
run capture
ok "incomplete boot keeps pstore" '[ "$(cat "$D/prev_boot/console-ramoops-0")" = "console of boot 1" ]'
ok "app tombstones are never kept" '[ ! -f "$D/prev_boot/tombstone_00" ]'
ok "summary says not completed" 'grep -qx "completed=0" "$D/prev_boot/summary.txt" && grep -qx "boot_id=id-1" "$D/prev_boot/summary.txt"'
# boot-completed for a different boot id changes nothing; for this one marks it.
echo "id-x" > "$T/boot_id"; run boot-completed; echo "id-2" > "$T/boot_id"
ok "foreign boot-completed ignored" 'grep -qx "completed=0" "$D/boot.state"'
run boot-completed
ok "boot completed marked" 'grep -qx "completed=1" "$D/boot.state" && grep -qx "boot_id=id-2" "$D/boot.state"'
# Boot 2 completed but Zygote crashed: only the Zygote tombstone is kept, no pstore.
sleep 1
printf 'pid: 2, tid: 2, name: main  >>> zygote64 <<<\nbacktrace:\n' > "$T/tomb/tombstone_01"
printf 'binary' > "$T/tomb/tombstone_01.pb"
printf 'pid: 3, tid: 3, name: x  >>> com.other <<<\n' > "$T/tomb/tombstone_02"
echo "id-3" > "$T/boot_id"
run capture
ok "zygote tombstone kept" '[ -f "$D/prev_boot/tombstone_01" ]'
ok "pb and app tombstones not kept" '[ ! -f "$D/prev_boot/tombstone_01.pb" ] && [ ! -f "$D/prev_boot/tombstone_02" ]'
ok "pstore not kept for a completed boot" '[ ! -f "$D/prev_boot/console-ramoops-0" ]'
ok "old tombstone_00 not re-kept" '[ ! -f "$D/prev_boot/tombstone_00" ]'
# Boot 3 completes cleanly: the next capture keeps the earlier evidence untouched.
run boot-completed
before=$(ls "$D/prev_boot" | sort | tr '\n' ' ')
sleep 1; echo "id-4" > "$T/boot_id"; run capture
ok "clean boot leaves evidence as it was" '[ "$(ls "$D/prev_boot" | sort | tr "\n" " ")" = "$before" ]'

# Status: module results, suspension, kernel hiding.
printf 'schema=1\nmode=auto\nsusfs=detected\nsusfs_version=v1.5.9\nunmount_owner=kernel\n' > "$T/work/kernel_hiding.status"
printf "exec_gate\n" > "$T/work/monitor_mode"
printf 'schema=1\nenabled=1\nboot_id=id-4\nsuspended=crashy\n' > "$T/work/crash_protection.status"
printf 'schema=1\nreporter=system_server\nmodule=modA|loaded\nmodule=crashy|suspended\n' > "$T/work/modules.status"
out=$(run status)
ok "status shows how Zygote is caught" 'grep -q "Zygote caught by: exec_gate" <<<"$out"'
ok "status shows kernel unmounting" 'grep -q "Unmounting: kernel (SUSFS v1.5.9)" <<<"$out"'
ok "status shows suspension" 'grep -q "suspended until reboot: crashy" <<<"$out"'
ok "status lists modules" 'grep -q "  modA: loaded" <<<"$out" && grep -q "  crashy: suspended" <<<"$out"'
ok "status filters the log" 'grep -q "Welcome to KriZygisk" <<<"$out" && ! grep -q unrelated <<<"$out"'
printf 'schema=1\nenabled=0\nboot_id=id-4\n' > "$T/work/crash_protection.status"
out=$(run status)
ok "status shows protection off" 'grep -q "Crash protection: off" <<<"$out"'

# Export: archive in the download dir, without the exclusion list.
printf 'exclude_apps=com.secret.app,com.other\nanonymous_memory=1\n' > "$T/work/config.prop"
arc=$(run export)
ok "export prints the archive path" '[ -f "$arc" ] && case "$arc" in "$T/dl/"KriZygisk-report-*.tar.gz) true;; *) false;; esac'
mkdir -p "$T/x" && tar -xzf "$arc" -C "$T/x"
ok "report has status and config" '[ -f "$T"/x/report-*/status.txt ] && grep -q anonymous_memory=1 "$T"/x/report-*/config.prop'
ok "report has no package names" '! grep -rq "com.secret.app" "$T/x"'
ok "report lists zygisk modules only" 'grep -qx "modA enabled" "$T"/x/report-*/zygisk-modules.txt && ! grep -q plain "$T"/x/report-*/zygisk-modules.txt'
ok "report work dir cleaned" '[ -z "$(ls -d "$D"/report-* 2>/dev/null)" ]'
ok "no dmesg file when the kernel log has no KriZygisk lines" '[ ! -e "$T"/x/report-*/dmesg.txt ]'

# A log buffer that turned over since boot: say so, and use the kernel-log mirror when present.
printf '#!/bin/sh\nexit 0\n' > "$T/bin/logcat"
printf '[ 5.1] krizygisk: daemon v2.7 started, root KernelSU, denylist_mode 2\n[ 5.2] other: noise\n' > "$T/dmesg_out"
out=$(run status)
ok "status explains an empty log" 'grep -q "no KriZygisk lines left in the log buffer" <<<"$out"'
ok "status shows kernel-log key events only" 'grep -q "krizygisk: daemon v2.7 started" <<<"$out" && ! grep -q "other: noise" <<<"$out"'
rm -rf "$T/x"; arc=$(run export); mkdir -p "$T/x" && tar -xzf "$arc" -C "$T/x"
ok "report keeps the kernel-log key events" 'grep -q "krizygisk: daemon v2.7 started" "$T"/x/report-*/dmesg.txt && ! grep -q noise "$T"/x/report-*/dmesg.txt'
ok "usage error" '! run bogus 2>/dev/null'

echo "diagnostics: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
