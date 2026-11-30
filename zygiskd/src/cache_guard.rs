// src/cache_guard.rs

//! Ordering between the exclusion snapshot and the shared process-flag cache (KriZygisk).
//!
//! The race it closes: a `GetProcessFlags` worker computes an answer from snapshot N, the
//! watcher publishes snapshot N+1 and clears the cache, and only then does the worker store
//! its (old) answer - which would then be served from the cache until the next change.
//!
//! Protocol, with one lock (the cache's write lock):
//! 1. A reload publishes the new snapshot and raises the generation while holding the
//!    snapshot lock (`exclude::Store`), and only afterwards clears the cache under the
//!    cache lock ([`invalidate`]).
//! 2. A worker records the generation together with its answer (same snapshot lock), and
//!    stores the answer under the cache lock only if that generation is still current and
//!    caching is allowed ([`insert_if_current`]).
//!
//! Either the store happens before the clear (and the clear removes it), or the clear
//! happened first - then the generation had already moved on and the store is skipped.

use std::sync::Mutex;

/// Runs `insert` under `lock` only if `computed` is still the current generation and the
/// cache may be used. Returns whether it inserted.
pub fn insert_if_current<T>(
    lock: &Mutex<T>,
    computed: u64,
    current: impl Fn() -> u64,
    allowed: impl Fn() -> bool,
    insert: impl FnOnce(&mut T),
) -> bool {
    let mut guard = lock.lock().unwrap();
    if !allowed() || current() != computed {
        return false;
    }
    insert(&mut guard);
    true
}

/// Clears the cache under `lock`. Call it after the new generation is published.
pub fn invalidate<T>(lock: &Mutex<T>, clear: impl FnOnce(&mut T)) {
    let mut guard = lock.lock().unwrap();
    clear(&mut guard);
}
