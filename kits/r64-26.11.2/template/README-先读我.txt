Radeon Pro 5600M · Forza 可用版 · 完整离线安装包
2026 年 12 月 4 日 · Apple MacBook Pro 16 英寸 Boot Camp

这是本机已安装并在正常重启后实测能直接进入《极限竞速：地平线 6》的组合。
内核为 AMD Boot Camp R6.4 30.0.13045.22003，用户态完整采用 26.11.2 Display2，
包括 DX12、DX11、Vulkan、OpenGL、OpenCL、ADL 和 ADLX。面板为原厂 AMD Software 26.11.2。
支持 PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41。设备管理器显示的版本仍是 R6.4 的真实内核版本。

以后重装

1. 全部解压到可写目录，例如 D:\5600M。整包保留，先双击 VERIFY-PACKAGE.cmd 校验。
2. 进入 Windows 设置 → 系统 → 恢复 → 高级启动 → 立即重新启动。
   选择 疑难解答 → 高级选项 → 启动设置 → 重启，再按 7 或 F7。
3. 在这次启动中右键 INSTALL-ALL.cmd，选“以管理员身份运行”。有现用 OEM 驱动时会先备份到 State。
   新装 Windows 若只有微软基本显示适配器，可直接用同一个入口，回退时使用随包的 AMD 原厂 R6.4。
   安装器会安装离线运行库、完整显示驱动和 26.11.2 面板。已有一致的面板会保留。
4. 安装完成后正常重启，然后以管理员运行 CHECK-AFTER-REBOOT.cmd。打开 AMD Software 确认能进主界面，
   再进 Forza。遇到仅面板需要重装时，以管理员运行 REPAIR-AMD-SOFTWARE.cmd，正常启动下也可运行。

驱动、面板、运行库以及恢复包都已包含。F7 是这个混合驱动的安装步骤，正常重启后即可验证。
AMD 原厂 CAT 仅覆盖各自原始包。混合驱动没有整包 WHQL 签名，安装脚本不会代你改启动设置或重启。
此包只包含显卡相关组件。干净重装系统仍需单独准备 Apple Boot Camp 的芯片组、键盘、音频等平台驱动。

怎么回退

- 以管理员运行 RESTORE-PREVIOUS-DRIVER.cmd，可恢复本次安装前导出的 OEM 显示驱动。
  如原驱动也是无整包签名的混合版，请在 F7 会话中恢复。此入口恢复显示驱动，面板版本由原驱动决定。
- 找不到 OEM 备份或要回到 AMD 原厂驱动时，以管理员运行 RESTORE-OFFICIAL-R64.cmd。
  它会解压 Recovery\AMD-Official-R6.4-Full.zip，并选用原厂 R6.4 的显示驱动 INF。
  如果该 INF 路径因系统版本等原因报错，保留窗口里的错误和 State 日志。原厂 ZIP 内还有 AMD Setup.exe。
  26.11.2 面板和原厂 R6.4 不是配套组合。需要原厂面板时，用原厂包内的 AMD Radeon Settings。
- 如果正常启动没有画面，在 Windows 恢复环境进安全模式，优先使用设备管理器的“回退驱动程序”。
  保留 State 中的备份。恢复入口不批量删除 Driver Store 驱动包。

可选的 ReBAR 修复（仅适用于自定义 UEFI 已开启大显存映射的机器）

打开 REBAR.cmd，按 C 检查，按 E 启用，按 R 恢复。启用和恢复需要管理员权限，操作后正常重启。
也可以在离线包目录用 PowerShell 运行以下只读检查：
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Tools\ReBAR.ps1 -Action Check
确认固件已开启 ReBAR、显卡映射至少为 512 MiB，且 AMD Software 仍显示禁用时，
用管理员权限将 Check 改为 Enable 运行，正常重启后再运行 Check，并核对 AMD Software。
若驱动重置参数或面板仍显示禁用，将 Check 改为 Restore 以管理员权限运行并重启。
备份保存在当前显卡的设备项中，换驱动或使用 DDU 前请先还原。自定义 UEFI 实机效果待验证。

本机验证范围

已启动的显示 INF 是 oem140.inf。打包时比对了它与包内 INF，以及实际选用的 R6.4 SYS、26.11.2 DX12 和 ADLX 文件。
已实测创建 DX12 设备并加载新版 amdxc64.dll，AMD Software 26.11.2 在安装后已打开主页面。
用户确认正常重启后 Forza Horizon 6 直接进入。这是本机一次启动结果。
最终包新增的干净重装和回退入口经过脚本语法、离线包和只读预检验证，未为打包重新安装或回退本机。

AMD Boot Camp 包来源 https://www.amd.com/en/resources/support-articles/release-notes/APPLE-BOOT-CAMP.html
AMD 26.11.2 来源 https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-11-2.html
