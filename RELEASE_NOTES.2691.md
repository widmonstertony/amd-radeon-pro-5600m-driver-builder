# Radeon Pro 5600M 26.9.1 Community Hybrid — validated GUI toolkit

This release updates the Radeon Pro 5600M community compatibility toolkit to AMD Software 26.9.1 user-mode components (`32.0.21045.9003`) while retaining the AMD-signed compatible kernel `30.0.21030.1003`.

This is not an icywire/Project Falcon release. The actual combination is AMD 26.9.1 user-mode components plus the AMD-signed `30.0.21030.1003` compatibility kernel obtained from the user's bananakid package. Legacy filenames containing `Falcon` are retained only to avoid breaking existing scripts and saved offline kits.

Reference validation on Apple MacBookPro16,4 completed on 2026-09-09:

- normal reboot confirmed (`BootId 290 → 291`);
- Radeon Pro 5600M started with `ProblemCode=0`;
- live kernel SHA-256 matched `B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF`;
- HVCI/Memory Integrity was active (`Code Integrity 0x0000F401`);
- AMD Software MSI `2026.0821.0147.2068` and signed `RadeonSoftware.exe 25.10.45.09` passed verification.

The GUI now uses UTF-8 end to end, remains open after validation, detects partial driver/software completion, and offers a dedicated AMD Software repair step. The installer quarantines stale `C:\AMD\WU-CCC2` MSI files, waits for extraction locks to clear, and requires repeated fixed-hash and signature checks before installation.

The public asset contains the bilingual source toolkit and local offline-kit builder, not AMD driver binaries. The modified driver is not WHQL-trusted and still requires a one-time Windows Startup Settings 7/F7 boot. This release supports only `MacBookPro16,4` with `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`.

---

# Radeon Pro 5600M 26.9.1 社区混合版——已验证 GUI 工具包

本版本将 Radeon Pro 5600M 社区兼容工具更新到 AMD Software 26.9.1 用户态组件（`32.0.21045.9003`），同时保留带 AMD 有效签名的兼容内核 `30.0.21030.1003`。

这不是 icywire/Project Falcon 的发布。实际组合是 AMD 26.9.1 用户态组件，加上用户从 bananakid 包中取得的 AMD 签名兼容内核 `30.0.21030.1003`。旧文件名继续保留 `Falcon`，只是为了避免破坏已有脚本和已经保存的离线包。

2026-09-09 已在 Apple MacBookPro16,4 参考机完成验证：

- 确认发生正常重启（`BootId 290 → 291`）；
- Radeon Pro 5600M 正常启动，`ProblemCode=0`；
- 实际运行内核 SHA-256 匹配；
- HVCI/内存完整性正常运行（`Code Integrity 0x0000F401`）；
- AMD Software MSI `2026.0821.0147.2068` 和带有效签名的 `RadeonSoftware.exe 25.10.45.09` 通过验证。

GUI 现已统一使用 UTF-8，验证后不会退出，并能识别“驱动成功、AMD Software 未完成”的状态，自动把主按钮切换为软件修复。安装器会隔离 `C:\AMD\WU-CCC2` 中残留的旧 MSI，等待文件锁释放，并在安装前连续验证固定哈希与签名。

公开资产只包含中英双语源码工具和本地离线包构建器，不包含 AMD 驱动二进制。修改后的驱动不具有 WHQL 目录信任，首次绑定仍需使用一次 Windows 启动设置 7/F7。本版本只支持 `MacBookPro16,4` 与硬件 ID `PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41`。
