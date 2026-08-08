# AMD Radeon Pro 5600M Falcon 26.6.1 工具包

中文说明 | [English](README.md)

这是一个面向 Intel `MacBookPro16,4` Boot Camp Windows、AMD Radeon Pro 5600M 的可重复构建、安装、验证、回退与安全审计工具包。

已经实机验证的组合为：

- AMD Software 26.6.1 用户态组件；
- Project Falcon 的 Radeon Pro 5600M 专用 INF/CAT；
- AMD 22.6.1 兼容内核 `amdkmdag.sys`（`30.0.21030.1003`）；
- bananakid 24.12.1 回退基准。

> 本项目不是 AMD、Apple、Project Falcon 或 bananakid 的官方项目，不具备 WHQL 认证，也不承诺任何反作弊产品兼容性。

## 公开 Release 与驱动二进制

请从 [GitHub Releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases) 下载体积较小的工具包 ZIP。

公开 Release **不会包含 AMD 驱动二进制、CAT、私钥或第三方证书**。AMD 当前 EULA 没有授予公开发布或再分发驱动软件的权限，因此工具会在用户电脑上，从用户自行取得的来源文件构建可安装离线包。

需要准备三个本地来源目录：

1. [AMD 官方 26.6.1](https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-6-1.html) 解压目录，其中应能找到 `WT6A_INF\u0201163.inf` 和 `B026079`。
2. [Project Falcon](https://github.com/icywire/project-falcon)，固定提交 `baaa80babb28dd2ac4d90e84796429e9d4ec2cdb`。
3. [bananakid Radeon Pro 5600M 24.12.1](https://github.com/bananakid/amd-radeon-pro-5600m-boot-camp)，仅用作已验证兼容内核与回退来源。

构建脚本会检查固定 SHA-256，不接受未知或被修改过的来源包。

## 实机验证结果

2026-08-07 已验证：

| 项目 | 结果 |
|---|---|
| 电脑 | Apple `MacBookPro16,4` |
| 硬件 ID | `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41` |
| 重启后设备状态 | `ProblemCode=0` |
| Falcon INF | `u0201163.inf` |
| 显示版本 | `32.0.21043.12001` |
| 内核版本 | `30.0.21030.1003` |
| 内核 SHA-256 | `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF` |
| 内核签名 | AMD 有效嵌入式签名 |
| 游戏测试 | 用户报告《Forza Horizon 6》运行正常 |
| HVCI 实机验证 | 本机通过：`HvciActive=True` 且显卡 `ProblemCode=0` |
| 反作弊认证 | 无 |

## 从 Release ZIP 开始

### 1. 构建离线安装包

解压 Release ZIP，双击：

```text
BUILD-PACKAGE.cmd
```

按提示输入三个来源目录。默认生成：

```text
AMD5600M-Falcon-26.6.1-OfflineKit
```

构建器会：

- 动态定位并验证官方 AMD 26.6.1 显示驱动负载；
- 验证 Project Falcon INF/CAT 的固定哈希；
- 将 INF 规范化为已审计 CAT 对应的精确字节形式；
- 只替换三个预期文件；
- 加入 bananakid 回退 `Driver` 目录；
- 为全部导出文件生成 `KIT-MANIFEST.json` 和 SHA-256；
- 拒绝 PFX/P12 私钥容器。

### 2. 安装前验证

打开生成的离线包，运行：

```text
START.cmd
```

选择 `1 - 验证驱动包`。这一步不会修改 Windows。

### 3. 进入一次性 F7 启动

依次打开：

```text
设置 → 系统 → 恢复 → 高级启动 → 立即重新启动
疑难解答 → 高级选项 → 启动设置 → 重新启动
按 7 或 F7：禁用驱动程序强制签名
```

不要永久开启 `testsigning`，也不要使用 `nointegritychecks`。

### 4. 安装

从 F7 会话回到 Windows 后，运行 `START.cmd` 并选择：

```text
2 - 安装驱动
```

部署需要管理员权限。脚本会验证当前回退基准、记录回退状态、安装驱动、强制绑定精确硬件 ID；即时验证失败时会自动回退。

### 5. 重启并验证

正常重启后运行 `START.cmd`，选择：

```text
3 - 重启后验证
```

成功必须同时满足：

- `ProblemCode=0`；
- 服务名以 `amduw23g-201163-` 开头；
- 内核版本为 `30.0.21030.1003`；
- 内核 SHA-256 与固定值一致。

验证失败时选择 `4 - 回退`。

## AMD Software 控制面板

驱动完成重启验证后，以管理员运行离线包中的：

```text
Falcon_Driver_26.6.1\B026079\ccc2_install.exe
```

安装控制面板后再次执行验证。

## 内存完整性与反作弊

当前 AMD 内核通过 NX、Force Integrity、Dynamic Base、`0x1000` 节对齐、无 RWX 节等 HVCI 静态基础检查。2026-08-07 又实测到 HVCI 正在运行（`CodeIntegrityOptions=0x0000F401`），同时 Radeon Pro 5600M 保持 `ProblemCode=0`、内核哈希正确，近期 Code Integrity 日志没有匹配的拒绝事件。这证明本机这个精确组合可用，不代表所有 Windows 版本或 Mac 机型都一定兼容。

可用菜单选项 `6` 查询 HVCI。尝试启用前请阅读 [安全与反作弊说明](docs/SECURITY-AND-ANTICHEAT.md)。

Project Falcon CAT 是自签名，本机 Windows 不信任该根。bananakid 的 “WHQL Digital Signature Link” 只是暂存另一份真正的 AMD WHQL 包，而那份 INF 不含 5600M 的 `DEV_7360`。它不会给 Falcon 包重新签名，也不能保证 EAC、BattlEye 或 Vanguard 兼容。

## 主要文件

- `BUILD-PACKAGE.cmd`：交互式本机构建器。
- `START.cmd`：中英文安装/验证/回退菜单。
- `Install-AMD5600MFalcon2661.ps1`：固定哈希部署引擎。
- `scripts/Build-AMD5600MFalconPackage.ps1`：可重复驱动组装。
- `scripts/Test-AMD5600MSecurity.ps1`：只读安全与签名审计。
- `scripts/Set-AMD5600MMemoryIntegrity.ps1`：HVCI 状态与试开工具。
- `docs/REINSTALL.md`：重装和恢复流程。
- `config/validated-package.json`：机器可读的验证常量。

## 许可范围

MIT 许可证只适用于本仓库原创脚本和文档。AMD、Apple、Project Falcon 与 bananakid 文件仍受各自权利人条款约束。详见 [NOTICE.md](NOTICE.md)。
