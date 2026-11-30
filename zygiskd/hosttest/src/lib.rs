//! Compiles the daemon's portable modules unchanged for the host test suite.
#[path = "../../src/cache_guard.rs"]
pub mod cache_guard;
#[path = "../../src/config_watch.rs"]
pub mod config_watch;
#[path = "../../src/exclude.rs"]
pub mod exclude;

#[cfg(test)]
mod tests;
