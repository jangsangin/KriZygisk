//! Host tests for the hand-written mountinfo parser (replaces the procfs crate).

use crate::mountinfo::{parse, MountEntry};

#[test]
fn parses_the_fields_the_daemon_uses() {
    let text = "22 1 0:21 / /proc rw,nosuid,nodev,noexec,relatime shared:5 - proc proc rw\n\
                40 23 7:0 / /data/adb/modules rw,relatime shared:12 master:3 - ext4 /dev/block/loop0 rw,seclabel\n\
                41 23 0:56 /adb/modules/a/system/bin /system/bin/x ro,relatime - overlay KSU ro\n\
                42 23 0:57 / /mnt/none rw - tmpfs none rw\n\
                43 23 0:58 / /mnt/empty rw unbindable - tmpfs  rw\n";
    let v = parse(text).expect("valid");
    assert_eq!(v.len(), 5);
    assert_eq!(v[0], MountEntry { mnt_id: 22, root: "/".into(), mount_point: "/proc".into(), mount_source: Some("proc".into()) });
    assert_eq!(v[1].mount_point, "/data/adb/modules");
    assert_eq!(v[1].mount_source.as_deref(), Some("/dev/block/loop0"));
    assert_eq!(v[2].root, "/adb/modules/a/system/bin");
    assert_eq!(v[2].mount_source.as_deref(), Some("KSU"));
    assert_eq!(v[3].mount_source, None, "\"none\" is no source");
    assert_eq!(v[4].mount_source, None, "an empty source is no source");
}

#[test]
fn fields_are_taken_as_written() {
    // mountinfo escapes spaces as \040; like procfs, the text is not unescaped.
    let v = parse("50 1 0:1 / /mnt/a\\040b rw - tmpfs tmpfs rw").unwrap();
    assert_eq!(v[0].mount_point, "/mnt/a\\040b");
}

#[test]
fn a_malformed_line_fails_the_whole_read() {
    assert!(parse("22 1 0:21 / /proc rw - proc proc rw\nbroken line\n").is_none());
    assert!(parse("x 1 0:21 / /proc rw - proc proc rw").is_none(), "mount id must be a number");
    assert!(parse("22 1 0:21 / /proc rw shared:x - proc proc rw").is_none(), "tag values are numbers");
    assert!(parse("22 1 0:21 / /proc rw shared:5 proc proc rw").is_none(), "the separator is required");
    assert!(parse("22 1 0:21 / /proc rw - proc proc").is_none(), "super options are required");
    assert_eq!(parse("").unwrap(), Vec::new());
}
