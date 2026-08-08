# AMD Radeon Pro 5600M Falcon 26.6.1 Toolkit

[中文说明](README.zh-CN.md) | English

A bilingual GUI and PowerShell toolkit that builds and installs the validated AMD Software 26.6.1 package for the Radeon Pro 5600M in the Intel `MacBookPro16,4` running Windows through Boot Camp.

The final ready kit contains one driver package only:

- AMD Software 26.6.1 user-mode components (`32.0.21043.12001`);
- Project Falcon's dedicated Radeon Pro 5600M INF/CAT;
- the AMD-compatible `amdkmdag.sys` `30.0.21030.1003` kernel carried by Project Falcon.

It does **not** include or require a complete bananakid rollback package.

> This is an independent community project, not an AMD, Apple, or Project Falcon product. The modified package is not WHQL-certified. Anti-cheat compatibility is not certified or guaranteed.

## Download and clean-Windows workflow

Download the latest small toolkit ZIP from [GitHub Releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases), extract it, and double-click:

```text
START-GUI.cmd
```

The application provides buttons for:

1. downloading AMD 26.6.1 and the audited Project Falcon commit;
2. verifying exact hashes and building a single ready package;
3. restarting to Windows Advanced Startup;
4. installing the driver and AMD Software together;
5. reboot verification, security audit, and uninstall/recovery.

This is reusable after a clean Windows installation. The default ready-package directory is:

```text
%USERPROFILE%\Downloads\AMD5600M-Falcon-26.6.1\AMD5600M-Falcon-26.6.1-Ready
```

Copy that generated directory to external storage if you want a fully offline reinstall kit.

## Why the public Release is small

bananakid's reported 454 MB file is a 7z archive. The verified local copy is 476,568,019 bytes compressed but 1.74 GiB after extraction. The earlier version of this toolkit produced about 3.33 GiB because it duplicated two complete driver trees: Falcon plus a bananakid rollback package.

This version outputs only the Falcon package. During preparation it downloads the official AMD installer and Project Falcon, extracts only the required display payload and 13 MB compressed compatible kernel, and can delete temporary sources after a successful build.

The public GitHub Release still contains no AMD driver binaries, modified AMD binaries, private keys, or third-party certificates. AMD binaries are downloaded directly from AMD after the user explicitly accepts AMD's EULA and are assembled locally.

## Installation sequence

### 1. Download and build

Open `START-GUI.cmd`, check the AMD EULA box, then click **Download + Build**. The application verifies:

- official AMD installer SHA-256;
- official `u0201163.inf`, CAT, and current kernel hashes;
- Project Falcon's exact commit INF/CAT hashes;
- compatible kernel version, AMD embedded signature, and SHA-256;
- final file count and every critical output hash.

### 2. Enter the one-time F7 boot

Click **Advanced startup**, then choose:

```text
Troubleshoot → Advanced options → Startup Settings → Restart
Press 7 or F7: Disable driver signature enforcement
```

This one-time boot is required because the package catalog is not Microsoft/WHQL trusted. The toolkit does not enable permanent `testsigning` or `nointegritychecks`.

### 3. Install driver and AMD Software

After returning to Windows, reopen `START-GUI.cmd` and click **Install driver + AMD Software**. The installer:

- refuses permanent test-signing mode;
- confirms the current one-time signing policy;
- adds and force-binds the exact Radeon Pro 5600M hardware ID;
- verifies the service, kernel hash, and immediate device status;
- launches AMD's signed `ccc2_install.exe`;
- records the previously bound INF for recovery without bundling a second driver.

### 4. Reboot and verify

Reboot normally, reopen the GUI, and click **Verify after reboot**. Success requires:

- `ProblemCode=0`;
- service name beginning with `amduw23g-201163-`;
- kernel version `30.0.21030.1003`;
- kernel SHA-256 `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF`.

## Recovery without a bundled old package

The installer records the INF that was bound before deployment. **Uninstall Falcon** first attempts to bind that existing Driver Store package. If it no longer exists, it removes Falcon and asks Windows to rescan; Windows then selects another available driver or Microsoft Basic Display Adapter.

This recovery is smaller and avoids carrying an additional 1.7 GiB driver tree. It is not a promise that Windows will have an older AMD package available after a completely clean install.

## Verified result

Validated on 2026-08-07:

| Item | Result |
|---|---|
| Computer | Apple `MacBookPro16,4` |
| Hardware ID | `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41` |
| Device after reboot | `ProblemCode=0` |
| Display version | `32.0.21043.12001` |
| Kernel version | `30.0.21030.1003` |
| HVCI | Observed active with `ProblemCode=0` on this machine |
| Game test | Forza Horizon 6 reported working normally |
| Anti-cheat certification | None |

Read [Security and anti-cheat notes](docs/SECURITY-AND-ANTICHEAT.md) before relying on HVCI or an online anti-cheat product.

## Command-line alternatives

Automatic local preparation:

```powershell
.\scripts\Prepare-AMD5600MSlimKit.ps1 `
  -AcceptAmdEula -DownloadMissing
```

Install driver and AMD Software after the F7 boot:

```powershell
.\Install-AMD5600MFalcon2661.ps1 `
  -DriverRoot '.\AMD5600M-Falcon-26.6.1-Ready\Falcon_Driver_26.6.1' `
  -Deploy -InstallSoftware
```

Verify after reboot:

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Verify
```

## Main files

- `START-GUI.cmd` / `START.cmd` — bilingual graphical application.
- `scripts/AMD5600M-GUI.ps1` — WPF GUI.
- `scripts/Prepare-AMD5600MSlimKit.ps1` — direct downloads, extraction, and one-package build.
- `scripts/Build-AMD5600MFalconPackage.ps1` — reproducible fixed-hash assembler.
- `Install-AMD5600MFalcon2661.ps1` — install, AMD Software, verification, and recovery engine.
- `scripts/Test-AMD5600MSecurity.ps1` — read-only security audit.
- `docs/REINSTALL.md` — clean-install and offline reuse guide.

## License scope

The MIT license applies only to original scripts and documentation in this repository. AMD, Apple, and Project Falcon materials remain subject to their respective owners' terms. See [NOTICE.md](NOTICE.md).
