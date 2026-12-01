//! SCM_RIGHTS receive: every descriptor the kernel installs in the daemon is either returned or
//! closed, on every path (KriZygisk FD contract). Counts this process's open fds around each case.
use crate::fdpass::recv_fd_cloexec;
use std::os::fd::{AsRawFd, RawFd};

/// Descriptors of this test's own memfds that are open in this process. Counting only these
/// keeps the check exact while other host tests open and close fds in parallel threads.
fn open_fds() -> usize {
    std::fs::read_dir("/proc/self/fd")
        .map(|d| {
            d.filter_map(|e| e.ok())
                .filter(|e| std::fs::read_link(e.path()).map(|l| l.to_string_lossy().starts_with("/memfd:kz-fdpass-test")).unwrap_or(false))
                .count()
        })
        .unwrap_or(0)
}

/// The fdpass tests share the memfd name, so they run one at a time.
static SERIAL: std::sync::Mutex<()> = std::sync::Mutex::new(());
fn serial() -> std::sync::MutexGuard<'static, ()> {
    SERIAL.lock().unwrap_or_else(|e| e.into_inner())
}

fn pair(ty: libc::c_int) -> (RawFd, RawFd) {
    let mut sv = [0 as RawFd; 2];
    assert_eq!(unsafe { libc::socketpair(libc::AF_UNIX, ty | libc::SOCK_CLOEXEC, 0, sv.as_mut_ptr()) }, 0);
    (sv[0], sv[1])
}

/// Sends `payload` bytes with `fds` attached (fds may be empty).
fn send_with_fds(sock: RawFd, payload: &[u8], fds: &[RawFd]) {
    let mut iov = libc::iovec { iov_base: payload.as_ptr() as *mut _, iov_len: payload.len() };
    let mut msg: libc::msghdr = unsafe { std::mem::zeroed() };
    msg.msg_iov = &mut iov;
    msg.msg_iovlen = 1;
    let mut buf = vec![0u8; 256];
    if !fds.is_empty() {
        let len = std::mem::size_of_val(fds);
        msg.msg_control = buf.as_mut_ptr() as *mut _;
        msg.msg_controllen = unsafe { libc::CMSG_SPACE(len as u32) } as _;
        unsafe {
            let c = libc::CMSG_FIRSTHDR(&msg);
            (*c).cmsg_level = libc::SOL_SOCKET;
            (*c).cmsg_type = libc::SCM_RIGHTS;
            (*c).cmsg_len = libc::CMSG_LEN(len as u32) as _;
            std::ptr::copy_nonoverlapping(fds.as_ptr() as *const u8, libc::CMSG_DATA(c), len);
        }
    }
    let r = unsafe { libc::sendmsg(sock, &msg, libc::MSG_NOSIGNAL) };
    assert!(r >= 0, "sendmsg: {}", std::io::Error::last_os_error());
}

fn memfd() -> RawFd {
    let fd = unsafe { libc::memfd_create(c"kz-fdpass-test".as_ptr(), libc::MFD_CLOEXEC) };
    assert!(fd >= 0);
    fd
}

fn close(fd: RawFd) { unsafe { libc::close(fd); } }

/// Runs one receive with `fds` memfds attached and returns (ok, cloexec, leaked fds).
fn case(ty: libc::c_int, payload: &[u8], nfds: usize) -> (bool, bool, isize) {
    let (a, b) = pair(ty);
    let fds: Vec<RawFd> = (0..nfds).map(|_| memfd()).collect();
    send_with_fds(b, payload, &fds);
    for fd in &fds { close(*fd); }
    let before = open_fds() as isize;
    let r = recv_fd_cloexec(a);
    let (ok, cloexec) = match &r {
        Ok(fd) => (true, unsafe { libc::fcntl(fd.as_raw_fd(), libc::F_GETFD) } & libc::FD_CLOEXEC != 0),
        Err(_) => (false, false),
    };
    drop(r);
    let after = open_fds() as isize;
    close(a); close(b);
    (ok, cloexec, after - before)
}

#[test]
fn one_fd_stream_and_dgram() {
    let _g = serial();
    for ty in [libc::SOCK_STREAM, libc::SOCK_DGRAM] {
        let (ok, cloexec, leaked) = case(ty, b"x", 1);
        assert!(ok && cloexec && leaked == 0, "ty {ty}: ok={ok} cloexec={cloexec} leaked={leaked}");
    }
}

#[test]
fn extra_fds_are_closed() {
    let _g = serial();
    for n in [2, 3] {
        let (ok, _, leaked) = case(libc::SOCK_DGRAM, b"x", n);
        assert!(!ok && leaked == 0, "{n} fds: ok={ok} leaked={leaked}");
    }
}

#[test]
fn no_fd_is_an_error_without_leak() {
    let _g = serial();
    let (ok, _, leaked) = case(libc::SOCK_DGRAM, b"x", 0);
    assert!(!ok && leaked == 0);
}

/// A zero-length datagram is valid on SOCK_DGRAM and can carry SCM_RIGHTS. The ZN broker reads a
/// DGRAM socket whose other end app processes inherit, so this path must not cost the root
/// daemon a descriptor per datagram.
#[test]
fn zero_byte_datagram_with_fd_does_not_leak() {
    let _g = serial();
    let (ok, _, leaked) = case(libc::SOCK_DGRAM, b"", 1);
    assert!(!ok && leaked == 0, "zero-byte datagram: ok={ok} leaked={leaked}");
    let (a, b) = pair(libc::SOCK_DGRAM);
    let before = open_fds();
    for _ in 0..100 {
        let fd = memfd();
        send_with_fds(b, b"", &[fd]);
        close(fd);
        let _ = recv_fd_cloexec(a);
    }
    let after = open_fds();
    close(a); close(b);
    assert_eq!(after, before, "100 zero-byte datagrams leaked {} fds", after as isize - before as isize);
}

#[test]
fn closed_stream_peer() {
    let _g = serial();
    let (a, b) = pair(libc::SOCK_STREAM);
    close(b);
    let before = open_fds();
    assert!(recv_fd_cloexec(a).is_err());
    assert_eq!(open_fds(), before);
    close(a);
}

/// Contract over the daemon sources: every socket or pipe the daemon creates itself is CLOEXEC,
/// because companions are started with fork+exec (Command::spawn) and would otherwise inherit
/// the daemon's listener and helper pipes (and everything they spawn would, too).
#[test]
fn daemon_creates_only_cloexec_sockets_and_pipes() {
    let dir = concat!(env!("CARGO_MANIFEST_DIR"), "/../src");
    let mut bad = Vec::new();
    for e in std::fs::read_dir(dir).unwrap().filter_map(|e| e.ok()) {
        let p = e.path();
        if p.extension().map(|x| x != "rs").unwrap_or(true) { continue; }
        let src = std::fs::read_to_string(&p).unwrap();
        for (i, line) in src.lines().enumerate() {
            let code = line.split("//").next().unwrap_or("");
            let plain_socket = code.contains(" socket(AddressFamily") || code.contains("net::socket(");
            let plain_pipe = code.contains("pipe::pipe()") || code.contains("libc::pipe(");
            let raw_socket = code.contains("libc::socket(") && !code.contains("SOCK_CLOEXEC");
            if plain_socket || plain_pipe || raw_socket {
                bad.push(format!("{}:{}: {}", p.display(), i + 1, line.trim()));
            }
        }
    }
    assert!(bad.is_empty(), "fds created without CLOEXEC:\n{}", bad.join("\n"));
}
