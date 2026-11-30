#!/system/bin/sh
MODDIR=${0%/*}
# Keep evidence of a previous boot that ended badly (bounded, local, see diagnostics.sh).
sh "$MODDIR/diagnostics.sh" capture >/dev/null 2>&1
if [ -x "$MODDIR/bin/zygisk-ptrace64" ]; then
  exec "$MODDIR/bin/zygisk-ptrace64" stage post-fs-data "$@"
elif [ -x "$MODDIR/bin/zygisk-ptrace32" ]; then
  exec "$MODDIR/bin/zygisk-ptrace32" stage post-fs-data "$@"
fi
exit 0
