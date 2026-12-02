//! Which `zn_modules.txt` targets KriZygisk can serve. std only, so the host suite
//! (zygiskd/hosttest) compiles this file unchanged.
//!
//! A ZN plan is requested only by processes KriZygisk itself injects: Zygote (app_process32/64)
//! and HyperOS hyos_spawner. A line naming any other process (a native service such as
//! surfaceflinger, an init-started daemon, `name=system_server`, which is never the exe
//! basename) can never be matched. Such targets are reported as unsupported instead of being
//! listed as if they would load. The reasons are in the code, not guesses: SELinux rules exist
//! only for zygote and system_server, the crash guard and crash-loop breaker attribute only
//! those, and the exec gate watches only app_process and hyos_spawner.

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ZnTarget {
    Zygote,
    HyosSpawner,
    Unsupported,
}

const ZYGOTE_NAMES: &[&str] = &["zygote", "zygote64", "zygote32", "app_process", "app_process32", "app_process64"];
const ZYGOTE_PATHS: &[&str] = &["/system/bin/app_process", "/system/bin/app_process32", "/system/bin/app_process64"];
const HYOS_PATHS: &[&str] = &["/system_ext/bin/hyos_spawner", "/system/bin/hyos_spawner"];

/// Classifies the first token of a `zn_modules.txt` line (`name=<x>` or `path=<exe>`).
pub fn classify(target: &str) -> ZnTarget {
    if let Some(name) = target.strip_prefix("name=") {
        if ZYGOTE_NAMES.contains(&name) {
            return ZnTarget::Zygote;
        }
        if name == "hyos_spawner" {
            return ZnTarget::HyosSpawner;
        }
    } else if let Some(path) = target.strip_prefix("path=") {
        if ZYGOTE_PATHS.contains(&path) {
            return ZnTarget::Zygote;
        }
        if HYOS_PATHS.contains(&path) {
            return ZnTarget::HyosSpawner;
        }
    }
    ZnTarget::Unsupported
}

/// The target text the WebUI shows for one module: its targets in file order, an unsupported
/// one marked as such. Lines with fewer than two tokens are not entries (as in the plan scan).
pub fn describe(content: &str) -> (String, Vec<String>) {
    let mut shown = Vec::new();
    let mut unsupported = Vec::new();
    for line in content.lines() {
        let parts: Vec<&str> = line.split_whitespace().collect();
        if parts.len() < 2 {
            continue;
        }
        if classify(parts[0]) == ZnTarget::Unsupported {
            shown.push(format!("{} (unsupported: not a Zygote or hyos_spawner process)", parts[0]));
            unsupported.push(parts[0].to_string());
        } else {
            shown.push(parts[0].to_string());
        }
    }
    let text = if shown.is_empty() { "unknown".to_string() } else { shown.join(", ") };
    (text, unsupported)
}
