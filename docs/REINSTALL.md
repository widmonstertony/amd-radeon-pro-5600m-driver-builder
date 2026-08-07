# Windows 重装后恢复 Radeon Pro 5600M Falcon 26.6.1

## 重装前

1. 使用 `Export-AMD5600MRecoveryKit.ps1` 导出到外置 SSD。
2. 确认外置盘中至少有：
   - `Falcon_Driver_26.6.1\u0201163.inf`
   - `Falcon_Driver_26.6.1\B026079\amdkmdag.sys`
   - `Bananakid_24.12.1\Driver\amdgpu.inf`
   - `Install-AMD5600MFalcon2661.ps1`
   - `KIT-MANIFEST.json`
3. 保留 Apple Boot Camp 驱动和网络驱动副本。
4. 不要只保存 Git 仓库；Git 仓库有意排除 AMD 二进制负载。

## 重装后准备

1. 完成 Windows Update 和 Apple Boot Camp 基础驱动安装。
2. 暂停 Windows Update 自动替换显示驱动，避免安装过程竞争。
3. 将整个恢复包复制到本地短路径，例如 `C:\AMD5600M-Recovery`。
4. 打开 PowerShell：

```powershell
cd C:\AMD5600M-Recovery
Set-ExecutionPolicy -Scope Process Bypass
.\Install-AMD5600MFalcon2661.ps1
```

无参数运行只做固定哈希和结构验证，不修改系统。

## 安装

1. 打开“设置 → 系统 → 恢复 → 高级启动 → 立即重新启动”。
2. 选择“疑难解答 → 高级选项 → 启动设置 → 重新启动”。
3. 按 `7` 或 `F7`，仅本次禁用驱动程序强制签名。
4. 回到 Windows 后不要先重启；打开管理员 PowerShell：

```powershell
cd C:\AMD5600M-Recovery
Set-ExecutionPolicy -Scope Process Bypass
.\Install-AMD5600MFalcon2661.ps1 -Deploy
```

脚本会自动找到恢复包内的 `Falcon_Driver_26.6.1` 和 `Bananakid_24.12.1`。如果目录名被改过，请显式传参：

```powershell
.\Install-AMD5600MFalcon2661.ps1 `
  -DriverRoot 'C:\AMD5600M-Recovery\Falcon_Driver_26.6.1' `
  -BananakidRoot 'C:\AMD5600M-Recovery\Bananakid_24.12.1' `
  -Deploy
```

## 重启后验证

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Verify
.\scripts\Test-AMD5600MSecurity.ps1 `
  -OutputPath .\reports\post-install.json
```

确认：

- `ProblemCode=0`；
- 服务名以 `amduw23g-201163-` 开头；
- 内核版本 `30.0.21030.1003`；
- SHA-256 为固定验证值。

然后安装 AMD Software：

```powershell
Start-Process '.\Falcon_Driver_26.6.1\B026079\ccc2_install.exe' -Verb RunAs
```

## 失败恢复

设备仍可进入 Windows 时：

```powershell
.\Install-AMD5600MFalcon2661.ps1 -Rollback
```

若普通启动黑屏：进入 Windows 安全模式，再执行回退。若刚刚试开 HVCI，先执行：

```powershell
.\scripts\Set-AMD5600MMemoryIntegrity.ps1 -Action Disable
```

重启后再运行 `-Rollback` 和 `-Verify`。

不要手动删除 `System32\DriverStore` 文件，也不要用 `git clean`、DDU 或 Driver Store 批量删除代替精确回退。
