# KriZygisk upstream and provenance

KriZygisk is an independent fork. It is not an upstream release and is not endorsed by the
upstream authors.

| | |
|---|---|
| Fork repository | https://github.com/krilikd-factory/KriZygisk |
| Fork base (default branch `master`) | `8612bc4599278de89cc093b51d42c1c864bec9c4` (tree `0140ef3a34fb349d853d9b1a5c81817c8923c262`) |
| Direct parent | NyaZygisk by NkBe — https://github.com/HSSkyBoy/NyaZygisk (also published as Nk-Be/NyaZygisk) |
| Original project | NeoZygisk by JingMatrix — https://github.com/JingMatrix/NeoZygisk |
| Base version | NyaZygisk v2.6; KriZygisk versions are `v2.6-kri.N` |
| License | GNU GPL v3.0 (unchanged; see `LICENSE`). Copyright stays with the original authors for their code. |

## Intentional differences

1. **Identity.** Name, version suffix, ZIP names (`KriZygisk-…-release.zip` / `-debug.zip`
   with `.sha256` sidecars), CI display names and log greetings say KriZygisk.
   - The module id stays `zygisksu`. It is the Zygisk family's shared id: Zygisk Next, NeoZygisk
     and NyaZygisk all use it, and other modules and tools look for it. With one id, installing
     KriZygisk replaces an installed family member instead of running next to it.
   - The work directory stays `/data/system_de/nyazygisk`. That is an inherited storage and
     protocol namespace, not branding: the daemon, injector, monitor and WebUI share it, and
     existing `config.prop` files live there.
   - Internal compatibility names stay as they are: `libzygisk.so`, `zygisk-ptrace*`, the
     Zygisk API exports, the `NeoZygiskWebUi` bridge, the ZN socket/protocol and the companion
     credentials and ACK.
2. **No foreign update channel or banner.** The upstream `updateJson` and the remote banner
   are removed. KriZygisk has no update JSON yet, so managers offer no updates.
3. **`config.prop` watcher.** The one-second `stat()` loop is replaced by an inotify watcher
   with a blocking `poll()` and no timeout.
   - The watcher coalesces bursts and recovers from directory delete/recreate and from
     `IN_Q_OVERFLOW`.
   - Reloads are transactional: last-known-good is kept on any read or parse error.
   - A generation guard keeps a stale answer out of the process-flag cache.
   - If inotify is unavailable, the daemon falls back to per-request reads instead of a timer.
   - Status is written to `watcher.status`.
   - Source: `zygiskd/src/config_watch.rs`, `exclude.rs` and `cache_guard.rs`. Host tests:
     `zygiskd/hosttest`.
4. **No automatic property spoofing.** The inherited `spoof.prop` path (applying every
   `key=value`, including bootloader, verified-boot, vbmeta, warranty, OEM-unlock and build
   identity overrides, plus a random vbmeta digest fallback) is no longer run.
   - An existing `spoof.prop` is kept on disk but not read.
   - The only property writer is the opt-in, OFF-by-default "Safe resetprop for OnePlus"
     (`module/src/safe-resetprop.sh`). It uses a fixed allowlist, a device gate and a boot
     gate, never creates a property, and reads back every write.
   - Mock tests: `module/test/safe-resetprop/run.sh`.
   - It is not a root, Zygisk, bootloader or attestation hiding feature.
5. **Installer conflict check.** Another enabled Zygisk implementation under its own id
   (ReZygisk/BreZygisk, YukiZygisk, OnyxZygisk) stops the install with instructions. Nothing
   is disabled or removed automatically.
6. **WebUI.** Full Russian translation; Russian is the default when nothing was chosen. The
   dark theme is AMOLED, and the WebUI shows watcher and safe-resetprop status (refreshed only
   on open and on manual refresh).

7. **ASB integration and lighter launches.**
   - The status files in the work directory are a documented read-only interface:
     - `module.prop`: `monitor_status`, `zygote_<abi>_status`, `daemon_<abi>_status`;
     - `watcher.status`;
     - `safe-resetprop.status`.
   - AutoSystemBoost reads them for its device page and `asbdiag`.
   - Per-process hook and ZN-plan logs are debug-only in release builds (LOGD / `debug!`). Warnings and errors are unchanged.
8. **Module card.** The status reads `[🟢 KriZygisk · 🛰️ Monitor ✅ · 🧬 Zygote 64-bit ✅]`. The parser strips both this form and the old `[Monitor: ...]` form.

## Credits

NeoZygisk — JingMatrix and contributors. NyaZygisk — NkBe and contributors. KriZygisk adds the
changes above on top of their work.
