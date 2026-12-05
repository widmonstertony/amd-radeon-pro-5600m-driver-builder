# AMD Radeon Pro 5600M — R6.4 + Adrenalin 26.11.2

[English](README.md) · [最新 Release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/latest)

**当前版本是 R6.4 + 26.11.2。** 采用 AMD Boot Camp R6.4 内核 `30.0.13045.22003`、完整的 Adrenalin 26.11.2 Display2 用户态驱动，以及配套的 AMD Software 26.11.2 面板。

适用于 Intel Boot Camp 的 `MacBookPro16,4` 和 Radeon Pro 5600M，硬件 ID 为 `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`。本机实测面板打开主界面，DX12 加载了 26.11.2 DLL。正常重启后，用户确认《极限竞速：地平线 6》直接进入。

## 下载和安装 26.11.2

1. 到[最新 Release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/latest)下载 `AMD5600M-R64-26.11.2-Offline-Builder.zip`。
2. 按 [26.11.2 构建说明](README.26112.zh-CN.md)，把两份 AMD 官方原包交给 `BUILD-R64-26112.cmd`。构建器会校验 189 个负载文件，生成完整个人离线包。
3. 在生成的离线包中运行 `VERIFY-PACKAGE.cmd`，进入 Windows 启动设置的一次性 **7/F7** 会话，以管理员运行 `INSTALL-ALL.cmd`。正常重启后运行 `CHECK-AFTER-REBOOT.cmd`。

生成的离线包含驱动、26.11.2 面板、离线运行库和回退文件。`REPAIR-AMD-SOFTWARE.cmd` 修复面板，`RESTORE-PREVIOUS-DRIVER.cmd` 恢复导出的驱动，`RESTORE-OFFICIAL-R64.cmd` 回退到 AMD 原厂 R6.4。

公开下载提供构建器和脚本。AMD 文件由用户从官方原包在本机组装，适用 [AMD Software EULA](https://www.amd.com/en/legal/eula/amd-software-eula.html)。

## 旧版归档

[26.9.1 GUI 说明](README.2691.zh-CN.md) · [全部 Release](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases)
