# AMD Radeon Pro 5600M — R6.4 + Adrenalin 26.12.1

**[Download 26.12.1 Full Offline Kit](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/AMD5600M-R64-26.12.1-Full-Offline-Kit.7z)** · [SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/AMD5600M-R64-26.12.1-Full-Offline-Kit.7z.sha256.txt) · [Install and recover](RELEASE_NOTES.26121.md#install-and-recover) · [中文说明](README.zh-CN.md)

Unofficial hybrid with an unsigned display INF for the Intel Boot Camp **MacBookPro16,4** with Radeon Pro 5600M REV_41. The 2025-06-11 date comes from the retained R6.4 kernel. DirectX, Vulkan and OpenGL user-mode components and AMD Software are from 26.12.1. The full kit includes offline recovery for the 26.11.2 driver and panel and the factory R6.4 display driver.

| Version | Verified on one Mac | Still to test |
| --- | --- | --- |
| 26.12.1 | Reboot, AMD Software, Black Myth: Wukong with an existing FSR 4.1.2 setup | Forza Horizon 6 and additional machines |
| 26.11.2 | AMD Software, Forza Horizon 6 launch, Black Myth: Wukong | Comparative long-term stability |

Both builds showed lower clocks after warm-up. Use `TEST-WUKONG-CLOCKS.cmd` on AC power to estimate time above 1000 MHz. [Measurements and build instructions](kits/r64-26.12.1/README.md)

## Previous version and rollback downloads · 26.11.2

- **[Download Offline Menu Edition (551 MB)](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Offline-Menu.7z)**
- **[Download Full Offline Kit (1.48 GB)](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z)**

It targets the Intel Boot Camp MacBook Pro `MacBookPro16,4` with Radeon Pro 5600M, hardware ID `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`.

## Verified on the reference MacBook Pro

AMD Software opened and its System page showed version 26.11.2 and identified the Radeon Pro 5600M. A native DirectX 12 test loaded the 26.11.2 driver DLL, and the user entered Forza Horizon 6 after a normal restart.

![Live AMD Software System page showing version 26.11.2 and the detected Radeon Pro 5600M](docs/5600m-26.11.2-amd-software.png)

## Install 26.11.2

Both archives include the Forza-tested R6.4 + 26.11.2 driver, the matching AMD Software app, and the offline runtime. Extract the archive with 7-Zip before using it.

- The **Offline Menu Edition** installs the driver and app from `5600M-26.11.2.cmd` and can restore a backed-up driver. To restore the original R6.4 driver, copy `Recovery/AMD-Official-R6.4-Full.zip` from the extracted Full Offline Kit into the menu edition's `Recovery` folder, then choose option `6`.
- The **Full Offline Kit** is `AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z`. It includes separate install, app repair, and rollback commands plus the original AMD R6.4 recovery ZIP.

Enter Windows Startup Settings **7/F7** once, then run the menu as administrator and choose `1`, or run `INSTALL-ALL.cmd` as administrator in the full edition. Restart normally and use menu option `4` or `CHECK-AFTER-REBOOT.cmd` to verify the installation.

![Offline Menu Edition CMD menu with driver, AMD Software, verification, and rollback options](docs/5600m-26.11.2-banana-kit-menu.png)

The original menu is shown above. Toolkit 2 adds option **8** for ReBAR checks and recovery.

You can also assemble a kit locally from the two original AMD packages. [Offline builder download](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-R64-26.11.2-Offline-Builder.zip) · [26.11.2 build guide](README.26112.md)

## ReBAR disabled after upgrading from 26.9.1

The [issue #5](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/issues/5) update reads individual 64-bit allocations from Windows Configuration Manager, including large memory descriptors. The 512 MiB requirement still applies. The refreshed 26.12.1 kit includes this fix in `REBAR.cmd`. The archived 26.11.2 kits retain their original tools.

For an existing 26.11.2 or 26.12.1 installation, [download ReBAR.ps1](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/ReBAR.ps1) outside the extracted kit to preserve its integrity checks. Open PowerShell in the download folder. No driver reinstall is required. If **System Settings Change** appears at each boot, leave it visible and run only `Check` to identify the window owner, adapter problem code and allocated ranges. If GPU-Z already shows ReBAR enabled, compare the AMD Software status before considering any change.

1. Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\ReBAR.ps1 -Action Check`. This reads the active 5600M driver and Windows memory ranges. Only proceed if firmware ReBAR is already enabled and the GPU has a range of at least 512 MiB.
2. In administrator PowerShell, repeat the command with `-Action Enable`. The script backs up the original values on that adapter and sets the [three community ReBAR flags](https://github.com/xCuri0/ReBarUEFI/wiki/Common-issues-%28and-fixes%29) together. Restart Windows normally.
3. Repeat `Check` and confirm SmartAccess Memory in AMD Software. If the driver resets a value or SAM stays disabled, run `-Action Restore` as administrator and restart. Restore before changing drivers or using DDU, which can remove the backup.

### If ControlMode returns to zero on restart

The 26.9.1 kit used `amdkmdag.sys` file version `30.0.21030.1003`. Both 26.11.2 and 26.12.1 keep Boot Camp R6.4 `30.0.13045.22003`. The following test keeps the installed kernel.

Run **C** in the updated `REBAR.cmd` or use `Check`. It now asks AMD ADLX about SAM independently of the Windows allocation. With `Enabled`, leave the settings alone even if ControlMode is zero. `Unknown` means the query failed. Check AMD Software before proceeding.

**Experimental, only for the reset reported in #5.** If SAM is off after restart, a single allocation is 8 GiB, the three flags read `1/1/0`, and `DisableWorkstation` is absent or zero, you can try **T** as administrator. Restore an existing override and restart before testing. The standalone equivalent is `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\ReBAR.ps1 -Action TestSAM`.

This saves all four values and sets them to 1 to test a workstation setting used by the 26.9.1 kit. It may affect workstation features. Restart, run **C** and check AMD Software. If SAM stays off or you see problems, use **R** (`-Action Restore`) as administrator and restart. The tool installs no startup task. The reset and restore logic passed simulated tests. SAM activation on the reporter's custom UEFI remains unverified.

## Previous versions

[26.9.1 GUI documentation](README.2691.md) · [All releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases)
