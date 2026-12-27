## 下载 Radeon Pro 5600M R6.4 + 26.11.2

- **[Offline Menu Edition（551 MB）](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Offline-Menu.7z)** · [SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Offline-Menu.7z.sha256.txt)
  一个 CMD 菜单即可安装驱动和面板、单独修复面板或恢复先前的驱动备份。
- **[Full Offline Kit（完整版，1.48 GB）](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z)** · [SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z.sha256.txt)
  文件名为 `AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z`，内含与菜单版相同的 R6.4 + 26.11.2 驱动、面板和离线运行库。它还自带原厂驱动恢复文件 `Recovery/AMD-Official-R6.4-Full.zip`，并提供独立的安装、面板修复和回退命令。

两套包均包含 R6.4 内核 `30.0.13045.22003`、26.11.2 用户态驱动、AMD Software 26.11.2 面板和 VC++ 运行库。适用于 Intel Boot Camp 的 `MacBookPro16,4` 和 Radeon Pro 5600M。参考机正常重启后能够打开 AMD Software、加载 26.11.2 DX12 DLL 并进入《极限竞速：地平线 6》。

### 可选 ReBAR 修复 · [#5](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/issues/5)

若使用历史 26.11.2 压缩包，请在包外运行[更新的独立检测脚本](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/ReBAR.ps1)，参阅[新版说明](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/blob/main/README.zh-CN.md#从-2691-升级后-rebar-显示已禁用)。脚本可直接检查 26.11.2 和 26.12.1。以下菜单步骤仅适用于重新构建的包。

若重启后参数回到 `1/1/0`，先用新版独立脚本的 `Check` 查询 AMD ADLX。只有在 SAM 关闭、单段映射为 8 GiB 且 `DisableWorkstation` 缺失或为 0 时才考虑按上方说明试验 `TestSAM`。它保留 R6.4，可能影响工作站功能，效果待实测。归档压缩包未变。

1. 按 **C** 检查。仅在自定义 UEFI 已开启 ReBAR、显卡映射至少 512 MiB 且 AMD Software 仍显示 SAM 禁用时继续。
2. 以管理员身份运行，按 **E**，再按 **Y** 确认，工具会先备份该显卡的原有设置。完成后正常重启。
3. 再按 **C** 核对参数，并在 AMD Software 确认 SmartAccess Memory。如果参数被重置或 SAM 仍未启用，以管理员身份按 **R** 还原后重启。换驱动或使用 DDU 前先还原。

注册表检查和还原已通过隔离测试，自定义 UEFI 的 5600M 仍待重启实测。

### Offline Menu Edition 怎么装

1. 用 7-Zip 完整解压，打开 `5600M-26.11.2.cmd`，按 **7** 校验文件。
2. 重启到 Windows 高级启动，选择 **疑难解答 → 高级选项 → 启动设置 → 重启**，再按 **7/F7**。
3. 在这次启动中，以管理员身份运行菜单，按 **1** 同时安装驱动和面板。按 **2** 可只装驱动，按 **3** 可单独安装或修复面板。
4. 正常重启，再打开菜单按 **4** 检查驱动和面板。

首版菜单截图如下。Toolkit 2 新增第 **8** 项。

![Offline Menu Edition installation and recovery menu](https://raw.githubusercontent.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/78d7762629450dbe6a14f1f05831913d1fbfcb83/docs/5600m-26.11.2-banana-kit-menu.png)

### 完整离线版怎么装

1. 用 7-Zip 完整解压，运行 `VERIFY-PACKAGE.cmd` 校验文件。
2. 进入 Windows 启动设置的 **7/F7** 会话，以管理员身份运行 `INSTALL-ALL.cmd`。
3. 正常重启，以管理员身份运行 `CHECK-AFTER-REBOOT.cmd`。单独修复面板时可运行 `REPAIR-AMD-SOFTWARE.cmd`。

### 回退到原厂 R6.4

- **菜单版**需要完整版里的 `Recovery/AMD-Official-R6.4-Full.zip`。把这个 ZIP 原样复制到菜单版的 `Recovery` 文件夹。以管理员身份打开菜单，按 **6** 回退原厂 R6.4。按 **5** 可恢复已有的安装前驱动备份。
- **完整版**已内置该 ZIP。以管理员身份运行 `RESTORE-OFFICIAL-R64.cmd` 回退原厂 R6.4，或运行 `RESTORE-PREVIOUS-DRIVER.cmd` 恢复安装前的驱动备份。

也可以用两份 AMD 官方原包在本机组装。[下载离线构建器](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-R64-26.11.2-Offline-Builder.zip) · [中文构建说明](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/blob/v26.11.2-r64-toolkit.2/README.26112.zh-CN.md)

[全部文件 SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/SHA256SUMS-R64-26.11.2.txt)

## English

- **[Offline Menu Edition (551 MB)](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Offline-Menu.7z)** · [SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Offline-Menu.7z.sha256.txt)
  One CMD menu for installation, app repair, and restoring a driver backup.
- **[Full Offline Kit (1.48 GB)](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z)** · [SHA-256](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z.sha256.txt)
  The file is `AMD5600M-Forza-R64-26.11.2-Full-Offline-Kit.7z`. It includes the same R6.4 + 26.11.2 driver, AMD Software, and offline runtime as the menu edition, plus `Recovery/AMD-Official-R6.4-Full.zip` for restoring the original AMD driver and separate commands for installation, app repair, and rollback.

Both packages include the Boot Camp R6.4 kernel `30.0.13045.22003`, 26.11.2 user-mode drivers, AMD Software 26.11.2, and the offline VC++ runtime. They target the Intel Boot Camp `MacBookPro16,4` with Radeon Pro 5600M. After a normal restart, the reference machine opened AMD Software, loaded the 26.11.2 DX12 DLL, and entered Forza Horizon 6.

### Optional ReBAR recovery · [#5](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/issues/5)

For existing archives, run the [updated standalone detector](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.12.1-r64/ReBAR.ps1) outside the kit. See [current instructions](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/blob/main/README.md#rebar-disabled-after-upgrading-from-2691). The script supports both 26.11.2 and 26.12.1. The menu steps below apply to rebuilt kits.

For a reset to `1/1/0`, use the new standalone `Check` to read AMD ADLX first. Consider the experimental `TestSAM` instructions above only with SAM off, a single 8 GiB mapping and `DisableWorkstation` absent or zero. It keeps R6.4 and may affect workstation features. SAM activation remains unverified. The archived kits are unchanged.

1. Choose **C** to check the device and memory ranges. Only continue if your custom UEFI already enables ReBAR, the GPU has a range of at least 512 MiB and AMD Software reports SAM disabled.
2. Run as administrator, choose **E**, confirm with **Y** and restart normally. The tool saves the previous settings for this adapter.
3. Choose **C** again and check SmartAccess Memory in AMD Software. If the driver resets a flag or SAM stays disabled, choose **R** as administrator and restart. Restore before changing drivers or running DDU.

The registry checks and rollback were tested in isolation. A custom-UEFI 5600M still needs to confirm SAM after restart.

### Install the menu edition

1. Extract the entire archive with 7-Zip. Open `5600M-26.11.2.cmd` and choose **7** to verify the files.
2. In Windows Advanced startup, select **Troubleshoot → Advanced options → Startup Settings → Restart**, then press **7/F7**.
3. In that session, run the menu as administrator and choose **1** to install the driver and AMD Software. Option **2** installs the driver only, and option **3** installs or repairs AMD Software separately.
4. Restart normally and choose **4** in the menu to verify the installation.

### Install the full edition

1. Extract the entire archive with 7-Zip and run `VERIFY-PACKAGE.cmd`.
2. Boot once with Startup Settings **7/F7**, then run `INSTALL-ALL.cmd` as administrator.
3. Restart normally and run `CHECK-AFTER-REBOOT.cmd` as administrator. Use `REPAIR-AMD-SOFTWARE.cmd` to repair the app separately.

### Restore the original AMD R6.4 driver

- **Menu edition.** Use `Recovery/AMD-Official-R6.4-Full.zip` from the full edition. Copy the ZIP as-is into the menu edition’s `Recovery` folder. Run the menu as administrator and choose **6** for original R6.4. Choose **5** to restore an existing pre-install driver backup.
- **Full edition.** The recovery ZIP is included. Run `RESTORE-OFFICIAL-R64.cmd` as administrator for original R6.4, or run `RESTORE-PREVIOUS-DRIVER.cmd` to restore the pre-install backup.

You can also assemble a kit locally from the two original AMD downloads. [Offline builder download](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/AMD5600M-R64-26.11.2-Offline-Builder.zip) · [English build guide](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/blob/v26.11.2-r64-toolkit.2/README.26112.md)

[SHA-256 checksums for all downloads](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases/download/v26.11.2-r64-toolkit.2/SHA256SUMS-R64-26.11.2.txt)
