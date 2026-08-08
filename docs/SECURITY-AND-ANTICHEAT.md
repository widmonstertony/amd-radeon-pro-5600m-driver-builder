# Security, Core Isolation and anti-cheat / 安全、内核隔离与反作弊

## What is signed

The compatible `amdkmdag.sys` retains a valid AMD embedded signature. Critical 26.7.1 binaries and the AMD Software MSI payload also retain valid publisher signatures. The 26.7.1 CAT file itself has a valid Microsoft signature, but changing the INF and kernel breaks the catalog-to-file hash relationship. The resulting package is therefore **not WHQL trusted**.

兼容内核保留有效 AMD 嵌入签名，关键 26.7.1 二进制与 AMD Software MSI 也保留发布者签名。26.7.1 CAT 文件本身有有效 Microsoft 签名，但修改 INF 与内核后，CAT 对文件的哈希关系已经失效，所以最终包**不受 WHQL 信任**。

## Installation security model

- The toolkit refuses permanent `testsigning` mode.
- Initial binding uses Windows Advanced Startup option 7/F7 for one boot only.
- Memory Integrity configuration is saved, temporarily disabled for that special boot, and restored before the following normal boot.
- Verification requires a different `BootId`, `ProblemCode=0`, exact running-kernel hash, and HVCI running whenever Memory Integrity is configured on.
- No private key, PFX, root certificate or fake CAT mechanism is included.

- 工具拒绝永久 `testsigning`；
- 首次绑定只使用一次高级启动 7/F7；
- 记录内存完整性配置，为特殊启动临时关闭，并在下一次正常启动前恢复；
- 验证必须看到新的 `BootId`、`ProblemCode=0`、精确实际内核哈希，以及配置开启时真正运行的 HVCI；
- 不包含私钥、PFX、根证书或伪造 CAT 机制。

## Core Isolation / Memory Integrity

`ProblemCode=0` with HVCI running is a machine-specific runtime result, not a Microsoft certification. Windows, firmware or driver changes can alter that result. If verification says Memory Integrity is configured on but HVCI is not running, treat the installation as not fully validated.

HVCI 运行且 `ProblemCode=0` 只是特定机器的运行结果，不等于 Microsoft 认证。Windows、固件或驱动变化都可能改变结果。如果验证器发现内存完整性配置已开启但 HVCI 没有运行，就不能称为完整验证通过。

## Anti-cheat

No modified, unsigned-catalog driver can be promised compatible with every anti-cheat. EAC, BattlEye, Vanguard and game publishers control their own policies and may change them without notice. A game launching today is useful user testing, but is not certification. This project will not install fake trust roots or spoof WHQL state to evade those checks.

任何修改过且目录签名失效的驱动，都不能承诺兼容所有反作弊。EAC、BattlEye、Vanguard 与游戏发行商可以随时修改策略。游戏今天能启动是有价值的用户测试，但不是认证。本项目不会安装伪造根证书或伪装 WHQL 状态来规避检查。
