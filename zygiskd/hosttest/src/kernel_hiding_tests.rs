//! Host tests for kernel_hiding: who owns per-app unmounting (kernel with SUSFS, or KriZygisk).
//! The SUSFS probe runs real child processes: small shell scripts stand in for the tool.

use crate::kernel_hiding::{self, Decision, Mode, Susfs};
use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::PathBuf;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::time::{Duration, Instant};

static SEQ: AtomicUsize = AtomicUsize::new(0);

struct Dir(PathBuf);
impl Dir {
    fn new() -> Dir {
        let p = std::env::temp_dir().join(format!(
            "kz-kh-{}-{}",
            std::process::id(),
            SEQ.fetch_add(1, Ordering::SeqCst)
        ));
        let _ = fs::remove_dir_all(&p);
        fs::create_dir_all(&p).unwrap();
        Dir(p)
    }
    fn script(&self, name: &str, body: &str) -> String {
        let p = self.0.join(name);
        fs::write(&p, format!("#!/bin/sh\n{}\n", body)).unwrap();
        fs::set_permissions(&p, fs::Permissions::from_mode(0o755)).unwrap();
        p.to_string_lossy().into_owned()
    }
    fn path(&self, name: &str) -> String {
        self.0.join(name).to_string_lossy().into_owned()
    }
}
impl Drop for Dir {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

#[test]
fn mode_defaults_to_auto() {
    assert_eq!(kernel_hiding::parse_mode(""), Mode::Auto);
    assert_eq!(kernel_hiding::parse_mode("anonymous_memory=1\n"), Mode::Auto);
    assert_eq!(kernel_hiding::parse_mode("kernel_hiding=maybe\n"), Mode::Auto);
    assert_eq!(kernel_hiding::parse_mode("# kernel_hiding=off\n"), Mode::Auto);
}

#[test]
fn mode_values() {
    assert_eq!(kernel_hiding::parse_mode("kernel_hiding=on"), Mode::On);
    assert_eq!(kernel_hiding::parse_mode("kernel_hiding=1\n"), Mode::On);
    assert_eq!(kernel_hiding::parse_mode("x=1\nkernel_hiding=off\r\n"), Mode::Off);
    assert_eq!(kernel_hiding::parse_mode("kernel_hiding=0 \n"), Mode::Off);
    assert_eq!(kernel_hiding::parse_mode("kernel_hiding=auto\nkernel_hiding=off\n"), Mode::Auto);
    assert_eq!(kernel_hiding::parse_mode("kernel_hiding=bad\nkernel_hiding=off\n"), Mode::Off);
}

#[test]
fn susfs_version_accepts_real_shapes() {
    for (out, want) in [
        ("v1.5.9\n", "v1.5.9"),
        ("1.5.12", "1.5.12"),
        ("\n  v2.0.0-r1  \nextra\n", "v2.0.0-r1"),
        ("V1.4.2", "V1.4.2"),
        ("v1.5", "v1.5"),
    ] {
        assert_eq!(kernel_hiding::parse_susfs_version(out).as_deref(), Some(want), "{:?}", out);
    }
}

#[test]
fn susfs_version_rejects_noise() {
    for out in [
        "",
        "\n\n",
        "Usage: ksu_susfs <cmd>",
        "unsupported",
        "v1",
        "1.x.2",
        "v12345.1",
        "v1.5.9 (kernel)",
        "v1.5.9;rm",
        "v1.5.9-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    ] {
        assert_eq!(kernel_hiding::parse_susfs_version(out), None, "{:?}", out);
    }
}

#[test]
fn decide_matrix() {
    let det = Susfs::Detected("v1.5.9".into());
    for susfs in [&det, &Susfs::Absent, &Susfs::NoAnswer, &Susfs::NotProbed] {
        for mode in [Mode::Auto, Mode::On, Mode::Off] {
            // Only KernelSU has the kernel unmount this hands over to.
            assert!(!kernel_hiding::decide(mode, false, susfs));
        }
        assert!(!kernel_hiding::decide(Mode::Off, true, susfs));
        assert!(kernel_hiding::decide(Mode::On, true, susfs));
    }
    assert!(kernel_hiding::decide(Mode::Auto, true, &det));
    assert!(!kernel_hiding::decide(Mode::Auto, true, &Susfs::Absent));
    assert!(!kernel_hiding::decide(Mode::Auto, true, &Susfs::NoAnswer));
}

#[test]
fn probe_absent_when_no_tool() {
    let d = Dir::new();
    let a = d.path("ksu_susfs");
    let b = d.path("susfs");
    assert_eq!(kernel_hiding::probe_susfs(&[&a, &b]), Susfs::Absent);
}

#[test]
fn probe_detects_version_and_passes_args() {
    let d = Dir::new();
    let a = d.script("ksu_susfs", r#"[ "$1 $2" = "show version" ] && echo v1.5.9 || echo bad"#);
    assert_eq!(kernel_hiding::probe_susfs(&[&a]), Susfs::Detected("v1.5.9".into()));
}

#[test]
fn probe_falls_through_to_second_tool() {
    let d = Dir::new();
    let a = d.script("ksu_susfs", "echo 'Usage: nothing'; exit 1");
    let b = d.script("susfs", "echo 1.5.12");
    assert_eq!(kernel_hiding::probe_susfs(&[&a, &b]), Susfs::Detected("1.5.12".into()));
    let missing = d.path("missing");
    assert_eq!(kernel_hiding::probe_susfs(&[&missing, &b]), Susfs::Detected("1.5.12".into()));
}

#[test]
fn probe_no_answer_when_tool_says_nothing_useful() {
    let d = Dir::new();
    let a = d.script("ksu_susfs", "exit 0");
    let b = d.script("susfs", "echo unsupported >&2; exit 2");
    assert_eq!(kernel_hiding::probe_susfs(&[&a, &b]), Susfs::NoAnswer);
}

#[test]
fn probe_times_out_on_hanging_tool() {
    let d = Dir::new();
    let a = d.script("ksu_susfs", "exec sleep 30");
    let start = Instant::now();
    assert_eq!(kernel_hiding::probe_susfs(&[&a]), Susfs::NoAnswer);
    assert!(start.elapsed() < Duration::from_secs(5), "probe took {:?}", start.elapsed());
}

#[test]
fn status_text_is_fixed_codes() {
    let d = Decision {
        mode: Mode::Auto,
        susfs: Susfs::Detected("v1.5.9".into()),
        kernel_owns: true,
    };
    assert_eq!(
        kernel_hiding::status_text(&d),
        "schema=1\nmode=auto\nsusfs=detected\nsusfs_version=v1.5.9\nunmount_owner=kernel\n"
    );
    let d = Decision { mode: Mode::Off, susfs: Susfs::NotProbed, kernel_owns: false };
    assert_eq!(
        kernel_hiding::status_text(&d),
        "schema=1\nmode=off\nsusfs=not_probed\nsusfs_version=\nunmount_owner=krizygisk\n"
    );
    let d = Decision { mode: Mode::On, susfs: Susfs::Absent, kernel_owns: true };
    assert!(kernel_hiding::status_text(&d).contains("susfs=absent\n"));
    let d = Decision { mode: Mode::Auto, susfs: Susfs::NoAnswer, kernel_owns: false };
    assert!(kernel_hiding::status_text(&d).contains("susfs=no_answer\n"));
}

#[test]
fn write_status_is_atomic_and_overwrites() {
    let dir = Dir::new();
    let d = Decision { mode: Mode::Off, susfs: Susfs::NotProbed, kernel_owns: false };
    fs::write(dir.0.join("kernel_hiding.status"), "old").unwrap();
    kernel_hiding::write_status(&dir.0, &d);
    let got = fs::read_to_string(dir.0.join("kernel_hiding.status")).unwrap();
    assert_eq!(got, kernel_hiding::status_text(&d));
    assert!(!dir.0.join("kernel_hiding.status.tmp").exists());
}

#[test]
fn init_is_once_and_respects_off() {
    let dir = Dir::new();
    let cfg = dir.0.join("config.prop");
    fs::write(&cfg, "kernel_hiding=off\n").unwrap();
    assert!(!kernel_hiding::kernel_owns());
    let first = kernel_hiding::init(cfg.to_str().unwrap(), true);
    assert_eq!(first.mode, Mode::Off);
    assert_eq!(first.susfs, Susfs::NotProbed);
    assert!(!first.kernel_owns);
    // A later config change does not flip the decision inside one daemon lifetime.
    fs::write(&cfg, "kernel_hiding=on\n").unwrap();
    let second = kernel_hiding::init(cfg.to_str().unwrap(), true);
    assert_eq!(second, first);
    assert!(!kernel_hiding::kernel_owns());
}
