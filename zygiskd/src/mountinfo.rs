// src/mountinfo.rs

//! `/proc/<pid>/mountinfo`, the four fields the daemon uses (mount id, root, mount point,
//! source). Parsed by hand instead of through the `procfs` crate, with the same rules: fields
//! are taken as written (no unescaping), the source "none" or "" is no source, and a malformed
//! line fails the whole read. Pure; host-tested.

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MountEntry {
    pub mnt_id: i32,
    pub root: String,
    pub mount_point: String,
    pub mount_source: Option<String>,
}

fn parse_line(line: &str) -> Option<MountEntry> {
    let mut f = line.split(' ');
    let mnt_id: i32 = f.next()?.parse().ok()?;
    let _parent: i32 = f.next()?.parse().ok()?;
    let _majmin = f.next()?;
    let root = f.next()?.to_owned();
    let mount_point = f.next()?.to_owned();
    let _options = f.next()?;
    // Optional fields up to the "-" separator; the known tags carry a number.
    loop {
        let field = f.next()?;
        if field == "-" {
            break;
        }
        let mut s = field.split(':');
        match s.next()? {
            "shared" | "master" | "propagate_from" => {
                let _: i32 = s.next()?.parse().ok()?;
            }
            _ => {}
        }
    }
    let _fs_type = f.next()?;
    let mount_source = match f.next()? {
        "none" | "" => None,
        x => Some(x.to_owned()),
    };
    let _super_options = f.next()?;
    Some(MountEntry { mnt_id, root, mount_point, mount_source })
}

/// Every line, or None when one of them is malformed.
pub fn parse(text: &str) -> Option<Vec<MountEntry>> {
    text.lines().map(parse_line).collect()
}
