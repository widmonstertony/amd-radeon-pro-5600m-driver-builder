# AMD Radeon Pro 5600M Falcon 26.6.1 工具

中文说明 | [English](README.md)

这是一个中英双语 GUI 与 PowerShell 工具，用于在 Intel `MacBookPro16,4` 的 Boot Camp Windows 中，本机构建并安装已经实机验证的 Radeon Pro 5600M AMD Software 26.6.1。

最终生成目录只包含一套驱动：

- AMD Software 26.6.1 用户态组件（`32.0.21043.12001`）；
- Project Falcon 的 Radeon Pro 5600M 专用 INF/CAT；
- Project Falcon 携带的 AMD 兼容内核 `amdkmdag.sys` `30.0.21030.1003`。

它**不再包含，也不要求完整 bananakid 回退包**。

> 本项目不是 AMD、Apple 或 Project Falcon 的官方产品。修改后的包不具备 WHQL 认证，也不承诺任何反作弊产品兼容性。

## 下载与重装系统后的使用方法

从 [GitHub Releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases) 下载最新版小型工具 ZIP，解压后双击：

```text
START-GUI.cmd
```

界面提供这些按钮：

1. 下载 AMD 26.6.1 与固定提交的 Project Falcon；
2. 校验精确哈希并生成单一可安装包；
3. 重启到 Windows 高级启动；
4. 一键安装驱动与 AMD Software；
5. 重启后验证、安全审计、卸载与恢复。

重装 Windows 后可以重复使用。默认最终目录为：

```text
%USERPROFILE%\Downloads\AMD5600M-Falcon-26.6.1\AMD5600M-Falcon-26.6.1-Ready
```

如果希望以后完全离线安装，把这个最终目录复制到移动硬盘即可。

## 为什么 bananakid 是 450 MB

bananakid 标注的 454 MB 是 7z 压缩体积。我们核验的文件为 476,568,019 字节，但解压后实际是 1.74 GiB。旧版工具输出约 3.33 GiB，是因为同时复制了 Falcon 与 bananakid 回退包两套完整驱动目录。

新版只输出 Falcon 这一套。准备阶段直接从 AMD 下载官方安装器，并从 Project Falcon 提取 13 MB 的兼容内核压缩文件；构建成功后还可以删除下载和解压临时文件。

公开 GitHub Release 仍不包含 AMD 驱动二进制、修改后的 AMD 二进制、私钥或第三方证书。用户勾选接受 AMD EULA 后，程序从 AMD 官方下载，并在本机完成组合。

## 安装顺序

### 1. 下载并构建

运行 `START-GUI.cmd`，勾选接受 AMD EULA，然后点击“下载 + 构建单包”。程序会检查：

- AMD 官方安装器 SHA-256；
- 官方 `u0201163.inf`、CAT 与新内核哈希；
- Project Falcon 固定提交的 INF/CAT 哈希；
- 兼容内核版本、AMD 嵌入式签名与 SHA-256；
- 最终文件数与全部关键输出哈希。

### 2. 进入一次性 F7 启动

点击“重启到高级启动”，然后选择：

```text
疑难解答 → 高级选项 → 启动设置 → 重启
按 7 或 F7：禁用驱动程序强制签名
```

修改后的目录 CAT 不受 Microsoft/WHQL 信任，因此首次绑定需要这一次启动。工具不会永久开启 `testsigning` 或 `nointegritychecks`。

### 3. 一键安装驱动与 AMD Software

回到 Windows 后重新打开 `START-GUI.cmd`，点击“一键安装驱动 + AMD Software”。安装程序会：

- 拒绝永久测试签名模式；
- 确认当前是一次性 F7 签名策略；
- 添加并强制绑定 5600M 的精确硬件 ID；
- 立即检查服务、内核哈希和设备状态；
- 运行 AMD 有效签名的 `ccc2_install.exe`；
- 记录安装前绑定的 INF，供卸载恢复使用，但不捆绑第二套驱动。

### 4. 重启并验证

正常重启，重新打开 GUI，点击“重启后验证”。成功必须同时满足：

- `ProblemCode=0`；
- 服务名以 `amduw23g-201163-` 开头；
- 内核版本为 `30.0.21030.1003`；
- 内核 SHA-256 为 `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF`。

## 不捆绑旧包时如何恢复

安装器会保存部署前绑定的 INF。“卸载 Falcon”会先尝试重新绑定仍在 Driver Store 中的旧驱动。如果旧包已经不存在，则卸载 Falcon 并让 Windows 重新扫描；Windows 会选择其他已有驱动，没有的话就使用 Microsoft 基本显示适配器。

这样可以少携带约 1.7 GiB 文件，但不保证全新系统里一定已有另一个 AMD 驱动可供恢复。

## 实机验证结果

2026-08-07 验证结果：

| 项目 | 结果 |
|---|---|
| 电脑 | Apple `MacBookPro16,4` |
| 硬件 ID | `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41` |
| 重启后设备状态 | `ProblemCode=0` |
| 显示版本 | `32.0.21043.12001` |
| 内核版本 | `30.0.21030.1003` |
| HVCI | 本机实测启用时仍为 `ProblemCode=0` |
| 游戏测试 | 用户报告《Forza Horizon 6》运行正常 |
| 反作弊认证 | 无 |

在依赖 HVCI 或联机反作弊前，请阅读[安全与反作弊说明](docs/SECURITY-AND-ANTICHEAT.md)。

## 命令行方式

自动下载并在本机构建：

```powershell
.\scripts\Prepare-AMD5600MSlimKit.ps1 `
  -AcceptAmdEula -DownloadMissing
```

F7 启动后安装驱动与 AMD Software：

```powershell
.\Install-AMD5600MFalcon2661.ps1 `
  -DriverRoot '.\AMD5600M-Falcon-26.6.1-Ready\Falcon_Driver_26.6.1' `
  -Deploy -InstallSoftware
```

重启后验证：

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Verify
```

## 主要文件

- `START-GUI.cmd` / `START.cmd`：中英双语图形界面。
- `scripts/AMD5600M-GUI.ps1`：WPF GUI。
- `scripts/Prepare-AMD5600MSlimKit.ps1`：直接下载、解压、校验并构建单包。
- `scripts/Build-AMD5600MFalconPackage.ps1`：固定哈希的可重复构建器。
- `Install-AMD5600MFalcon2661.ps1`：驱动、AMD Software、验证和恢复引擎。
- `scripts/Test-AMD5600MSecurity.ps1`：只读安全审计。
- `docs/REINSTALL.md`：重装系统与离线复用说明。

## 许可范围

MIT 许可证只适用于本仓库原创脚本与文档。AMD、Apple 与 Project Falcon 材料仍受各自权利人条款约束。详见 [NOTICE.md](NOTICE.md)。
