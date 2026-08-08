# Reinstall / 重装系统后复用

## English

The public GitHub toolkit is not the recovery kit. Before wiping Windows, use the GUI's **Build personal offline kit** button and save the entire resulting folder to private storage. It contains:

- `Falcon_Driver_26.7.1` (188 files);
- `Install-AMD5600MFalcon2671.ps1`;
- `START-GUI.cmd`, GUI/build scripts and guides;
- `KIT-MANIFEST.json` with every file's SHA-256.

After reinstalling Windows:

1. Copy the complete personal kit to a local NTFS folder.
2. Open `START-GUI.cmd`. The wizard recognizes the complete kit and recommends **Validate kit**.
3. From this point, use only the large recommended-next-step button. It advances through validation, security preparation and Advanced Startup; choose 7/F7 when Windows asks.
4. Reopen the GUI after the F7 boot and use the same large button to install the driver and AMD Software, then restart normally.
5. Reopen the GUI once more and use the same button for final verification.

No network, Git, WDK, test certificate, complete bananakid package or separate AMD Software download is required at reinstall time. Do not upload the personal kit publicly; it contains AMD files governed by AMD's EULA.

## 中文

公开 GitHub 工具包不是恢复包。重装 Windows 前，请先用 GUI 的“构建个人离线包”，并把生成的整个目录保存到私人存储。里面包括：

- `Falcon_Driver_26.7.1`（188 个文件）；
- `Install-AMD5600MFalcon2671.ps1`；
- `START-GUI.cmd`、GUI/构建脚本和指南；
- 记录所有文件 SHA-256 的 `KIT-MANIFEST.json`。

重装 Windows 后：

1. 把完整个人离线包复制到本机 NTFS 目录；
2. 打开 `START-GUI.cmd`，向导会识别完整离线包并推荐“验证安装包”；
3. 从这里开始只使用醒目的“推荐下一步”大按钮。它会依次完成验证、安全准备和高级启动；Windows 提示时选择 7/F7；
4. F7 启动后重新打开 GUI，使用同一个大按钮安装驱动和 AMD Software，然后正常重启；
5. 再次打开 GUI，仍使用同一个大按钮完成最终验证。

重装时不需要网络、Git、WDK、测试证书、完整 bananakid 包或单独下载 AMD Software。个人离线包含有受 AMD EULA 约束的文件，请勿公开上传。
