//! Receiving a file descriptor over a Unix socket (SCM_RIGHTS). std + libc only, so the host
//! test suite (zygiskd/hosttest) compiles this file unchanged.
use std::os::fd::{FromRawFd, OwnedFd, RawFd};

/// Receives a single file descriptor accompanied by a 1-byte payload via `SCM_RIGHTS`,
/// setting `FD_CLOEXEC` atomically. Works on both `SOCK_STREAM` and `SOCK_DGRAM` Unix sockets.
pub fn recv_fd_cloexec(sockfd: RawFd) -> std::io::Result<OwnedFd> {
    let mut dummy: u8 = 0;
    let mut iov = libc::iovec {
        iov_base: &mut dummy as *mut u8 as *mut libc::c_void,
        iov_len: 1,
    };
    #[repr(C)]
    union ControlBuf {
        _align: libc::cmsghdr,
        buf: [u8; 64],
    }
    let cmsg_space = unsafe { libc::CMSG_SPACE(std::mem::size_of::<RawFd>() as u32) as usize };
    assert!(cmsg_space <= 64);
    let mut control = ControlBuf { buf: [0u8; 64] };
    let mut msg: libc::msghdr = unsafe { std::mem::zeroed() };
    msg.msg_iov = &mut iov;
    msg.msg_iovlen = 1;
    msg.msg_control = unsafe { control.buf.as_mut_ptr() as *mut libc::c_void };
    msg.msg_controllen = cmsg_space as _;

    let n = loop {
        let ret = unsafe { libc::recvmsg(sockfd, &mut msg, libc::MSG_CMSG_CLOEXEC) };
        if ret < 0 {
            let err = std::io::Error::last_os_error();
            if err.raw_os_error() == Some(libc::EINTR) {
                continue;
            }
            return Err(err);
        }
        break ret;
    };

    let mut received: Option<OwnedFd> = None;
    let mut overflow = false;
    unsafe {
        let mut cmsg = libc::CMSG_FIRSTHDR(&msg);
        while !cmsg.is_null() {
            if (*cmsg).cmsg_level == libc::SOL_SOCKET && (*cmsg).cmsg_type == libc::SCM_RIGHTS {
                let hdr_len = libc::CMSG_LEN(0) as usize;
                let total_len = (*cmsg).cmsg_len as usize;
                if total_len >= hdr_len {
                    let nfds = (total_len - hdr_len) / std::mem::size_of::<RawFd>();
                    let data = libc::CMSG_DATA(cmsg);
                    for i in 0..nfds {
                        let mut fd: RawFd = -1;
                        std::ptr::copy_nonoverlapping(
                            data.add(i * std::mem::size_of::<RawFd>()),
                            &mut fd as *mut RawFd as *mut u8,
                            std::mem::size_of::<RawFd>(),
                        );
                        if fd >= 0 {
                            if received.is_none() {
                                received = Some(OwnedFd::from_raw_fd(fd));
                            } else {
                                overflow = true;
                                libc::close(fd);
                            }
                        }
                    }
                }
            }
            cmsg = libc::CMSG_NXTHDR(&msg, cmsg);
        }
    }

    // Checked only after the walk above: descriptors that came with a zero-length message (a
    // valid SOCK_DGRAM datagram) are already installed here and must be closed, not dropped on
    // the floor. `received` closes on return.
    if n == 0 {
        return Err(std::io::Error::new(
            std::io::ErrorKind::UnexpectedEof,
            "peer closed socket while receiving fd",
        ));
    }

    if (msg.msg_flags & libc::MSG_CTRUNC) != 0 || overflow {
        return Err(std::io::Error::new(
            std::io::ErrorKind::InvalidData,
            "control message truncated or contained extra fds",
        ));
    }

    received.ok_or_else(|| {
        std::io::Error::new(
            std::io::ErrorKind::InvalidData,
            "no SCM_RIGHTS file descriptor attached",
        )
    })
}
