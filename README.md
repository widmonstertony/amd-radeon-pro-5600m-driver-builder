# AMD Radeon Pro 5600M — R6.4 + Adrenalin 26.11.2

[中文说明](README.zh-CN.md) · [Latest release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/latest)

**Current version: R6.4 + 26.11.2.** This community build combines AMD's Boot Camp R6.4 kernel `30.0.13045.22003` with the complete Adrenalin 26.11.2 Display2 user-mode stack and the matching AMD Software 26.11.2 app.

It targets the Intel Boot Camp MacBook Pro `MacBookPro16,4` with Radeon Pro 5600M, hardware ID `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`. On the reference machine, the AMD Software home screen opened and native DX12 loaded the 26.11.2 DLL. The user entered Forza Horizon 6 after a normal restart.

## Get and install 26.11.2

1. Download `AMD5600M-R64-26.11.2-Offline-Builder.zip` from the [latest release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/latest).
2. Follow the [26.11.2 build guide](README.26112.md) to run `BUILD-R64-26112.cmd` with the two original AMD packages. The builder verifies all 189 payload files and creates a complete personal offline kit.
3. From the generated kit, run `VERIFY-PACKAGE.cmd`. Enter Windows Startup Settings **7/F7** once, then run `INSTALL-ALL.cmd` as administrator. Restart normally and run `CHECK-AFTER-REBOOT.cmd`.

The generated kit contains the driver, 26.11.2 app, offline runtime and recovery files. Use `REPAIR-AMD-SOFTWARE.cmd` for App repair, `RESTORE-PREVIOUS-DRIVER.cmd` for the exported driver, or `RESTORE-OFFICIAL-R64.cmd` for AMD's original R6.4.

The public download contains the builder and scripts. The AMD payload is assembled locally from the original sources, subject to the [AMD Software EULA](https://www.amd.com/en/legal/eula/amd-software-eula.html).

## Previous versions

[26.9.1 GUI documentation](README.2691.md) · [All releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases)
