#!/system/bin/sh
# KriZygisk: the loader still starts this file by name at the service stage ("late").
#
# The inherited behaviour is gone on purpose: it applied every key=value line of spoof.prop
# (bootloader, verified-boot, vbmeta, warranty, OEM-unlock and build-identity overrides among
# them) and could generate a random vbmeta digest. A spoof.prop already on the device is left
# where it is, but nothing reads or applies it any more.
#
# The only property writer now is the opt-in, OFF-by-default safe profile with a fixed
# allowlist (safe-resetprop.sh); with the switch off this exits without waiting or writing.
MODDIR=${0%/*}
[ "${1:-}" = late ] || exit 0
exec sh "$MODDIR/safe-resetprop.sh" boot
