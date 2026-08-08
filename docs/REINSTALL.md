# Windows 重装与离线复用 / Clean reinstall and offline reuse

## 最简单方式

1. 从项目的 [GitHub Releases](https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder/releases) 下载最新版工具 ZIP。
2. 解压并双击 `START-GUI.cmd`。
3. 勾选 AMD EULA，点击“下载 + 构建单包”。
4. 点击“重启到高级启动”，选择启动选项 7/F7。
5. 返回 Windows 后点击“一键安装驱动 + AMD Software”。
6. 正常重启，再点击“重启后验证”。

The GUI performs the same sequence in English: download, fixed-hash build, F7 guidance, driver plus AMD Software installation, and reboot verification.

## 保存一个真正离线的包

第一次构建完成后，只需要备份这个目录：

```text
AMD5600M-Falcon-26.6.1-Ready
```

它包含：

- `Falcon_Driver_26.6.1`：唯一一套驱动负载；
- GUI、安装脚本和安全检查脚本；
- `KIT-MANIFEST.json`：文件大小与 SHA-256 清单。

不需要保存完整 bananakid 包。默认工作目录中的 `Downloads`、`Sources` 和 `Tools` 只是构建缓存；构建时勾选清理选项即可删除。

Copy the ready directory to external storage. It is the reusable offline kit; the source caches are not required after a verified build.

## 离线安装

在重装后的 Windows 中复制回最终目录，双击 `START-GUI.cmd`，跳过下载构建，直接按以下顺序操作：

1. “静态验证”；
2. “重启到高级启动”，选择 7/F7；
3. “一键安装驱动 + AMD Software”；
4. 正常重启；
5. “重启后验证”。

## 命令行安装

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\Install-AMD5600MFalcon2661.ps1
```

F7 启动后：

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Deploy -InstallSoftware
```

重启后：

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Verify
```

## 卸载与恢复

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Rollback
```

脚本会优先恢复安装前记录且仍留在 Driver Store 中的 INF；否则卸载 Falcon、扫描设备，并让 Windows 选择已有驱动或 Microsoft 基本显示适配器。

The toolkit does not bundle a second old driver. On a completely clean Windows installation, uninstalling Falcon may therefore leave Microsoft Basic Display Adapter until another AMD package is installed.

## 重要限制

- 不要永久开启 `testsigning` 或 `nointegritychecks`。
- F7 只影响当前一次启动；正常重启后签名强制会恢复。
- 修改后的 CAT 不受 Microsoft/WHQL 信任。
- HVCI 已在这一台实机上验证，不代表所有 Windows 构建与 Mac 型号。
- 没有任何 EAC、BattlEye、Vanguard 或其他反作弊兼容认证。
