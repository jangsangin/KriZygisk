//! Host tests for settings.rs: denylist_mode, dmesg_log and the modules.status text.

use crate::settings::{self, DenylistMode, LoadResult};

#[test]
fn denylist_mode_values_and_default() {
    assert_eq!(settings::parse_denylist_mode(""), DenylistMode::UnmountLoadModules);
    assert_eq!(settings::parse_denylist_mode("denylist_mode=0\n"), DenylistMode::Ignore);
    assert_eq!(settings::parse_denylist_mode("x=1\ndenylist_mode=1\r\n"), DenylistMode::UnmountSkipModules);
    assert_eq!(settings::parse_denylist_mode("denylist_mode=2"), DenylistMode::UnmountLoadModules);
    assert_eq!(settings::parse_denylist_mode("denylist_mode=7\ndenylist_mode=1"), DenylistMode::UnmountSkipModules);
    assert_eq!(settings::parse_denylist_mode("denylist_mode=0\ndenylist_mode=1"), DenylistMode::Ignore);
    assert_eq!(DenylistMode::Ignore.code(), 0);
    assert_eq!(DenylistMode::UnmountLoadModules.code(), 2);
}

#[test]
fn dmesg_log_off_by_default() {
    assert!(!settings::parse_dmesg_log(""));
    assert!(settings::parse_dmesg_log("dmesg_log=1\n"));
    assert!(!settings::parse_dmesg_log("dmesg_log=0\ndmesg_log=1\n"));
    assert!(!settings::parse_dmesg_log("dmesg_log=yes\n"));
}

#[test]
fn load_result_codes() {
    for (c, s) in [(1, "loaded"), (2, "dlopen_failed"), (3, "no_entry"), (4, "rejected")] {
        assert_eq!(LoadResult::from_code(c).map(|r| r.as_str()), Some(s));
    }
    assert_eq!(LoadResult::from_code(0), None);
    assert_eq!(LoadResult::from_code(5), None);
}

#[test]
fn modules_status_text_is_sanitized() {
    let t = settings::modules_status_text(
        "app",
        &[("modA".into(), LoadResult::Loaded), ("bad\nmodule=x|loaded".into(), LoadResult::NoEntry), ("".into(), LoadResult::Loaded)],
        &["crashy".into()],
    );
    assert_eq!(
        t,
        "schema=1\nreporter=app\nmodule=modA|loaded\nmodule=badmodulexloaded|no_entry\nmodule=crashy|suspended\n"
    );
}
