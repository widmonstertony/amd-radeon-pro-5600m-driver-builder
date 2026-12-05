# AMD Radeon Pro 5600M — R6.4 + Adrenalin 26.11.2

- **[下载 Offline Menu Edition（551 MB）](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-Forza-R64-26.11.2-Offline-Menu.7z)**
- **[下载 Full Offline Kit（完整版，1.48 GB）](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-Forza-R64-26.11.2-Final.7z)**

[English](README.md) · [最新 Release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/latest)

**当前版本是 R6.4 + 26.11.2。** 采用 AMD Boot Camp R6.4 内核 `30.0.13045.22003`、完整的 Adrenalin 26.11.2 Display2 用户态驱动，以及配套的 AMD Software 26.11.2 面板。

适用于 Intel Boot Camp 的 `MacBookPro16,4` 和 Radeon Pro 5600M，硬件 ID 为 `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`。

## 实机验证

AMD Software 能正常打开，系统页显示 **26.11.2** 并识别到 **Radeon Pro 5600M**。本机还通过了原生 DirectX 12 测试，实际加载了 26.11.2 的驱动 DLL。正常重启后，用户确认能直接进入《极限竞速：地平线 6》。

![AMD Software 实机系统页，显示 26.11.2 版本和识别到的 Radeon Pro 5600M](docs/5600m-26.11.2-amd-software.png)

## 安装 26.11.2

两套离线包都包含通过 Forza 启动验证的 R6.4 + 26.11.2 驱动、同版本 AMD Software 面板和离线运行库。使用前先用 7-Zip 完整解压。

- **Offline Menu Edition（离线菜单版）**通过 `5600M-26.11.2.cmd` 安装、修复面板或恢复此前备份的驱动。回退到原厂 R6.4 时，菜单从解压后的完整版读取 `Recovery/AMD-Official-R6.4-Full.zip`。
- **Full Offline Kit** 就是 `AMD5600M-Forza-R64-26.11.2-Final.7z`。包内有独立的安装、面板修复和回退命令，自带用于恢复 AMD 原厂 R6.4 显示驱动的 `Recovery/AMD-Official-R6.4-Full.zip`。菜单版按 `6` 也使用这个 ZIP。

在 Windows 启动设置中进入一次性 **7/F7** 会话。菜单版以管理员身份运行菜单并选 `1`，完整版以管理员身份运行 `INSTALL-ALL.cmd`。正常重启后，可用菜单选项 `4` 或 `CHECK-AFTER-REBOOT.cmd` 核对安装结果。

![离线安装 CMD 菜单，含驱动安装、面板修复、文件校验和回退选项](docs/5600m-26.11.2-banana-kit-menu.png)

也可以用两份 AMD 官方原包在本机组装离线包。[下载离线构建器](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.1/AMD5600M-R64-26.11.2-Offline-Builder.zip) · [26.11.2 构建说明](README.26112.zh-CN.md)

## 旧版归档

[26.9.1 GUI 说明](README.2691.zh-CN.md) · [全部 Release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases)
