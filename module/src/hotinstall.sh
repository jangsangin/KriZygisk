#!/system/bin/sh
MODDIR=${0%/*}
# Safe mode (the boot guard) wins over a hot install, as in every other entry point.
sh "$MODDIR/diagnostics.sh" safe-now >/dev/null 2>&1 && exit 0
if [ -x "$MODDIR/bin/zygisk-ptrace64" ]; then
  exec "$MODDIR/bin/zygisk-ptrace64" stage hotinstall "$@"
elif [ -x "$MODDIR/bin/zygisk-ptrace32" ]; then
  exec "$MODDIR/bin/zygisk-ptrace32" stage hotinstall "$@"
fi
exit 0
