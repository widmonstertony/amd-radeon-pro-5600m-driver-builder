# AMD Radeon Pro 5600M 社区混合驱动工具

中文说明 | [English](README.md)

**R6.4 + 26.11.2 新版。** 使用 Boot Camp R6.4 内核、完整 26.11.2 用户态驱动和新版面板，请看[离线包构建器和 Forza 启动验证](README.26112.zh-CN.md)。下文为 26.9.1 GUI 的说明。

## 26.9.1 GUI

这是一个中英双语 WPF 图形界面与 PowerShell 工具，用于在下面这套已经限定的 Intel Boot Camp 硬件上，本机生成并安装个人 AMD Software 26.9.1 离线包：

- Apple `MacBookPro16,4`
- AMD Radeon Pro 5600M
- `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`

安装器会拒绝不匹配的硬件。“任何 MacBook 都支持”不是本项目的承诺；其他 Apple AMD 显卡需要独立的 INF 配置和重启实测证据。

## 个人离线包包含什么

- AMD Software 26.9.1 用户态文件（`32.0.21045.9003`）；
- 针对 Apple 硬件审核过的 Radeon Pro 5600M INF 兼容配置；
- 带有效 AMD 嵌入签名的兼容内核 `amdkmdag.sys` `30.0.21030.1003`；
- GUI、安装/回退引擎、中英指南和完整 SHA-256 清单。

公开 GitHub Release **只包含工具源码**。AMD EULA 不允许本项目公开重新发布完整 AMD 软件包或修改后的 AMD 文件。因此 GUI 会使用用户自己合法持有的文件在本机生成完整包。首次构建完成后，这个**个人离线包完全自包含**，以后重装 Windows 时不需要再下载其他显卡驱动。

AMD EULA：<https://www.amd.com/en/legal/eula/amd-software-eula.html>

AMD 26.9.1 官方发布与下载页面：<https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-9-1.html>

从完整个人包启动时，GUI 会自动切换为**完整离线安装模式**：隐藏来源文件与构建阶段，直接从“验证安装包”开始。修改后的驱动负载、AMD Software 和 GUI 已经包含在私人完整包中，因此安装和以后重装 Windows 都不需要网络或额外下载。成品包不会保留 986 MB 的 AMD 原始安装器。

## GUI 傻瓜式操作

从 [GitHub Releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases) 下载源码工具 ZIP，解压后双击：

```text
START-GUI-2691.cmd
```

GUI 会保留所有错误和详细日志，并跨重启记住当前进度。语言默认读取 Windows UI 语言；主题默认读取 Windows 应用的明暗设置，并在 GUI 打开期间自动跟随变化。右上角可在“跟随系统/English/中文”以及“跟随系统/浅色/深色”之间切换，选择会被记住。Windows 的安全机制决定了整个过程必须包含两次重启，但正常流程只有一个醒目的“推荐下一步”大按钮；用户不需要手动打开任何 PowerShell 脚本。

1. 首次构建时选择精确的 AMD 26.9.1 官方安装器和兼容、带 AMD 签名的 `amdkmdag.sys`，勾选接受 AMD EULA，然后点击大按钮。
2. 以后始终点击同一个大按钮；它会依次变为“构建 → 验证 → 准备 → F7”。
3. 进入 Windows 启动设置后按 `7` 或 `F7`，仅为本次启动禁用驱动签名强制，然后重新打开 `START-GUI-2691.cmd`。
4. 点击大按钮安装驱动与 AMD Software；安装结束后按钮会变成“正常重启”，继续点击即可。
5. 正常重启后重新打开 `START-GUI.cmd`，点击大按钮完成最终验证。驱动、服务、实际内核、HVCI 与 AMD Software 版本必须全部匹配才会报告成功。

“高级恢复控制”里的手动按钮默认折叠，正常安装完全不需要使用。

更详细的按钮说明见 [GUI-GUIDE.zh-CN.md](docs/GUI-GUIDE.zh-CN.md)，重装系统流程见 [REINSTALL.md](docs/REINSTALL.md)。

## 安全设计

- 不永久开启 `testsigning` 或 `nointegritychecks`；
- 只在首次绑定修改后的 INF 时使用一次 Windows 高级启动 7/F7；
- 记录并恢复安装前的“内存完整性”配置；
- 强制要求随后发生一次正常启动，验证器会拒绝安装时相同的 `BootId`；
- 必须满足 `ProblemCode=0`、精确服务名和实际运行内核 SHA-256；
- 对关键 AMD 文件和直接 MSI 负载校验固定 SHA-256 与嵌入签名；
- 保存安装前 OEM INF 名称，在 Driver Store 仍保留旧驱动时支持回退。

修改 INF 后目录与 CAT 的 WHQL 信任关系已经失效。已限定机器可以在安装后运行内核隔离/内存完整性，但本项目不认证任何反作弊系统。反作弊厂商可以随时调整内核策略，详见 [SECURITY-AND-ANTICHEAT.md](docs/SECURITY-AND-ANTICHEAT.md)。

## 精确预期值

| 项目 | 预期值 |
|---|---|
| 显示版本 | `32.0.21045.9003` |
| 兼容内核版本 | `30.0.21030.1003` |
| 兼容内核 SHA-256 | `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF` |
| 构建后 INF SHA-256 | `3C96687F45E171EDA9133221BC076FE0F9A55E6EA405ECB67867E9C958BB4C37` |
| 官方 CAT SHA-256 | `3A7D5011F2B9571473BBE96119F1E61FB0692CCD0B04BF9FC994010B15AC971F` |
| AMD Settings MSI 版本 | `2026.0821.0147.2068` |
| 支持的硬件 ID | `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41` |

## 命令行方式

生成完整个人离线包：

```powershell
.\scripts\Build-AMD5600MFalcon2691OfflineKit.ps1 `
  -OfficialInstallerPath 'D:\Sources\whql-amd-software-adrenalin-edition-26.9.1-win11-a.exe' `
  -CompatibleKernelPath 'D:\Sources\amdkmdag.sys' `
  -OutputRoot 'D:\AMD5600M-Falcon-26.9.1-OfflineKit' `
  -AcceptAmdEula
```

准备、F7 启动后安装、正常重启后验证：

```powershell
.\Install-AMD5600MFalcon2691Candidate.ps1 -DriverRoot '.\Falcon_Driver_26.9.1' -Prepare
.\Install-AMD5600MFalcon2691Candidate.ps1 -DriverRoot '.\Falcon_Driver_26.9.1' -Deploy -InstallSoftware
.\Install-AMD5600MFalcon2691Candidate.ps1 -DriverRoot '.\Falcon_Driver_26.9.1' -Verify
```

回退或恢复记录的内存完整性设置：

```powershell
.\Install-AMD5600MFalcon2691Candidate.ps1 -Rollback
.\Install-AMD5600MFalcon2691Candidate.ps1 -RestoreSecurity
```

## 当前状态

已于 2026-09-09 经过正常重启实机验证。记录结果为 `BootId 290 → 291`、`ProblemCode=0`、HVCI 正常运行（`Code Integrity 0x0000F401`）、显示版本 `32.0.21045.9003`、实际兼容内核完全匹配、AMD Settings MSI `2026.0821.0147.2068`，以及带有效签名的 `RadeonSoftware.exe 25.10.45.09`。GUI 生命周期和 UTF-8 中文输出测试通过，应用程序日志没有对应崩溃事件。机器可读证据见 `config/validated-package-26.9.1.json`。

本项目不是 AMD、Apple、Microsoft 或 Project Falcon 的官方产品。MIT 只适用于本仓库原创脚本和文档；上游材料继续受各自权利人的条款约束。详见 [NOTICE.md](NOTICE.md)。

部分旧文件名仍包含 `Falcon`，仅为保持已有安装包和脚本兼容；这个 26.9.1 版本不是 icywire/Project Falcon 的发布。Project Falcon 已公开的 5600M 包使用另一套兼容内核来源。本项目实际组合为 AMD 26.9.1 用户态组件，加上用户从 bananakid 包中取得的 AMD 签名兼容内核 `30.0.21030.1003`。
