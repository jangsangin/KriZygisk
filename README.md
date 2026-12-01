<p align="center">
  <a href="README.md"><img src="https://img.shields.io/badge/🇬🇧%20English-16a34a?style=flat-square" alt="English"></a>
  <a href="docs/README.ru.md"><img src="https://img.shields.io/badge/🇷🇺%20Русский-1f2937?style=flat-square" alt="Русский"></a>
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/krilikd-factory/KriZygisk/master/module/src/webroot/icon.svg" alt="KriZygisk" width="96">
</p>

<h1 align="center">KriZygisk</h1>

<p align="center"><strong>One Zygisk for both module APIs — quiet when idle, honest about its state.</strong></p>
<p align="center">A ptrace-based Zygisk for KernelSU, APatch and Magisk.</p>

<p align="center">
  <img src="https://img.shields.io/badge/ZYGISK_API-v5-16a34a?style=for-the-badge" alt="Zygisk API v5">
  <img src="https://img.shields.io/badge/ZYGISK_NEXT_API-v4-0f766e?style=for-the-badge" alt="Zygisk Next API v4">
  <img src="https://img.shields.io/badge/CONFIG-EVENT--DRIVEN-0ea5e9?style=for-the-badge" alt="Event-driven config">
  <img src="https://img.shields.io/badge/WEBUI-RU_%2F_AMOLED_%2F_GLASS-f59e0b?style=for-the-badge" alt="Russian WebUI: AMOLED, light, Liquid Glass">
  <img src="https://img.shields.io/badge/PLT_HOOKS-HOST--TESTED-7c3aed?style=for-the-badge" alt="Host-tested PLT hooks">
  <img src="https://img.shields.io/badge/LICENSE-GPL--3.0-dc2626?style=for-the-badge" alt="GPL-3.0">
</p>

<p align="center">
  <a href="https://github.com/krilikd-factory/KriZygisk/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/krilikd-factory/KriZygisk/ci.yml?branch=master&style=for-the-badge&logo=github&label=CI" alt="CI"></a>
  <a href="https://github.com/krilikd-factory/KriZygisk/stargazers"><img src="https://img.shields.io/github/stars/krilikd-factory/KriZygisk?style=for-the-badge&logo=github&label=Stars" alt="GitHub stars"></a>
</p>

<p align="center">
  <a href="https://github.com/krilikd-factory/KriZygisk/actions/workflows/ci.yml?query=branch%3Amaster"><img src="https://img.shields.io/badge/⬇️_Download_(CI)-16a34a?style=for-the-badge&logo=github&logoColor=white" alt="Download"></a>
  <a href="UPSTREAM.md"><img src="https://img.shields.io/badge/🧬_Upstream_%26_differences-0f766e?style=for-the-badge&logo=github&logoColor=white" alt="Upstream and differences"></a>
  <a href="https://t.me/AutoSystemBoost/3425"><img src="https://img.shields.io/badge/Telegram-229ED9?style=for-the-badge&logo=telegram&logoColor=white" alt="Telegram"></a>
</p>

## ⚡ What is KriZygisk?

KriZygisk injects into Zygote with `ptrace`. It loads **Magisk Zygisk API** modules (such as LSPosed) and **Zygisk Next API** modules (`zn_modules.txt`) from one implementation. It can also replace Magisk's built-in Zygisk.

What sets it apart:

> 🍃 **Quiet when idle.** Exclusion changes are picked up through Linux inotify; there is no once-a-second polling.
>
> 🧾 **Honest.** A bad config never wipes your exclusion list. The WebUI shows the real state of the watcher, including when it is degraded.
>
> 🛡 **No hidden spoofing.** Nothing rewrites system properties behind your back.
>
> 🪝 **Sturdier PLT hooks.** ZN modules hook the library they asked for, get an original that works from the first call, and leave nothing behind after the last unhook.
>
> 🤝 **Built for ASB.** AutoSystemBoost recognises KriZygisk exactly and reads its real state.

## ✨ Highlights

| Area | What you get |
|:---|:---|
| 🧩 **Two module APIs** | Magisk Zygisk API v5 and Zygisk Next API v4 (inline hooks via Dobby, PLT hooks via YukiPLT, ByteHook or LSPlt, companions), plus HyperOS Runtime API v1. |
| 🚫 **Per-app exclusion** | Chosen user apps load no Zygisk modules, with optional unmount like the DenyList. Shared-UID packages switch together, and system apps are never touched. |
| 🍃 **Event-driven config** | inotify on the config directory, bursts merged into one reload, recovery when the directory is deleted or recreated or events overflow. When idle the daemon does not wake up at all. |
| 🧾 **Transactional reloads** | Size-bounded, validated reads. The last-known-good list survives a broken or half-written file, and a generation guard keeps stale answers out of the flag cache. |
| 🟢 **Status at a glance** | The module card shows `[🟢 KriZygisk · 🛰️ Monitor ✅ · 🧬 Zygote 64-bit ✅]`. In the WebUI you also see the watcher mode, reload counters and the last error code. |
| 🧪 **Safe resetprop for OnePlus** | Opt-in, **off by default**. Four allowlisted properties only, a OnePlus device gate and a boot gate. Nothing is ever created or rewritten without need. |
| 🪝 **PLT hooks for ZN modules** | Each loaded library is its own target, even two libraries inside one APK. A reload after `dlclose` is detected. `*original` is callable as soon as it is handed out. Packed `DT_ANDROID_REL(A)` imports are found. Host tests with ASan/UBSan back every fix. |
| 🎨 **WebUI** | Dark AMOLED, light and **Liquid Glass** themes, drawn edge to edge, 44 px touch targets, no background refresh. |
| 🤝 **ASB integration** | A documented read-only status interface that AutoSystemBoost reads for its device page and `asbdiag`. |
| 🛡 **Fail-safe install** | One Zygisk at a time: the installer stops, and changes nothing, when another implementation is enabled. |
| 📱 **Platforms** | KernelSU (including LKM late-load and emulated soft reboot), APatch, Magisk · `arm64-v8a`, `armeabi-v7a`, `x86_64`, `riscv64` · Android 7.1+ · HyperOS `hyos_spawner`. |

## 🆕 What's inside

| Area | KriZygisk |
|:---|:---|
| 📂 Exclusion changes | **inotify**, blocking `poll()`, no timer |
| 🧾 Broken `config.prop` | **last-known-good kept**, generation-guarded cache |
| 🏷 System properties | **nothing by default**; opt-in safe resetprop for OnePlus |
| 🪝 ZN PLT hooks | **keyed by the loaded image**; reload-aware; original valid at once; LSPlt `a89012e` |
| 🧹 After the last unhook | **pages restored**, checked by a lifecycle self-test |
| 🛡 Install | **stops** if another Zygisk is enabled, changes nothing |
| 🤝 AutoSystemBoost | **recognised exactly**, documented status interface |
| 🪶 Launch logging | **debug-only** per-process logs; warnings and errors kept |
| 🧷 KernelSU + SUSFS | **the kernel unmounts**; KriZygisk skips its duplicate Zygote unmount and namespace switch |

Sources and tests for every item are in [UPSTREAM.md](UPSTREAM.md).

## 🆚 How it compares

| | Zygisk Next | **KriZygisk** | NeoZygisk | ReZygisk | ZNNext |
| :--- | :---: | :---: | :---: | :---: | :---: |
| License | closed | **GPL-3.0** | GPL-3.0 | AGPL-3.0 | GPL-3.0 |
| Magisk Zygisk API | ✅ | ✅ v5 | ✅ v5 | ✅ v5 | ❌ |
| Zygisk Next API | ✅ | ✅ v4 | ❌ | ❌ | ✅ v4 |
| HyperOS Runtime API | ✅ | ✅ v1 | ❌ | ❌ | ✅ |
| Both APIs in one module | ✅ | ✅ | ❌ | ❌ | ❌ |

## 🚀 Installation

| Step | |
|:---:|:---|
| 1️⃣ | Download a ZIP from [CI artifacts](https://github.com/krilikd-factory/KriZygisk/actions/workflows/ci.yml?query=branch%3Amaster). Use `release` for daily use and `debug` only to collect logs. Each ZIP has a `.sha256` file. |
| 2️⃣ | Install it from KernelSU, APatch or Magisk (on Magisk, built-in Zygisk must be **off**). |
| 3️⃣ | Reboot, then check the card: `🟢 KriZygisk · 🛰️ Monitor ✅ · 🧬 Zygote ✅`. |

| Requirement | Minimum |
|:---|:---|
| Android | 7.1 (API 25) |
| KernelSU | kernel 10940, ksud 11425 |
| APatch | 10762 |
| Magisk | 26402, built-in Zygisk disabled |

> [!IMPORTANT]
> **One Zygisk implementation at a time.** KriZygisk keeps the family id `zygisksu`, so it replaces an installed Zygisk Next, NeoZygisk or NyaZygisk. ReZygisk, BreZygisk, YukiZygisk and OnyxZygisk use their own ids; while one of them is enabled, the installer stops and changes nothing. Disable it first.

## 🎛 WebUI

- **Overview.** Monitor, Zygote and daemon state; root, ROM, kernel and ABI; active modules labelled `Zygisk` / `ZN` with their targets and companions.
- **ASB module.** On the device card: AutoSystemBoost's version and state (enabled, disabled, pending removal or not installed), and whether its Zygisk part is installed or parked. Read only.
- **Theme.** The switch in the header: dark (AMOLED), light or Liquid Glass. The choice is remembered; until you pick one the page follows the system.
- **Settings.** Anonymous memory, custom linker, PLT hook engine and language. Settings are stored in `/data/system_de/nyazygisk/config.prop` and apply to apps started afterwards.
- **App exclusion.** Search and filter. Apps that share a UID are grouped, and apps that need a restart are marked.
- **config.prop watcher.** Mode (`inotify` / degraded), watch state, reloads and the last error.
- **Safe resetprop for OnePlus.** A switch, a preview and a manual apply with confirmation.

Status is read when the page opens and when you tap Reload; nothing refreshes in the background. The work directory keeps its inherited name: it is a storage and protocol namespace shared by the daemon, injector, monitor and WebUI.

### ⚗️ Experimental options

Both are **off by default**.

- **Anonymous memory** (`anonymous_memory=1`) turns module mappings in `/proc/self/maps` into anonymous ones. If the system UI fails to start or the card shows `🛰️ Monitor ❌`, turn it off first.
- **Custom linker** (`custom_linker=1`) loads modules with the built-in ELF loader, so they never enter the system linker's solist. It falls back to the system linker when needed.

## 🧷 Kernel-level hiding (KernelSU + SUSFS)

On a KernelSU kernel with SUSFS (KRILIKD, for example) the kernel already unmounts module traces in every app on the manager's "Umount modules" list, at the moment the app gets its UID. KriZygisk then does not repeat that work:

- the daemon keeps KernelSU's `kernel_umount` **on** instead of turning it off;
- Zygote's mount namespace is not scanned or unmounted;
- apps the kernel unmounts are not switched to KriZygisk's clean mount namespace.

What the kernel does not cover stays on: apps on KriZygisk's own exclusion list with unmounting, `webview_zygote`, modules that ask for `FORCE_DENYLIST_UNMOUNT`, linker/solist cleanup and Zygote memory cleanup.

The daemon decides once per boot and writes `kernel_hiding.status` next to `config.prop`; the WebUI shows it as **Hiding: Kernel · SUSFS v…** or **KriZygisk**. The key in `config.prop`:

| `kernel_hiding=` | Behaviour |
|:---|:---|
| `auto` (default) | hand over to the kernel on KernelSU when `ksu_susfs` / `susfs` in `/data/adb/ksu/bin` reports a version |
| `on` | hand over on any KernelSU kernel |
| `off` | KriZygisk unmounts itself and turns `kernel_umount` off, as before |

APatch and Magisk always keep KriZygisk's own unmounting. The setting applies after a reboot.

## 🛟 Crash protection and diagnostics

- **Crash protection** (on by default, `crash_protection=0` turns it off). When Zygote or system_server crashes inside a module, the daemon reads the tombstone, finds the module by the ELF build id of its library and turns **only that module** off until the next reboot. Every other module keeps working, and the WebUI shows a banner. Strict on purpose: only Zygote and system_server, only the crashing frame (or the first frame past libc for an abort).
- **Module results.** The WebUI marks each module *Loaded*, *Failed to load*, *No entry point*, *Rejected* or *Off until reboot*. Results come from the first process that loads modules after a start or a refresh, so ordinary app launches make no extra request.
- **DenyList apps** (`denylist_mode`): *Ignore*, *No modules* (unmount, load nothing) or *With modules* (unmount, load modules; the default, as before).
- **Action button and report.** The module's Action button prints the status, suspended modules and recent log lines. *Create report* in the WebUI saves an archive to Downloads only when you tap; it holds the status, the KriZygisk log and the previous boot's Zygote and system_server crashes, without the exclusion list. When a boot does not complete, the next one keeps that boot's console log from pstore (local, root only).
- **Log to dmesg** (`dmesg_log=1`, off by default) copies key daemon events into the kernel log, so they survive a crash.

## 🚪 KRILIKD exec gate

On a KRILIKD kernel built with the opt-in **exec gate** (`CONFIG_KRILIKD_EXEC_GATE`), the monitor no longer traces init for the whole boot. The kernel holds Zygote for a moment right after `execve()` and tells the monitor, which attaches to Zygote directly; from there the hand-off to the injector is the same as before. init is not stopped on every fork, and nothing traces init anymore.

- Used automatically when `/dev/krilikd_exec_gate` exists; `exec_gate=off` in config.prop keeps the old init tracing.
- Fail-safe in the kernel: a held task continues after 3 s on its own, closing the device (monitor exit or crash) lets everything go, and more than 5 gated execs in a minute switch the gate off for the boot. The monitor then falls back to tracing init.
- The Action button shows `Zygote caught by: exec_gate` or `ptrace_init`. Every other kernel keeps working as before.

## 🪝 PLT hooks for ZN modules

ZN modules hook imports through `pltHook`. KriZygisk keeps YukiPLT as the default engine, with ByteHook and LSPlt selectable in the WebUI, and makes the chain manager around them stricter:

| Case | Before | KriZygisk |
|:---|:---|:---|
| Two libraries in one APK | the second hook joined the first one's chain and its own GOT stayed unpatched | each load has its own chain |
| Library unloaded and loaded again | a new hook attached to the stale chain and never ran | the stale chain is dropped without writing; the hook is installed |
| Thread already inside a handler | could jump to a null original | the trampoline is filled before `*original` is published |
| Image LSPlt cannot match | request stayed queued with a dead pointer | matched in the same call or refused |
| Packed `DT_ANDROID_RELA` import | not found by LSPlt | found (LSPlt `a89012e`) |
| Anonymous / custom-linker image | opaque failure | explicit "unsupported" |

`loader/test/zn_hook_host` builds the real `zn_hook.cpp` with the real LSPlt and YukiPLT and runs 38 cases, plain and under ASan/UBSan. These are host tests, not a phone run. LSPlt's own two-`mremap` window during a first patch is a known upstream limit; YukiPLT, the default, has no such window.

## 🧪 Safe resetprop for OnePlus

KriZygisk does **not** apply `spoof.prop`, a file that rewrote bootloader, verified-boot, vbmeta, warranty, OEM-unlock and build properties at boot. An old `spoof.prop` stays on disk but is not read.

The only property writer is this optional profile, **off by default**:

| Key | Value | Written only if |
|:---|:---:|:---|
| `ro.debuggable` | `0` | it exists and differs |
| `ro.secure` | `1` | it exists and differs |
| `ro.adb.secure` | `1` | it exists and differs |
| `ro.force.debuggable` | `0` | it exists and differs |

- ✅ It runs once per boot after `sys.boot_completed=1`, or when you apply it by hand. **Preview** shows every key without writing.
- ✅ At least two read-only system properties must agree that the device is a OnePlus; otherwise it writes nothing. Every model is marked *untested* until confirmed.
- ✅ It never creates a property, never rewrites a correct one, and reads every write back.
- ❌ It never touches `ro.boot.*`, vbmeta, verified-boot, warranty, OEM-unlock, build identity or `persist.*`.
- ❌ It is **not** a way to hide root, Zygisk or an unlocked bootloader, or to pass attestation, banking or anti-cheat checks.

## 🤝 ASB + KriZygisk

KriZygisk is the Zygisk provider that [AutoSystemBoost](https://github.com/krilikd-factory/AutoSystemBoost) recognises by name:

- **Recognised exactly.** ASB's provider registry knows `zygisksu` + `KriZygisk`, so its Zygisk libraries are unparked for it without guessing.
- **Real runtime state.** ASB's device page and `asbdiag` read KriZygisk's documented status files and show running / partial / not running, the config watcher and safe resetprop. A file from a previous boot is reported as stale, not as current.
- **Lighter on every app launch.** Per-process hook and ZN-plan logs are debug-only in release builds; warnings and errors are kept.

Status interface (read-only, fixed codes only), in the work directory `/data/system_de/nyazygisk/`:

| File | Fields |
|:---|:---|
| `module.prop` | `name=KriZygisk`, `monitor_status`, `zygote_<abi>_status`, `daemon_<abi>_status` |
| `watcher.status` | `watcher_mode`, `watcher_watch_state`, `last_result`, `last_error`, counters |
| `safe-resetprop.status` | `state`, `applied`, `already_ok`, `skipped_absent`, `errors` |

Recommended on OnePlus: **KernelSU Next** + KriZygisk + ASB. APatch, Magisk and other KernelSU builds remain supported.

## 🕶 The DenyList explained

Systemless root mounts overlays instead of modifying partitions. The DenyList hides them by controlling each app's mount namespace.

| App state | Sees | Typical use |
|:---|:---|:---|
| **Granted root** | root + module mounts | apps that need root |
| **On the DenyList** | a clean namespace | apps that detect root |

KriZygisk unmounts root traces from **Zygote itself**, after a safety check that aborts if a module provides critical resources such as an overlay in `/product`. Otherwise it **switches** the forked app into a cached clean namespace with `setns`.

- **APatch / KernelSU:** enable **Umount modules** for the app.
- **Magisk:** use **Configure DenyList**.

> [!IMPORTANT]
> Keep Magisk's **Enforce DenyList** off. It is Magisk's own mechanism, separate from KriZygisk, and may conflict with it.

**Known limitation:** ZN modules can target any init-spawned process in Zygisk Next and ZNNext. KriZygisk intercepts only Zygote and `hyos_spawner`.

## 🛠 Building

Requires JDK 21, Android SDK 37 with NDK `27.2.12479018` and CMake 4.1.2, plus Rust nightly with `rust-src` and [`cargo-ndk`](https://github.com/bbqsrc/cargo-ndk).

```sh
./gradlew zipRelease zipDebug                  # -> module/build/outputs/release/KriZygisk-*.zip (+ .sha256)
(cd zygiskd/hosttest && cargo test)            # config watcher, reload contract, cache ordering (host)
sh module/test/safe-resetprop/run.sh           # safe resetprop with a mock resetprop
node module/test/webui/run.js                  # WebUI in Chromium (Playwright)
loader/test/zn_hook_host/run.sh                # ZN pltHook with real LSPlt + YukiPLT (host, plain + ASan/UBSan)
```

## 🙏 Credits

- [NeoZygisk](https://github.com/JingMatrix/NeoZygisk) by JingMatrix and [NyaZygisk](https://github.com/HSSkyBoy/NyaZygisk) by NkBe — the code KriZygisk builds on (Zygisk core, Zygisk Next API, trace cleanup).
- [Magisk](https://github.com/topjohnwu/Magisk) and [Zygisk Next](https://github.com/Dr-TSNG/ZygiskNext) — Zygisk and the ZN API.
- [ZNNext](https://github.com/VeryBaaad/ZNNext), [Dobby](https://github.com/LSPosed/Dobby), [rv64hook](https://github.com/eirv/riscv64-inline-hook), [YukiPLT](https://github.com/Rouyashiki/YukiPLT), [LSPlt](https://github.com/LSPosed/LSPlt), [xz-embedded](https://github.com/tukaani-project/xz-embedded).

KriZygisk is not an upstream release and is not endorsed by the upstream authors. The base, upstream links and every intentional difference are in [UPSTREAM.md](UPSTREAM.md).

## ⚖️ License

[GNU General Public License v3.0](LICENSE), like NeoZygisk and NyaZygisk.
