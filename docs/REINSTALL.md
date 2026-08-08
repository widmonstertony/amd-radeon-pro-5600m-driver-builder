# Reinstall / 重装系统后复用

## English

The public GitHub toolkit is not the recovery kit. Before wiping Windows, use the GUI's **Build personal offline kit** button and save the entire resulting folder to private storage. It contains:

- `Falcon_Driver_26.7.1` (188 files);
- `Install-AMD5600MFalcon2671.ps1`;
- `START-GUI.cmd`, GUI/build scripts and guides;
- `KIT-MANIFEST.json` with every file's SHA-256.

After reinstalling Windows:

1. Copy the complete personal kit to a local NTFS folder.
2. Open `START-GUI.cmd` and click **Validate kit**.
3. Click **Prepare security**, restart through Advanced Startup and choose 7/F7.
4. Reopen the GUI and click **Install driver + AMD Software**.
5. Perform a normal restart and click **Verify after reboot**.

No network, Git, WDK, test certificate, complete bananakid package or separate AMD Software download is required at reinstall time. Do not upload the personal kit publicly; it contains AMD files governed by AMD's EULA.

## 中文

公开 GitHub 工具包不是恢复包。重装 Windows 前，请先用 GUI 的“构建个人离线包”，并把生成的整个目录保存到私人存储。里面包括：

- `Falcon_Driver_26.7.1`（188 个文件）；
- `Install-AMD5600MFalcon2671.ps1`；
- `START-GUI.cmd`、GUI/构建脚本和指南；
- 记录所有文件 SHA-256 的 `KIT-MANIFEST.json`。

重装 Windows 后：

1. 把完整个人离线包复制到本机 NTFS 目录；
2. 打开 `START-GUI.cmd`，点击“验证安装包”；
3. 点击“准备安全设置”，通过高级启动重启并选择 7/F7；
4. 重新打开 GUI，点击“一键安装驱动 + AMD Software”；
5. 正常重启，再点击“重启后验证”。

重装时不需要网络、Git、WDK、测试证书、完整 bananakid 包或单独下载 AMD Software。个人离线包含有受 AMD EULA 约束的文件，请勿公开上传。
