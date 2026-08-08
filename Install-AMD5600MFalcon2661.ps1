#Requires -Version 5.1

<#
.SYNOPSIS
    验证、部署、检查或卸载 Radeon Pro 5600M 的 Project Falcon AMD 26.6.1 实机验证包。

.DESCRIPTION
    这个脚本只接受经过离线审计的固定组合：
      - AMD 官方 26.6.1 Display2 用户态负载；
      - Project Falcon 提交 baaa80babb28dd2ac4d90e84796429e9d4ec2cdb 的 5600M INF/CAT；
      - AMD 22.6.1 / 30.0.21030.1003 的已签名兼容内核。

    与此前失败的简单混合包不同，Falcon INF 还包含 Apple Boot Camp/Falcon SMC
    注册表配置，并且不复制新版 amdgcf.dat。脚本不会安装 Falcon 自签根证书，
    部署仍要求本次启动已通过 7/F7 一次性禁用驱动签名强制。2026-08-07
    已在 MacBookPro16,4 / Radeon Pro 5600M 上完成重启后 ProblemCode=0 验证。

    不带参数时仅做静态验证，不修改系统。
#>

[CmdletBinding()]
param(
    [Parameter()]
    [string]$DriverRoot = '',

    [Parameter()]
    [string]$HardwareId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41',

    [Parameter()]
    [switch]$Deploy,

    [Parameter()]
    [switch]$Verify,

    [Parameter()]
    [switch]$Rollback,

    [Parameter()]
    [switch]$InstallSoftware
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Windows PowerShell 5.1 在 param() 默认值求值期间可能尚未填充 $PSScriptRoot，
# 因此必须在参数绑定完成后再解析默认驱动目录。
if ([string]::IsNullOrWhiteSpace($DriverRoot)) {
    $DriverRoot = Join-Path $PSScriptRoot 'Falcon_Driver_26.6.1'
}

$script:Expected = [ordered]@{
    FalconCommit       = 'baaa80babb28dd2ac4d90e84796429e9d4ec2cdb'
    InfName            = 'u0201163.inf'
    InfSHA256          = '44EA13368E6BC1530864DF6EF7A2D061FBEBE391B9756F1E0B638838E9B8218D'
    CatSHA256          = 'E287AAC386AA4DC3684DB14AB76D94811CC32381B969FF2629618B4AB8A422E1'
    CatSignerThumbprint = 'A87A53CCAB1B99C0DFC927BFD2A8D189583A0B0B'
    KernelSHA256       = 'B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF'
    KernelVersion      = '30.0.21030.1003'
    SoftwareVersion    = '32.0.21043.12001'
    DriverDate         = '05/29/2026'
    FileCount          = 188
}

$script:LogPath = Join-Path $PSScriptRoot ("AMD5600M-Falcon2661-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:TranscriptStarted = $false

function Write-Step {
    param([int]$Number, [string]$Message)
    Write-Host ''
    Write-Host ("========== 步骤 {0}：{1} ==========" -f $Number, $Message) -ForegroundColor Cyan
}

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Read-AnsiText {
    param([Parameter(Mandatory)][string]$Path)
    return [Text.Encoding]::GetEncoding(1252).GetString([IO.File]::ReadAllBytes($Path))
}

function Invoke-NativeCommand {
    param(
        [Parameter(Mandatory)][string]$FilePath,
        [string[]]$ArgumentList = @(),
        [int[]]$SuccessExitCodes = @(0)
    )

    Write-Host ("> {0} {1}" -f $FilePath, ($ArgumentList -join ' ')) -ForegroundColor DarkGray
    $output = & $FilePath @ArgumentList 2>&1
    $exitCode = $LASTEXITCODE
    $output | ForEach-Object { Write-Host $_ }
    if ($SuccessExitCodes -notcontains $exitCode) {
        throw "命令执行失败，退出码 $exitCode：$FilePath $($ArgumentList -join ' ')"
    }
    return [pscustomobject]@{ ExitCode = $exitCode; Output = @($output) }
}

function Test-FalconPackage {
    param([Parameter(Mandatory)][string]$Root)

    $resolvedRoot = [IO.Path]::GetFullPath($Root)
    if (-not (Test-Path -LiteralPath $resolvedRoot -PathType Container)) {
        throw "Falcon 驱动目录不存在：$resolvedRoot"
    }

    $infPath = Join-Path $resolvedRoot $script:Expected.InfName
    $catPath = Join-Path $resolvedRoot 'u0201163.cat'
    $kernelPath = Join-Path $resolvedRoot 'B026079\amdkmdag.sys'
    foreach ($required in @($infPath, $catPath, $kernelPath)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "驱动包缺少文件：$required" }
    }

    $files = @(Get-ChildItem -LiteralPath $resolvedRoot -Recurse -File)
    if ($files.Count -ne $script:Expected.FileCount) {
        throw "驱动包文件数异常：实际 $($files.Count)，预期 $($script:Expected.FileCount)。"
    }

    $infHash = (Get-FileHash -LiteralPath $infPath -Algorithm SHA256).Hash
    $catHash = (Get-FileHash -LiteralPath $catPath -Algorithm SHA256).Hash
    $kernelHash = (Get-FileHash -LiteralPath $kernelPath -Algorithm SHA256).Hash
    if ($infHash -ne $script:Expected.InfSHA256) { throw 'Falcon INF 哈希不匹配，拒绝部署。' }
    if ($catHash -ne $script:Expected.CatSHA256) { throw 'Falcon CAT 哈希不匹配，拒绝部署。' }
    if ($kernelHash -ne $script:Expected.KernelSHA256) { throw '兼容内核哈希不匹配，拒绝部署。' }

    $kernel = Get-Item -LiteralPath $kernelPath
    if ($kernel.VersionInfo.FileVersion -ne $script:Expected.KernelVersion) {
        throw "兼容内核版本异常：$($kernel.VersionInfo.FileVersion)"
    }
    if ((Get-AuthenticodeSignature -LiteralPath $kernelPath).Status -ne 'Valid') {
        throw '兼容内核的 AMD 嵌入式签名无效。'
    }

    $catSignature = Get-AuthenticodeSignature -LiteralPath $catPath
    if ($null -eq $catSignature.SignerCertificate -or
        $catSignature.SignerCertificate.Thumbprint -ne $script:Expected.CatSignerThumbprint) {
        throw 'Falcon CAT 的签名证书指纹不符合已审计提交。'
    }

    $infText = Read-AnsiText -Path $infPath
    if ($infText -notmatch [regex]::Escape($HardwareId)) { throw 'Falcon INF 缺少本机精确硬件 ID。' }
    if ($infText -notmatch '(?im)^DriverVer=05/29/2026,\s*30\.0\.21030\.1003\s*$') {
        throw 'Falcon INF 没有使用与兼容内核匹配的 DriverVer。'
    }
    if ($infText -notmatch '(?im)^HKR,,KMD_BootCampPlatform,%REG_DWORD%,1\s*$' -or
        $infText -notmatch '(?im)^HKR,,PP_EnableLoadFalconSmcFirmware,%REG_DWORD%,1\s*$' -or
        $infText -notmatch '(?im)^HKR,,PP_Falcon_QuickTransition_Enable,%REG_DWORD%,1\s*$') {
        throw 'Falcon INF 缺少关键 Apple Boot Camp/Falcon SMC 配置。'
    }
    if ($infText -match '(?im)^(?!\s*[;#])\s*amdgcf\.dat(?:\s*=.*)?\s*$') {
        throw 'Falcon INF 仍在主动复制新版 amdgcf.dat，拒绝部署。'
    }
    if ($infText -notmatch '(?im)^\s*AddService\s*=\s*amduw23g-201163-[a-z0-9]+\s*,') {
        throw 'Falcon INF 的专用内核服务定义缺失。'
    }

    $criticalVersions = [ordered]@{
        'B026079\amdxx64.dll'  = '9.17.11.0082'
        'B026079\amdxc64.dll'  = '8.18.10.0500'
        'B026079\amdvlk64.dll' = '9.2.10.353'
        'B026079\ccc2_install.exe' = '8.911.3.3000'
    }
    foreach ($relativePath in $criticalVersions.Keys) {
        $path = Join-Path $resolvedRoot $relativePath
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "缺少关键 26.6.1 文件：$relativePath" }
        $item = Get-Item -LiteralPath $path
        if ($item.VersionInfo.FileVersion -ne $criticalVersions[$relativePath]) {
            throw "关键文件版本不匹配：$relativePath = $($item.VersionInfo.FileVersion)"
        }
        if ((Get-AuthenticodeSignature -LiteralPath $path).Status -ne 'Valid') {
            throw "关键文件嵌入式签名无效：$relativePath"
        }
    }

    return [pscustomobject]@{
        Root             = $resolvedRoot
        InfPath          = $infPath
        Files            = $files.Count
        Bytes            = ($files | Measure-Object Length -Sum).Sum
        InfSHA256        = $infHash
        CatSHA256        = $catHash
        CatSigner        = $catSignature.SignerCertificate.Subject
        CatTrustStatus   = [string]$catSignature.Status
        KernelVersion    = $kernel.VersionInfo.FileVersion
        KernelSHA256     = $kernelHash
        SoftwareVersion  = $script:Expected.SoftwareVersion
        FalconCommit     = $script:Expected.FalconCommit
    }
}

function Get-CodeIntegrityState {
    if (-not ('Codex5600MFalcon.CodeIntegrityNative' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Codex5600MFalcon {
    [StructLayout(LayoutKind.Sequential)]
    public struct SystemCodeIntegrityInformation {
        public UInt32 Length;
        public UInt32 CodeIntegrityOptions;
    }
    public static class CodeIntegrityNative {
        [DllImport("ntdll.dll")]
        public static extern Int32 NtQuerySystemInformation(Int32 cls,
            ref SystemCodeIntegrityInformation info, Int32 length, out Int32 returned);
    }
}
'@
    }

    $info = [Codex5600MFalcon.SystemCodeIntegrityInformation]::new()
    $info.Length = [Runtime.InteropServices.Marshal]::SizeOf([type][Codex5600MFalcon.SystemCodeIntegrityInformation])
    $returned = 0
    $status = [Codex5600MFalcon.CodeIntegrityNative]::NtQuerySystemInformation(103, [ref]$info, $info.Length, [ref]$returned)
    if ($status -ne 0) { throw "无法读取 Code Integrity，NTSTATUS 0x$('{0:X8}' -f $status)" }
    $options = [uint32]$info.CodeIntegrityOptions
    return [pscustomobject]@{
        Options                    = $options
        KernelCodeIntegrityEnabled = (($options -band 0x01) -ne 0)
        TestSigningActive          = (($options -band 0x02) -ne 0)
        HvciActive                 = (($options -band 0x0400) -ne 0)
    }
}

function Initialize-DeviceNativeTypes {
    if ('Codex5600MFalcon.DeviceNative' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Codex5600MFalcon {
    public static class DeviceNative {
        [DllImport("newdev.dll", CharSet = CharSet.Unicode, SetLastError = true,
            EntryPoint = "UpdateDriverForPlugAndPlayDevicesW")]
        [return: MarshalAs(UnmanagedType.Bool)]
        public static extern bool UpdateDriver(IntPtr parent, string hardwareId, string inf,
            UInt32 flags, [MarshalAs(UnmanagedType.Bool)] out bool rebootRequired);

        [DllImport("cfgmgr32.dll", CharSet = CharSet.Unicode)]
        public static extern UInt32 CM_Locate_DevNodeW(out UInt32 devInst, string deviceId, UInt32 flags);

        [DllImport("cfgmgr32.dll")]
        public static extern UInt32 CM_Get_DevNode_Status(out UInt32 status, out UInt32 problem,
            UInt32 devInst, UInt32 flags);
    }
}
'@
}

function Get-TargetDeviceInfo {
    param([Parameter(Mandatory)][string]$TargetHardwareId, [switch]$IncludeKernelHash)

    $parts = $TargetHardwareId -split '\\', 2
    if ($parts.Count -ne 2 -or $parts[0] -ine 'PCI') { throw "不支持的硬件 ID：$TargetHardwareId" }
    $root = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Enum\PCI\$($parts[1])"
    $instanceKey = Get-ChildItem -LiteralPath $root -ErrorAction Stop | Select-Object -First 1
    $device = Get-ItemProperty -LiteralPath $instanceKey.PSPath
    $instanceId = "$TargetHardwareId\$($instanceKey.PSChildName)"

    $classKey = ''
    $driver = $null
    if (-not [string]::IsNullOrWhiteSpace([string]$device.Driver)) {
        $classKey = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\$($device.Driver)"
        $driver = Get-ItemProperty -LiteralPath $classKey -ErrorAction SilentlyContinue
    }

    $serviceName = [string]$device.Service
    $serviceImage = ''
    $kernelPath = ''
    if (-not [string]::IsNullOrWhiteSpace($serviceName)) {
        $service = Get-ItemProperty -LiteralPath "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\$serviceName" -ErrorAction SilentlyContinue
        if ($null -ne $service) {
            $serviceImage = [string]$service.ImagePath
            if ($serviceImage -match '^\\SystemRoot\\(?<rest>.+)$') {
                $kernelPath = Join-Path $env:SystemRoot $Matches.rest
            }
            elseif (-not [string]::IsNullOrWhiteSpace($serviceImage)) {
                $kernelPath = [Environment]::ExpandEnvironmentVariables($serviceImage.Trim('"'))
            }
        }
    }

    Initialize-DeviceNativeTypes
    $devInst = [uint32]0
    $locate = [Codex5600MFalcon.DeviceNative]::CM_Locate_DevNodeW([ref]$devInst, $instanceId, 0)
    if ($locate -ne 0) { throw "CM_Locate_DevNode 失败，CONFIGRET=$locate" }
    $status = [uint32]0
    $problem = [uint32]0
    $getStatus = [Codex5600MFalcon.DeviceNative]::CM_Get_DevNode_Status([ref]$status, [ref]$problem, $devInst, 0)
    if ($getStatus -ne 0) { throw "CM_Get_DevNode_Status 失败，CONFIGRET=$getStatus" }

    $kernelVersion = ''
    $kernelHash = ''
    if (-not [string]::IsNullOrWhiteSpace($kernelPath) -and (Test-Path -LiteralPath $kernelPath -PathType Leaf)) {
        $kernelVersion = (Get-Item -LiteralPath $kernelPath).VersionInfo.FileVersion
        if ($IncludeKernelHash) { $kernelHash = (Get-FileHash -LiteralPath $kernelPath -Algorithm SHA256).Hash }
    }

    return [pscustomobject]@{
        InstanceId       = $instanceId
        StatusFlags      = $status
        ProblemCode      = $problem
        InfPath          = if ($null -ne $driver) { [string]$driver.InfPath } else { '' }
        DriverVersion    = if ($null -ne $driver) { [string]$driver.DriverVersion } else { '' }
        DriverDate       = if ($null -ne $driver) { [string]$driver.DriverDate } else { '' }
        ClassKeyPath     = $classKey
        ServiceName      = $serviceName
        ServiceImagePath = $serviceImage
        KernelPath       = $kernelPath
        KernelVersion    = $kernelVersion
        KernelSHA256     = $kernelHash
    }
}

function Invoke-ForcedDriverUpdate {
    param([Parameter(Mandatory)][string]$TargetHardwareId, [Parameter(Mandatory)][string]$InfPath)

    Initialize-DeviceNativeTypes
    $reboot = $false
    $ok = [Codex5600MFalcon.DeviceNative]::UpdateDriver(
        [IntPtr]::Zero, $TargetHardwareId, [IO.Path]::GetFullPath($InfPath), [uint32]1, [ref]$reboot)
    if (-not $ok) {
        $code = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
        $message = [ComponentModel.Win32Exception]::new($code).Message
        throw "UpdateDriverForPlugAndPlayDevices 失败：Win32 $code（$message）"
    }
    return [bool]$reboot
}

function Test-PublishedInfIdentity {
    param(
        [Parameter(Mandatory)][string]$PublishedInf,
        [Parameter(Mandatory)][string]$TargetHardwareId,
        [Parameter(Mandatory)][ValidateSet('Falcon','Bananakid')][string]$Kind
    )

    if ($PublishedInf -notmatch '(?i)^oem\d+\.inf$') { return $false }
    $path = Join-Path "$env:SystemRoot\INF" $PublishedInf
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $false }
    $text = Read-AnsiText -Path $path
    if ($text -notmatch [regex]::Escape($TargetHardwareId)) { return $false }
    if ($Kind -eq 'Falcon') {
        return ($text -match '(?im)^DriverVer=05/29/2026,\s*30\.0\.21030\.1003\s*$' -and
                $text -match '(?im)^\s*AddReg\s*=\s*falcon_navi\s*$')
    }
    return ($text -match '(?im)^\s*DriverVer\s*=\s*12/01/2024,\s*30\.0\.21030\.1003\s*$' -and
            $text -match '(?im)^\s*AddService\s*=\s*amduw23g\s*,')
}

function Remove-VerifiedFalconPackage {
    param([Parameter(Mandatory)][string]$PublishedInf, [Parameter(Mandatory)][string]$TargetHardwareId)
    $isFalcon = Test-PublishedInfIdentity -PublishedInf $PublishedInf -TargetHardwareId $TargetHardwareId -Kind Falcon
    $isPrevious2671 = $false
    if (-not $isFalcon -and $PublishedInf -match '(?i)^oem\d+\.inf$') {
        $path = Join-Path "$env:SystemRoot\INF" $PublishedInf
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            $text = Read-AnsiText -Path $path
            $isPrevious2671 = ($text -match [regex]::Escape($TargetHardwareId) -and
                $text -match '(?im)^\s*DriverVer\s*=\s*07/23/2026,\s*32\.0\.21045\.1000\s*$')
        }
    }

    if ($isFalcon -or $isPrevious2671) {
        $kind = if ($isFalcon) { 'Falcon 26.6.1' } else { '先前已确认失败的 26.7.1 实验' }
        Write-Warning "正在删除已不再绑定的 $kind 包：$PublishedInf"
        Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/delete-driver', $PublishedInf, '/force') -SuccessExitCodes @(0, 259, 3010) | Out-Null
    }
    else {
        Write-Warning "包 $PublishedInf 未通过 Falcon 精确身份校验，保留不删除。"
    }
}

function Get-CapturedPreviousInf {
    param([Parameter(Mandatory)][string]$TargetHardwareId)

    $statePath = Join-Path $PSScriptRoot 'ROLLBACK-STATE.json'
    if (-not (Test-Path -LiteralPath $statePath -PathType Leaf)) { return '' }
    try {
        $state = Get-Content -Raw -LiteralPath $statePath | ConvertFrom-Json
        if ([string]$state.HardwareId -ine $TargetHardwareId) { return '' }
        $published = [string]$state.PreviousInfPath
        if ($published -notmatch '(?i)^oem\d+\.inf$') { return '' }
        if (Test-PublishedInfIdentity -PublishedInf $published -TargetHardwareId $TargetHardwareId -Kind Falcon) { return '' }
        $path = Join-Path "$env:SystemRoot\INF" $published
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    }
    catch { Write-Warning "无法读取回退状态：$($_.Exception.Message)" }
    return ''
}

function Invoke-SafeRollback {
    param([Parameter(Mandatory)][string]$TargetHardwareId)

    if (-not (Test-IsAdministrator)) { throw '卸载/回退需要管理员 PowerShell。' }
    $before = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId
    Write-Host "操作前：$($before.InfPath)，版本 $($before.DriverVersion)，ProblemCode=$($before.ProblemCode)"
    $isFalcon = Test-PublishedInfIdentity -PublishedInf $before.InfPath -TargetHardwareId $TargetHardwareId -Kind Falcon
    if (-not $isFalcon) {
        Write-Host '当前没有绑定 Falcon 26.6.1；未修改任何驱动包。' -ForegroundColor Yellow
        return
    }

    $previousInf = Get-CapturedPreviousInf -TargetHardwareId $TargetHardwareId
    if (-not [string]::IsNullOrWhiteSpace($previousInf)) {
        Write-Host "正在恢复安装前驱动：$previousInf"
        [void](Invoke-ForcedDriverUpdate -TargetHardwareId $TargetHardwareId -InfPath $previousInf)
        Start-Sleep -Seconds 3
        $restored = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId
        if ($restored.InfPath -ine $before.InfPath -and $restored.ProblemCode -in @(0,14)) {
            Remove-VerifiedFalconPackage -PublishedInf $before.InfPath -TargetHardwareId $TargetHardwareId
            Write-Host "已恢复 $($restored.InfPath)；如提示 Code 14，请重启。" -ForegroundColor Green
            return
        }
        Write-Warning '安装前驱动未能重新绑定，将卸载 Falcon 包并让 Windows 自动选择可用驱动。'
    }

    Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/delete-driver', $before.InfPath, '/uninstall', '/force') -SuccessExitCodes @(0,259,3010) | Out-Null
    Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/scan-devices') -SuccessExitCodes @(0,3010) | Out-Null
    Write-Host 'Falcon 包已卸载。Windows 将绑定已有兼容驱动；若没有，则使用 Microsoft 基本显示适配器。请重启。' -ForegroundColor Green
}

function Invoke-AMDSoftwareInstallation {
    param([Parameter(Mandatory)]$Package)

    if (-not (Test-IsAdministrator)) { throw '安装 AMD Software 需要管理员 PowerShell。' }
    $setup = Join-Path $Package.Root 'B026079\ccc2_install.exe'
    if (-not (Test-Path -LiteralPath $setup -PathType Leaf)) { throw "AMD Software 安装程序不存在：$setup" }
    if ((Get-AuthenticodeSignature -LiteralPath $setup).Status -ne 'Valid') { throw 'AMD Software 安装程序的 AMD 签名无效。' }
    Write-Host "正在启动 AMD Software 安装程序：$setup"
    $process = Start-Process -FilePath $setup -WorkingDirectory (Split-Path -Parent $setup) -Wait -PassThru
    if ($process.ExitCode -notin @(0,3010)) { throw "AMD Software 安装失败，退出码 $($process.ExitCode)。" }
    Write-Host 'AMD Software 安装程序已完成。' -ForegroundColor Green
}

function Invoke-FalconDeployment {
    param(
        [Parameter(Mandatory)]$Package,
        [Parameter(Mandatory)][string]$TargetHardwareId
    )

    if (-not (Test-IsAdministrator)) { throw '部署需要管理员 PowerShell。' }
    $ci = Get-CodeIntegrityState
    Write-Host ('当前 Code Integrity：0x{0:X8}' -f $ci.Options)
    if ($ci.TestSigningActive) {
        throw '检测到永久 testsigning 测试模式。为减少反作弊和系统信任问题，请先执行 bcdedit /set testsigning off 并重启；部署只接受 7/F7 一次性会话。'
    }
    if ($ci.KernelCodeIntegrityEnabled -and -not $ci.TestSigningActive) {
        throw '当前启动仍在强制驱动签名。请从 Windows 高级启动选择 7/F7，回到 Windows 后再运行 -Deploy。'
    }
    if ($ci.HvciActive) { throw 'HVCI/内存完整性仍在活动，脚本拒绝部署。' }

    $before = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId -IncludeKernelHash
    Write-Host "部署前：$($before.InfPath)，版本 $($before.DriverVersion)，ProblemCode=$($before.ProblemCode)"
    if ($before.ProblemCode -ne 0) {
        throw "部署前设备已有 ProblemCode=$($before.ProblemCode)。请先在设备管理器恢复正常状态再试。"
    }

    $rollbackState = [ordered]@{
        CapturedAt   = (Get-Date).ToString('o')
        HardwareId   = $TargetHardwareId
        InfPath      = $before.InfPath
        DriverVersion = $before.DriverVersion
        DriverDate   = $before.DriverDate
        PreviousInfPath = $before.InfPath
    }
    $rollbackState | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'ROLLBACK-STATE.json') -Encoding UTF8

    $pnputil = Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/add-driver', $Package.InfPath, '/install') -SuccessExitCodes @(0,259,3010)
    $rebootRequired = ($pnputil.ExitCode -eq 3010)
    $after = $null
    try {
        $rebootRequired = (Invoke-ForcedDriverUpdate -TargetHardwareId $TargetHardwareId -InfPath $Package.InfPath) -or $rebootRequired
        Start-Sleep -Seconds 3
        $after = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId -IncludeKernelHash
        Write-Host "部署后：$($after.InfPath)，服务 $($after.ServiceName)，ProblemCode=$($after.ProblemCode)"

        if ($after.KernelSHA256 -ne $script:Expected.KernelSHA256) {
            throw '当前服务没有指向已验证的兼容内核。'
        }
        if ($after.ProblemCode -notin @(0,14)) {
            throw "Falcon 候选包即时启动失败，ProblemCode=$($after.ProblemCode)。"
        }
        if ($after.ServiceName -notmatch '(?i)^amduw23g-201163-') {
            throw "当前服务名不是 Falcon 26.6.1 服务：$($after.ServiceName)"
        }

        # Project Falcon 原安装器会把显示类键的版本改成新版用户态版本，
        # 但内核文件和 INF DriverVer 仍保持 30.0.21030.1003。这是显示用途，
        # 不会改动内核二进制。
        if (-not [string]::IsNullOrWhiteSpace($after.ClassKeyPath)) {
            Set-ItemProperty -LiteralPath $after.ClassKeyPath -Name DriverVersion -Value $script:Expected.SoftwareVersion
        }
    }
    catch {
        $failure = $_.Exception.Message
        Write-Warning "Falcon 部署未通过即时检查：$failure"
        $failedInf = if ($null -ne $after) { $after.InfPath } else { (Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId).InfPath }
        $previousInf = if ($before.InfPath -match '(?i)^oem\d+\.inf$') { Join-Path "$env:SystemRoot\INF" $before.InfPath } else { '' }
        if (-not [string]::IsNullOrWhiteSpace($previousInf) -and (Test-Path -LiteralPath $previousInf -PathType Leaf)) {
            Write-Warning "正在恢复安装前驱动：$($before.InfPath)"
            [void](Invoke-ForcedDriverUpdate -TargetHardwareId $TargetHardwareId -InfPath $previousInf)
            Start-Sleep -Seconds 3
            $rolledBack = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId
            if ($rolledBack.ProblemCode -in @(0,14) -and $rolledBack.InfPath -ine $failedInf) {
                if ($failedInf -match '(?i)^oem\d+\.inf$') {
                    Remove-VerifiedFalconPackage -PublishedInf $failedInf -TargetHardwareId $TargetHardwareId
                }
                throw "Falcon 26.6.1 即时测试失败，已恢复安装前驱动：$($rolledBack.InfPath)。原始错误：$failure"
            }
        }
        if (-not [string]::IsNullOrWhiteSpace($failedInf) -and
            (Test-PublishedInfIdentity -PublishedInf $failedInf -TargetHardwareId $TargetHardwareId -Kind Falcon)) {
            Write-Warning '没有可恢复的旧 OEM 驱动，正在卸载失败的 Falcon 包。'
            Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/delete-driver', $failedInf, '/uninstall', '/force') -SuccessExitCodes @(0,259,3010) | Out-Null
            Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/scan-devices') -SuccessExitCodes @(0,3010) | Out-Null
        }
        throw "Falcon 安装失败，失败包已尽量卸载；Windows 可能暂时使用基本显示驱动。原始错误：$failure"
    }

    Write-Host ''
    if ($after.ProblemCode -eq 14 -or $rebootRequired) {
        Write-Warning '当前 Code 14 只表示等待重启，不代表最终兼容性已经验证。'
    }
    Write-Host '候选包已绑定。现在重启 Windows，重启后立即运行本脚本 -Verify；在验证前不要启动游戏。' -ForegroundColor Green
}

function Invoke-FalconVerification {
    param([Parameter(Mandatory)][string]$TargetHardwareId)

    $current = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId -IncludeKernelHash
    $current | Format-List InstanceId,StatusFlags,ProblemCode,InfPath,DriverVersion,DriverDate,ServiceName,ServiceImagePath,KernelVersion,KernelSHA256

    $isFalcon = ($current.ServiceName -match '(?i)^amduw23g-201163-')
    if ($isFalcon) {
        if ($current.ProblemCode -ne 0) {
            throw "Falcon 26.6.1 重启后仍有 ProblemCode=$($current.ProblemCode)。请立即运行 -Rollback 卸载候选包。"
        }
        if ($current.KernelVersion -ne $script:Expected.KernelVersion -or $current.KernelSHA256 -ne $script:Expected.KernelSHA256) {
            throw '设备已启动，但当前 Falcon 内核版本或哈希不符合候选包。'
        }
        if ($current.DriverVersion -ne $script:Expected.SoftwareVersion) {
            Write-Warning "设备正常，但显示版本未写成 $($script:Expected.SoftwareVersion)：当前 $($current.DriverVersion)。"
        }
        Write-Host 'Falcon 26.6.1 已在重启后正常启动，ProblemCode=0。' -ForegroundColor Green
        return
    }

    if ($current.ProblemCode -eq 0) {
        Write-Host "当前设备状态正常，但没有绑定 Falcon 包；当前 INF：$($current.InfPath)。" -ForegroundColor Yellow
        return
    }
    throw "设备没有正常启动；ProblemCode=$($current.ProblemCode)。"
}

function Invoke-Main {
    try {
        try {
            Start-Transcript -LiteralPath $script:LogPath -Force | Out-Null
            $script:TranscriptStarted = $true
        }
        catch { Write-Warning "无法启动日志：$($_.Exception.Message)" }

        $actionCount = @($Deploy.IsPresent,$Verify.IsPresent,$Rollback.IsPresent).Where({ $_ }).Count
        if ($actionCount -gt 1) { throw '-Deploy、-Verify 和 -Rollback 不能同时使用。' }

        Write-Host '单包模式：不要求或捆绑完整 bananakid 回退包。'
        Write-Host "运行日志：$script:LogPath"

        if ($Rollback) {
            Write-Step -Number 1 -Message '恢复安装前驱动或卸载 Falcon 包'
            Invoke-SafeRollback -TargetHardwareId $HardwareId
            return
        }
        if ($Verify) {
            Write-Step -Number 1 -Message '验证重启后的设备、服务和实际内核'
            Invoke-FalconVerification -TargetHardwareId $HardwareId
            return
        }

        Write-Step -Number 1 -Message '静态验证 Falcon 26.6.1 候选包'
        $package = Test-FalconPackage -Root $DriverRoot
        $package | Format-List
        Write-Host '候选包静态验证通过。' -ForegroundColor Green

        if ($InstallSoftware -and -not $Deploy) {
            Write-Step -Number 2 -Message '安装 AMD Software'
            Invoke-AMDSoftwareInstallation -Package $package
            return
        }

        if (-not $Deploy) {
            Write-Host ''
            Write-Host '当前只完成构建验证，尚未改动系统驱动。' -ForegroundColor Green
            Write-Host '从高级启动选择 7/F7 后，以管理员 PowerShell 加 -Deploy；加 -InstallSoftware 可同时安装 AMD Software。'
            return
        }

        Write-Step -Number 2 -Message '部署 Falcon 26.6.1 单包并记录安装前驱动'
        Invoke-FalconDeployment -Package $package -TargetHardwareId $HardwareId
        if ($InstallSoftware) {
            Write-Step -Number 3 -Message '安装 AMD Software'
            Invoke-AMDSoftwareInstallation -Package $package
        }
    }
    catch {
        Write-Error ("操作失败：{0}`n位置：{1}" -f $_.Exception.Message, $_.InvocationInfo.PositionMessage)
        throw
    }
    finally {
        if ($script:TranscriptStarted) {
            try { Stop-Transcript | Out-Null } catch { }
        }
    }
}

Invoke-Main
