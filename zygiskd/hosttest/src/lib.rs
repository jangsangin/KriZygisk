//! Compiles the daemon's portable modules unchanged for the host test suite.
#[path = "../../src/cache_guard.rs"]
pub mod cache_guard;
#[path = "../../src/config_watch.rs"]
pub mod config_watch;
#[path = "../../src/exclude.rs"]
pub mod exclude;
#[path = "../../src/kernel_hiding.rs"]
pub mod kernel_hiding;
#[path = "../../src/crash_guard.rs"]
pub mod crash_guard;
#[path = "../../src/settings.rs"]
pub mod settings;
#[path = "../../src/mountinfo.rs"]
pub mod mountinfo;
#[path = "../../src/pool.rs"]
pub mod pool;
#[path = "../../src/fdpass.rs"]
pub mod fdpass;
#[path = "../../src/zn_targets.rs"]
pub mod zn_targets;

#[cfg(test)]
mod tests;
#[cfg(test)]
mod kernel_hiding_tests;
#[cfg(test)]
mod crash_guard_tests;
#[cfg(test)]
mod settings_tests;
#[cfg(test)]
mod pool_tests;
#[cfg(test)]
mod mountinfo_tests;
#[cfg(test)]
mod fdpass_tests;
#[cfg(test)]
mod zn_targets_tests;
