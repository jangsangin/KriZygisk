//! zn_modules.txt targets: the ones KriZygisk serves, and native/init targets reported as
//! unsupported instead of being listed as if they would load.
use crate::zn_targets::{ZnTarget, classify, describe};

#[test]
fn supported_targets() {
    for t in ["name=zygote", "name=zygote64", "name=zygote32", "name=app_process64", "name=app_process32",
              "path=/system/bin/app_process64", "path=/system/bin/app_process32", "path=/system/bin/app_process"] {
        assert_eq!(classify(t), ZnTarget::Zygote, "{t}");
    }
    for t in ["name=hyos_spawner", "path=/system_ext/bin/hyos_spawner", "path=/system/bin/hyos_spawner"] {
        assert_eq!(classify(t), ZnTarget::HyosSpawner, "{t}");
    }
}

#[test]
fn native_and_init_targets_are_unsupported() {
    for t in ["path=/system/bin/surfaceflinger", "name=netd", "name=system_server", "name=init",
              "path=/vendor/bin/hw/android.hardware.audio.service", "path=/system/bin/app_process64x",
              "name=", "path=", "zygote", "/system/bin/app_process64"] {
        assert_eq!(classify(t), ZnTarget::Unsupported, "{t}");
    }
}

#[test]
fn description_marks_unsupported_targets() {
    let content = "name=zygote companion lib/a.so\n\npath=/system/bin/surfaceflinger lib/b.so\nbogus\nname=hyos_spawner lib/c.so\n";
    let (text, unsupported) = describe(content);
    assert_eq!(
        text,
        "name=zygote, path=/system/bin/surfaceflinger (unsupported: not a Zygote or hyos_spawner process), name=hyos_spawner"
    );
    assert_eq!(unsupported, vec!["path=/system/bin/surfaceflinger".to_string()]);
    assert_eq!(describe("").0, "unknown");
    assert_eq!(describe("only_one_token\n").0, "unknown");
}
