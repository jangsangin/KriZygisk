// src/pool.rs

//! Elastic worker pool for the daemon's connections.
//!
//! The daemon is idle almost all the time, so keeping sixteen threads parked costs memory for
//! nothing. The pool keeps `min` workers that block on the queue with no timeout (no wakeups
//! at all when idle), starts more when a job arrives and nobody is free, up to `max`, and lets
//! each extra worker exit after `idle_timeout` without work. Throughput under a burst (many
//! apps starting at boot) is the same as a fixed pool of `max`.

use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, SyncSender, TrySendError};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::Duration;

type Handler<T> = Box<dyn Fn(T) + Send + Sync>;

struct Shared<T> {
    rx: Mutex<Receiver<T>>,
    /// Workers waiting for a job (on the queue or for the queue's lock).
    idle: AtomicUsize,
    /// Workers alive.
    total: AtomicUsize,
    /// Jobs queued and not yet taken by a worker.
    pending: AtomicUsize,
    min: usize,
    max: usize,
    idle_timeout: Duration,
    name: &'static str,
    handler: Handler<T>,
}

pub struct Pool<T: Send + 'static> {
    tx: SyncSender<T>,
    shared: Arc<Shared<T>>,
}

impl<T: Send + 'static> Pool<T> {
    pub fn new(
        name: &'static str,
        min: usize,
        max: usize,
        queue: usize,
        idle_timeout: Duration,
        handler: impl Fn(T) + Send + Sync + 'static,
    ) -> Pool<T> {
        let (tx, rx) = mpsc::sync_channel(queue);
        let shared = Arc::new(Shared {
            rx: Mutex::new(rx),
            idle: AtomicUsize::new(0),
            total: AtomicUsize::new(0),
            pending: AtomicUsize::new(0),
            min: min.max(1),
            max: max.max(min.max(1)),
            idle_timeout,
            name,
            handler: Box::new(handler),
        });
        let pool = Pool { tx, shared };
        for _ in 0..pool.shared.min {
            pool.spawn_worker();
        }
        pool
    }

    /// Queues a job; starts a worker when the queued jobs outnumber the free workers and the
    /// pool may grow. Returns the job back when the queue is full.
    pub fn submit(&self, job: T) -> Result<(), T> {
        let s = &self.shared;
        s.pending.fetch_add(1, Ordering::SeqCst);
        match self.tx.try_send(job) {
            Ok(()) => {
                if s.pending.load(Ordering::SeqCst) > s.idle.load(Ordering::SeqCst) {
                    self.spawn_worker();
                }
                Ok(())
            }
            Err(TrySendError::Full(job)) | Err(TrySendError::Disconnected(job)) => {
                s.pending.fetch_sub(1, Ordering::SeqCst);
                Err(job)
            }
        }
    }

    pub fn workers(&self) -> usize {
        self.shared.total.load(Ordering::SeqCst)
    }

    fn spawn_worker(&self) {
        let shared = &self.shared;
        // Reserve a slot first so concurrent submits never overshoot `max`.
        let reserved = shared
            .total
            .fetch_update(Ordering::SeqCst, Ordering::SeqCst, |n| (n < shared.max).then_some(n + 1))
            .is_ok();
        if !reserved {
            return;
        }
        let worker = Arc::clone(shared);
        let n = shared.total.load(Ordering::SeqCst);
        let spawned = thread::Builder::new()
            .name(format!("{}-{}", shared.name, n))
            .spawn(move || worker_loop(&worker));
        if let Err(e) = spawned {
            shared.total.fetch_sub(1, Ordering::SeqCst);
            log::warn!("Failed to start a {} worker: {}", shared.name, e);
        }
    }
}

fn worker_loop<T>(s: &Shared<T>) {
    loop {
        s.idle.fetch_add(1, Ordering::SeqCst);
        let received = {
            let rx = s.rx.lock().unwrap();
            // Workers up to `min` block without a deadline; extra ones time out and leave.
            if s.total.load(Ordering::SeqCst) <= s.min {
                rx.recv().map_err(|_| RecvTimeoutError::Disconnected)
            } else {
                rx.recv_timeout(s.idle_timeout)
            }
        };
        s.idle.fetch_sub(1, Ordering::SeqCst);
        match received {
            Ok(job) => {
                s.pending.fetch_sub(1, Ordering::SeqCst);
                (s.handler)(job)
            }
            Err(RecvTimeoutError::Timeout) => {
                let left = s
                    .total
                    .fetch_update(Ordering::SeqCst, Ordering::SeqCst, |n| (n > s.min).then_some(n - 1))
                    .is_ok();
                if left {
                    return;
                }
            }
            Err(RecvTimeoutError::Disconnected) => {
                s.total.fetch_sub(1, Ordering::SeqCst);
                return;
            }
        }
    }
}
