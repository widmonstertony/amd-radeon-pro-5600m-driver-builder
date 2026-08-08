# AMD Radeon Pro 5600M Falcon 26.6.1 工具包 — 第 1 版

## 主要内容

- 从用户自行准备的 AMD/Project Falcon/bananakid 固定来源进行可重复本地构建。
- 对全部关键来源和输出文件进行固定 SHA-256 验证。
- 中英文 `START.cmd` 菜单：验证、安装、重启后检查、回退、安全审计、HVCI 状态。
- 部署即时检查失败时自动回退。
- 为完整离线包生成文件清单。
- 独立英文与简体中文 README。
- 公开 Release 只包含工具和源码，不含 AMD 二进制、私钥或证书。

## 已验证结果

- Apple `MacBookPro16,4`
- Radeon Pro 5600M 精确硬件 ID
- 显示版本 `32.0.21043.12001`
- AMD 内核 `30.0.21030.1003`
- 重启结果 `ProblemCode=0`
- HVCI 运行时显卡仍保持 `ProblemCode=0`
- 用户报告《Forza Horizon 6》运行正常

## 重要限制

- 修改驱动不具备 WHQL 认证，安装需要 Windows 一次性 F7 启动会话。
- HVCI 已在当前验证机通过，但其他 Windows 版本和 Mac 机型仍需自行测试。
- 不保证或认证反作弊兼容性。
- 由于没有获得第三方再分发授权，Release 不包含驱动二进制。
