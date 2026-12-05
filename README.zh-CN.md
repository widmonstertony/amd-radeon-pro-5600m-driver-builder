# AMD Radeon Pro 5600M — R6.4 + Adrenalin 26.11.2

[English](README.md) · [最新 Release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/latest)

**当前版本是 R6.4 + 26.11.2。** 采用 AMD Boot Camp R6.4 内核 `30.0.13045.22003`、完整的 Adrenalin 26.11.2 Display2 用户态驱动，以及配套的 AMD Software 26.11.2 面板。

适用于 Intel Boot Camp 的 `MacBookPro16,4` 和 Radeon Pro 5600M，硬件 ID 为 `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`。本机实测面板打开主界面，DX12 加载了 26.11.2 DLL。正常重启后，用户确认《极限竞速：地平线 6》直接进入。

## 下载和安装 26.11.2

两套离线包都包含通过 Forza 启动验证的 R6.4 + 26.11.2 驱动、同版本 AMD Software 面板和离线运行库。使用前先用 7-Zip 完整解压。

- **Banana Kit 风格菜单版**通过 `5600M-26.11.2.cmd` 安装、修复面板或恢复此前备份的驱动。回退到原厂 R6.4 时，菜单从解压后的完整版读取 `Recovery/AMD-Official-R6.4-Full.zip`。[下载菜单版（551 MB）](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-Forza-R64-26.11.2-BananaStyle.7z)
- **完整版离线包**自带原厂 R6.4 回退压缩包，并提供独立的安装、面板修复和回退命令。[下载完整版（1.48 GB）](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-Forza-R64-26.11.2-Final.7z)

在 Windows 启动设置中进入一次性 **7/F7** 会话。菜单版以管理员身份运行菜单并选 `1`，完整版以管理员身份运行 `INSTALL-ALL.cmd`。正常重启后，可用菜单选项 `4` 或 `CHECK-AFTER-REBOOT.cmd` 核对安装结果。

也可以用两份 AMD 官方原包在本机组装离线包。[下载离线构建器](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-R64-26.11.2-Offline-Builder.zip) · [26.11.2 构建说明](README.26112.zh-CN.md)

## 旧版归档

[26.9.1 GUI 说明](README.2691.zh-CN.md) · [全部 Release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases)
