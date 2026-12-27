# AMD Radeon Pro 5600M — R6.4 + Adrenalin 26.12.1

**[下载 26.12.1 完整离线包](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/AMD5600M-R64-26.12.1-Full-Offline-Kit.7z)** · [SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/AMD5600M-R64-26.12.1-Full-Offline-Kit.7z.sha256.txt) · [安装和回退](RELEASE_NOTES.26121.md#中文说明) · [English](README.md)

适用于 Intel Boot Camp **MacBookPro16,4** 的 Radeon Pro 5600M REV_41。非官方混合驱动，主 INF 未签名。2025 年 6 月 11 日是保留的 R6.4 内核日期。DirectX、Vulkan、OpenGL 用户态组件和 AMD Software 面板已更新到 26.12.1。完整版内含 26.11.2 驱动与面板回退包、原厂 R6.4 显示驱动恢复包。

| 版本 | 已验证 | 仍待验证 |
| --- | --- | --- |
| 26.12.1 | 重启、AMD 面板、《黑神话：悟空》与已有的 FSR 4.1.2 配置 | 《地平线 6》及更多机器 |
| 26.11.2 | AMD 面板、《地平线 6》启动、《黑神话：悟空》 | 长时间运行的跨版本稳定性比较 |

两版都出现热机降频。接电后可运行 `TEST-WUKONG-CLOCKS.cmd` 测量超过 1000 MHz 的时间占比。[实测数据和方法](kits/r64-26.12.1/README.md#实测说明)

## 上一版与回退下载 · 26.11.2

- **[下载 Offline Menu Edition（551 MB）](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Offline-Menu.7z)**
- **[下载 Full Offline Kit（完整版，1.48 GB）](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z)**

适用于 Intel Boot Camp 的 `MacBookPro16,4` 和 Radeon Pro 5600M，硬件 ID 为 `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`。

## 实机验证

AMD Software 能正常打开，系统页显示 **26.11.2** 并识别到 **Radeon Pro 5600M**。本机还通过了原生 DirectX 12 测试，实际加载了 26.11.2 的驱动 DLL。正常重启后，用户确认能直接进入《极限竞速：地平线 6》。

![AMD Software 实机系统页，显示 26.11.2 版本和识别到的 Radeon Pro 5600M](docs/5600m-26.11.2-amd-software.png)

## 安装 26.11.2

两套离线包都包含通过 Forza 启动验证的 R6.4 + 26.11.2 驱动、同版本 AMD Software 面板和离线运行库。使用前先用 7-Zip 完整解压。

- **Offline Menu Edition（离线菜单版）**通过 `5600M-26.11.2.cmd` 安装、修复面板或恢复此前备份的驱动。要回退到原厂 R6.4，把解压后完整版里的 `Recovery/AMD-Official-R6.4-Full.zip` 原样复制到菜单版的 `Recovery` 文件夹，再按 `6`。
- **Full Offline Kit** 的文件名是 `AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z`。包内有独立的安装、面板修复和回退命令，并内置 AMD 原厂 R6.4 恢复 ZIP。

在 Windows 启动设置中进入一次性 **7/F7** 会话。菜单版以管理员身份运行菜单并选 `1`，完整版以管理员身份运行 `INSTALL-ALL.cmd`。正常重启后，可用菜单选项 `4` 或 `CHECK-AFTER-REBOOT.cmd` 核对安装结果。

![离线安装 CMD 菜单，含驱动安装、面板修复、文件校验和回退选项](docs/5600m-26.11.2-banana-kit-menu.png)

上图为首版安装菜单。Toolkit 2 另有第 **8** 项用于 ReBAR 检查与恢复。

也可以用两份 AMD 官方原包在本机组装离线包。[下载离线构建器](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-R64-26.11.2-Offline-Builder.zip) · [26.11.2 构建说明](README.26112.zh-CN.md)

## 从 26.9.1 升级后 ReBAR 显示已禁用

[Issue #5](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/issues/5) 的工具修订版逐项读取 Windows 分配给这块 GPU 的普通和大内存区间，保留 64 位地址和 512 MiB 门槛。最新 26.12.1 包内的 `REBAR.cmd` 已包含修订。原 26.11.2 压缩包保留原版工具。

已安装 26.11.2 或 26.12.1 的用户请[单独下载 ReBAR.ps1](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/ReBAR.ps1)，放在解压目录之外，避免影响整包校验。无需重装驱动。请在脚本目录打开 PowerShell。如果每次开机都提示 **System Settings Change**，保持窗口打开并仅运行 `Check`，记录弹窗所属进程、设备问题代码和各内存区间。若 GPU-Z 显示已启用，先核对 AMD Software 的状态，避免反复写入。

1. 运行 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\ReBAR.ps1 -Action Check`，只读检查当前 5600M 驱动和 Windows 分配的内存范围。仅在固件已启用 ReBAR 且显卡有至少 512 MiB 的映射时继续。
2. 用管理员 PowerShell 把同一条命令的最后一个参数改成 `Enable` 再运行。脚本会在这块显卡的设备项下备份原值，并一起设置[社区方案中的三个 ReBAR 参数](https://github.com/xCuri0/ReBarUEFI/wiki/Common-issues-%28and-fixes%29)。完成后正常重启。
3. 再次运行 `Check`，并在 AMD Software 里确认 SmartAccess Memory 状态。如果驱动重置了参数或面板仍显示禁用，用管理员权限运行 `-Action Restore` 并重启。换驱动或使用 DDU 前先还原，避免备份随设备项被清除。

### 如果重启后 ControlMode 又变为 0

26.9.1 包中的显卡内核 `amdkmdag.sys` 文件版本为 `30.0.21030.1003`。26.11.2 和 26.12.1 都使用 Boot Camp R6.4 的 `30.0.13045.22003`。以下测试保留当前内核。

在新版 `REBAR.cmd` 中按 **C** 或运行 `Check`，分别查看 Windows 映射和 AMD ADLX 返回的 SAM 状态。若为 `Enabled`，即使 ControlMode 为 0 也无需调整。`Unknown` 表示查询失败，请先核对 AMD 面板。

**仅供 Issue #5 的重置情况试验。** 确认重启后 SAM 关闭、单段映射为 8 GiB、三个参数变回 `1/1/0`，且 `DisableWorkstation` 缺失或为 0 时，可用管理员权限按 **T**。有旧备份时先还原、重启并复查。独立脚本命令为 `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\ReBAR.ps1 -Action TestSAM`。

工具会备份四项原值并全部设为 1，以测试 26.9.1 包用过的工作站设置，可能影响专业功能。重启后按 **C** 并核对 AMD 面板。若仍关闭或有异常，用管理员权限按 **R**（`-Action Restore`）还原并重启。工具不会创建开机任务。重置和还原逻辑已通过模拟测试，自定义 UEFI 上能否启用 SAM 仍待实测。

## 旧版归档

[26.9.1 GUI 说明](README.2691.zh-CN.md) · [全部 Release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases)
