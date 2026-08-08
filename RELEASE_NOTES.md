# AMD Radeon Pro 5600M Falcon 26.6.1 Toolkit — GUI single-package release

## Highlights

- New bilingual WPF GUI launched by `START-GUI.cmd` or `START.cmd`.
- Direct AMD 26.6.1 and fixed Project Falcon commit downloads.
- Explicit AMD EULA acceptance before the official driver download.
- One final Falcon driver package; no complete bananakid rollback tree.
- Project Falcon's 13 MB compressed compatible kernel is extracted locally and checked against the validated SHA-256.
- One-button driver plus AMD Software installation after the required F7 boot.
- Recovery restores the previously bound Driver Store INF when available, or safely removes Falcon and rescans devices.
- English and Simplified Chinese documentation for clean-Windows and offline reuse.

## Validated result

- Apple `MacBookPro16,4`
- Radeon Pro 5600M exact hardware ID
- Display version `32.0.21043.12001`
- AMD kernel `30.0.21030.1003`
- Reboot result `ProblemCode=0`
- HVCI active with the driver still at `ProblemCode=0`
- Forza Horizon 6 reported working normally

## Important limitations

- The public release contains tooling only; AMD binaries are downloaded directly and assembled locally.
- Installation requires a one-time Windows F7 session because the modified package is not WHQL trusted.
- Anti-cheat compatibility is not certified or guaranteed.
