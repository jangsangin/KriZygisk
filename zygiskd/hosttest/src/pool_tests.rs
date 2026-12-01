//! Host tests for the daemon's elastic worker pool.

use crate::pool::Pool;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Barrier};
use std::thread;
use std::time::{Duration, Instant};

fn wait_until(limit: Duration, f: impl Fn() -> bool) -> bool {
    let end = Instant::now() + limit;
    while Instant::now() < end {
        if f() {
            return true;
        }
        thread::sleep(Duration::from_millis(5));
    }
    f()
}

#[test]
fn starts_with_min_workers() {
    let p: Pool<u32> = Pool::new("t", 2, 16, 8, Duration::from_millis(100), |_| {});
    assert!(wait_until(Duration::from_secs(1), || p.workers() == 2));
}

#[test]
fn grows_under_load_never_past_max_and_runs_every_job() {
    let done = Arc::new(AtomicUsize::new(0));
    let gate = Arc::new(Barrier::new(9)); // 8 jobs + this test
    let (d, g) = (Arc::clone(&done), Arc::clone(&gate));
    let p = Pool::new("t", 2, 8, 64, Duration::from_millis(200), move |_: u32| {
        g.wait(); // every job blocks until all 8 run at once
        d.fetch_add(1, Ordering::SeqCst);
    });
    for i in 0..8 {
        p.submit(i).unwrap();
    }
    gate.wait(); // only reachable if 8 workers ran the 8 jobs concurrently
    assert!(wait_until(Duration::from_secs(2), || done.load(Ordering::SeqCst) == 8));
    assert!(p.workers() <= 8);
    // More work than workers queues up and still completes.
    let more = Arc::new(AtomicUsize::new(0));
    let m = Arc::clone(&more);
    let q = Pool::new("t", 1, 3, 64, Duration::from_millis(200), move |_: u32| {
        thread::sleep(Duration::from_millis(5));
        m.fetch_add(1, Ordering::SeqCst);
    });
    for i in 0..30 {
        q.submit(i).unwrap();
    }
    assert!(wait_until(Duration::from_secs(3), || more.load(Ordering::SeqCst) == 30));
    assert!(q.workers() <= 3);
}

#[test]
fn shrinks_back_to_min_after_idle() {
    let gate = Arc::new(Barrier::new(7));
    let g = Arc::clone(&gate);
    let p = Pool::new("t", 2, 6, 64, Duration::from_millis(100), move |_: u32| {
        g.wait();
    });
    for i in 0..6 {
        p.submit(i).unwrap();
    }
    gate.wait();
    assert!(wait_until(Duration::from_secs(1), || p.workers() == 6), "grew to {}", p.workers());
    assert!(wait_until(Duration::from_secs(3), || p.workers() == 2), "shrank to {}", p.workers());
    thread::sleep(Duration::from_millis(400));
    assert_eq!(p.workers(), 2, "never below min");
}

#[test]
fn full_queue_hands_the_job_back() {
    let gate = Arc::new(Barrier::new(2));
    let g = Arc::clone(&gate);
    let p = Pool::new("t", 1, 1, 1, Duration::from_millis(100), move |_: u32| {
        g.wait();
    });
    p.submit(1).unwrap(); // taken by the only worker, which blocks
    assert!(wait_until(Duration::from_secs(1), || p.submit(2).is_ok()));
    assert_eq!(p.submit(3), Err(3));
    gate.wait();
    let g2 = Arc::clone(&gate);
    thread::spawn(move || g2.wait());
}
