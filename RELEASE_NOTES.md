# Falcon 26.7.1 Toolkit release notes

## v26.7.1-toolkit.1

- Adds an exact-hash local builder for a complete personal AMD Software 26.7.1 offline kit.
- Adds a redesigned bilingual WPF GUI with build, security preparation, F7 install, direct AMD Software MSI installation, normal-boot verification and rollback stages.
- Replaces the hanging `WULaunchApp` wait with signed, fixed-hash direct MSI installation and individual logs.
- Enforces the single validated `MacBookPro16,4` Radeon Pro 5600M hardware ID.
- Records install `BootId`; post-reboot verification refuses to pass in the original F7 session.
- Requires `ProblemCode=0`, exact INF/service/running-kernel values, restored HVCI when configured, and AMD Settings MSI `2026.0713.1703.2068`.
- Public asset remains source-only. The full personal AMD package is generated locally and is not redistributed through GitHub.

Normal-boot validation passed on 2026-08-08. Evidence is recorded in `config/validated-package.json`. This validates only the exact listed MacBookPro16,4 hardware profile; anti-cheat compatibility is not certified.
