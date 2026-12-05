# AMD Radeon Pro 5600M — R6.4 + Adrenalin 26.11.2

- **[Download Banana Kit-style menu edition (551 MB)](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-Forza-R64-26.11.2-BananaStyle.7z)**
- **[Download full offline edition (1.48 GB)](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-Forza-R64-26.11.2-Final.7z)**

[中文说明](README.zh-CN.md) · [Latest release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/latest)

**Current version: R6.4 + 26.11.2.** This community build combines AMD's Boot Camp R6.4 kernel `30.0.13045.22003` with the complete Adrenalin 26.11.2 Display2 user-mode stack and the matching AMD Software 26.11.2 app.

It targets the Intel Boot Camp MacBook Pro `MacBookPro16,4` with Radeon Pro 5600M, hardware ID `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`.

## Verified on the reference MacBook Pro

AMD Software opened and its System page showed version 26.11.2 and identified the Radeon Pro 5600M. A native DirectX 12 test loaded the 26.11.2 driver DLL, and the user entered Forza Horizon 6 after a normal restart.

![Live AMD Software System page showing version 26.11.2 and the detected Radeon Pro 5600M](docs/5600m-26.11.2-amd-software.png)

## Install 26.11.2

Both archives include the Forza-tested R6.4 + 26.11.2 driver, the matching AMD Software app, and the offline runtime. Extract the archive with 7-Zip before using it.

- The **Banana Kit-style menu edition** installs the driver and app from `5600M-26.11.2.cmd` and can restore a backed-up driver. The original R6.4 rollback option reads `Recovery/AMD-Official-R6.4-Full.zip` from the extracted full edition.
- The **full offline edition** includes the original R6.4 rollback archive and separate commands for installation, app repair, and rollback.

Enter Windows Startup Settings **7/F7** once, then run the menu as administrator and choose `1`, or run `INSTALL-ALL.cmd` as administrator in the full edition. Restart normally and use menu option `4` or `CHECK-AFTER-REBOOT.cmd` to verify the installation.

![Banana Kit CMD menu with driver, AMD Software, verification, and rollback options](docs/5600m-26.11.2-banana-kit-menu.png)

You can also assemble a kit locally from the two original AMD packages. [Offline builder download](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-R64-26.11.2-Offline-Builder.zip) · [26.11.2 build guide](README.26112.md)

## Previous versions

[26.9.1 GUI documentation](README.2691.md) · [All releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases)
