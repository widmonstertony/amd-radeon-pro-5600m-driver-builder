#Requires -Version 5.1

<#
.SYNOPSIS
    只读审计 Radeon Pro 5600M、HVCI（内存完整性）和常见反作弊前置条件。

.DESCRIPTION
    不修改注册表、BCD、证书存储或驱动。报告当前实际加载的内核、嵌入式签名、
    驱动包目录签名、HVCI/VBS、Secure Boot、TPM、Code Integrity 事件以及常见
    反作弊服务。报告只能判断已知前置条件，不能替第三方反作弊厂商做兼容认证。
#>

[CmdletBinding()]
param(
    [string]$HardwareId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41',
    [string]$OutputPath = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-CodeIntegrityState {
    if (-not ('AMD5600MSecurity.CodeIntegrityNative' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace AMD5600MSecurity {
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

    $info = [AMD5600MSecurity.SystemCodeIntegrityInformation]::new()
    $info.Length = [Runtime.InteropServices.Marshal]::SizeOf([type][AMD5600MSecurity.SystemCodeIntegrityInformation])
    $returned = 0
    $status = [AMD5600MSecurity.CodeIntegrityNative]::NtQuerySystemInformation(103, [ref]$info, $info.Length, [ref]$returned)
    if ($status -ne 0) { throw "NtQuerySystemInformation 失败：0x$('{0:X8}' -f $status)" }
    $options = [uint32]$info.CodeIntegrityOptions
    [pscustomobject]@{
        Options                    = ('0x{0:X8}' -f $options)
        KernelCodeIntegrityEnabled = (($options -band 0x0001) -ne 0)
        TestSigningActive          = (($options -band 0x0002) -ne 0)
        HvciActive                 = (($options -band 0x0400) -ne 0)
    }
}

function Get-TargetDriver {
    param([Parameter(Mandatory)][string]$TargetHardwareId)

    $parts = $TargetHardwareId -split '\\', 2
    if ($parts.Count -ne 2 -or $parts[0] -ine 'PCI') { throw "不支持的硬件 ID：$TargetHardwareId" }
    $deviceRoot = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Enum\PCI\$($parts[1])"
    $instanceKey = Get-ChildItem -LiteralPath $deviceRoot -ErrorAction Stop | Select-Object -First 1
    if ($null -eq $instanceKey) { throw "找不到目标设备：$TargetHardwareId" }
    $device = Get-ItemProperty -LiteralPath $instanceKey.PSPath

    $class = $null
    if (-not [string]::IsNullOrWhiteSpace([string]$device.Driver)) {
        $class = Get-ItemProperty -LiteralPath "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\$($device.Driver)" -ErrorAction SilentlyContinue
    }

    $serviceName = [string]$device.Service
    $service = Get-ItemProperty -LiteralPath "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\$serviceName" -ErrorAction Stop
    $imagePath = [string]$service.ImagePath
    if ($imagePath -match '^\\SystemRoot\\(?<rest>.+)$') {
        $kernelPath = Join-Path $env:SystemRoot $Matches.rest
    }
    else {
        $kernelPath = [Environment]::ExpandEnvironmentVariables($imagePath.Trim('"'))
    }
    if (-not (Test-Path -LiteralPath $kernelPath -PathType Leaf)) { throw "实际内核不存在：$kernelPath" }

    [pscustomobject]@{
        InstanceId    = "$TargetHardwareId\$($instanceKey.PSChildName)"
        InfPath       = if ($null -ne $class) { [string]$class.InfPath } else { '' }
        DriverVersion = if ($null -ne $class) { [string]$class.DriverVersion } else { '' }
        ServiceName   = $serviceName
        KernelPath    = $kernelPath
    }
}

function Test-PeHvciBasics {
    param([Parameter(Mandatory)][string]$Path)

    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 512) { throw 'PE 文件过小。' }
    $peOffset = [BitConverter]::ToInt32($bytes, 0x3C)
    if ([Text.Encoding]::ASCII.GetString($bytes, $peOffset, 4) -ne "PE`0`0") { throw 'PE 签名无效。' }
    $sectionCount = [BitConverter]::ToUInt16($bytes, $peOffset + 6)
    $optionalSize = [BitConverter]::ToUInt16($bytes, $peOffset + 20)
    $optional = $peOffset + 24
    $sectionAlignment = [BitConverter]::ToUInt32($bytes, $optional + 32)
    $dllCharacteristics = [BitConverter]::ToUInt16($bytes, $optional + 70)
    $sectionTable = $optional + $optionalSize
    $rwxSections = @()
    for ($index = 0; $index -lt $sectionCount; $index++) {
        $offset = $sectionTable + ($index * 40)
        $name = [Text.Encoding]::ASCII.GetString($bytes, $offset, 8).Trim([char]0)
        $characteristics = [BitConverter]::ToUInt32($bytes, $offset + 36)
        if (($characteristics -band 0x20000000L) -ne 0 -and
            ($characteristics -band 0x80000000L) -ne 0) {
            $rwxSections += $name
        }
    }

    [pscustomobject]@{
        SectionAlignment = ('0x{0:X}' -f $sectionAlignment)
        NxCompat         = (($dllCharacteristics -band 0x0100) -ne 0)
        ForceIntegrity   = (($dllCharacteristics -band 0x0080) -ne 0)
        DynamicBase      = (($dllCharacteristics -band 0x0040) -ne 0)
        RwxSections      = @($rwxSections)
        BasicChecksPass  = ($sectionAlignment -eq 0x1000 -and
                            ($dllCharacteristics -band 0x0100) -ne 0 -and
                            $rwxSections.Count -eq 0)
    }
}

$isAdmin = Test-IsAdministrator
$driver = Get-TargetDriver -TargetHardwareId $HardwareId
$kernel = Get-Item -LiteralPath $driver.KernelPath
$kernelHash = (Get-FileHash -LiteralPath $driver.KernelPath -Algorithm SHA256).Hash
$kernelSignature = Get-AuthenticodeSignature -LiteralPath $driver.KernelPath
$pe = Test-PeHvciBasics -Path $driver.KernelPath

$driverStoreRoot = Split-Path -Parent (Split-Path -Parent $driver.KernelPath)
$catalog = Get-ChildItem -LiteralPath $driverStoreRoot -Filter '*.cat' -File -ErrorAction SilentlyContinue | Select-Object -First 1
$catalogReport = $null
if ($null -ne $catalog) {
    $catalogSignature = Get-AuthenticodeSignature -LiteralPath $catalog.FullName
    $catalogReport = [pscustomobject]@{
        Path       = $catalog.FullName
        Status     = [string]$catalogSignature.Status
        Signer     = if ($catalogSignature.SignerCertificate) { $catalogSignature.SignerCertificate.Subject } else { '' }
        Thumbprint = if ($catalogSignature.SignerCertificate) { $catalogSignature.SignerCertificate.Thumbprint } else { '' }
        Message    = $catalogSignature.StatusMessage
    }
}

$deviceGuard = $null
$deviceGuardError = ''
try {
    $dg = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard
    $deviceGuard = [pscustomobject]@{
        VbsStatus                  = [int]$dg.VirtualizationBasedSecurityStatus
        SecurityServicesConfigured = @($dg.SecurityServicesConfigured)
        SecurityServicesRunning    = @($dg.SecurityServicesRunning)
        HvciRunning                = (@($dg.SecurityServicesRunning) -contains 2)
        AvailableSecurityProperties = @($dg.AvailableSecurityProperties)
    }
}
catch { $deviceGuardError = $_.Exception.Message }

$hvciRegistry = Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity' -ErrorAction SilentlyContinue
$hvciEnabledValue = if ($null -ne $hvciRegistry -and $null -ne $hvciRegistry.Enabled) { [int]$hvciRegistry.Enabled } else { 0 }

$secureBoot = $null
$secureBootError = ''
try { $secureBoot = [bool](Confirm-SecureBootUEFI -ErrorAction Stop) }
catch { $secureBootError = $_.Exception.Message }

$tpm = $null
$tpmError = ''
try {
    $tpmValue = Get-Tpm -ErrorAction Stop
    $tpm = [pscustomobject]@{ Present = [bool]$tpmValue.TpmPresent; Ready = [bool]$tpmValue.TpmReady }
}
catch { $tpmError = $_.Exception.Message }

$bcdText = ''
try { $bcdText = (@(& bcdedit.exe /enum 2>&1) | Out-String) }
catch { $bcdText = $_.Exception.Message }
$bcdFlags = [pscustomobject]@{
    TestSigning      = ($bcdText -match '(?im)^\s*testsigning\s+(yes|on|是)\s*$')
    NoIntegrityChecks = ($bcdText -match '(?im)^\s*nointegritychecks\s+(yes|on|是)\s*$')
}

$antiCheatServices = @(Get-Service -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -match '(?i)^(vgc|vgk|EasyAntiCheat|EasyAntiCheat_EOS|BEService|FACEIT|ESEA|ACE|xhunter)' -or
    $_.DisplayName -match '(?i)(Vanguard|Easy Anti-Cheat|BattlEye|FACEIT|Anti-Cheat)'
} | Select-Object Status,Name,DisplayName)

$ciEvents = @()
try {
    $ciEvents = @(Get-WinEvent -FilterHashtable @{
        LogName = 'Microsoft-Windows-CodeIntegrity/Operational'
        StartTime = (Get-Date).AddDays(-14)
    } -ErrorAction Stop | Where-Object {
        $_.Message -match '(?i)(amdkmdag|u0201163|Project Falcon)'
    } | Select-Object -First 30 TimeCreated,Id,LevelDisplayName,Message)
}
catch { }

$ciState = Get-CodeIntegrityState
$hvciVerdict = 'TrialRequired'
if ($ciState.HvciActive -or ($null -ne $deviceGuard -and $deviceGuard.HvciRunning)) { $hvciVerdict = 'EnabledAndRunning' }
elseif ($ciState.TestSigningActive -or $bcdFlags.TestSigning -or $bcdFlags.NoIntegrityChecks) { $hvciVerdict = 'BlockedByBootPolicy' }
elseif ([string]$kernelSignature.Status -ne 'Valid' -or -not $pe.BasicChecksPass) { $hvciVerdict = 'BlockedByDriverBasics' }

$computerSystem = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue

$result = [pscustomobject]@{
    CollectedAt = (Get-Date).ToString('o')
    Computer = [pscustomobject]@{
        Manufacturer = if ($null -ne $computerSystem) { [string]$computerSystem.Manufacturer } else { '' }
        Model = if ($null -ne $computerSystem) { [string]$computerSystem.Model } else { '' }
        Administrator = $isAdmin
    }
    Device = [pscustomobject]@{
        InstanceId = $driver.InstanceId
        InfPath = $driver.InfPath
        DriverVersion = $driver.DriverVersion
        ServiceName = $driver.ServiceName
        KernelPath = $driver.KernelPath
        KernelVersion = $kernel.VersionInfo.FileVersion
        KernelSHA256 = $kernelHash
    }
    KernelSignature = [pscustomobject]@{
        Status = [string]$kernelSignature.Status
        Signer = if ($kernelSignature.SignerCertificate) { $kernelSignature.SignerCertificate.Subject } else { '' }
        Issuer = if ($kernelSignature.SignerCertificate) { $kernelSignature.SignerCertificate.Issuer } else { '' }
    }
    CatalogSignature = $catalogReport
    PeHvciBasics = $pe
    CodeIntegrity = $ciState
    DeviceGuard = $deviceGuard
    DeviceGuardError = $deviceGuardError
    HvciRegistryEnabled = $hvciEnabledValue
    SecureBoot = $secureBoot
    SecureBootError = $secureBootError
    Tpm = $tpm
    TpmError = $tpmError
    BcdFlags = $bcdFlags
    RecentCodeIntegrityEvents = $ciEvents
    DetectedAntiCheatServices = $antiCheatServices
    Assessment = [pscustomobject]@{
        Hvci = $hvciVerdict
        AntiCheat = 'NotCertified'
        Notes = @(
            $(if ($hvciVerdict -eq 'EnabledAndRunning') {
                '当前已观测到 HVCI 正在运行；仍需同时确认显卡 ProblemCode=0 和实际内核哈希。'
            } else {
                '静态检查通过不等于 HVCI 重启后运行验证通过。'
            }),
            'Project Falcon CAT 为自签名且当前不受系统信任；AMD 内核自身的嵌入式签名有效。',
            '反作弊策略由各游戏和厂商动态决定，脚本不能保证全部兼容。'
        )
    }
}

Write-Host ''
Write-Host 'AMD Radeon Pro 5600M 安全状态' -ForegroundColor Cyan
$result.Device | Format-List
$result.KernelSignature | Format-List
$result.PeHvciBasics | Format-List
$result.Assessment | Format-List

if (-not [string]::IsNullOrWhiteSpace($OutputPath)) {
    $resolvedOutput = [IO.Path]::GetFullPath($OutputPath)
    $parent = Split-Path -Parent $resolvedOutput
    if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $result | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $resolvedOutput -Encoding UTF8
    Write-Host "JSON 报告：$resolvedOutput" -ForegroundColor Green
}

$result
