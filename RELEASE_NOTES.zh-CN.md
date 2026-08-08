# AMD Radeon Pro 5600M Falcon 26.6.1 工具 — GUI 单包版

## 主要更新

- 新增 `START-GUI.cmd` / `START.cmd` 启动的中英双语 WPF GUI。
- 可直接下载 AMD 官方 26.6.1 与固定提交的 Project Falcon。
- 下载 AMD 驱动前要求用户明确接受 AMD EULA。
- 最终只生成一套 Falcon 驱动，不再捆绑完整 bananakid 回退目录。
- 从 Project Falcon 的 13 MB 压缩文件提取兼容内核，并校验实机验证 SHA-256。
- 在完成必要的 F7 启动后，一键安装驱动与 AMD Software。
- 恢复时优先绑定安装前 Driver Store INF；如果不存在，则安全卸载 Falcon 并扫描设备。
- 更新中英文重装系统与离线复用文档。

## 已验证结果

- Apple `MacBookPro16,4`
- Radeon Pro 5600M 精确硬件 ID
- 显示版本 `32.0.21043.12001`
- AMD 内核 `30.0.21030.1003`
- 重启后 `ProblemCode=0`
- HVCI 启用时仍为 `ProblemCode=0`
- 用户报告《Forza Horizon 6》运行正常

## 重要限制

- 公开 Release 只含工具；AMD 二进制从官方直接下载并在本机组合。
- 修改后的包不受 WHQL 信任，安装仍需要一次 F7 启动。
- 不承诺或认证任何反作弊兼容性。
