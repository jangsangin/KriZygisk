#!/system/bin/sh
MODDIR=${0%/*}
# Safe mode (boot guard): this boot runs without Zygisk.
sh "$MODDIR/diagnostics.sh" safe-now >/dev/null 2>&1 && exit 0
if [ -x "$MODDIR/bin/zygisk-ptrace64" ]; then
  exec "$MODDIR/bin/zygisk-ptrace64" stage soft-reboot "$@"
elif [ -x "$MODDIR/bin/zygisk-ptrace32" ]; then
  exec "$MODDIR/bin/zygisk-ptrace32" stage soft-reboot "$@"
fi
exit 0
