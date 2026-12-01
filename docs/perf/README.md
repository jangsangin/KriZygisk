# Measuring KriZygisk against another provider on the phone

Nothing here is measured yet: host tests and the build ledger cannot say how KriZygisk compares
with BreZygisk (or any other provider) on a real OnePlus/ColorOS/KernelSU device. Until the pass
below has been run on the phone, every comparison is **not measured**.

Owner-run protocol (read-only; the owner installs, switches and reboots, nothing here does):

1. Install KriZygisk as the only Zygisk provider, reboot, wait 3 minutes after the lock screen.
2. `su -c sh /sdcard/Download/kz_measure.sh krizygisk 10`
3. Repeat step 1-2 two more times (three boots), keeping the result files.
4. Switch to the other provider (e.g. BreZygisk) as the only provider, same modules otherwise,
   reboot, and run steps 1-3 with the label `brezygisk`.
5. Compare medians: `boot_progress_enable_screen`, Zygote PSS, the provider's process PSS/RSS and
   Settings cold start. A difference smaller than the spread between the three boots of one
   provider is not a difference.

What the script reads: boot event times, `/proc/<pid>/smaps_rollup` and `status` of Zygote and
of processes whose command line names zygiskd / zygisk-ptrace / zygisk-monitor, and
`am start -S -W` TotalTime of the system Settings app. What it does not read: serial, IMEI,
accounts, network identifiers, the package list.
