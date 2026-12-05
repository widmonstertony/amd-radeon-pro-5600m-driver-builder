# AMD Radeon Pro 5600M Community Hybrid Toolkit

[中文说明](README.zh-CN.md) | English

**New R6.4 + 26.11.2 release.** For the full 26.11.2 user-mode stack and AMD Software on the Boot Camp R6.4 kernel, see the [offline builder and Forza launch verification](README.26112.md). The original 26.9.1 GUI documentation follows below.

## 26.9.1 GUI

A bilingual WPF GUI and PowerShell toolkit for building and installing a personal AMD Software 26.9.1 offline kit on the validated Intel Boot Camp profile below:

- Apple `MacBookPro16,4`
- AMD Radeon Pro 5600M
- `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`

The installer refuses unsupported hardware. “Any MacBook” is not a support claim: other Apple AMD GPU profiles need their own tested INF delta and reboot evidence.

## What the personal kit contains

- AMD Software 26.9.1 user-mode payload (`32.0.21045.9003`);
- the audited Radeon Pro 5600M INF compatibility configuration for Apple hardware;
- the AMD-signed compatible `amdkmdag.sys` `30.0.21030.1003`;
- the GUI, installer, rollback engine, bilingual guides and a complete SHA-256 manifest.

The public GitHub release contains **tooling only**. AMD's EULA does not permit this project to republish the full AMD package or modified AMD files. The GUI therefore builds the full package locally from files the user already lawfully holds. Once built, that **personal offline kit is self-contained** and can be saved for a future Windows reinstall without additional driver downloads.

AMD EULA: <https://www.amd.com/en/legal/eula/amd-software-eula.html>

Official AMD 26.9.1 release and download page: <https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-9-1.html>

When launched from a complete personal kit, the GUI automatically switches to **full offline installer mode**: source-file fields and the build stage disappear, and the workflow starts directly at Validate. The modified driver payload, AMD Software and GUI are already inside that private kit, so installation and later Windows reinstalls require no network connection or additional download. The original 986 MB AMD installer is not retained in the finished kit.

## GUI quick start

Download the source-toolkit ZIP from [GitHub Releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases), extract it, then double-click:

```text
START-GUI-2691.cmd
```

The GUI keeps errors visible, writes detailed logs and persists progress across restarts. Language defaults to the Windows UI language; theme defaults to the Windows app light/dark setting and follows changes while open. Header controls allow System/English/Chinese and System/Light/Dark overrides, which are remembered. Windows security requires two restarts, but the normal workflow has only one large **Recommended next step** button. No PowerShell script needs to be opened manually.

1. For the first build, select the exact official AMD 26.9.1 installer and compatible AMD-signed `amdkmdag.sys`, accept the AMD EULA, then press the large button.
2. Keep pressing that same large button as its label advances through **Build → Validate → Prepare → F7**.
3. In Windows Startup Settings choose `7` or `F7` (disable driver signature enforcement for this boot only), then reopen `START-GUI-2691.cmd`.
4. Press the large button to install the driver and AMD Software; press it again when it changes to **Restart normally**.
5. After the normal restart, reopen `START-GUI.cmd` and press the large **Verify** button. Success requires the driver, service, kernel, HVCI state and AMD Software version to all match.

Manual task buttons remain hidden under **Advanced recovery controls** and are not needed in the normal flow.

The detailed illustrated control flow is in [GUI-GUIDE.md](docs/GUI-GUIDE.md). Reinstallation steps are in [REINSTALL.md](docs/REINSTALL.md).

## Security model

- Does not enable permanent `testsigning` or `nointegritychecks`.
- Uses Windows Advanced Startup option 7/F7 only for the first modified-INF binding.
- Records and restores the original Memory Integrity configuration.
- Requires a later normal boot; verification rejects the installation boot's `BootId`.
- Requires `ProblemCode=0`, the exact compatible service and exact running-kernel SHA-256.
- Verifies fixed SHA-256 values and valid embedded signatures for critical AMD binaries and the direct MSI payload.
- Keeps the previous OEM INF name for rollback when it remains in Driver Store.

Modified INF/catalog relationships are not WHQL trusted. Core Isolation/Memory Integrity may run after installation on the validated machine, but this project does not certify anti-cheat compatibility. Kernel anti-cheat policies can change independently; read [SECURITY-AND-ANTICHEAT.md](docs/SECURITY-AND-ANTICHEAT.md).

## Exact expected values

| Item | Expected value |
|---|---|
| Display version | `32.0.21045.9003` |
| Compatible kernel version | `30.0.21030.1003` |
| Compatible kernel SHA-256 | `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF` |
| Built INF SHA-256 | `3C96687F45E171EDA9133221BC076FE0F9A55E6EA405ECB67867E9C958BB4C37` |
| Official CAT SHA-256 | `3A7D5011F2B9571473BBE96119F1E61FB0692CCD0B04BF9FC994010B15AC971F` |
| AMD Settings MSI version | `2026.0821.0147.2068` |
| Supported hardware ID | `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41` |

## Command line

Build the complete personal offline kit:

```powershell
.\scripts\Build-AMD5600MFalcon2691OfflineKit.ps1 `
  -OfficialInstallerPath 'D:\Sources\whql-amd-software-adrenalin-edition-26.9.1-win11-a.exe' `
  -CompatibleKernelPath 'D:\Sources\amdkmdag.sys' `
  -OutputRoot 'D:\AMD5600M-Falcon-26.9.1-OfflineKit' `
  -AcceptAmdEula
```

Prepare, install after F7, then verify after a normal restart:

```powershell
.\Install-AMD5600MFalcon2691Candidate.ps1 -DriverRoot '.\Falcon_Driver_26.9.1' -Prepare
.\Install-AMD5600MFalcon2691Candidate.ps1 -DriverRoot '.\Falcon_Driver_26.9.1' -Deploy -InstallSoftware
.\Install-AMD5600MFalcon2691Candidate.ps1 -DriverRoot '.\Falcon_Driver_26.9.1' -Verify
```

Rollback or explicitly restore the recorded Memory Integrity configuration:

```powershell
.\Install-AMD5600MFalcon2691Candidate.ps1 -Rollback
.\Install-AMD5600MFalcon2691Candidate.ps1 -RestoreSecurity
```

## Project status

Validated on 2026-09-09 after a normal restart. The recorded result is `BootId 290 → 291`, `ProblemCode=0`, HVCI active (`Code Integrity 0x0000F401`), display version `32.0.21045.9003`, the exact compatible running kernel, AMD Settings MSI `2026.0821.0147.2068`, and a valid-signed `RadeonSoftware.exe 25.10.45.09`. The GUI validation lifecycle and UTF-8 output tests passed with no matching crash event. See `config/validated-package-26.9.1.json` for the machine-readable evidence.

This is not an AMD, Apple, Microsoft or Project Falcon product. MIT covers only this repository's original scripts and documentation; upstream materials remain subject to their owners' terms. See [NOTICE.md](NOTICE.md).

Despite legacy filenames containing `Falcon`, this 26.9.1 build is not an icywire/Project Falcon release. Project Falcon's published 5600M packages use a different compatibility-kernel lineage. This project combines AMD 26.9.1 user-mode components with the AMD-signed `30.0.21030.1003` compatibility kernel obtained from the user's bananakid package.
