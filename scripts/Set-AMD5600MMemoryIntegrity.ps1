#Requires -Version 5.1

<#
.SYNOPSIS
    查询、试开或关闭 Windows 内存完整性（HVCI）。

.DESCRIPTION
    默认只查询。Enable 会先确认当前 Radeon Pro 5600M 实际加载的是已验证内核、
    AMD 嵌入式签名有效，并拒绝在 testsigning/nointegritychecks 下继续。脚本只修改
    Windows 文档化的 Device Guard/HVCI 注册表项，不改 Secure Boot、固件或证书库。

    HVCI 兼容性最终只能在重启后确认，因此 Enable 必须显式传入 -AcknowledgeRisk。
#>

[CmdletBinding()]
param(
    [ValidateSet('Status','Enable','Disable')]
    [string]$Action = 'Status',

    [string]$HardwareId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41',

    [switch]$AcknowledgeRisk
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$expectedKernelHash = 'B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF'
$deviceGuardKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'
$hvciKey = Join-Path $deviceGuardKey 'Scenarios\HypervisorEnforcedCodeIntegrity'
$stateRoot = Join-Path (Split-Path -Parent $PSScriptRoot) 'state'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-CodeIntegrityState {
    if (-not ('AMD5600MHvci.CodeIntegrityNative' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace AMD5600MHvci {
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
    $info = [AMD5600MHvci.SystemCodeIntegrityInformation]::new()
    $info.Length = [Runtime.InteropServices.Marshal]::SizeOf([type][AMD5600MHvci.SystemCodeIntegrityInformation])
    $returned = 0
    $status = [AMD5600MHvci.CodeIntegrityNative]::NtQuerySystemInformation(103, [ref]$info, $info.Length, [ref]$returned)
    if ($status -ne 0) { throw "无法读取 Code Integrity：0x$('{0:X8}' -f $status)" }
    $options = [uint32]$info.CodeIntegrityOptions
    [pscustomobject]@{
        Options = ('0x{0:X8}' -f $options)
        TestSigningActive = (($options -band 0x0002) -ne 0)
        HvciActive = (($options -band 0x0400) -ne 0)
    }
}

function Get-CurrentKernelPath {
    $parts = $HardwareId -split '\\', 2
    $root = "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Enum\PCI\$($parts[1])"
    $instance = Get-ChildItem -LiteralPath $root -ErrorAction Stop | Select-Object -First 1
    if ($null -eq $instance) { throw "找不到目标设备：$HardwareId" }
    $device = Get-ItemProperty -LiteralPath $instance.PSPath
    $service = Get-ItemProperty -LiteralPath "Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\$($device.Service)" -ErrorAction Stop
    $image = [string]$service.ImagePath
    if ($image -match '^\\SystemRoot\\(?<rest>.+)$') { return (Join-Path $env:SystemRoot $Matches.rest) }
    return [Environment]::ExpandEnvironmentVariables($image.Trim('"'))
}

function Get-HvciStatus {
    $registry = Get-ItemProperty -LiteralPath $hvciKey -ErrorAction SilentlyContinue
    $deviceGuard = $null
    try { $deviceGuard = Get-CimInstance -ClassName Win32_DeviceGuard -Namespace root\Microsoft\Windows\DeviceGuard }
    catch { }
    $ci = Get-CodeIntegrityState
    [pscustomobject]@{
        RegistryEnabled = if ($null -ne $registry -and $null -ne $registry.Enabled) { [int]$registry.Enabled } else { 0 }
        VbsStatus = if ($null -ne $deviceGuard) { [int]$deviceGuard.VirtualizationBasedSecurityStatus } else { -1 }
        SecurityServicesRunning = if ($null -ne $deviceGuard) { @($deviceGuard.SecurityServicesRunning) } else { @() }
        HvciRunning = ($ci.HvciActive -or ($null -ne $deviceGuard -and @($deviceGuard.SecurityServicesRunning) -contains 2))
        CodeIntegrityOptions = $ci.Options
        TestSigningActive = $ci.TestSigningActive
    }
}

if ($Action -eq 'Status') {
    $status = Get-HvciStatus
    $status | Format-List
    if ($status.HvciRunning) {
        Write-Host '内存完整性当前正在运行。' -ForegroundColor Green
    }
    elseif ($status.RegistryEnabled -eq 1) {
        Write-Warning '注册表已请求启用，但 HVCI 尚未运行；通常需要重启，或存在兼容性/固件阻止项。'
    }
    else {
        Write-Host '内存完整性当前关闭。' -ForegroundColor Yellow
    }
    return
}

if (-not (Test-IsAdministrator)) { throw "$Action 需要管理员 PowerShell。" }

if ($Action -eq 'Disable') {
    if (-not (Test-Path -LiteralPath $hvciKey)) { New-Item -Path $hvciKey -Force | Out-Null }
    New-ItemProperty -LiteralPath $hvciKey -Name Enabled -PropertyType DWord -Value 0 -Force | Out-Null
    Write-Host '已请求关闭内存完整性。重启 Windows 后生效。未修改 Secure Boot、BCD 或证书库。' -ForegroundColor Yellow
    return
}

if (-not $AcknowledgeRisk) {
    throw '试开 HVCI 可能使不兼容驱动无法加载。请先阅读 README 的恢复步骤，然后加 -AcknowledgeRisk。'
}

$ciState = Get-CodeIntegrityState
if ($ciState.TestSigningActive) {
    throw '当前处于 testsigning 测试模式；HVCI 与反作弊测试没有意义。请先关闭 testsigning 并重启。'
}
$bcdText = (@(& bcdedit.exe /enum 2>&1) | Out-String)
if ($bcdText -match '(?im)^\s*nointegritychecks\s+(yes|on|是)\s*$') {
    throw 'BCD nointegritychecks 当前启用；请先恢复正常代码完整性策略并重启。'
}

$kernelPath = Get-CurrentKernelPath
if (-not (Test-Path -LiteralPath $kernelPath -PathType Leaf)) { throw "实际内核不存在：$kernelPath" }
$kernelHash = (Get-FileHash -LiteralPath $kernelPath -Algorithm SHA256).Hash
if ($kernelHash -ne $expectedKernelHash) {
    throw "当前内核不是已验证的 30.0.21030.1003 文件，拒绝试开：$kernelHash"
}
$signature = Get-AuthenticodeSignature -LiteralPath $kernelPath
if ($signature.Status -ne 'Valid' -or $null -eq $signature.SignerCertificate -or
    $signature.SignerCertificate.Subject -notmatch 'Advanced Micro Devices') {
    throw '当前内核没有通过 AMD 嵌入式签名验证，拒绝试开。'
}

if (-not (Test-Path -LiteralPath $stateRoot)) { New-Item -ItemType Directory -Path $stateRoot -Force | Out-Null }
$oldDeviceGuard = Get-ItemProperty -LiteralPath $deviceGuardKey -ErrorAction SilentlyContinue
$oldHvci = Get-ItemProperty -LiteralPath $hvciKey -ErrorAction SilentlyContinue
$state = [ordered]@{
    CapturedAt = (Get-Date).ToString('o')
    DeviceGuardEnableVbs = if ($null -ne $oldDeviceGuard -and $null -ne $oldDeviceGuard.EnableVirtualizationBasedSecurity) { [int]$oldDeviceGuard.EnableVirtualizationBasedSecurity } else { $null }
    HvciEnabled = if ($null -ne $oldHvci -and $null -ne $oldHvci.Enabled) { [int]$oldHvci.Enabled } else { $null }
    HvciLocked = if ($null -ne $oldHvci -and $null -ne $oldHvci.Locked) { [int]$oldHvci.Locked } else { $null }
    KernelPath = $kernelPath
    KernelSHA256 = $kernelHash
}
$statePath = Join-Path $stateRoot ("HVCI-before-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$state | ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding UTF8

if (-not (Test-Path -LiteralPath $deviceGuardKey)) { New-Item -Path $deviceGuardKey -Force | Out-Null }
if (-not (Test-Path -LiteralPath $hvciKey)) { New-Item -Path $hvciKey -Force | Out-Null }
New-ItemProperty -LiteralPath $deviceGuardKey -Name EnableVirtualizationBasedSecurity -PropertyType DWord -Value 1 -Force | Out-Null
New-ItemProperty -LiteralPath $hvciKey -Name Enabled -PropertyType DWord -Value 1 -Force | Out-Null
New-ItemProperty -LiteralPath $hvciKey -Name Locked -PropertyType DWord -Value 0 -Force | Out-Null

Write-Host '已请求启用内存完整性；尚未重启，因此还不能宣称兼容。' -ForegroundColor Green
Write-Host "变更前状态：$statePath"
Write-Host '现在正常重启。重启后先运行本脚本 -Action Status，再运行 Test-AMD5600MSecurity.ps1。'
Write-Host '若显卡出现感叹号/黑屏：进入安全模式，以管理员运行本脚本 -Action Disable，然后重启。' -ForegroundColor Yellow
