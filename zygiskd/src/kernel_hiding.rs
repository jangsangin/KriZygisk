// src/kernel_hiding.rs

//! Who owns per-app module unmounting: the kernel (KRILIKD + SUSFS) or KriZygisk.
//!
//! On a KernelSU kernel with SUSFS, the kernel already unmounts module traces for the apps the
//! root manager marks "Umount modules" (KernelSU's `kernel_umount` at setuid, which SUSFS hooks
//! into). KriZygisk's own path - scanning Zygote's mountinfo, unmounting in Zygote and switching
//! apps between root and clean mount namespaces - then repeats the same work. With the kernel as
//! the owner, the daemon keeps `kernel_umount` on (instead of turning it off) and tells the
//! injector, through a private process flag, to skip those steps for the apps the kernel covers.
//!
//! What SUSFS does not cover stays on: linker/solist cleanup and Zygote memory ("fossil") cleanup
//! work on user-space structures the kernel never sees.
//!
//! `kernel_hiding` in config.prop: `auto` (default) hands the work to the kernel only when the
//! root stack is KernelSU and a SUSFS userspace tool reports a version; `on` forces it on
//! KernelSU; `off` keeps KriZygisk's own unmounting. Other root stacks always keep it.

use std::fs;
use std::io::Read;
use std::path::Path;
use std::process::{Command, Stdio};
use std::sync::OnceLock;
use std::thread;
use std::time::{Duration, Instant};

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Mode {
    Auto,
    On,
    Off,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Susfs {
    /// A SUSFS tool answered with this version.
    Detected(String),
    /// No SUSFS tool is installed.
    Absent,
    /// A tool exists but gave no version (no kernel support, or it failed).
    NoAnswer,
    /// Not probed (not KernelSU, or mode `off`).
    NotProbed,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Decision {
    pub mode: Mode,
    pub susfs: Susfs,
    pub kernel_owns: bool,
}

/// SUSFS userspace tools: susfs4ksu's name and the shorter one some kernels ship.
pub const SUSFS_BINS: [&str; 2] = ["/data/adb/ksu/bin/ksu_susfs", "/data/adb/ksu/bin/susfs"];
const PROBE_TIMEOUT: Duration = Duration::from_secs(2);

static DECISION: OnceLock<Decision> = OnceLock::new();

/// The `kernel_hiding` value from config.prop text; the first recognised line wins, anything
/// else (missing, misspelt) is `auto`.
pub fn parse_mode(config: &str) -> Mode {
    for line in config.lines() {
        match line.trim_end_matches(['\r', ' ', '\t']) {
            "kernel_hiding=auto" => return Mode::Auto,
            "kernel_hiding=on" | "kernel_hiding=1" => return Mode::On,
            "kernel_hiding=off" | "kernel_hiding=0" => return Mode::Off,
            _ => {}
        }
    }
    Mode::Auto
}

/// A version from a SUSFS tool's `show version` output: its first non-empty line, when that
/// looks like a version ("v1.5.9", "1.5.12", "v2.0.0-r1"); anything else is no answer.
pub fn parse_susfs_version(out: &str) -> Option<String> {
    let line = out.lines().map(str::trim).find(|l| !l.is_empty())?;
    let body = line.strip_prefix('v').or_else(|| line.strip_prefix('V')).unwrap_or(line);
    let mut parts = body.split(['.', '-', '_']);
    let major = parts.next()?;
    let minor = parts.next()?;
    let digits = |s: &str| !s.is_empty() && s.len() <= 4 && s.bytes().all(|b| b.is_ascii_digit());
    if !digits(major) || !digits(minor) || line.len() > 32 {
        return None;
    }
    if !line.bytes().all(|b| b.is_ascii_alphanumeric() || b".-_".contains(&b)) {
        return None;
    }
    Some(line.to_owned())
}

pub fn decide(mode: Mode, is_ksu: bool, susfs: &Susfs) -> bool {
    if !is_ksu {
        return false;
    }
    match mode {
        Mode::Off => false,
        Mode::On => true,
        Mode::Auto => matches!(susfs, Susfs::Detected(_)),
    }
}

/// Runs `<bin> show version` with a deadline; output is read only after the child exited.
fn run_with_timeout(bin: &str) -> Option<String> {
    let mut child = Command::new(bin)
        .args(["show", "version"])
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::null())
        .spawn()
        .ok()?;
    let start = Instant::now();
    loop {
        match child.try_wait() {
            Ok(Some(_)) => break,
            Ok(None) if start.elapsed() < PROBE_TIMEOUT => thread::sleep(Duration::from_millis(20)),
            _ => {
                let _ = child.kill();
                let _ = child.wait();
                return None;
            }
        }
    }
    let mut out = String::new();
    child.stdout.take()?.take(4096).read_to_string(&mut out).ok()?;
    Some(out)
}

pub fn probe_susfs(bins: &[&str]) -> Susfs {
    let mut any = false;
    for bin in bins {
        if !Path::new(bin).is_file() {
            continue;
        }
        any = true;
        if let Some(version) = run_with_timeout(bin).as_deref().and_then(parse_susfs_version) {
            return Susfs::Detected(version);
        }
    }
    if any { Susfs::NoAnswer } else { Susfs::Absent }
}

/// Decides once per daemon start; later calls return the same answer.
pub fn init(config_path: &str, is_ksu: bool) -> &'static Decision {
    DECISION.get_or_init(|| {
        let mode = parse_mode(&fs::read_to_string(config_path).unwrap_or_default());
        let susfs = if is_ksu && mode != Mode::Off { probe_susfs(&SUSFS_BINS) } else { Susfs::NotProbed };
        let kernel_owns = decide(mode, is_ksu, &susfs);
        Decision { mode, susfs, kernel_owns }
    })
}

/// Whether the kernel owns per-app unmounting in this daemon's lifetime (false before `init`).
pub fn kernel_owns() -> bool {
    DECISION.get().is_some_and(|d| d.kernel_owns)
}

/// The `kernel_hiding.status` text: fixed codes only.
pub fn status_text(d: &Decision) -> String {
    let mode = match d.mode {
        Mode::Auto => "auto",
        Mode::On => "on",
        Mode::Off => "off",
    };
    let (susfs, version) = match &d.susfs {
        Susfs::Detected(v) => ("detected", v.as_str()),
        Susfs::Absent => ("absent", ""),
        Susfs::NoAnswer => ("no_answer", ""),
        Susfs::NotProbed => ("not_probed", ""),
    };
    format!(
        "schema=1\nmode={}\nsusfs={}\nsusfs_version={}\nunmount_owner={}\n",
        mode,
        susfs,
        version,
        if d.kernel_owns { "kernel" } else { "krizygisk" }
    )
}

/// Writes `kernel_hiding.status` next to config.prop, atomically.
pub fn write_status(dir: &Path, d: &Decision) {
    let tmp = dir.join("kernel_hiding.status.tmp");
    let dst = dir.join("kernel_hiding.status");
    if fs::write(&tmp, status_text(d)).is_ok() {
        let _ = fs::rename(&tmp, &dst);
    }
}
