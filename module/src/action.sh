#!/system/bin/sh
# The module's Action button: current status, suspended modules and recent log lines.
MODDIR=${0%/*}
sh "$MODDIR/diagnostics.sh" status
exit 0
