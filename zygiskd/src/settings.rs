// src/settings.rs

//! Small config.prop switches read by the daemon outside the exclusion store, and the
//! module status file the WebUI shows. Pure functions, tested on the host.

/// How apps on the root manager's DenyList ("umount modules") are treated.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DenylistMode {
    /// KriZygisk ignores the DenyList: modules load, KriZygisk does not unmount.
    Ignore = 0,
    /// Unmount, and do not load any module (like an app on KriZygisk's exclusion list).
    UnmountSkipModules = 1,
    /// Unmount, and still load modules (the long-standing default).
    UnmountLoadModules = 2,
}

impl DenylistMode {
    pub fn code(self) -> u8 {
        self as u8
    }
}

/// `denylist_mode=0|1|2`; the first valid line wins, anything else is the default (2).
pub fn parse_denylist_mode(config: &str) -> DenylistMode {
    for line in config.lines() {
        match line.trim_end_matches(['\r', ' ', '\t']) {
            "denylist_mode=0" => return DenylistMode::Ignore,
            "denylist_mode=1" => return DenylistMode::UnmountSkipModules,
            "denylist_mode=2" => return DenylistMode::UnmountLoadModules,
            _ => {}
        }
    }
    DenylistMode::UnmountLoadModules
}

/// `dmesg_log=1` mirrors the daemon's warnings and errors into the kernel log (off by default).
pub fn parse_dmesg_log(config: &str) -> bool {
    for line in config.lines() {
        match line.trim_end_matches(['\r', ' ', '\t']) {
            "dmesg_log=1" | "dmesg_log=on" => return true,
            "dmesg_log=0" | "dmesg_log=off" => return false,
            _ => {}
        }
    }
    false
}

/// What a module did in the process that reported (wire codes from the injector).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum LoadResult {
    Loaded = 1,
    DlopenFailed = 2,
    NoEntry = 3,
    Rejected = 4,
}

impl LoadResult {
    pub fn from_code(c: u8) -> Option<LoadResult> {
        match c {
            1 => Some(LoadResult::Loaded),
            2 => Some(LoadResult::DlopenFailed),
            3 => Some(LoadResult::NoEntry),
            4 => Some(LoadResult::Rejected),
            _ => None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            LoadResult::Loaded => "loaded",
            LoadResult::DlopenFailed => "dlopen_failed",
            LoadResult::NoEntry => "no_entry",
            LoadResult::Rejected => "rejected",
        }
    }
}

fn clean_name(s: &str) -> String {
    s.chars().filter(|c| c.is_ascii_alphanumeric() || "._-+@".contains(*c)).take(128).collect()
}

/// `modules.status`: one line per served module with its result, then one per module
/// suspended by the crash guard. `process` names the reporter's kind, not the app.
pub fn modules_status_text(process: &str, results: &[(String, LoadResult)], suspended: &[String]) -> String {
    let mut out = format!("schema=1\nreporter={}\n", clean_name(process));
    for (name, r) in results {
        let n = clean_name(name);
        if !n.is_empty() {
            out += &format!("module={}|{}\n", n, r.as_str());
        }
    }
    for name in suspended {
        let n = clean_name(name);
        if !n.is_empty() {
            out += &format!("module={}|suspended\n", n);
        }
    }
    out
}

/// A JSON string literal (quotes, backslashes and control characters escaped).
pub fn json_str(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

/// One `modules_list` entry, keys in the order serde_json used to write them.
pub fn module_json(name: &str, kind: &str, target: &str, companion: bool) -> String {
    format!(
        "{{\"companion\":{},\"name\":{},\"target\":{},\"type\":{}}}",
        companion,
        json_str(name),
        json_str(target),
        json_str(kind)
    )
}
