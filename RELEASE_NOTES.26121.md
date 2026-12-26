## R6.4 + Adrenalin 26.12.1 · Full Offline Kit

**[Download the full offline kit](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/AMD5600M-R64-26.12.1-Full-Offline-Kit.7z)** · [SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/AMD5600M-R64-26.12.1-Full-Offline-Kit.7z.sha256.txt) · [Previous 26.11.2 downloads](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/tag/v26.11.2-r64-toolkit.2)

**One Mac tested.** The AMD Software 26.12.1 panel opened after reboot. Black Myth: Wukong loaded the B026884 DirectX driver and ran with the tester's existing FSR 4.1.2 setup. Forza Horizon 6 was previously tested on 26.11.2 and still needs a 26.12.1 run. No comparative stability ranking or sustained 1 GHz claim.

- Intel Boot Camp **MacBookPro16,4** only, Radeon Pro 5600M `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`.
- Unofficial unsigned hybrid. The 2025-06-11 date belongs to the retained R6.4 kernel `30.0.13045.22003`. Includes the 26.12.1 Display2 user-mode stack and matching AMD app.
- Includes both offline recovery archives, optional MPO and ReBAR checks, and read-only clock measurements. No game mods, firmware changes, power-limit adjustments or frame caps are applied.

### ReBAR detection update · [issue #5](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/issues/5)

[Standalone ReBAR.ps1 for 26.11.2 and 26.12.1](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/ReBAR.ps1) · [SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/ReBAR.ps1.sha256.txt)

The new check reads ordinary and large Windows resource descriptors separately. The reported 8 GiB and adjacent 2 MiB layout passes a simulated test. Testing on the reporter's custom UEFI is pending. A large allocation alone cannot confirm AMD SAM. Leave a recurring **System Settings Change** dialog visible and run only `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\ReBAR.ps1 -Action Check` to identify its owner. Keep the standalone tool outside older kits. This revision updates tooling and documentation, with the same driver and panel.

### Install and recover

1. Keep a working recovery option. Verify the SHA-256, extract everything to a new writable short path, then run `VERIFY-PACKAGE.cmd`.
2. Use Windows Startup Settings **7/F7** for one boot. Run `INSTALL-ALL.cmd` as administrator. Restart normally and run `CHECK-AFTER-REBOOT.cmd`. Keep the extracted directory and its State folder.
3. To roll back, use one-time F7 again and run **one** restore command as administrator. `RESTORE-26.11.2.cmd` restores both driver and panel and needs another 2.5 GiB. `RESTORE-OFFICIAL-R64.cmd` restores only the original display driver. Restart normally.

### Clock test

Load a save on AC power. Run `TEST-WUKONG-CLOCKS.cmd` as administrator and return to the game within 8 seconds. Keep the same scene for 16 minutes. The second entry in `State/Clocks-*/clocks.json` excludes the first ten minutes. In the previous 26.12.1 run, no valid late interval exceeded 1000 MHz. The cause of GPU clock changes remains under investigation.

## 中文说明

已修正大内存区间检测。已装 26.11.2 或 26.12.1 可在包外运行[独立脚本](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/ReBAR.ps1)，无需重装。若开机反复出现 **System Settings Change**，保持弹窗打开，仅运行 `Check` 查看来源。已通过 8 GiB 模拟布局测试，仍需自定义 UEFI 实机确认。

新版已在一台 MacBookPro16,4 上验证重启、AMD 面板和《黑神话：悟空》。26.11.2 已验证《地平线 6》启动，新版仍待复测。两版都有热机降频记录，目前无法判断哪版更稳定。游戏使用原有的 FSR 4.1.2 配置，公开包不含游戏补丁。

1. 仅适用于上面的 5600M 硬件 ID。非官方混合驱动，主 INF 未签名。保留可用的恢复手段，核对 SHA-256，完整解压到新的短路径并运行 `VERIFY-PACKAGE.cmd`。
2. Windows 启动设置一次性选择 **7/F7**，管理员运行 `INSTALL-ALL.cmd`，正常重启后运行 `CHECK-AFTER-REBOOT.cmd`。保留原目录和 State 文件夹。
3. 回退时再次使用一次性 F7。管理员运行 `RESTORE-26.11.2.cmd` 可恢复旧驱动和面板，需额外 2.5 GiB 空间。若要原厂显示驱动，改用 `RESTORE-OFFICIAL-R64.cmd`。完成后正常重启。
4. 接电进游戏后管理员运行 `TEST-WUKONG-CLOCKS.cmd`，8 秒内切回，固定视角测 16 分钟。工具只记录频率，没有修改固件或锁频。
