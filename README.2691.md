# AMD Radeon Pro 5600M · 26.9.1 Community Hybrid

This is a complete offline test kit for the exact **MacBookPro16,4 / Radeon Pro 5600M** hardware ID:

`PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`

The package includes the driver payload, AMD Software, and a bilingual GUI; no additional download is required during installation. It combines AMD 26.9.1 user-mode components and AMD Software (display version `32.0.21045.9003`) with the previously validated AMD-signed kernel `30.0.21030.1003`. It is therefore a hybrid compatibility build—not a pure 26.9.1 kernel and not an official AMD, Apple, or Project Falcon release.

This exact build passed a normal-reboot test on the reference MacBookPro16,4 on 2026-09-09: `BootId 290 → 291`, `ProblemCode=0`, HVCI active (`0x0000F401`), the pinned live-kernel hash, AMD Software `25.10.45.09`, and valid AMD signatures. Every installation still performs its own final verification.

This is not an icywire/Project Falcon release. Legacy filenames retain `Falcon` only for compatibility with earlier versions of this toolkit. The actual combination is AMD 26.9.1 user-mode components plus the AMD-signed `30.0.21030.1003` compatibility kernel obtained from the user's bananakid package.

## Installation

1. Fully extract the archive and double-click `START-GUI.cmd`.
2. In the GUI, use only the prominent **Recommended next step** button.
3. The GUI first verifies every file and its pinned SHA-256.
4. Follow the GUI to temporarily prepare Memory Integrity and enter Windows Advanced Startup.
5. In Startup Settings choose **7/F7: Disable driver signature enforcement**. After Windows starts, open `START-GUI.cmd` again.
6. Choose **Install everything**. After the driver and AMD Software finish, perform one **normal restart**—do not select F7 this time.
7. Reopen the GUI and run final verification. Completion is recorded only after `ProblemCode=0`, the live kernel, AMD Software, and signature checks all pass.

If the candidate fails its immediate device checks, the installer attempts to restore the pre-install driver automatically. Do not remove your stable driver package before final verification succeeds.

## Important

- 26.9.1 passed the reference-machine normal-reboot test, but remains an unsupported community compatibility build.
- The modified INF no longer matches the official WHQL catalog, so installation requires a one-time 7/F7 boot.
- The scripts do not enable permanent `testsigning` and do not bypass Secure Boot or anti-cheat systems.
- The original Memory Integrity setting is restored. Runtime availability still depends on the compatible kernel and current Windows configuration.
- Any device other than the exact hardware ID above is rejected.

On failure, keep the GUI Activity output and the package-root `AMD5600M-Falcon2691-*.log` file.
