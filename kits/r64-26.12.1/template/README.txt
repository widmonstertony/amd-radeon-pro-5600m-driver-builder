Radeon Pro 5600M | R6.4 + Adrenalin 26.12.1 | Full Offline Kit

English
For Intel Boot Camp MacBookPro16,4, PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41 only.
This is an unofficial hybrid with an unsigned display INF. The R6.4 kernel is
30.0.13045.22003 dated 2025-06-11. Display2 B026884 and AMD Software are 26.12.1.
Back up first. Keep a separate known working driver and recovery access.
Extract the complete archive to a new, writable short path. Run VERIFY-PACKAGE.cmd.
Use Windows Startup Settings 7/F7 once. Run INSTALL-ALL.cmd as administrator.
Restart normally. Run CHECK-AFTER-REBOOT.cmd and open AMD Software.
Keep the extracted kit and State folder for recovery. Do not mix releases.
REPAIR-AMD-SOFTWARE.cmd repairs the matching app.
Restore with one-time F7 and administrator rights, then restart normally.
  RESTORE-26.11.2.cmd restores the 26.11.2 driver and panel. Allow 2.5 GiB extra.
  RESTORE-OFFICIAL-R64.cmd restores the factory display driver only.
  RESTORE-PREVIOUS-DRIVER.cmd uses the installation record and saved driver.
MPO-CHECK.cmd reports support. MPO-DEFAULT.cmd and MPO-RESTORE.cmd are optional
policy changes for this installed driver. Keep State and restart after changes.
ReBAR is optional. Use REBAR.cmd and C for a read-only check of individual
64-bit memory ranges. With a recurring System Settings Change prompt, leave
it open during Check and note the window owner and adapter problem code.
A large range alone cannot confirm SAM. Check also reads AMD ADLX. Unknown
means the query failed. If Enabled, leave the settings alone even with Mode 0.
T is an optional experiment for issue #5 only. Use it as administrator only
after confirming a reset to 1/1/0 with an 8 GiB mapping and SAM off in AMD
Software. It backs up the three flags and DisableWorkstation, then tries all
four at 1 on the same R6.4 kernel. This may affect workstation features.
If DisableWorkstation is already 1, skip T. Restart and run C. If SAM remains
off, use R as administrator and restart. No scheduled writes or guarantee of SAM.
REBAR.cmd cannot enable a large BAR in firmware.
For measurements, load the game on AC power. Run as administrator and switch
back within 8 seconds. TEST-WUKONG.cmd and TEST-FORZA.cmd sample 60 seconds.
TEST-WUKONG-CLOCKS.cmd samples 16 minutes. Keep a fixed camera. See State.
Above1000Pct estimates time strictly above 1000 MHz. BusyAbove1000Pct only counts
intervals with at least 90% GPU utilization. SkipSeconds=600 excludes 10 minutes.
These tests do not lock clocks, change firmware, or install game modifications.
The panel and Wukong ran on the reference machine. Forza 6 awaits a 26.12.1 test.
Third-party software remains subject to its own terms. See Tools\PresentMon-LICENSE.txt.
7-Zip 19.00 by Igor Pavlov, GNU LGPL with unRAR restriction. https://www.7-zip.org/

中文
仅适用于 MacBookPro16,4 的 5600M REV_41。第三方混合驱动，主 INF 未签名。
2025 年 6 月 11 日是保留的 R6.4 内核日期，显示组件和 AMD 面板为 26.12.1。
先备份并保留可用驱动和恢复方式。完整解压到新的短路径，运行 VERIFY-PACKAGE.cmd。
通过 Windows 启动设置一次性选择 7/F7，管理员运行 INSTALL-ALL.cmd，正常重启后
运行 CHECK-AFTER-REBOOT.cmd 并打开 AMD 面板。保留解压目录和 State 记录。
回退也请用一次性 F7 和管理员权限，完成后正常重启。
  RESTORE-26.11.2.cmd 回退驱动和面板，需额外 2.5 GiB 空间。
  RESTORE-OFFICIAL-R64.cmd 只恢复原厂显示驱动。
  RESTORE-PREVIOUS-DRIVER.cmd 使用安装记录和备份恢复。
建议保持 MPO 和 ReBAR 默认值。REBAR.cmd 按 C 可只读检查各内存区间。
同时查看 AMD ADLX 状态。Unknown 表示查询失败。Enabled 时即使 Mode 为 0 也无需改动。
仅当确认重启后变回 1/1/0、单段映射为 8 GiB 且面板显示 SAM 关闭时，才考虑以管理员
身份按 T 试验。若 DisableWorkstation 已为 1，请跳过。工具备份三项 ReBAR 设置及
DisableWorkstation，尝试将四项设为 1，保留 R6.4 内核，可能影响工作站功能。
重启后按 C 复查。若仍未启用，以管理员身份按 R 还原再重启。工具不会开机反复写入。
开机反复提示 System Settings Change 时，保留弹窗并检查窗口进程和设备问题代码。
更改 MPO 策略后要重启，在相同驱动下使用原目录恢复。
接电并载入游戏后，管理员运行 TEST-WUKONG.cmd 或 TEST-FORZA.cmd，8 秒内切回游戏。
TEST-WUKONG-CLOCKS.cmd 单独采样 16 分钟，保持视角不变。State 内 clocks.json
第二行统计跳过前 10 分钟后的结果。Above1000Pct 是超过 1000 MHz 的时间占比估算，
BusyAbove1000Pct 只统计 GPU 占用至少 90% 的区间。工具不锁频，不改固件和游戏文件。
本机已验证面板和《黑神话：悟空》，《地平线 6》仍待 26.12.1 实测。
