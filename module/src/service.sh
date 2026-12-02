#!/system/bin/sh
MODDIR=${0%/*}
# KernelSU and APatch run boot-completed.sh; Magisk has no such stage, so wait for the
# property change there (resetprop -w blocks on the property, no polling).
if [ -z "$KSU" ] && [ -z "$APATCH" ] && command -v resetprop >/dev/null 2>&1; then
  (resetprop -w sys.boot_completed 0 && sh "$MODDIR/diagnostics.sh" boot-completed && sh "$MODDIR/safe-resetprop.sh" boot) >/dev/null 2>&1 &
fi
# Safe mode (boot guard): this boot runs without Zygisk.
sh "$MODDIR/diagnostics.sh" safe-now >/dev/null 2>&1 && exit 0
if [ -x "$MODDIR/bin/zygisk-ptrace64" ]; then
  exec "$MODDIR/bin/zygisk-ptrace64" stage service "$@"
elif [ -x "$MODDIR/bin/zygisk-ptrace32" ]; then
  exec "$MODDIR/bin/zygisk-ptrace32" stage service "$@"
fi
exit 0
