# Radeon Pro 5600M R6.4 + 26.11.2 offline builder

[中文说明](README.26112.zh-CN.md)

Build a personal offline kit for the Apple `MacBookPro16,4` with Radeon Pro 5600M, PCI hardware ID `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`. The kit combines AMD's Boot Camp R6.4 kernel `30.0.13045.22003` with the full AMD Adrenalin 26.11.2 Display2 user-mode stack and 26.11.2 settings app. It includes the 26.11.2 graphics libraries, ADL and ADLX, the VC++ runtime, and an original AMD R6.4 recovery package.

The reference Mac was tested on December 4, 2026. Before restarting, Direct3D 12 loaded the 26.11.2 `amdxc64.dll` and the AMD Software 26.11.2 home screen opened. After a normal restart, the user reported that Forza Horizon 6 entered directly. The installed driver still matched the tested kernel, DirectX and ADLX files. This record covers one system and one reported game start.

## Build the personal offline kit

Use Windows with Python 3.11 or later. Download the original packages yourself and review the applicable [AMD Software EULA](https://www.amd.com/en/legal/eula/amd-software-eula.html). The builder uses the extractor bundled in the original R6.4 ZIP and never runs AMD Setup during the build.

| Official source | Exact filename |
| --- | --- |
| [AMD Apple Boot Camp downloads](https://www.amd.com/en/resources/support-articles/release-notes/APPLE-BOOT-CAMP.html) | `unified_r6.4_21.30.45.22_whql_250611a-418524c.zip` |
| [AMD 26.11.2 release notes and downloads](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-11-2.html) | `whql-amd-software-adrenalin-edition-26.11.2-win11-c.exe` |

From Command Prompt, using the actual locations of the downloaded files:

```bat
BUILD-R64-26112.cmd ^
  --r64-zip "D:\Downloads\unified_r6.4_21.30.45.22_whql_250611a-418524c.zip" ^
  --amd-26112 "D:\Downloads\whql-amd-software-adrenalin-edition-26.11.2-win11-c.exe" ^
  --output "D:\AMD5600M-Forza-R64-26.11.2-Personal" --accept-amd-eula --zip
```

The two inputs and all 189 output payload files are checked by SHA-256. Omit `--zip` to create just the directory. Save the complete output privately. The GitHub release contains the builder, scripts and reference hashes. AMD's licensing terms govern redistribution of the software assembled locally.

## Install and restore

1. Use `VERIFY-PACKAGE.cmd`, then choose the one-time **7/F7** option in Windows Startup Settings. The mixed package does not have an applicable WHQL catalog.
2. In that session, run `INSTALL-ALL.cmd` as administrator. It exports the existing OEM display driver if present, installs the display stack and verifies the 26.11.2 app. The personal kit supports running offline from a freshly extracted folder after reinstalling Windows.
3. Restart normally, then run `CHECK-AFTER-REBOOT.cmd`. Open AMD Software and launch Forza to check both on your machine.

`REPAIR-AMD-SOFTWARE.cmd` targets the App alone. `RESTORE-PREVIOUS-DRIVER.cmd` uses the local export and `RESTORE-OFFICIAL-R64.cmd` uses the included AMD R6.4 ZIP. Establish and preserve your device's own recovery backup when installing. The scripts do not initiate a restart.

The design follows the community approach documented by [bananakid](https://github.com/bananakid/amd-radeon-pro-5600m-boot-camp/blob/master/README.md) and [Project Falcon](https://github.com/icywire/project-falcon). This toolkit uses the original AMD Boot Camp R6.4 kernel and AMD 26.11.2 packages.

### Optional ReBAR recovery · [#5](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/issues/5)

For existing archives, run the [updated standalone detector](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/ReBAR.ps1) outside the kit. See [current instructions](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/blob/main/README.md#rebar-disabled-after-upgrading-from-2691). The script supports both 26.11.2 and 26.12.1. The menu steps below apply to rebuilt kits.

1. Choose **C** to check the device and memory ranges. Only continue if your custom UEFI already enables ReBAR, the GPU has a range of at least 512 MiB and AMD Software reports SAM disabled.
2. Run as administrator, choose **E**, confirm with **Y** and restart normally. The tool saves the previous settings for this adapter.
3. Choose **C** again and check SmartAccess Memory in AMD Software. If the driver resets a flag or SAM stays disabled, choose **R** as administrator and restart. Restore before changing drivers or running DDU.

The registry checks and rollback were tested in isolation. A custom-UEFI 5600M still needs to confirm SAM after restart.
