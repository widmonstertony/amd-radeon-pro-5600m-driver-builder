# Falcon 26.7.1 Toolkit release notes

## v26.7.1-toolkit.2

- Detects a complete private offline package and hides every source/build input, starting directly at the six-stage installer.
- Defaults language to the Windows UI language and theme to the Windows app light/dark setting, with remembered English/Chinese and Light/Dark overrides.
- Links the original AMD 26.7.1 release/download page for provenance.
- Keeps the public GitHub asset source-only; a locally built private full package remains self-contained and requires no network or additional download.

## v26.7.1-toolkit.1

- Adds an exact-hash local builder for a complete personal AMD Software 26.7.1 offline kit.
- Adds a redesigned bilingual WPF GUI with build, security preparation, F7 install, direct AMD Software MSI installation, normal-boot verification and rollback stages.
- Replaces the hanging `WULaunchApp` wait with signed, fixed-hash direct MSI installation and individual logs.
- Enforces the single validated `MacBookPro16,4` Radeon Pro 5600M hardware ID.
- Records install `BootId`; post-reboot verification refuses to pass in the original F7 session.
- Requires `ProblemCode=0`, exact INF/service/running-kernel values, restored HVCI when configured, and AMD Settings MSI `2026.0713.1703.2068`.
- Public asset remains source-only. The full personal AMD package is generated locally and is not redistributed through GitHub.

Normal-boot validation passed on 2026-08-08. Evidence is recorded in `config/validated-package.json`. This validates only the exact listed MacBookPro16,4 hardware profile; anti-cheat compatibility is not certified.
