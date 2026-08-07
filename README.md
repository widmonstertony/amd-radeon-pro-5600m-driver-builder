# AMD Radeon Pro 5600M Falcon 26.6.1 Toolkit

[中文说明](README.zh-CN.md) | English

A reproducible build, installation, verification, rollback, and security-audit toolkit for the AMD Radeon Pro 5600M in the Intel `MacBookPro16,4` running Windows through Boot Camp.

The validated combination uses:

- AMD Software 26.6.1 user-mode components;
- Project Falcon's dedicated Radeon Pro 5600M INF/CAT;
- the AMD 22.6.1-compatible `amdkmdag.sys` (`30.0.21030.1003`);
- bananakid 24.12.1 as the rollback baseline.

> This is an independent community toolkit. It is not affiliated with AMD, Apple, Project Falcon, or bananakid. It is not WHQL-certified and is not guaranteed to work with any anti-cheat product.

## Public release and driver binaries

Download the small toolkit ZIP from [GitHub Releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases).

The public release intentionally contains **no AMD driver binaries, CAT files, private keys, or third-party certificates**. AMD's current EULA does not grant permission to publicly redistribute or publish the driver software. The toolkit therefore builds the ready-to-install package locally from copies obtained by the user from their respective sources.

You need these local source folders:

1. [Official AMD Software 26.6.1](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-6-1.html), extracted to reveal `WT6A_INF\u0201163.inf` and `B026079`.
2. [Project Falcon](https://github.com/icywire/project-falcon) at commit `baaa80babb28dd2ac4d90e84796429e9d4ec2cdb`.
3. [bananakid Radeon Pro 5600M 24.12.1](https://github.com/bananakid/amd-radeon-pro-5600m-boot-camp), used only as the verified compatible kernel and rollback source.

The build script checks exact SHA-256 values. It refuses unknown or changed source packages.

## Verified hardware result

Validated on 2026-08-07:

| Item | Result |
|---|---|
| Computer | Apple `MacBookPro16,4` |
| Hardware ID | `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41` |
| Device state after reboot | `ProblemCode=0` |
| Falcon INF | `u0201163.inf` |
| Display version | `32.0.21043.12001` |
| Kernel version | `30.0.21030.1003` |
| Kernel SHA-256 | `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF` |
| Kernel signature | Valid AMD embedded signature |
| Game test | Forza Horizon 6 reported working normally |
| HVCI runtime validation | Passed on this machine: `HvciActive=True`, driver `ProblemCode=0` |
| Anti-cheat certification | None |

## Quick start from the Release ZIP

### 1. Build the offline installation kit

Extract the Release ZIP and double-click:

```text
BUILD-PACKAGE.cmd
```

Enter the three local source paths when prompted. The default output is:

```text
AMD5600M-Falcon-26.6.1-OfflineKit
```

The builder:

- locates and verifies the exact official AMD 26.6.1 display payload;
- verifies Project Falcon's INF/CAT hashes;
- normalizes the INF to the exact byte form covered by the audited CAT;
- replaces only the three expected files;
- includes the verified bananakid rollback `Driver` folder;
- creates a complete `KIT-MANIFEST.json` with SHA-256 for every exported file;
- rejects PFX/P12 private-key containers.

### 2. Validate before installation

Open the generated offline kit and run:

```text
START.cmd
```

Choose `1 - Validate package`. This does not modify Windows.

### 3. Enter the one-time F7 boot session

Open Windows Settings and navigate to:

```text
System → Recovery → Advanced startup → Restart now
Troubleshoot → Advanced options → Startup Settings → Restart
Press 7 or F7: Disable driver signature enforcement
```

Do not enable permanent `testsigning` and do not use `nointegritychecks`.

### 4. Install

After returning from the F7 boot, open `START.cmd` and choose:

```text
2 - Deploy driver
```

The deployment requires an Administrator terminal. It verifies the currently loaded baseline, records rollback state, installs the package, force-binds the exact hardware ID, and automatically rolls back if immediate validation fails.

### 5. Reboot and verify

Reboot normally, open `START.cmd`, and choose:

```text
3 - Verify after reboot
```

Success requires all of the following:

- `ProblemCode=0`;
- a service name beginning with `amduw23g-201163-`;
- kernel version `30.0.21030.1003`;
- the expected kernel SHA-256.

If validation fails, choose `4 - Roll back`.

## AMD Software UI

After the driver passes reboot verification, run this file from the generated offline kit as Administrator:

```text
Falcon_Driver_26.6.1\B026079\ccc2_install.exe
```

Run the toolkit verification again after installing the UI.

## Memory integrity and anti-cheat

The loaded AMD kernel passes basic static HVCI checks: NX, Force Integrity, Dynamic Base, `0x1000` section alignment, and no RWX sections. On 2026-08-07, HVCI was also observed running (`CodeIntegrityOptions=0x0000F401`) while the Radeon Pro 5600M remained at `ProblemCode=0` with the expected kernel hash and no matching recent Code Integrity rejection event. This validates this exact machine/configuration, not every Windows build or Mac.

Use menu option `6` to query HVCI status. Read [Security and anti-cheat notes](docs/SECURITY-AND-ANTICHEAT.md) before attempting to enable it.

The Project Falcon CAT is self-signed and is not trusted by Windows on the validated machine. The bananakid “WHQL Digital Signature Link” stages a different genuine AMD WHQL package that does not contain the 5600M `DEV_7360` hardware ID. It does not re-sign this Falcon package and cannot guarantee EAC, BattlEye, or Vanguard compatibility.

## Main files

- `BUILD-PACKAGE.cmd` — interactive local package builder.
- `START.cmd` — bilingual install/verify/rollback menu.
- `Install-AMD5600MFalcon2661.ps1` — fixed-hash deployment engine.
- `scripts/Build-AMD5600MFalconPackage.ps1` — reproducible package assembly.
- `scripts/Test-AMD5600MSecurity.ps1` — read-only security and signature audit.
- `scripts/Set-AMD5600MMemoryIntegrity.ps1` — HVCI status/trial controls.
- `docs/REINSTALL.md` — reinstall and recovery procedure.
- `config/validated-package.json` — machine-readable validated constants.

## License scope

The MIT license applies only to the original scripts and documentation in this repository. AMD, Apple, Project Falcon, and bananakid files remain subject to their respective owners' terms. See [NOTICE.md](NOTICE.md).
