# AMD Radeon Pro 5600M Falcon 26.6.1 Toolkit — Release 1

## Highlights

- Reproducible local build from exact, user-supplied AMD/Project Falcon/bananakid sources.
- Fixed SHA-256 validation for all critical source and output files.
- Bilingual `START.cmd` menu for validation, deployment, reboot verification, rollback, security audit, and HVCI status.
- Automatic rollback when immediate deployment checks fail.
- Complete offline-kit manifest generation.
- English and Simplified Chinese README files.
- Public Release asset is source/tooling only and contains no AMD binaries, private keys, or certificates.

## Validated result

- Apple `MacBookPro16,4`
- Radeon Pro 5600M exact hardware ID
- Display version `32.0.21043.12001`
- AMD kernel `30.0.21030.1003`
- Reboot result `ProblemCode=0`
- HVCI active with the driver still at `ProblemCode=0`
- Forza Horizon 6 reported working normally

## Important limitations

- Installation requires a one-time Windows F7 boot session because the modified driver package is not WHQL-certified.
- HVCI passed on the validated machine, but other Windows builds and Mac models still require their own test.
- Anti-cheat compatibility is not certified or guaranteed.
- Driver binaries are not included because third-party redistribution rights have not been granted.
