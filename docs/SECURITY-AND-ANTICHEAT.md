# 内存完整性、签名与反作弊

## 三种不同的“签名”

这个驱动组合中必须区分：

1. `amdkmdag.sys` 的嵌入式签名：当前由 Advanced Micro Devices Inc. 签署，Windows 验证为有效。
2. `u0201163.cat` 的驱动包目录签名：由 `CN=Project Falcon` 自签，当前根证书不受 Windows 信任。
3. WHQL/Attestation 签名：只能由微软签发或认可的流程产生，普通本地脚本不能生成。

一次性 F7 解决的是“把修改过的 INF/CAT 放入 Driver Store”的安装门槛。重启后旧 AMD 内核能加载，主要依赖其自身有效嵌入签名。这不把整个修改包转换为 WHQL 包。

不建议导入 Project Falcon PFX/根证书：它扩大了本机信任面，而且把一个公开流通的私钥加入信任链不能提高真实身份保证。仓库故意不包含、也不自动导入 PFX/CER。

## bananakid 的证书和 “WHQL Link” 实测

本机对 bananakid 24.12.1 包的文件做了直接签名检查：

- `Driver\amdgpu.cat` 由自签名的 `Boot Camp Hardware Certification Authority` 签署；当前 Windows 验证结果同样是根不受信任。
- `Certificate\Boot Camp.cer` 的指纹为 `D12D9BE90A79039DD50923BA9579F24EF8CF246C`，当前未安装到本机受信任根或 Trusted Publishers。
- `WHQL\u0410212.cat` 的确拥有有效 Microsoft Windows Hardware Compatibility Publisher 签名。
- 但配套 `u0410212.inf` 不包含 Radeon Pro 5600M 的 `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B`，它是另一份官方 AMD 驱动包，不是 Falcon INF 的签名。

因此，“WHQL Digital Signature Link”至多是把另一份真 WHQL 包暂存到 Driver Store。它不会改变当前绑定的 `oem124.inf/u0201163.inf` 的目录签名，也不能作为 Falcon 已获 WHQL 或一定通过 EAC 的证据。本仓库不提供把该机制用于规避反作弊检查的自动化。

## HVCI 当前判断

本机最初关闭 HVCI 时完成静态检查；2026-08-07 随后又完成了开启后的运行复核：

- VBS 状态为运行中；
- HVCI 注册表 `Enabled=1`；
- Code Integrity 为 `0x0000F401`，`HvciActive=True`、`TestSigningActive=False`；
- HVCI 运行时显卡仍为 `ProblemCode=0`，实际内核版本和 SHA-256 正确；
- AMD 内核嵌入式签名有效；
- PE 静态基础项通过：NX、Force Integrity、Dynamic Base、`0x1000` 节对齐、无 RWX 节；
- 最近 Code Integrity 日志没有匹配 `amdkmdag/u0201163/Project Falcon` 的拒绝事件。

因此，这个精确的 MacBookPro16,4 / Windows / Falcon 26.6.1 组合已经通过本机 HVCI 运行测试。该结果不能外推到所有系统。微软面向驱动发布者的完整验证路径仍包括：

1. Driver Verifier Code Integrity 检查；
2. HVCI 开启后的实际运行；
3. Windows HLK HyperVisor Code Integrity Readiness Test。

不要在日常主系统上随意对显示驱动启用 Driver Verifier；配置错误可能形成启动/蓝屏循环。此仓库默认采用可回退的 HVCI 实机试验，不自动启用 Driver Verifier。

微软资料：

- [Driver compatibility with memory integrity and VBS](https://learn.microsoft.com/windows-hardware/test/hlk/testref/driver-compatibility-with-device-guard)
- [Enable memory integrity](https://learn.microsoft.com/windows/security/hardware-security/enable-virtualization-based-protection-of-code-integrity)
- [Driver security checklist](https://learn.microsoft.com/windows-hardware/drivers/driversecurity/driver-security-checklist)

## 反作弊为什么不能“一键全修”

反作弊产品可以独立检查并随时改变策略，例如：

- Windows 是否在测试模式或禁用 Code Integrity；
- Secure Boot、TPM 2.0、IOMMU/DMAr、VBS/HVCI；
- 驱动是否在微软易受攻击驱动阻止列表；
- 目录/发布者是否拥有受信任的微软签名链；
- 内核模块、叠加层、调试器和特定驱动版本；
- 游戏发行商自己的允许/拒绝名单。

因此仓库只提供“环境审计”和“可重复测试”，不会绕过、隐藏或欺骗反作弊。不要把反作弊游戏作为驱动安装后的第一次测试，也不要在重要账号上实验未知组合。

### Vanguard

Riot 在 Windows 11 上会按具体错误要求 Secure Boot、TPM、IOMMU/DMAr、HVCI/VBS 或其他安全功能。Intel Mac Boot Camp 是否向 Windows 暴露这些能力取决于 Apple 固件和机型；macOS 的 T2 Secure Boot 不等同于 Windows 一定能识别的 UEFI Secure Boot/TPM。

本次自动探测未能取得可信的 TPM 和 Windows Secure Boot 最终值，所以不能把 Vanguard 标记为就绪。应以 Vanguard 的实际错误代码和 `Test-AMD5600MSecurity.ps1` 管理员报告为准。

Riot 资料：[VAN: RESTRICTION](https://support-leagueoflegends.riotgames.com/hc/en-us/articles/48069719245587-Error-VAN-RESTRICTION)

### Easy Anti-Cheat / BattlEye / 其他

没有公开、永久且覆盖所有游戏的“某驱动必定兼容”清单。同一个反作弊在不同游戏中也可能启用不同策略。只能逐个游戏、逐个版本实测，并保留错误日志和回退能力。

## 推荐测试矩阵

1. 正常代码完整性：确认没有 `testsigning`、`nointegritychecks`。
2. 设备健康：`ProblemCode=0`，实际内核哈希正确。
3. 图形基础：亮度、睡眠唤醒、外接屏、视频硬解。
4. HVCI：重启后 `HvciRunning=True`，再次验证显卡。
5. 非反作弊游戏：15–30 分钟压力测试。
6. 反作弊游戏：先用不重要账号/不影响排位的模式，记录明确错误代码。

任何阶段出现 Code 31/43/52、黑屏、TDR 或 BSOD，都先回退，不要继续叠加修改。

当前用户已报告《Forza Horizon 6》运行正常。这是有价值的图形运行验证，但如果该次启动没有加载目标反作弊服务，就不能据此推断 EAC、BattlEye 或 Vanguard 兼容。
