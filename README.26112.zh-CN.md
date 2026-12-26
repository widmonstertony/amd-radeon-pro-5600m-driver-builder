# Radeon Pro 5600M R6.4 + 26.11.2 离线包构建器

[English](README.26112.md)

适用于 Apple `MacBookPro16,4` 内的 Radeon Pro 5600M，硬件 ID 为 `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`。本版本组合 AMD Boot Camp R6.4 内核 `30.0.13045.22003` 和完整的 26.11.2 Display2 用户态驱动，并提供 AMD Software 26.11.2 面板、VC++ 离线运行库与 AMD 原厂 R6.4 回退包。用户态包含 DX12、DX11、Vulkan、OpenGL、OpenCL、ADL 和 ADLX。

2026 年 12 月 4 日，本机实测 Direct3D 12 加载 26.11.2 `amdxc64.dll`，AMD Software 26.11.2 打开了主界面。正常重启后，用户确认《极限竞速：地平线 6》直接进入，之后再次核对实际内核、DX12 和 ADLX 文件一致。验证范围是这一台机器和这次游戏启动。

## 构建个人离线包

构建在 Windows 上运行，需要 Python 3.11 或更新版本。请先阅读适用的 [AMD Software EULA](https://www.amd.com/en/legal/eula/amd-software-eula.html)，并自行下载原始 AMD 文件。构建器调用 R6.4 原包内的解压工具，只解包、组合和校验文件。

| 官方来源 | 原始文件名 |
| --- | --- |
| [AMD Apple Boot Camp 下载页](https://www.amd.com/en/resources/support-articles/release-notes/APPLE-BOOT-CAMP.html) | `unified_r6.4_21.30.45.22_whql_250611a-418524c.zip` |
| [AMD 26.11.2 下载与发行说明](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-11-2.html) | `whql-amd-software-adrenalin-edition-26.11.2-win11-c.exe` |

打开 Windows 命令提示符，把示例路径换成你的下载位置：

```bat
BUILD-R64-26112.cmd ^
  --r64-zip "D:\Downloads\unified_r6.4_21.30.45.22_whql_250611a-418524c.zip" ^
  --amd-26112 "D:\Downloads\whql-amd-software-adrenalin-edition-26.11.2-win11-c.exe" ^
  --output "D:\AMD5600M-Forza-R64-26.11.2-Personal" --accept-amd-eula --zip
```

构建器会核对两份原包以及成品中 189 个负载文件的 SHA-256。`--zip` 会额外生成完整个人离线 ZIP 和校验文件。把成品完整保存在本机或私人备份中。公开 Release 随附源码构建器、安装脚本和参考哈希，AMD 文件的分发权由适用许可决定。

## 重装与回退

1. 双击 `VERIFY-PACKAGE.cmd`，然后通过 Windows 高级启动选择一次性的 `7/F7`。混合包没有适用的整包 WHQL 目录签名。
2. 以管理员运行 `INSTALL-ALL.cmd`，它会先导出已有的 OEM 显示驱动，然后安装完整驱动和面板。重装 Windows 后可使用完整个人包离线安装。
3. 正常重启后运行 `CHECK-AFTER-REBOOT.cmd`，实际打开面板和 Forza 验证。

`REPAIR-AMD-SOFTWARE.cmd` 可独立修复面板。`RESTORE-PREVIOUS-DRIVER.cmd` 恢复刚安装前导出的 OEM 驱动，`RESTORE-OFFICIAL-R64.cmd` 使用随包的原厂 R6.4 ZIP 回退。这些入口不会代你重启。

兼容结构参考 [bananakid](https://github.com/bananakid/amd-radeon-pro-5600m-boot-camp/blob/master/README.md) 和 [Project Falcon](https://github.com/icywire/project-falcon)，本版使用 AMD 原厂 Boot Camp R6.4 和 26.11.2 文件。

### 可选 ReBAR 修复 · [#5](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/issues/5)

在构建好的离线包中打开 **REBAR.cmd**。已装上一版 R6.4 + 26.11.2 的用户也可以[单独下载 ReBAR.ps1](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/ReBAR.ps1)，按[独立脚本说明](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/blob/v26.11.2-r64-toolkit.2/README.zh-CN.md#从-2691-升级后-rebar-显示已禁用)操作。

1. 按 **C** 检查。仅在自定义 UEFI 已开启 ReBAR、显卡映射至少 512 MiB 且 AMD Software 仍显示 SAM 禁用时继续。
2. 以管理员身份运行，按 **E**，再按 **Y** 确认，工具会先备份该显卡的原有设置。完成后正常重启。
3. 再按 **C** 核对参数，并在 AMD Software 确认 SmartAccess Memory。如果参数被重置或 SAM 仍未启用，以管理员身份按 **R** 还原后重启。换驱动或使用 DDU 前先还原。

注册表检查和还原已通过隔离测试，自定义 UEFI 的 5600M 仍待重启实测。
