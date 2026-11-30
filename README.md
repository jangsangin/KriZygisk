# KriZygisk

> KriZygisk is an independent GPL-3.0 fork of [NyaZygisk](https://github.com/HSSkyBoy/NyaZygisk) (by NkBe), itself a fork of [NeoZygisk](https://github.com/JingMatrix/NeoZygisk) (by JingMatrix). It is not an upstream release and is not endorsed by the upstream authors. Base, upstream links and every intentional difference: [UPSTREAM.md](UPSTREAM.md).

KriZygisk is an open-source Zygote injection framework implemented via [`ptrace`](https://man7.org/linux/man-pages/man2/ptrace.2.html) for APatch, KernelSU, and Magisk.
It loads both **Magisk Zygisk API** modules and **Zygisk Next (ZN) API** modules from a single implementation, and can replace Magisk's built-in Zygisk.

The NyaZygisk base extends [JingMatrix/NeoZygisk](https://github.com/JingMatrix/NeoZygisk) with Zygisk Next API compatibility, additional trace hiding, and broader platform support; KriZygisk keeps all of that. On top of it KriZygisk adds an event-driven `config.prop` watcher with transactional reloads, a Russian/AMOLED WebUI, and replaces automatic property spoofing with an opt-in, allowlist-only "Safe resetprop for OnePlus".

## Why one implementation for both APIs

There are two distinct module APIs in the Zygisk ecosystem:

* **Magisk Zygisk API** (`zygisk_module_entry`): used by most Zygisk modules, such as LSPosed.
* **Zygisk Next API** (`zn_module`, declared in `zn_modules.txt`): introduced by Zygisk Next after it went closed-source, offering inline / PLT hooking and HyperOS Rust Runtime callbacks.

Before NyaZygisk (KriZygisk's base), running both kinds of modules with open-source software meant stacking two modules: a Zygisk implementation (NeoZygisk or ReZygisk) plus a separate ZN loader (ZNNext). NyaZygisk does both in one GPL-3.0 module.

| | Zygisk Next | **KriZygisk / NyaZygisk** | NeoZygisk | ReZygisk | ZNNext |
| :--- | :--- | :--- | :--- | :--- | :--- |
| License | Closed source | **GPL-3.0** | GPL-3.0 | AGPL-3.0 | GPL-3.0 |
| Magisk Zygisk API | ✅ | ✅ v5 | ✅ v5 | ✅ v5 | ❌ |
| Zygisk Next API | ✅ | ✅ v4 | ❌ | ❌ | ✅ v4 |
| HyperOS Runtime API | ✅ | ✅ v1 | ❌ | ❌ | ✅ |
| Both APIs in one module | ✅ | ✅ | ❌ | ❌ | ❌ |

A detailed comparison (in Traditional Chinese) is available at [nkbe.top](https://www.nkbe.top/posts/zygisk-implementations-compare/).

## Features

### Dual API support

* **Magisk Zygisk API v5:** full compatibility with modules built for [Magisk's built-in Zygisk](https://github.com/topjohnwu/Magisk/tree/master/native/src/core/zygisk).
* **Zygisk Next API v4:** loads modules declared in `zn_modules.txt`, providing:
  * `inlineHook` via [Dobby](https://github.com/LSPosed/Dobby) and `pltHook` via [YukiPLT](https://github.com/Rouyashiki/YukiPLT) (default), [ByteHook](https://github.com/bytedance/bhook), or [LSPlt](https://github.com/LSPosed/LSPlt);
  * ELF symbol resolution, including `.gnu_debugdata` LZMA decompression for stripped system libraries;
  * companion processes hosted by the root daemon (`zygiskd`).
* **HyperOS Runtime API v1:** application callbacks for modules targeting Xiaomi's `hyos_spawner`.

### DenyList and trace hiding

* Clean mount namespaces for apps on the DenyList (see [The DenyList Explained](#the-denylist-explained)).
* Complete removal of injection traces once all Zygisk modules are unloaded, including traces left by the unloading itself.
* Memory map spoofing and CFI shadow handling.
* FD-tracked `TracerPid` sanitization.

### Platform support

* APatch, KernelSU, and Magisk.
* KernelSU LKM late-load mode and KernelSU emulated soft reboot (temporary root).
* HyperOS `hyos_spawner` runtime injection.
* Android 17 Zygote signatures, including GrapheneOS.
* BTI-enabled devices.
* `riscv64` devices, with ZN inline hooks backed by [rv64hook](https://github.com/eirv/riscv64-inline-hook).

### WebUI

* Real-time status of the daemons and injection.
* Active modules labelled by type (`[Zygisk]` / `[Next]`) with their target process bindings.
* Per-app module exclusion list for user apps.
* Device information, including the vendor ROM version.
* Settings, stored in `/data/system_de/nyazygisk/config.prop`, that apply to app processes started afterwards (see [Experimental options](#experimental-options)). The work directory keeps its inherited name: it is a storage/protocol namespace shared by the daemon, injector, monitor and WebUI.
* Exclusion changes are picked up by an inotify watcher (no periodic polling); its state is in `watcher.status` and shown in the WebUI on open and on manual refresh.
* Russian by default (English and Chinese selectable), AMOLED-black dark theme.

### Experimental options

Both options are off by default and can be switched in the WebUI.

* **Anonymous memory** (`anonymous_memory=1`): after specialization, turns the module mappings in `/proc/self/maps` into anonymous mappings. Some users have reported problems with it enabled, such as the system UI failing to start or `Monitor: NO`; if you see that, turn it off first.
* **Custom linker** (`custom_linker=1`): loads modules with the built-in ELF loader instead of the system linker, so they never enter its solist. If a module cannot be loaded this way, it falls back to the system linker.

## Requirements

| Item | Requirement |
| :--- | :--- |
| Android | 7.1 (API 25) or newer |
| Architecture | `arm64-v8a`, `armeabi-v7a`, `x86_64`, `riscv64` |
| APatch | 10762 or newer |
| KernelSU | kernel 10940 or newer, ksud 11425 or newer |
| Magisk | 26402 or newer, with built-in Zygisk **disabled** |

Install only one Zygisk implementation at a time. KriZygisk keeps the family id `zygisksu`, so it replaces an installed Zygisk Next, NeoZygisk or NyaZygisk. The installer stops (and changes nothing) if another implementation under its own id, such as ReZygisk/BreZygisk, YukiZygisk or OnyxZygisk, is enabled: disable or remove it first.

## Installation

1. Download a build from [KriZygisk on GitHub](https://github.com/krilikd-factory/KriZygisk) (Releases or the CI artifacts). Every ZIP has a `.sha256` sidecar.
2. Install the zip from your root manager (APatch, KernelSU, or Magisk).
3. Reboot.
4. Check the module description or open the WebUI to confirm the daemons are running.

Use the `release` build for daily use. The `debug` build has verbose logging and should only be used to collect logs for bug reports.


## Support
KriZygisk issues go to [krilikd-factory/KriZygisk](https://github.com/krilikd-factory/KriZygisk/issues), not to the upstream projects.


## Known Limitations

* **ZN module injection targets:** Zygisk Next and ZNNext can inject ZN modules into any init-spawned process declared with `path=` / `name=` in `zn_modules.txt`. KriZygisk (like NyaZygisk) currently intercepts only Zygote and `hyos_spawner`, so ZN modules targeting other system daemons will not be loaded.

## The DenyList Explained

Modern systemless root solutions operate by creating overlay filesystems using [`mount`](https://man7.org/linux/man-pages/man8/mount.8.html) rather than directly modifying system partitions. The DenyList hides these modifications by controlling the [mount namespace](https://man7.org/linux/man-pages/man7/mount_namespaces.7.html) of each application process.

| Application State | Mount Namespace Visibility | Use Case |
| :--- | :--- | :--- |
| **Granted Root Privileges** | Root solution mounts + module mounts | Trusted apps that require root access (e.g., advanced file managers). |
| **On DenyList** | Clean, unmodified mount namespace | Apps that perform root detection. Root and module mounts are hidden. |

KriZygisk uses two strategies to provide a clean mount namespace:

1. **Direct Zygote unmounting (primary):**
   KriZygisk unmounts root-related traces from the Zygote process itself, so the environment is clean *before* the app process is specialized. This only runs after a safety check: if a module provides critical system resources (e.g., an overlay in `/product`), the unmount is aborted to avoid crashing Zygote.

2. **Namespace switching (fallback):**
   If the direct unmount is aborted, or any trace fails to unmount, the forked app process is switched into a cached, clean mount namespace with `setns`.

### Configuration

* **APatch / KernelSU:** enable **`Umount modules`** for the target app.
* **Magisk:** use the **`Configure DenyList`** menu.

> [!IMPORTANT]
> Magisk's **`Enforce DenyList`** option enables Magisk's *own* DenyList, which is separate from KriZygisk, does not guarantee hiding all mount traces, and may conflict with KriZygisk. Keep it disabled.

## Safe resetprop for OnePlus (opt-in)

KriZygisk does **not** apply `spoof.prop`. NyaZygisk applied every `key=value` line of it at boot (bootloader, verified-boot, vbmeta, warranty, OEM-unlock and build properties) and generated a random `ro.boot.vbmeta.digest`; that path is gone. A `spoof.prop` left by an earlier install stays on disk but is not read.

The only property writer is an optional profile, **off by default**:

| Key | Value | Written only if |
| :--- | :--- | :--- |
| `ro.debuggable` | `0` | the property exists and differs |
| `ro.secure` | `1` | the property exists and differs |
| `ro.adb.secure` | `1` | the property exists and differs |
| `ro.force.debuggable` | `0` | the property exists and differs |

* It runs once per boot after `sys.boot_completed=1` (bounded wait, then it gives up without writing), or when you apply it by hand in the WebUI; a dry run previews every key without writing.
* It needs at least two read-only system properties that agree the device is a OnePlus; anything else (another brand, missing or conflicting signals) means zero writes. Only the owner's OnePlus 15 is the first target; every other model/ROM is untested.
* It never creates a property, never rewrites a correct one, reads every write back, and never touches `ro.boot.*`, vbmeta, verified-boot, warranty, OEM-unlock, build identity, `persist.*` or any other key.
* It is **not** a way to hide root, Zygisk, an unlocked bootloader or to pass attestation, banking or anti-cheat checks, and it says nothing about the real SELinux or bootloader state.

Status: `/data/system_de/nyazygisk/safe-resetprop.status` (shown in the WebUI).

## Building

Requirements: JDK 21, Android SDK with NDK `27.2.12479018`, Rust with [`cargo-ndk`](https://github.com/bbqsrc/cargo-ndk).

```sh
./gradlew zipRelease zipDebug
```

The module zips (`KriZygisk-<version>-<count>-<commit>-release.zip` / `-debug.zip`, each with a `.sha256` sidecar) are written to `module/build/outputs/release/`.

Host tests (no device needed):

```sh
(cd zygiskd/hosttest && cargo test)          # config watcher, reload contract, cache ordering
sh module/test/safe-resetprop/run.sh          # safe resetprop with a mock resetprop
```

## Credits & Acknowledgements

* [NeoZygisk](https://github.com/JingMatrix/NeoZygisk) by JingMatrix: the original base project
* [NyaZygisk](https://github.com/HSSkyBoy/NyaZygisk) by NkBe: the direct parent of this fork
* [Magisk](https://github.com/topjohnwu/Magisk): the foundation of modern Android root and Zygisk
* [ZygiskNext](https://github.com/Dr-TSNG/ZygiskNext): the original Zygisk Next architecture and API
* [ZNNext](https://github.com/VeryBaaad/ZNNext): reference implementation of the standalone Zygisk Next API
* [Dobby](https://github.com/LSPosed/Dobby): inline hooking engine
* [rv64hook](https://github.com/eirv/riscv64-inline-hook): inline hooking engine for RISC-v 64
* [YukiPLT](https://github.com/Rouyashiki/YukiPLT): default in-place PLT/GOT hooking library for ZN modules
* [LSPlt](https://github.com/LSPosed/LSPlt): PLT hooking library for Android
* [xz-embedded](https://github.com/tukaani-project/xz-embedded): `.gnu_debugdata` decompression

## License

KriZygisk, like NyaZygisk and NeoZygisk, is licensed under the [GNU General Public License v3.0](LICENSE).
