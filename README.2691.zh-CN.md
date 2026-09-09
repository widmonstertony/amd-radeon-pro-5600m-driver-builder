# AMD Radeon Pro 5600M · 26.9.1 社区混合版

这是给 **MacBookPro16,4 / Radeon Pro 5600M** 精确硬件 ID 制作的完整离线测试包：

`PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`

包内已包含驱动负载、AMD Software 和中英双语 GUI，安装时无需下载其他文件。它采用 AMD 26.9.1 的用户态驱动与 AMD Software（显示版本 `32.0.21045.9003`），同时保留已验证可启动的 AMD 签名内核 `30.0.21030.1003`。因此它是混合兼容版本，不是纯 26.9.1 内核，也不是 AMD、Apple 或 Project Falcon 的官方发布。

这个精确版本已于 2026-09-09 在参考 MacBookPro16,4 上通过正常重启验证：`BootId 290 → 291`、`ProblemCode=0`、HVCI 正常运行（`0x0000F401`）、实际内核哈希匹配、AMD Software `25.10.45.09` 且 AMD 签名有效。每台电脑安装后仍会执行自己的最终验证。

这不是 icywire/Project Falcon 的发布。旧文件名继续保留 `Falcon`，只是为了兼容此前的工具包。实际组合是 AMD 26.9.1 用户态组件，加上用户从 bananakid 包中取得的 AMD 签名兼容内核 `30.0.21030.1003`。

## 安装

1. 解压完整压缩包，双击 `START-GUI.cmd`。
2. 在 GUI 中只点击醒目的“推荐下一步”按钮。
3. GUI 会先校验全部文件和固定 SHA-256。
4. 按 GUI 提示临时准备 Memory Integrity，然后进入 Windows 高级启动。
5. 在“启动设置”选择 **7/F7：禁用驱动程序强制签名**；回到 Windows 后再次双击 `START-GUI.cmd`。
6. 点击“一键安装全部”。安装驱动与 AMD Software 后执行一次**普通重启**，这次不要再选择 F7。
7. 重启后再次打开 GUI，运行最终验证。只有 `ProblemCode=0`、实际内核、AMD Software 和签名检查全部通过，GUI 才会显示完成。

候选驱动若在即时检查阶段失败，安装器会尽可能自动恢复安装前的驱动。请不要在最终验证完成前删除原有稳定驱动包。

## 重要说明

- 26.9.1 已通过参考机器正常重启验证，但仍属于没有厂商支持的社区兼容版本。
- 修改后的 INF/驱动目录不再具有有效的 WHQL 目录关系，所以安装必须使用一次性的 7/F7 启动。
- 脚本不会启用永久 `testsigning`，也不会绕过 Secure Boot 或反作弊。
- Memory Integrity 会按安装前记录恢复；最终能否运行取决于兼容内核与当前 Windows 配置。
- 只允许上述精确硬件 ID；其他 MacBook 或 AMD GPU 会被拒绝。

如失败，请保留 GUI Activity 区域和包根目录中的 `AMD5600M-Falcon2691-*.log`。
