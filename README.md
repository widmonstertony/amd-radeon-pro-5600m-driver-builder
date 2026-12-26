# AMD Radeon Pro 5600M — R6.4 + Adrenalin 26.11.2

- **[Download Offline Menu Edition (551 MB)](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Offline-Menu.7z)**
- **[Download Full Offline Kit (1.48 GB)](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z)**

[中文说明](README.zh-CN.md) · [Latest release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/latest)

**Current version: R6.4 + 26.11.2.** This community build combines AMD's Boot Camp R6.4 kernel `30.0.13045.22003` with the complete Adrenalin 26.11.2 Display2 user-mode stack and the matching AMD Software 26.11.2 app.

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

**Toolkit 2** includes the optional workaround for [issue #5](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/issues/5). Choose **8** in the menu edition or open `REBAR.cmd` in the full kit. Use **C** to check, **E** as administrator to enable and **C** after a normal restart. Check AMD Software and use **R** to restore if needed.

If you already installed Toolkit 1, [download ReBAR.ps1](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/ReBAR.ps1) separately and open PowerShell in its folder.

1. Run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\ReBAR.ps1 -Action Check`. This reads the active 5600M driver and Windows memory ranges. Only proceed if firmware ReBAR is already enabled and the GPU has a range of at least 512 MiB.
2. In administrator PowerShell, repeat the command with `-Action Enable`. The script backs up the original values on that adapter and sets the [three community ReBAR flags](https://github.com/xCuri0/ReBarUEFI/wiki/Common-issues-%28and-fixes%29) together. Restart Windows normally.
3. Repeat `Check` and confirm SmartAccess Memory in AMD Software. If the driver resets a value or SAM stays disabled, run `-Action Restore` as administrator and restart. Restore before changing drivers or using DDU, which can remove the backup.

The 26.11.2 kit uses a different kernel from 26.9.1. Registry persistence alone cannot confirm SAM operation. Verification on a custom-UEFI 5600M is pending.

## Previous versions

[26.9.1 GUI documentation](README.2691.md) · [All releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases)
