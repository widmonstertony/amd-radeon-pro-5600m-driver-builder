# AMD Radeon Pro 5600M Falcon 26.6.1 安装、验证与恢复工具

面向 `MacBookPro16,4`（16 英寸 Intel MacBook Pro）中 AMD Radeon Pro 5600M 的可重复部署仓库。它固定使用 Project Falcon 26.6.1 的 5600M 配置、AMD 26.6.1 用户态组件，以及已验证可启动的 AMD 22.6.1 内核。

> 本仓库不是 AMD、Apple 或 Project Falcon 的官方项目，不提供微软/WHQL 签名，也不承诺第三方反作弊兼容性。

## 已验证状态

2026-08-07 在本机完成部署、正常重启和复核：

| 项目 | 实测值 |
|---|---|
| 设备 | `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41` |
| Windows 设备状态 | `ProblemCode=0` |
| Falcon INF | `u0201163.inf`（系统发布名当时为 `oem124.inf`） |
| 显示版本 | `32.0.21043.12001` |
| 内核版本 | `30.0.21030.1003` |
| 内核 SHA-256 | `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF` |
| 内核嵌入签名 | AMD 有效签名 |
| Falcon CAT | Project Falcon 自签名，当前 Windows 根信任不接受 |
| 游戏实测 | 用户报告《Forza Horizon 6》可正常运行；这不是反作弊认证 |

同一台机器上，简单替换 26.7.1 内核/负载的两种实验都在重启后触发 Code 31，因此这些旧实验不再用于部署。

## 安全结论（先看这里）

- 当前内存完整性/HVCI 是关闭状态；VBS 正在运行。
- 当前实际加载的 `amdkmdag.sys` 拥有有效 AMD 嵌入签名。
- 静态 HVCI 基础检查通过：NX、Force Integrity、ASLR、`0x1000` 节对齐，无 RWX 节。
- 上述结果只说明“具备试开条件”。微软要求 Driver Verifier、HVCI 实机运行和 HLK 才能完整验证；本机尚未完成 HVCI 重启试验。
- Falcon 驱动目录由 `CN=Project Falcon` 自签名，系统当前不信任该根。一次性 F7 允许安装，但它不会因此变成 WHQL 驱动。
- 没有脚本可以保证“所有反作弊”。反作弊规则会更新，也可能检查 Secure Boot、TPM、IOMMU/DMAr、HVCI、易受攻击驱动列表和厂商签名策略。
- 本机检查时未发现已安装的 Vanguard、Easy Anti-Cheat、BattlEye 等常见服务，因此目前没有实际游戏级兼容结果。
- bananakid 的“WHQL Digital Signature Link”是另一份微软签名的官方 AMD 24.12.1 驱动包；它的 INF 不包含 `DEV_7360`，不会给 Falcon 包重新签名，也不能把 Falcon 包变成 WHQL。

详见 [安全与反作弊说明](docs/SECURITY-AND-ANTICHEAT.md)。

## 仓库文件

- `Install-AMD5600MFalcon2661.ps1`：固定哈希验证、部署、重启后验证和 bananakid 回退。
- `scripts/Test-AMD5600MSecurity.ps1`：只读安全审计，输出 HVCI、签名、CAT、Secure Boot、TPM、常见反作弊服务和 Code Integrity 事件。
- `scripts/Set-AMD5600MMemoryIntegrity.ps1`：查询、试开或关闭 HVCI；默认仅查询。
- `scripts/Export-AMD5600MRecoveryKit.ps1`：制作包含驱动负载、回退基准和哈希清单的离线恢复包。
- `docs/REINSTALL.md`：Windows 重装后的完整恢复流程。
- `config/validated-package.json`：已验证组合的机器可读常量。

驱动二进制、CAT、证书、日志和私钥不会提交 Git。这样可以避免超大文件、再分发许可问题以及把 Project Falcon 的 PFX 私钥放进个人仓库。你应当从自己保存的合法副本创建离线恢复包。

## 当前系统快速复核

在 PowerShell 中：

```powershell
Set-ExecutionPolicy -Scope Process Bypass
cd 'C:\AMD5600M-Tools'
.\Install-AMD5600MFalcon2661.ps1 `
  -DriverRoot 'D:\Downloads\AMD_5600M_26.6.1_Falcon_Build\Falcon_Driver_26.6.1' `
  -BananakidRoot 'D:\Downloads\amd_software_adrenalin_edition_24.12.1_whql_radeon_pro_5600m' `
  -Verify
```

安全审计建议在管理员 PowerShell 中执行，这样 Secure Boot、TPM 和 Device Guard 字段更完整：

```powershell
.\scripts\Test-AMD5600MSecurity.ps1 `
  -OutputPath .\reports\security.json
```

## 制作重装可用的离线恢复包

建议目标使用外置 SSD，而不是系统盘：

```powershell
.\scripts\Export-AMD5600MRecoveryKit.ps1 `
  -FalconBuildRoot 'D:\Downloads\AMD_5600M_26.6.1_Falcon_Build' `
  -BananakidRoot 'D:\Downloads\amd_software_adrenalin_edition_24.12.1_whql_radeon_pro_5600m' `
  -Destination 'E:\AMD5600M-Falcon-26.6.1-RecoveryKit'
```

导出脚本会：

1. 核验 Falcon INF 和两个兼容内核的固定 SHA-256；
2. 复制 Falcon 驱动、bananakid `Driver` 回退目录、脚本和文档；
3. 为每个导出文件生成 `KIT-MANIFEST.json`；
4. 拒绝覆盖已有目标目录。

完整重装步骤见 [REINSTALL.md](docs/REINSTALL.md)。

## 尝试开启内存完整性

不要直接把“开关能点开”视作成功。按下面顺序进行，并先确保手边有恢复包。

只读检查：

```powershell
.\scripts\Set-AMD5600MMemoryIntegrity.ps1 -Action Status
.\scripts\Test-AMD5600MSecurity.ps1
```

管理员 PowerShell 请求试开：

```powershell
.\scripts\Set-AMD5600MMemoryIntegrity.ps1 `
  -Action Enable `
  -AcknowledgeRisk
```

脚本不会自动重启。正常重启后先检查：

```powershell
.\scripts\Set-AMD5600MMemoryIntegrity.ps1 -Action Status
.\Install-AMD5600MFalcon2661.ps1 `
  -BananakidRoot 'D:\Downloads\amd_software_adrenalin_edition_24.12.1_whql_radeon_pro_5600m' `
  -Verify
.\scripts\Test-AMD5600MSecurity.ps1 `
  -OutputPath .\reports\security-after-hvci.json
```

只有同时满足以下条件，才能记为这台机器上的 HVCI 成功：

- `HvciRunning=True`；
- Radeon Pro 5600M 仍为 `ProblemCode=0`；
- 内核哈希仍为已验证值；
- 没有新的 Code Integrity 拒绝/崩溃事件；
- 完成睡眠唤醒、亮度、外接显示、视频和游戏压力测试。

若显卡无法启动，在安全模式的管理员 PowerShell 中执行：

```powershell
.\scripts\Set-AMD5600MMemoryIntegrity.ps1 -Action Disable
```

然后重启。脚本不会修改 Mac 固件 Secure Boot，也不会更改 BCD 测试签名。

## 全新部署（不是当前已装好的机器）

部署 Falcon 自签 CAT 时，仅使用 Windows 高级启动中的 `7/F7 - 禁用驱动程序强制签名` 一次性会话。不要永久开启 `testsigning`，不要使用 `nointegritychecks`。

```powershell
# F7 启动回到 Windows 后，管理员 PowerShell：
Set-ExecutionPolicy -Scope Process Bypass
.\Install-AMD5600MFalcon2661.ps1 -Deploy
```

部署脚本会拒绝永久 testsigning，会记录回退状态，并在即时检查失败时恢复 bananakid 基准。部署后重启：

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Verify
```

出现 Code 31、43、52 或黑屏时：

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Rollback
```

默认不要 DDU。先使用精确回退；只有回退、设备管理器回退和安全模式恢复都失败时才考虑 DDU。

## AMD Software

驱动稳定后，可从恢复包运行官方 AMD 用户界面安装器：

```powershell
Start-Process '.\Falcon_Driver_26.6.1\B026079\ccc2_install.exe' -Verb RunAs
```

安装后再次执行 `-Verify`。AMD Software 能打开不代表 HVCI 或反作弊已经通过。

## 来源与固定版本

- Project Falcon 本机参考提交：`baaa80babb28dd2ac4d90e84796429e9d4ec2cdb`
- Falcon INF：`u0201163.inf`
- Falcon INF SHA-256：`44EA13368E6BC1530864DF6EF7A2D061FBEBE391B9756F1E0B638838E9B8218D`
- Falcon CAT SHA-256：`E287AAC386AA4DC3684DB14AB76D94811CC32381B969FF2629618B4AB8A422E1`
- Falcon CAT 证书指纹：`A87A53CCAB1B99C0DFC927BFD2A8D189583A0B0B`

不要只改 INF 日期或显示版本来冒充更新驱动；内核、用户态负载、Apple/Falcon SMC 注册表项和排除文件必须作为已验证组合处理。
