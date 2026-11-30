#!/system/bin/sh
MODDIR=${0%/*}
sh "$MODDIR/diagnostics.sh" boot-completed >/dev/null 2>&1
exit 0
