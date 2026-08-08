# Falcon 26.7.1 工具发行说明

## v26.7.1-toolkit.1

- 新增固定哈希的本地构建器，可生成完整个人 AMD Software 26.7.1 离线包。
- 重新设计中英双语 WPF GUI，覆盖构建、安全准备、F7 安装、直接安装 AMD Software MSI、正常重启验证与回退。
- 不再无限等待 `WULaunchApp`，改为对签名和固定哈希验证后的 MSI 直接安装，并分别保留日志。
- 只允许已限定的 `MacBookPro16,4` Radeon Pro 5600M 精确硬件 ID。
- 记录安装时 `BootId`；验证器不会在原 F7 会话中误报“重启后成功”。
- 成功必须满足 `ProblemCode=0`、精确 INF/服务/实际内核、配置开启时 HVCI 恢复运行，以及 AMD Settings MSI `2026.0713.1703.2068`。
- 公开资产仍然只含源码。完整个人 AMD 包只在本机生成，不通过 GitHub 重新分发。

正常启动验证已于 2026-08-08 通过，证据记录在 `config/validated-package.json`。该结果只适用于列出的精确 MacBookPro16,4 硬件配置，不构成反作弊认证。
