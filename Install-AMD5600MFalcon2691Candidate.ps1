#Requires -Version 5.1

<#
.SYNOPSIS
    Radeon Pro 5600M / MacBookPro16,4 的 Falcon 26.9.1 构建、部署与恢复工具。

.DESCRIPTION
    不带参数时只做离线校验，不修改系统。-Deploy 会在用户已经通过 Windows
    高级启动 7/F7 一次性禁用驱动签名强制的当前启动中安装兼容包，并记录安装前
    OEM INF。-Verify 用于重启后验证，-Rollback 恢复安装前驱动。

    兼容包组合：AMD 官方 26.9.1 用户态负载 + 完整迁移的 Falcon 5600M INF
    配置 + AMD 30.0.21030.1003 已签名兼容内核。它不是 AMD、Apple 或 Project
    Falcon 官方发布；这个精确构建已通过参考机正常重启验证。每次新安装仍须在重启后
    运行 -Verify；若即时设备检查失败，脚本会尝试自动恢复安装前驱动。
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
    [switch]$Prepare,

    [Parameter()]
    [switch]$RestoreSecurity,

    [Parameter()]
    [switch]$InstallSoftware,

    [Parameter()]
    [switch]$SkipFullSignatureScan
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
if ($env:AMD5600M_GUI_UTF8 -eq '1') {
    $utf8Console = [Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $utf8Console
    $OutputEncoding = $utf8Console
}

if ([string]::IsNullOrWhiteSpace($DriverRoot)) {
    $DriverRoot = Join-Path $PSScriptRoot 'Falcon_Driver_26.9.1'
}

$validatedHardwareId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
if ($HardwareId -ine $validatedHardwareId) {
    throw "不支持的硬件 ID：$HardwareId。此版本只允许 $validatedHardwareId（MacBookPro16,4 Radeon Pro 5600M）。"
}

$script:Expected = [ordered]@{
    InfName             = 'u0203729.inf'
    CatName             = 'u0203729.cat'
    PayloadDirectory    = 'B026432'
    InfSHA256           = '3C96687F45E171EDA9133221BC076FE0F9A55E6EA405ECB67867E9C958BB4C37'
    CatSHA256           = '3A7D5011F2B9571473BBE96119F1E61FB0692CCD0B04BF9FC994010B15AC971F'
    CatSignerThumbprint = '32B4E7CE92A59C722B8BDF7AE3E66520CFB9DE21'
    KernelSHA256        = 'B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF'
    KernelVersion       = '30.0.21030.1003'
    SoftwareVersion     = '32.0.21045.9003'
    OfficialDriverDate  = '08/27/2026'
    InfDriverDate       = '05/29/2026'
    CompatibleService   = 'amduw23g-201163-242f9a0a'
    AppProductVersion   = '2026.0821.0147.2068'
    AppProductCode      = '{5E53FCB9-1883-4118-A3DD-3A04F0599DAF}'
    AppUpgradeCode      = '{A837E2B7-5BA6-4286-BC21-A002FCDD9A85}'
    AppCNVersion        = '25.10.45.09'
    AppDriverVersion    = '32.0.21045.9003'
    FileCount           = 188
}

$script:CriticalFiles = [ordered]@{
    'B026432\amdxx64.dll' = '78980BCB9534D49AB04C9D1C2DD0E111CA561808750A72A30FBC95A4F19ED10F'
    'B026432\amdxc64.dll' = '6C42F438658E61CD5953732147959B0104A13C5131E237D3999AA61595DEA9B9'
    'B026432\amdvlk64.dll' = '5C1581FB8C14A2935313673F8D0FF91853055547BDCA38251DF6B6844A2B8235'
    'B026432\ccc2_install.exe' = '9BA6A0FCD8AC21141930C014A08C77A147AE34A074AB0E0D12C32A9F58840A1A'
}

$script:SoftwarePayload = [ordered]@{
    'CN\cnext\cnext64\ccc-next64.msi' = '09FED10B8C51FCFB89723DB26F4B4F2734F9B3A01A6C6E7AD7CE35AF7F57849A'
    'CN\amddvr\amddvr64\amddvr64.msi' = '64D6B84CEAD48CDA478901DA5102C15C914CE4E6163E3BBC65490B185BAAC7F4'
    'CN\wvr64\WVR64.msi' = '6F265D3D8CF80796488BAF345112A631C276A5A68F73580926FC4D583EEF3A37'
    'VC22RTx64\VC_redist.x64.exe' = '1AD7988C17663CC742B01BEF1A6DF2ED1741173009579AD50A94434E54F56073'
}

$script:LogPath = Join-Path $PSScriptRoot ("AMD5600M-Falcon2691-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$script:RollbackStatePath = Join-Path $PSScriptRoot 'ROLLBACK-STATE-2691.json'
$script:SecurityStatePath = Join-Path $PSScriptRoot 'SECURITY-STATE-2691.json'
$script:ValidationStatePath = Join-Path $PSScriptRoot 'VALIDATION-STATE-2691.json'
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

function Invoke-MsiProcess {
    param(
        [Parameter(Mandatory)][string[]]$ArgumentList,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$LogPath,
        [int[]]$SuccessExitCodes = @(0,1641,3010)
    )
    $argumentString = @($ArgumentList | ForEach-Object {
        $value = [string]$_
        if ($value -match '[\s"]') { '"' + $value.Replace('"','\"') + '"' } else { $value }
    }) -join ' '
    Write-Host ("> msiexec.exe {0}" -f $argumentString) -ForegroundColor DarkGray
    $process = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\msiexec.exe') -ArgumentList $argumentString -Wait -PassThru
    if ($process.ExitCode -notin $SuccessExitCodes) {
        throw "MSI 操作失败：$Name，退出码 $($process.ExitCode)。日志：$LogPath"
    }
    Write-Host ("{0} 完成，退出码 {1}。" -f $Name,$process.ExitCode)
    return $process.ExitCode
}

function Test-CandidateInfText {
    param([Parameter(Mandatory)][string]$Text, [Parameter(Mandatory)][string]$TargetHardwareId)

    $activeLines = @($Text -split "`r?`n" | Where-Object { $_ -notmatch '^\s*;' })
    $activeText = $activeLines -join "`n"
    if ([regex]::Matches($activeText, [regex]::Escape($TargetHardwareId), 'IgnoreCase').Count -ne 1) { return $false }
    if ($Text -notmatch '(?im)^DriverVer=05/29/2026,\s*30\.0\.21030\.1003\s*$') { return $false }
    if ($Text -notmatch '(?im)^;;DriverVer=08/27/2026,\s*32\.0\.21045\.9003\s*$') { return $false }
    if ($Text -notmatch '(?im)^CatalogFile\s*=\s*u0203729\.cat\s*$') { return $false }
    if ([regex]::Matches($activeText, 'AddReg\s*=\s*falcon_navi', 'IgnoreCase').Count -ne 4) { return $false }
    if ([regex]::Matches($activeText, [regex]::Escape($script:Expected.CompatibleService), 'IgnoreCase').Count -ne 12) { return $false }
    if ($activeText -match '(?i)amduw23g-203729-bd2ab5ab') { return $false }
    if ($activeText -match '(?im)^\s*amdgcf\.dat\s*,') { return $false }
    foreach ($required in @('KMD_BootCampPlatform','PP_Apple_Bootcamp_Enable','PP_EnableLoadFalconSmcFirmware','PP_Falcon_QuickTransition_Enable')) {
        if ($activeText -notmatch [regex]::Escape($required)) { return $false }
    }
    return $true
}

function Test-Stable2661InfText {
    param([Parameter(Mandatory)][string]$Text, [Parameter(Mandatory)][string]$TargetHardwareId)
    return ($Text -match [regex]::Escape($TargetHardwareId) -and
            $Text -match '(?im)^DriverVer=05/29/2026,\s*30\.0\.21030\.1003\s*$' -and
            $Text -match '(?im)^CatalogFile\s*=\s*u0201163\.cat\s*$' -and
            $Text -match '(?im)^\s*AddReg\s*=\s*falcon_navi\s*$')
}

function Test-CandidatePackage {
    param([Parameter(Mandatory)][string]$Root, [Parameter(Mandatory)][string]$TargetHardwareId)

    $resolvedRoot = [IO.Path]::GetFullPath($Root)
    if (-not (Test-Path -LiteralPath $resolvedRoot -PathType Container)) {
        throw "Falcon 26.9.1 驱动目录不存在：$resolvedRoot"
    }

    $infPath = Join-Path $resolvedRoot $script:Expected.InfName
    $catPath = Join-Path $resolvedRoot $script:Expected.CatName
    $kernelPath = Join-Path $resolvedRoot "$($script:Expected.PayloadDirectory)\amdkmdag.sys"
    foreach ($required in @($infPath,$catPath,$kernelPath)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "Falcon 26.9.1 包缺少文件：$required" }
    }

    $files = @(Get-ChildItem -LiteralPath $resolvedRoot -Recurse -File)
    if ($files.Count -ne $script:Expected.FileCount) {
        throw "Falcon 26.9.1 包文件数异常：实际 $($files.Count)，预期 $($script:Expected.FileCount)。"
    }

    $infHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $infPath).Hash
    $catHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $catPath).Hash
    $kernelHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $kernelPath).Hash
    if ($infHash -ne $script:Expected.InfSHA256) { throw 'Falcon 26.9.1 INF 哈希不匹配，拒绝部署。' }
    if ($catHash -ne $script:Expected.CatSHA256) { throw '官方 26.9.1 CAT 哈希不匹配，拒绝部署。' }
    if ($kernelHash -ne $script:Expected.KernelSHA256) { throw '兼容内核哈希不匹配，拒绝部署。' }

    $kernel = Get-Item -LiteralPath $kernelPath
    if ($kernel.VersionInfo.FileVersion -ne $script:Expected.KernelVersion) {
        throw "兼容内核版本异常：$($kernel.VersionInfo.FileVersion)"
    }
    if ((Get-AuthenticodeSignature -LiteralPath $kernelPath).Status -ne 'Valid') {
        throw '兼容内核的 AMD 嵌入式签名无效。'
    }

    $catSignature = Get-AuthenticodeSignature -LiteralPath $catPath
    if ($catSignature.Status -ne 'Valid' -or $null -eq $catSignature.SignerCertificate -or
        $catSignature.SignerCertificate.Thumbprint -ne $script:Expected.CatSignerThumbprint) {
        throw '官方 26.9.1 CAT 本身的 Microsoft 签名或证书指纹不匹配。'
    }

    $infText = Read-AnsiText -Path $infPath
    if (-not (Test-CandidateInfText -Text $infText -TargetHardwareId $TargetHardwareId)) {
        throw 'Falcon 26.9.1 INF 的 5600M、Falcon、服务名或 amdgcf.dat 规则未通过审计。'
    }
    if ([regex]::Matches($infText,'(?m)^\s*\[[^\]]+\]\s*$').Count -ne 143) {
        throw 'Falcon 26.9.1 INF 段数量异常。'
    }
    if ($infText -match '(?m)^(<<<<<<<|=======|>>>>>>>)') { throw 'Falcon 26.9.1 INF 含有未解决的合并标记。' }

    foreach ($relativePath in $script:CriticalFiles.Keys) {
        $path = Join-Path $resolvedRoot $relativePath
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "缺少关键 26.9.1 文件：$relativePath" }
        if ((Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash -ne $script:CriticalFiles[$relativePath]) {
            throw "关键 26.9.1 文件哈希不匹配：$relativePath"
        }
        if ((Get-AuthenticodeSignature -LiteralPath $path).Status -ne 'Valid') {
            throw "关键文件嵌入式签名无效：$relativePath"
        }
    }

    $signedBinaryCount = 0
    if (-not $SkipFullSignatureScan) {
        $binaryFiles = @($files | Where-Object { $_.Extension -in @('.sys','.dll','.exe','.ax','.ocx') })
        foreach ($file in $binaryFiles) {
            if ((Get-AuthenticodeSignature -LiteralPath $file.FullName).Status -ne 'Valid') {
                throw "二进制嵌入式签名无效：$($file.FullName.Substring($resolvedRoot.Length + 1))"
            }
        }
        $signedBinaryCount = $binaryFiles.Count
    }

    return [pscustomobject]@{
        Root                = $resolvedRoot
        InfPath             = $infPath
        Files               = $files.Count
        Bytes               = ($files | Measure-Object Length -Sum).Sum
        InfSHA256           = $infHash
        CatSHA256           = $catHash
        CatSigner           = $catSignature.SignerCertificate.Subject
        KernelVersion       = $kernel.VersionInfo.FileVersion
        KernelSHA256        = $kernelHash
        SoftwareVersion     = $script:Expected.SoftwareVersion
        SignedBinaries      = if ($SkipFullSignatureScan) { '已跳过' } else { $signedBinaryCount }
        MachineValidated    = $true
    }
}

function Get-CodeIntegrityState {
    if (-not ('Codex5600MFalcon2691.CodeIntegrityNative' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Codex5600MFalcon2691 {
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

    $info = [Codex5600MFalcon2691.SystemCodeIntegrityInformation]::new()
    $info.Length = [Runtime.InteropServices.Marshal]::SizeOf([type][Codex5600MFalcon2691.SystemCodeIntegrityInformation])
    $returned = 0
    $status = [Codex5600MFalcon2691.CodeIntegrityNative]::NtQuerySystemInformation(103,[ref]$info,$info.Length,[ref]$returned)
    if ($status -ne 0) { throw "无法读取 Code Integrity，NTSTATUS 0x$('{0:X8}' -f $status)" }
    $options = [uint32]$info.CodeIntegrityOptions
    return [pscustomobject]@{
        Options                    = $options
        KernelCodeIntegrityEnabled = (($options -band 0x01) -ne 0)
        TestSigningActive          = (($options -band 0x02) -ne 0)
        HvciActive                 = (($options -band 0x0400) -ne 0)
    }
}

function Get-MemoryIntegrityConfiguration {
    $keyPath = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity'
    if (-not (Test-Path -LiteralPath $keyPath)) { throw "未找到 Memory Integrity 注册表键：$keyPath" }
    $values = Get-ItemProperty -LiteralPath $keyPath
    $enabled = if ($null -ne $values.PSObject.Properties['Enabled']) { [int]$values.Enabled } else { 0 }
    $wasEnabledBy = if ($null -ne $values.PSObject.Properties['WasEnabledBy']) { [int]$values.WasEnabledBy } else { -1 }
    $locked = if ($null -ne $values.PSObject.Properties['Locked']) { [int]$values.Locked } else { 0 }
    $ci = Get-CodeIntegrityState
    return [pscustomobject]@{
        KeyPath      = $keyPath
        Enabled      = $enabled
        WasEnabledBy = $wasEnabledBy
        Locked       = $locked
        RuntimeHvci  = $ci.HvciActive
        CodeIntegrityOptions = ('0x{0:X8}' -f $ci.Options)
    }
}

function Get-BootIdentity {
    $prefetch = Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters' -ErrorAction Stop
    return [pscustomobject]@{
        BootId = [int64]$prefetch.BootId
    }
}

function Get-AMDSoftwareInfo {
    $productVersion = ''
    $productCode = ''
    try {
        $installer = New-Object -ComObject WindowsInstaller.Installer
        foreach ($code in @($installer.RelatedProducts($script:Expected.AppUpgradeCode))) {
            $version = [string]$installer.ProductInfo($code,'VersionString')
            if ([string]::IsNullOrWhiteSpace($productVersion) -or [version]$version -gt [version]$productVersion) {
                $productVersion = $version
                $productCode = $code
            }
        }
    } catch { Write-Warning "无法读取 AMD Settings MSI 状态：$($_.Exception.Message)" }
    $cn = Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\AMD\CN' -ErrorAction SilentlyContinue
    $cnVersion = ''
    $driverVersion = ''
    if ($null -ne $cn) {
        if ($null -ne $cn.PSObject.Properties['CNVersion']) { $cnVersion = [string]$cn.CNVersion }
        if ($null -ne $cn.PSObject.Properties['DriverVersion']) { $driverVersion = [string]$cn.DriverVersion }
    }
    $executable = 'C:\Program Files\AMD\CNext\CNext\RadeonSoftware.exe'
    $executableVersion = ''
    $executableSignature = 'Missing'
    if (Test-Path -LiteralPath $executable -PathType Leaf) {
        $executableVersion = [string](Get-Item -LiteralPath $executable).VersionInfo.ProductVersion
        $executableSignature = [string](Get-AuthenticodeSignature -LiteralPath $executable).Status
    }
    return [pscustomobject]@{
        ProductCode    = $productCode
        ProductVersion = $productVersion
        CNVersion      = $cnVersion
        DriverVersion  = $driverVersion
        ExecutableVersion = $executableVersion
        ExecutableSignature = $executableSignature
    }
}

function Assert-PostInstallReboot {
    param([Parameter(Mandatory)][string]$CurrentInf)
    if (-not (Test-Path -LiteralPath $script:RollbackStatePath -PathType Leaf)) {
        throw '缺少安装状态文件，无法证明 Falcon 26.9.1 已经经历正常重启。'
    }
    $state = Get-Content -Raw -LiteralPath $script:RollbackStatePath | ConvertFrom-Json
    if ([string]$state.CandidateInfPath -ine $CurrentInf) {
        throw "安装状态记录的 Falcon INF 与当前不一致：$($state.CandidateInfPath) / $CurrentInf"
    }
    $boot = Get-BootIdentity
    if ($null -eq $state.PSObject.Properties['InstallBootId']) {
        throw '安装状态文件缺少 InstallBootId，无法证明驱动已经经历正常重启。'
    }
    if ([int64]$state.InstallBootId -eq $boot.BootId) {
        throw "尚未完成安装后的正常重启：当前仍是安装时 BootId=$($boot.BootId)。"
    }
    $boot | Add-Member -NotePropertyName InstallBootId -NotePropertyValue ([int64]$state.InstallBootId) -Force
    return $boot
}

function Invoke-PrepareInstallation {
    if (-not (Test-IsAdministrator)) { throw '准备安装需要管理员 PowerShell。' }
    $current = Get-MemoryIntegrityConfiguration
    $current | Format-List Enabled,WasEnabledBy,Locked,RuntimeHvci,CodeIntegrityOptions
    if ($current.Locked -ne 0) {
        throw 'Memory Integrity 受 UEFI Lock 或策略锁定，脚本不会尝试绕过。请先解除组织策略或固件锁定。'
    }

    $originalEnabled = $current.Enabled
    if (Test-Path -LiteralPath $script:SecurityStatePath -PathType Leaf) {
        try {
            $previous = Get-Content -Raw -LiteralPath $script:SecurityStatePath | ConvertFrom-Json
            if ($null -ne $previous.PSObject.Properties['OriginalEnabled'] -and
                $null -eq $previous.PSObject.Properties['RestoredAt']) {
                $originalEnabled = [int]$previous.OriginalEnabled
            }
        } catch { Write-Warning "旧安全状态文件无法读取，将使用当前值：$($_.Exception.Message)" }
    }

    [ordered]@{
        CapturedAt      = (Get-Date).ToString('o')
        OriginalEnabled = $originalEnabled
        WasEnabledBy    = $current.WasEnabledBy
        HardwareId      = $HardwareId
        PreparedBy      = 'Falcon2691Toolkit-v26.9.1-toolkit.2'
    } | ConvertTo-Json | Set-Content -LiteralPath $script:SecurityStatePath -Encoding UTF8

    if ($current.Enabled -ne 0) {
        Set-ItemProperty -LiteralPath $current.KeyPath -Name Enabled -Value 0
    }
    $after = Get-MemoryIntegrityConfiguration
    if ($after.Enabled -ne 0) { throw 'Memory Integrity 配置未能改为 0。可能存在组织策略，请不要继续安装。' }

    Write-Host '已为下一次启动临时关闭 Memory Integrity 配置；当前正在运行的 HVCI 要到重启后才会停止。' -ForegroundColor Green
    Write-Host '下一步：回到 GUI 点击“进入高级启动”，在 Windows 启动设置中选择 7/F7；进入 Windows 后重新打开同一个 GUI。'
    Write-Host 'Falcon 26.9.1 成功绑定后，安装器会在下一次正常重启前自动恢复原 Memory Integrity 配置。'
}

function Restore-MemoryIntegritySetting {
    param([switch]$Quiet)
    if (-not (Test-Path -LiteralPath $script:SecurityStatePath -PathType Leaf)) {
        if (-not $Quiet) { Write-Host '没有找到由本工具保存的 Memory Integrity 状态；未修改安全配置。' -ForegroundColor Yellow }
        return
    }
    $state = Get-Content -Raw -LiteralPath $script:SecurityStatePath | ConvertFrom-Json
    if ($null -eq $state.PSObject.Properties['OriginalEnabled']) { throw '安全状态文件缺少 OriginalEnabled，拒绝猜测原配置。' }
    $current = Get-MemoryIntegrityConfiguration
    $originalEnabled = [int]$state.OriginalEnabled
    Set-ItemProperty -LiteralPath $current.KeyPath -Name Enabled -Value $originalEnabled
    $state | Add-Member -NotePropertyName RestoredAt -NotePropertyValue (Get-Date).ToString('o') -Force
    $state | Add-Member -NotePropertyName RestoredEnabled -NotePropertyValue $originalEnabled -Force
    $state | ConvertTo-Json | Set-Content -LiteralPath $script:SecurityStatePath -Encoding UTF8
    if (-not $Quiet) {
        Write-Host "Memory Integrity 配置已恢复为 $originalEnabled；重启后生效。" -ForegroundColor Green
    }
}

function Initialize-DeviceNativeTypes {
    if ('Codex5600MFalcon2691.DeviceNative' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Codex5600MFalcon2691 {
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

    $parts = $TargetHardwareId -split '\\',2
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
            } elseif (-not [string]::IsNullOrWhiteSpace($serviceImage)) {
                $kernelPath = [Environment]::ExpandEnvironmentVariables($serviceImage.Trim('"'))
            }
        }
    }

    Initialize-DeviceNativeTypes
    $devInst = [uint32]0
    $locate = [Codex5600MFalcon2691.DeviceNative]::CM_Locate_DevNodeW([ref]$devInst,$instanceId,0)
    if ($locate -ne 0) { throw "CM_Locate_DevNode 失败，CONFIGRET=$locate" }
    $status = [uint32]0
    $problem = [uint32]0
    $getStatus = [Codex5600MFalcon2691.DeviceNative]::CM_Get_DevNode_Status([ref]$status,[ref]$problem,$devInst,0)
    if ($getStatus -ne 0) { throw "CM_Get_DevNode_Status 失败，CONFIGRET=$getStatus" }

    $kernelVersion = ''
    $kernelHash = ''
    if (-not [string]::IsNullOrWhiteSpace($kernelPath) -and (Test-Path -LiteralPath $kernelPath -PathType Leaf)) {
        $kernelVersion = (Get-Item -LiteralPath $kernelPath).VersionInfo.FileVersion
        if ($IncludeKernelHash) { $kernelHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $kernelPath).Hash }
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
    param([Parameter(Mandatory)][string]$TargetHardwareId,[Parameter(Mandatory)][string]$InfPath)
    Initialize-DeviceNativeTypes
    $reboot = $false
    $ok = [Codex5600MFalcon2691.DeviceNative]::UpdateDriver([IntPtr]::Zero,$TargetHardwareId,[IO.Path]::GetFullPath($InfPath),[uint32]1,[ref]$reboot)
    if (-not $ok) {
        $code = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
        $message = [ComponentModel.Win32Exception]::new($code).Message
        throw "UpdateDriverForPlugAndPlayDevices 失败：Win32 $code（$message）"
    }
    return [bool]$reboot
}

function Get-PublishedInfPath {
    param([Parameter(Mandatory)][string]$PublishedInf)
    if ($PublishedInf -notmatch '(?i)^oem\d+\.inf$') { return '' }
    $path = Join-Path "$env:SystemRoot\INF" $PublishedInf
    if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    return ''
}

function Test-PublishedInfIdentity {
    param(
        [Parameter(Mandatory)][string]$PublishedInf,
        [Parameter(Mandatory)][string]$TargetHardwareId,
        [Parameter(Mandatory)][ValidateSet('Candidate2691','Stable2661')][string]$Kind
    )
    $path = Get-PublishedInfPath -PublishedInf $PublishedInf
    if ([string]::IsNullOrWhiteSpace($path)) { return $false }
    $text = Read-AnsiText -Path $path
    if ($Kind -eq 'Candidate2691') { return Test-CandidateInfText -Text $text -TargetHardwareId $TargetHardwareId }
    return Test-Stable2661InfText -Text $text -TargetHardwareId $TargetHardwareId
}

function Find-Stable2661Inf {
    param([Parameter(Mandatory)][string]$TargetHardwareId)
    foreach ($file in Get-ChildItem -LiteralPath "$env:SystemRoot\INF" -Filter 'oem*.inf' -File) {
        $text = Read-AnsiText -Path $file.FullName
        if (Test-Stable2661InfText -Text $text -TargetHardwareId $TargetHardwareId) { return $file.FullName }
    }
    return ''
}

function Get-RollbackInf {
    param([Parameter(Mandatory)][string]$TargetHardwareId)
    if (Test-Path -LiteralPath $script:RollbackStatePath -PathType Leaf) {
        try {
            $state = Get-Content -Raw -LiteralPath $script:RollbackStatePath | ConvertFrom-Json
            if ([string]$state.HardwareId -ieq $TargetHardwareId) {
                $path = Get-PublishedInfPath -PublishedInf ([string]$state.PreviousInfPath)
                if (-not [string]::IsNullOrWhiteSpace($path)) {
                    $text = Read-AnsiText -Path $path
                    if ($text -match [regex]::Escape($TargetHardwareId) -and
                        -not (Test-CandidateInfText -Text $text -TargetHardwareId $TargetHardwareId)) { return $path }
                }
            }
        } catch { Write-Warning "无法读取回退状态：$($_.Exception.Message)" }
    }
    return Find-Stable2661Inf -TargetHardwareId $TargetHardwareId
}

function Remove-VerifiedCandidatePackage {
    param([Parameter(Mandatory)][string]$PublishedInf,[Parameter(Mandatory)][string]$TargetHardwareId)
    if (-not (Test-PublishedInfIdentity -PublishedInf $PublishedInf -TargetHardwareId $TargetHardwareId -Kind Candidate2691)) {
        Write-Warning "包 $PublishedInf 未通过 Falcon 26.9.1 精确身份校验，保留不删除。"
        return
    }
    Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/delete-driver',$PublishedInf,'/force') -SuccessExitCodes @(0,259,3010) | Out-Null
}

function Invoke-SafeRollback {
    param([Parameter(Mandatory)][string]$TargetHardwareId)
    if (-not (Test-IsAdministrator)) { throw '回退需要管理员 PowerShell。' }
    $before = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId
    Write-Host "回退前：$($before.InfPath)，版本 $($before.DriverVersion)，ProblemCode=$($before.ProblemCode)"
    if (-not (Test-PublishedInfIdentity -PublishedInf $before.InfPath -TargetHardwareId $TargetHardwareId -Kind Candidate2691)) {
        Write-Host '当前没有绑定 Falcon 26.9.1；未修改驱动。' -ForegroundColor Yellow
        Restore-MemoryIntegritySetting
        if (Test-Path -LiteralPath $script:ValidationStatePath) { Remove-Item -LiteralPath $script:ValidationStatePath -Force }
        return
    }
    $failedInf = $before.InfPath
    $rollbackInf = Get-RollbackInf -TargetHardwareId $TargetHardwareId
    if (-not [string]::IsNullOrWhiteSpace($rollbackInf)) {
        Write-Warning "正在恢复：$rollbackInf"
        [void](Invoke-ForcedDriverUpdate -TargetHardwareId $TargetHardwareId -InfPath $rollbackInf)
        Start-Sleep -Seconds 3
        $after = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId
        if ($after.InfPath -ine $failedInf -and $after.ProblemCode -in @(0,14)) {
            Remove-VerifiedCandidatePackage -PublishedInf $failedInf -TargetHardwareId $TargetHardwareId
            Restore-MemoryIntegritySetting
            if (Test-Path -LiteralPath $script:ValidationStatePath) { Remove-Item -LiteralPath $script:ValidationStatePath -Force }
            Write-Host "已恢复 $($after.InfPath)，ProblemCode=$($after.ProblemCode)。若为 14，请重启。" -ForegroundColor Green
            return
        }
    }
    Write-Warning '未能重新绑定安装前驱动，将卸载 Falcon 26.9.1 并让 Windows 重新枚举。'
    Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/delete-driver',$failedInf,'/uninstall','/force') -SuccessExitCodes @(0,259,3010) | Out-Null
    Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/scan-devices') -SuccessExitCodes @(0,3010) | Out-Null
    Restore-MemoryIntegritySetting
    if (Test-Path -LiteralPath $script:ValidationStatePath) { Remove-Item -LiteralPath $script:ValidationStatePath -Force }
    Write-Host 'Falcon 26.9.1 已卸载；请重启。' -ForegroundColor Green
}

function Test-AMDSoftwarePayload {
    param([Parameter(Mandatory)][string]$Root)

    foreach ($relative in $script:SoftwarePayload.Keys) {
        $path = Join-Path $Root $relative
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
            return [pscustomobject]@{ Ready=$false; Reason="等待文件出现：$relative" }
        }
        try {
            # ccc2_install.exe 会先创建 MSI，再继续写入或由子进程短暂占用。
            # 所有读取错误都应视为“尚未准备好”，不能让一键流程立即失败。
            $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $path -ErrorAction Stop).Hash
        } catch {
            return [pscustomobject]@{ Ready=$false; Reason="等待文件释放：$relative" }
        }
        if ($hash -ne $script:SoftwarePayload[$relative]) {
            return [pscustomobject]@{ Ready=$false; Reason="等待文件写入完成：$relative" }
        }
        try {
            $signature = Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Stop
        } catch {
            return [pscustomobject]@{ Ready=$false; Reason="等待签名验证可用：$relative" }
        }
        if ($signature.Status -ne 'Valid') {
            return [pscustomobject]@{ Ready=$false; Reason="等待完整的已签名文件：$relative" }
        }
    }
    return [pscustomobject]@{ Ready=$true; Reason='AMD Software 负载已完整释放并通过验证。' }
}

function Wait-AMDSoftwarePayload {
    param(
        [Parameter(Mandatory)][string]$Root,
        [int]$TimeoutSeconds = 90,
        [int]$RequiredConsecutivePasses = 2
    )

    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    $passes = 0
    $lastReason = ''
    do {
        $state = Test-AMDSoftwarePayload -Root $Root
        if ($state.Ready) {
            $passes++
            if ($passes -ge $RequiredConsecutivePasses) { return $state }
        } else {
            $passes = 0
            if ($state.Reason -ne $lastReason) {
                Write-Host $state.Reason
                $lastReason = $state.Reason
            }
        }
        Start-Sleep -Seconds 2
    } until ((Get-Date) -ge $deadline)

    throw "AMD Software 负载在 $TimeoutSeconds 秒内仍未释放或未通过哈希/签名验证：$($state.Reason)"
}

function Stop-AMDSoftwareBootstrapProcesses {
    param(
        [Parameter(Mandatory)][string]$ExtractedRoot,
        [Diagnostics.Process]$Extractor
    )

    foreach ($process in @(Get-Process -Name 'WULaunchApp','ccc2_install' -ErrorAction SilentlyContinue)) {
        try {
            $path = $process.Path
            $isOurExtractor = ($null -ne $Extractor -and $process.Id -eq $Extractor.Id)
            $isExtractedLauncher = (-not [string]::IsNullOrWhiteSpace($path) -and
                $path.StartsWith($ExtractedRoot + '\',[StringComparison]::OrdinalIgnoreCase))
            if ($isOurExtractor -or $isExtractedLauncher) {
                Stop-Process -Id $process.Id -Force -ErrorAction Stop
                try { $process.WaitForExit(10000) | Out-Null } catch { }
            }
        } catch {
            Write-Warning "无法结束 AMD Software 解包进程 PID $($process.Id)：$($_.Exception.Message)"
        }
    }
}

function Move-StaleAMDSoftwarePayload {
    param(
        [Parameter(Mandatory)][string]$Root,
        [Parameter(Mandatory)][string]$QuarantineRoot
    )

    $moved = 0
    foreach ($relative in $script:SoftwarePayload.Keys) {
        $source = Join-Path $Root $relative
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { continue }
        $destination = Join-Path $QuarantineRoot $relative
        $parent = Split-Path -Parent $destination
        if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }

        $lastError = $null
        for ($attempt=1; $attempt -le 10; $attempt++) {
            try {
                Move-Item -LiteralPath $source -Destination $destination -Force -ErrorAction Stop
                $lastError = $null
                $moved++
                break
            } catch {
                $lastError = $_
                Start-Sleep -Seconds 1
            }
        }
        if ($null -ne $lastError) {
            throw "无法隔离旧版或未完成的 AMD Software 文件：$relative。请关闭 AMD Software 后重试。$($lastError.Exception.Message)"
        }
    }
    return $moved
}

function Invoke-AMDSoftwareInstallation {
    param([Parameter(Mandatory)]$Package)
    if (-not (Test-IsAdministrator)) { throw '安装 AMD Software 需要管理员 PowerShell。' }
    $setup = Join-Path $Package.Root 'B026432\ccc2_install.exe'
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $setup).Hash -ne $script:CriticalFiles['B026432\ccc2_install.exe']) { throw 'AMD Software 解包程序哈希不匹配。' }
    if ((Get-AuthenticodeSignature -LiteralPath $setup).Status -ne 'Valid') { throw 'AMD Software 解包程序签名无效。' }

    $extractedRoot = 'C:\AMD\WU-CCC2\ccc2_install'
    $payloadReady = (Test-AMDSoftwarePayload -Root $extractedRoot).Ready
    $quarantineRoot = $null

    if (-not $payloadReady) {
        # AMD 的自解压程序总是复用 C:\AMD\WU-CCC2\ccc2_install。若旧版文件仍在，
        # 单凭“文件存在”会误判解包完成。先停止本目录的启动器并隔离四个固定负载文件。
        Stop-AMDSoftwareBootstrapProcesses -ExtractedRoot $extractedRoot
        if (Test-Path -LiteralPath $extractedRoot -PathType Container) {
            $quarantineRoot = Join-Path (Split-Path -Parent $extractedRoot) ("Falcon2691-Stale-{0}" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
            $moved = Move-StaleAMDSoftwarePayload -Root $extractedRoot -QuarantineRoot $quarantineRoot
            if ($moved -gt 0) { Write-Host "已隔离 $moved 个旧版/未完成文件，确保本次从干净负载安装。" }
        }

        Write-Host '正在解出 AMD Software 26.9.1 安装负载；不会等待 WULaunchApp。'
        $extractor = Start-Process -FilePath $setup -WorkingDirectory (Split-Path -Parent $setup) -PassThru
        $deadline = (Get-Date).AddMinutes(4)
        do {
            Start-Sleep -Seconds 2
            $payloadReady = $true
            foreach ($relative in $script:SoftwarePayload.Keys) {
                $path = Join-Path $extractedRoot $relative
                if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { $payloadReady = $false; break }
            }
        } until ($payloadReady -or (Get-Date) -ge $deadline)
        if (-not $payloadReady) { throw 'AMD Software 解包超过 4 分钟，未找到完整 MSI 负载。' }
        Start-Sleep -Seconds 3
        Stop-AMDSoftwareBootstrapProcesses -ExtractedRoot $extractedRoot -Extractor $extractor
        # Stop-Process 返回时，映像及其子进程可能仍需数秒才会释放 MSI。
        # 在哈希读取前持续等待，并要求连续两次验证通过，避免读取半写入文件。
        [void](Wait-AMDSoftwarePayload -Root $extractedRoot -TimeoutSeconds 120 -RequiredConsecutivePasses 2)

        if ($null -ne $quarantineRoot -and (Test-Path -LiteralPath $quarantineRoot -PathType Container)) {
            # 这里只删除本函数刚创建、且位于 AMD 临时解包目录下的精确隔离路径。
            Remove-Item -LiteralPath $quarantineRoot -Recurse -Force
            Write-Host '新的 26.9.1 负载验证通过，旧版临时负载已清理。'
        }
    }

    # 即使负载在本轮启动前已经存在，也可能正被杀毒扫描或残留安装进程占用。
    # 统一通过带重试的验证入口，避免瞬时共享冲突中断 GUI 流程。
    [void](Wait-AMDSoftwarePayload -Root $extractedRoot -TimeoutSeconds 90 -RequiredConsecutivePasses 2)

    $installerInProgress = ((Test-Path -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Installer\InProgress') -or
        (Test-Path -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Installer\InProgress'))
    if ($installerInProgress) { throw '检测到其他 Windows Installer 事务正在运行，请等待其完成后重试。' }
    foreach ($process in @(Get-Process -Name 'RadeonSoftware','cncmd','WULaunchApp','ccc2_install' -ErrorAction SilentlyContinue)) {
        try { Stop-Process -Id $process.Id -Force -ErrorAction Stop } catch { Write-Warning "无法关闭旧 AMD UI 进程 $($process.ProcessName)：$($_.Exception.Message)" }
    }

    $msiLogRoot = Join-Path $PSScriptRoot 'AMDSoftware-MSI-Logs'
    if (-not (Test-Path -LiteralPath $msiLogRoot)) { New-Item -ItemType Directory -Path $msiLogRoot -Force | Out-Null }
    $windowsInstaller = New-Object -ComObject WindowsInstaller.Installer
    $relatedSettings = @($windowsInstaller.RelatedProducts($script:Expected.AppUpgradeCode))
    foreach ($code in $relatedSettings) {
        $version = [string]$windowsInstaller.ProductInfo($code,'VersionString')
        if ([version]$version -lt [version]$script:Expected.AppProductVersion) {
            $removeLog = Join-Path $msiLogRoot ("Remove-AMD-Settings-{0}.log" -f ($code.Trim('{}')))
            Write-Warning "正在移除被旧文件版本锁定的 AMD Settings $version：$code"
            [void](Invoke-MsiProcess -Name "Remove AMD Settings $version" -LogPath $removeLog -ArgumentList @('/x',$code,'/qn','/norestart','REBOOT=ReallySuppress','/L*v',$removeLog) -SuccessExitCodes @(0,1605,1641,3010))
        }
    }
    $targetAlreadyInstalled = $false
    foreach ($code in @($windowsInstaller.RelatedProducts($script:Expected.AppUpgradeCode))) {
        if ([string]$windowsInstaller.ProductInfo($code,'VersionString') -eq $script:Expected.AppProductVersion) { $targetAlreadyInstalled = $true }
    }

    $vc = Join-Path $extractedRoot 'VC22RTx64\VC_redist.x64.exe'
    $vcProcess = Start-Process -FilePath $vc -ArgumentList @('/install','/quiet','/norestart') -Wait -PassThru
    if ($vcProcess.ExitCode -notin @(0,1638,3010)) { throw "Visual C++ Runtime 安装失败，退出码 $($vcProcess.ExitCode)。" }

    $packages = @(
        @{ Name='AMD Settings'; Relative='CN\cnext\cnext64\ccc-next64.msi'; Extra=@() },
        @{ Name='AMD DVR64'; Relative='CN\amddvr\amddvr64\amddvr64.msi'; Extra=@('LAUNCHED_FROM_CIM=1') },
        @{ Name='AMD WVR64'; Relative='CN\wvr64\WVR64.msi'; Extra=@() }
    )
    foreach ($entry in $packages) {
        $msi = Join-Path $extractedRoot $entry.Relative
        $log = Join-Path $msiLogRoot (($entry.Name -replace '\s+','-') + '.log')
        $arguments = @('/i',$msi,'/qn','/norestart','REBOOT=ReallySuppress','/L*v',$log) + @($entry.Extra)
        if ($entry.Name -eq 'AMD Settings' -and $targetAlreadyInstalled) {
            $arguments += @('REINSTALL=ALL','REINSTALLMODE=amus')
        }
        [void](Invoke-MsiProcess -Name $entry.Name -LogPath $log -ArgumentList $arguments)
    }

    $info = Get-AMDSoftwareInfo
    $info | Format-List ProductCode,ProductVersion,CNVersion,DriverVersion,ExecutableVersion,ExecutableSignature
    if ($info.ProductVersion -ne $script:Expected.AppProductVersion) {
        throw "AMD Settings MSI 版本仍不正确：$($info.ProductVersion)，预期 $($script:Expected.AppProductVersion)。"
    }
    if ($info.ExecutableSignature -ne 'Valid' -or $info.ExecutableVersion -notmatch [regex]::Escape($script:Expected.AppCNVersion)) {
        throw "RadeonSoftware.exe 尚未更新到 $($script:Expected.AppCNVersion) 或签名无效：$($info.ExecutableVersion) / $($info.ExecutableSignature)"
    }
    Write-Host 'AMD Software 26.9.1 已通过固定哈希 MSI 直接升级完成；请重启后验证。' -ForegroundColor Green
}

function Invoke-CandidateDeployment {
    param([Parameter(Mandatory)]$Package,[Parameter(Mandatory)][string]$TargetHardwareId)
    if (-not (Test-IsAdministrator)) { throw '部署需要管理员 PowerShell。' }
    $ci = Get-CodeIntegrityState
    Write-Host ('当前 Code Integrity：0x{0:X8}' -f $ci.Options)
    if ($ci.TestSigningActive) { throw '检测到永久 testsigning。请关闭测试模式；此工具只接受 7/F7 一次性会话。' }
    if ($ci.KernelCodeIntegrityEnabled) { throw '当前仍在强制驱动签名。请从高级启动选择 7/F7 后再运行 -Deploy。' }
    if ($ci.HvciActive) { throw 'HVCI/内存完整性仍在活动。请回到 GUI 运行“准备安全设置”和“进入高级启动”，然后在启动设置选择 7/F7。尚未写入任何驱动。' }

    $before = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId -IncludeKernelHash
    Write-Host "部署前：$($before.InfPath)，版本 $($before.DriverVersion)，ProblemCode=$($before.ProblemCode)"
    if ($before.ProblemCode -ne 0) { throw "部署前设备已有 ProblemCode=$($before.ProblemCode)，拒绝覆盖。" }
    if (Test-PublishedInfIdentity -PublishedInf $before.InfPath -TargetHardwareId $TargetHardwareId -Kind Candidate2691) {
        throw '当前已经绑定同一个 Falcon 26.9.1；请正常重启后在 GUI 中继续验证，或使用高级恢复中的回退。'
    }

    $installBoot = Get-BootIdentity
    if (Test-Path -LiteralPath $script:ValidationStatePath) { Remove-Item -LiteralPath $script:ValidationStatePath -Force }
    [ordered]@{
        CapturedAt       = (Get-Date).ToString('o')
        InstallBootId    = $installBoot.BootId
        HardwareId       = $TargetHardwareId
        PreviousInfPath  = $before.InfPath
        PreviousVersion  = $before.DriverVersion
        PreviousDate     = $before.DriverDate
        PreviousProblem  = $before.ProblemCode
    } | ConvertTo-Json | Set-Content -LiteralPath $script:RollbackStatePath -Encoding UTF8

    $rebootRequired = $false
    $after = $null
    try {
        $pnputil = Invoke-NativeCommand -FilePath 'pnputil.exe' -ArgumentList @('/add-driver',$Package.InfPath,'/install') -SuccessExitCodes @(0,259,3010)
        $rebootRequired = ($pnputil.ExitCode -eq 3010)
        $rebootRequired = (Invoke-ForcedDriverUpdate -TargetHardwareId $TargetHardwareId -InfPath $Package.InfPath) -or $rebootRequired
        Start-Sleep -Seconds 3
        $after = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId -IncludeKernelHash
        Write-Host "部署后：$($after.InfPath)，服务 $($after.ServiceName)，ProblemCode=$($after.ProblemCode)"
        if (-not (Test-PublishedInfIdentity -PublishedInf $after.InfPath -TargetHardwareId $TargetHardwareId -Kind Candidate2691)) {
            throw "系统没有绑定精确的 Falcon 26.9.1 INF：$($after.InfPath)"
        }
        if ($after.KernelSHA256 -ne $script:Expected.KernelSHA256) { throw '当前服务没有指向已验证的兼容内核。' }
        if ($after.ServiceName -ine $script:Expected.CompatibleService) { throw "内核服务名不匹配：$($after.ServiceName)" }
        if ($after.ProblemCode -notin @(0,14)) { throw "Falcon 26.9.1 即时启动失败，ProblemCode=$($after.ProblemCode)。" }
        if (-not [string]::IsNullOrWhiteSpace($after.ClassKeyPath)) {
            Set-ItemProperty -LiteralPath $after.ClassKeyPath -Name DriverVersion -Value $script:Expected.SoftwareVersion
        }
        $state = Get-Content -Raw -LiteralPath $script:RollbackStatePath | ConvertFrom-Json
        $state | Add-Member -NotePropertyName CandidateInfPath -NotePropertyValue $after.InfPath -Force
        $state | ConvertTo-Json | Set-Content -LiteralPath $script:RollbackStatePath -Encoding UTF8
        Restore-MemoryIntegritySetting -Quiet
    } catch {
        $failure = $_.Exception.Message
        Write-Warning "Falcon 26.9.1 部署未通过即时检查：$failure"
        Restore-MemoryIntegritySetting -Quiet
        $failedInf = if ($null -ne $after) { $after.InfPath } else { (Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId).InfPath }
        $previousPath = Get-PublishedInfPath -PublishedInf $before.InfPath
        if (-not [string]::IsNullOrWhiteSpace($previousPath)) {
            Write-Warning "正在恢复安装前驱动：$($before.InfPath)"
            [void](Invoke-ForcedDriverUpdate -TargetHardwareId $TargetHardwareId -InfPath $previousPath)
            Start-Sleep -Seconds 3
            $rolledBack = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId
            if ($rolledBack.InfPath -ine $failedInf -and $rolledBack.ProblemCode -in @(0,14)) {
                if ($failedInf -match '(?i)^oem\d+\.inf$') { Remove-VerifiedCandidatePackage -PublishedInf $failedInf -TargetHardwareId $TargetHardwareId }
                throw "Falcon 26.9.1 即时测试失败，已恢复 $($rolledBack.InfPath)。原始错误：$failure"
            }
        }
        throw "Falcon 26.9.1 安装失败；请在 GUI 的高级恢复控制中执行回退。原始错误：$failure"
    }

    if ($after.ProblemCode -eq 14 -or $rebootRequired) { Write-Warning 'Code 14 表示等待重启，不代表最终兼容性已经通过。' }
    Write-Host 'Falcon 26.9.1 已绑定。请回到 GUI 点击“正常重启”；重启后重新打开 GUI 完成最终验证，验证前不要启动游戏。' -ForegroundColor Green
}

function Invoke-CandidateVerification {
    param([Parameter(Mandatory)][string]$TargetHardwareId)
    $current = Get-TargetDeviceInfo -TargetHardwareId $TargetHardwareId -IncludeKernelHash
    $current | Format-List InstanceId,StatusFlags,ProblemCode,InfPath,DriverVersion,DriverDate,ServiceName,ServiceImagePath,KernelVersion,KernelSHA256
    $isCandidate = Test-PublishedInfIdentity -PublishedInf $current.InfPath -TargetHardwareId $TargetHardwareId -Kind Candidate2691
    if (-not $isCandidate) {
        if ($current.ProblemCode -eq 0) {
            Write-Host "设备正常，但没有绑定 Falcon 26.9.1；当前 INF：$($current.InfPath)。" -ForegroundColor Yellow
            return
        }
        throw "设备未绑定 Falcon 26.9.1 且状态异常，ProblemCode=$($current.ProblemCode)。"
    }
    $boot = Assert-PostInstallReboot -CurrentInf $current.InfPath
    Write-Host "已确认发生安装后的新启动：安装 BootId=$($boot.InstallBootId)，当前 BootId=$($boot.BootId)"
    if ($current.ProblemCode -ne 0) { throw "Falcon 26.9.1 重启后 ProblemCode=$($current.ProblemCode)。请立即使用 GUI 高级恢复中的回退。" }
    if ($current.ServiceName -ine $script:Expected.CompatibleService) { throw "重启后服务名不匹配：$($current.ServiceName)" }
    if ($current.KernelVersion -ne $script:Expected.KernelVersion -or $current.KernelSHA256 -ne $script:Expected.KernelSHA256) {
        throw '设备已启动，但当前内核版本或哈希不符合 Falcon 26.9.1。'
    }
    if ($current.DriverVersion -ne $script:Expected.SoftwareVersion) {
        Write-Warning "设备正常，但显示版本不是 $($script:Expected.SoftwareVersion)：当前 $($current.DriverVersion)。"
    }
    $ci = Get-CodeIntegrityState
    Write-Host ('当前 Code Integrity：0x{0:X8}；HVCI={1}' -f $ci.Options,$ci.HvciActive)
    $memory = Get-MemoryIntegrityConfiguration
    if ($memory.Enabled -eq 1 -and -not $ci.HvciActive) {
        throw 'Memory Integrity 配置已经恢复为 1，但 HVCI 在本次正常启动中没有运行。'
    }
    $software = Get-AMDSoftwareInfo
    $software | Format-List ProductCode,ProductVersion,CNVersion,DriverVersion,ExecutableVersion,ExecutableSignature
    if ($software.ProductVersion -ne $script:Expected.AppProductVersion) {
        throw "AMD Software 尚未升级到 26.9.1：当前 MSI $($software.ProductVersion)，预期 $($script:Expected.AppProductVersion)。请运行 -InstallSoftware。"
    }
    if ($software.ExecutableSignature -ne 'Valid' -or $software.ExecutableVersion -notmatch [regex]::Escape($script:Expected.AppCNVersion)) {
        throw "AMD Software MSI 已注册，但 RadeonSoftware.exe 不是 $($script:Expected.AppCNVersion) 有效签名文件：$($software.ExecutableVersion) / $($software.ExecutableSignature)。"
    }
    [ordered]@{
        SchemaVersion       = 1
        ValidatedAt         = (Get-Date).ToString('o')
        HardwareId          = $TargetHardwareId
        InstallBootId       = $boot.InstallBootId
        VerifiedBootId      = $boot.BootId
        InfPath             = $current.InfPath
        DriverVersion       = $current.DriverVersion
        ProblemCode         = $current.ProblemCode
        KernelSHA256        = $current.KernelSHA256
        CodeIntegrity       = ('0x{0:X8}' -f $ci.Options)
        HvciActive          = $ci.HvciActive
        AppProductVersion   = $software.ProductVersion
        AppExecutableVersion = $software.ExecutableVersion
        AppSignature        = $software.ExecutableSignature
    } | ConvertTo-Json | Set-Content -LiteralPath $script:ValidationStatePath -Encoding UTF8
    Write-Host 'Falcon 26.9.1 已通过本机重启验证：ProblemCode=0。GUI 已保存完成状态。' -ForegroundColor Green
}

function Invoke-Main {
    try {
        try {
            Start-Transcript -LiteralPath $script:LogPath -Force | Out-Null
            $script:TranscriptStarted = $true
        } catch { Write-Warning "无法启动日志：$($_.Exception.Message)" }

        $actionCount = @($Deploy.IsPresent,$Verify.IsPresent,$Rollback.IsPresent,$Prepare.IsPresent,$RestoreSecurity.IsPresent).Where({ $_ }).Count
        if ($actionCount -gt 1) { throw '-Deploy、-Verify、-Rollback、-Prepare 和 -RestoreSecurity 不能同时使用。' }
        if (Test-Path -LiteralPath $script:ValidationStatePath -PathType Leaf) {
            Write-Host '验证状态：已找到 Falcon 26.9.1 本机验证记录；-Verify 仍会重新核对当前设备、内核与 AMD Software。'
        } else {
            Write-Warning 'Falcon 26.9.1 参考构建已通过重启验证，但当前这次安装尚未完成本机验证。请保留稳定驱动以便自动回退。'
        }
        Write-Host "运行日志：$script:LogPath"

        if ($Prepare) {
            Write-Step -Number 1 -Message '保存并临时关闭 Memory Integrity 配置'
            Invoke-PrepareInstallation
            return
        }
        if ($RestoreSecurity) {
            Write-Step -Number 1 -Message '恢复安装前 Memory Integrity 配置'
            if (-not (Test-IsAdministrator)) { throw '恢复安全配置需要管理员 PowerShell。' }
            Restore-MemoryIntegritySetting
            return
        }
        if ($Rollback) {
            Write-Step -Number 1 -Message '恢复安装前驱动'
            Invoke-SafeRollback -TargetHardwareId $HardwareId
            return
        }
        if ($Verify) {
            Write-Step -Number 1 -Message '验证重启后的设备、INF、服务和实际内核'
            Invoke-CandidateVerification -TargetHardwareId $HardwareId
            return
        }

        Write-Step -Number 1 -Message '静态验证 Falcon 26.9.1 安装包'
        $package = Test-CandidatePackage -Root $DriverRoot -TargetHardwareId $HardwareId
        $package | Format-List
        Write-Warning '官方 CAT 本身签名有效，但修改 INF/内核后目录哈希关系已失效；部署仍必须使用 7/F7 一次性会话。'
        Write-Host 'Falcon 26.9.1 安装包静态验证通过；系统驱动尚未改动。' -ForegroundColor Green

        if ($InstallSoftware -and -not $Deploy) {
            Write-Step -Number 2 -Message '安装 AMD Software 26.9.1'
            Invoke-AMDSoftwareInstallation -Package $package
            return
        }
        if (-not $Deploy) {
            Write-Host '下一步请回到 GUI，继续点击醒目的“推荐下一步”大按钮。'
            return
        }

        Write-Step -Number 2 -Message '部署 Falcon 26.9.1 并记录安装前 OEM INF'
        Invoke-CandidateDeployment -Package $package -TargetHardwareId $HardwareId
        if ($InstallSoftware) {
            Write-Step -Number 3 -Message '安装 AMD Software 26.9.1'
            Invoke-AMDSoftwareInstallation -Package $package
        }
    } catch {
        Write-Error ("操作失败：{0}`n位置：{1}" -f $_.Exception.Message,$_.InvocationInfo.PositionMessage)
        throw
    } finally {
        if ($script:TranscriptStarted) { try { Stop-Transcript | Out-Null } catch { } }
    }
}

Invoke-Main
