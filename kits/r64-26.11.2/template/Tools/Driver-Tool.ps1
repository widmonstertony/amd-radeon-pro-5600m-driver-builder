#Requires -Version 5.1
[CmdletBinding()]
param([ValidateSet('Check','Install','Restore','RestoreOfficial','RepairApp')][string]$Action = 'Check')
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$targetId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
$candidate = Join-Path $root 'Driver\amdr64full.inf'
$stateRoot = Join-Path $root 'State'
$stateFile = Join-Path $stateRoot 'last-install.json'
$panel = Join-Path $env:ProgramFiles 'AMD\CNext\CNext\RadeonSoftware.exe'
$panelHash = '7B4D09534778C7A6AD3E4D0A1FD6B91E1849D0923282FA3E3B6F00A0D220C143'
$officialInfHash = 'FBCBC95C202CC34761A66309CAD689822A90FCB7A452171468775D8AFE69F8C0'

function Get-OptionalDeviceProperty([string]$InstanceId,[string]$KeyName) {
    $property = Get-PnpDeviceProperty -InstanceId $InstanceId -KeyName $KeyName -ErrorAction SilentlyContinue
    if ($null -ne $property) { return $property.Data }
}

function Get-DeviceInfo {
    $dev = @(Get-PnpDevice -Class Display -PresentOnly | Where-Object { $_.InstanceId -like 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B*' })
    if ($dev.Count -ne 1) { throw 'Expected exactly one Apple Radeon Pro 5600M (7360 / 021E106B).' }
    $id = $dev[0].InstanceId
    $ids = @((Get-PnpDeviceProperty -InstanceId $id -KeyName DEVPKEY_Device_HardwareIds).Data)
    if ($targetId -notin $ids) { throw 'Exact hardware ID / revision mismatch.' }
    [pscustomobject]@{
        InstanceId = $id
        HardwareId = $targetId
        ProblemCode = (Get-PnpDeviceProperty -InstanceId $id -KeyName DEVPKEY_Device_ProblemCode).Data
        InfName = Get-OptionalDeviceProperty $id DEVPKEY_Device_DriverInfPath
        DriverVersion = Get-OptionalDeviceProperty $id DEVPKEY_Device_DriverVersion
        DriverKey = Get-OptionalDeviceProperty $id DEVPKEY_Device_Driver
        Service = Get-OptionalDeviceProperty $id DEVPKEY_Device_Service
    }
}

function Test-CandidateBinding($info) {
    if ($info.InfName -notmatch '^oem\d+\.inf$') { return $false }
    $installed = Join-Path "$env:windir\INF" $info.InfName
    return ((Get-FileHash -LiteralPath $installed).Hash -eq (Get-FileHash -LiteralPath $candidate).Hash)
}

function Invoke-DriverUpdate([string]$inf) {
    if (-not ('R64Offline.Native' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace R64Offline {
  public static class Native {
    [DllImport("newdev.dll", CharSet=CharSet.Unicode, SetLastError=true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool UpdateDriverForPlugAndPlayDevicesW(IntPtr parent, string hardwareId, string infPath, uint flags, [MarshalAs(UnmanagedType.Bool)] out bool reboot);
  }
}
'@
    }
    $reboot = $false
    $ok = [R64Offline.Native]::UpdateDriverForPlugAndPlayDevicesW([IntPtr]::Zero,$targetId,[IO.Path]::GetFullPath($inf),1,[ref]$reboot)
    if (-not $ok) {
        $code = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
        throw ('Driver update failed: 0x{0:X8}: {1}. No security setting was changed. See installation instructions and State logs.' -f $code,([ComponentModel.Win32Exception]::new($code).Message))
    }
    Write-Host "Windows driver update completed. Reboot requested by Windows: $reboot"
}

function Assert-FileHash([string]$path,[string]$hash,[string]$label) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "$label missing: $path" }
    if ((Get-FileHash -LiteralPath $path).Hash -ne $hash) { throw "$label does not match this package: $path" }
    Write-Host "$label hash: PASS"
}

function Assert-ActiveDriver([string]$hash,[string]$label) {
    $current = Get-DeviceInfo
    if ($current.InfName -notmatch '^oem\d+\.inf$') { throw "No active OEM INF after $label." }
    Assert-FileHash (Join-Path "$env:windir\INF" $current.InfName) $hash "$label active INF"
    if ($current.ProblemCode -notin @(0,14)) { throw "$label device ProblemCode=$($current.ProblemCode)." }
}

function Restore-OfficialR64 {
    $archive = Join-Path $root 'Recovery\AMD-Official-R6.4-Full.zip'
    Assert-FileHash $archive '81F032540F02BA066873081FFACD8F925D77F70B7E958F27A7BF7E14EA6B8452' 'AMD official recovery ZIP'
    $alreadyActive = Get-DeviceInfo
    if ($alreadyActive.InfName -match '^oem\d+\.inf$' -and $alreadyActive.ProblemCode -eq 0 -and
        (Get-FileHash -LiteralPath (Join-Path "$env:windir\INF" $alreadyActive.InfName)).Hash -eq $officialInfHash) {
        Write-Host 'The original AMD R6.4 display driver is already active.'
        return
    }
    $destination = Join-Path $stateRoot ('Official-R64-' + (Get-Date -Format 'yyyyMMdd-HHmmssfff'))
    Expand-Archive -LiteralPath $archive -DestinationPath $destination
    $stock = Join-Path $destination 'unified_r6.4_21.30.45.22_whql_250611a-418524C\Packages\Drivers\Display\WT6A_INF'
    $inf = Join-Path $stock 'u0418524.inf'
    Assert-FileHash $inf $officialInfHash 'Original AMD R6.4 INF'
    Assert-FileHash (Join-Path $stock 'u0418524.cat') 'C1977BEB3C6E0AE00F0B58CFC458F5150F0AC698BE30736B4EE5AEAD6B69B256' 'Original AMD R6.4 catalog'
    Invoke-DriverUpdate $inf
    Assert-ActiveDriver $officialInfHash 'Official R6.4 recovery'
    Write-Host 'Original AMD R6.4 display driver is bound. Restart normally. The current AMD Software App was not changed.'
}

function Install-AMDSoftware([switch]$Force) {
    $productCode = '{A25FC505-410B-4EC2-97D1-5724208F2F18}'
    $windowsInstaller = New-Object -ComObject WindowsInstaller.Installer
    $registered = $windowsInstaller.ProductState($productCode) -eq 5
    if (-not $Force -and $registered -and (Test-Path -LiteralPath $panel -PathType Leaf) -and
        (Get-FileHash -LiteralPath $panel).Hash -eq $panelHash) {
        Write-Host 'AMD Software 26.11.2 is already registered and its executable matches.'
        return
    }
    $msi = Join-Path $root 'AMD-Software\payload\AMD-Settings-26.11.2.msi'
    Assert-FileHash $msi '1655DEE236059A0DD28B10821D1D853DBFF84719C19A0A8348724559D6FCFAAD' 'AMD Software offline MSI'
    $msilog = Join-Path $stateRoot ('App-' + (Get-Date -Format 'yyyyMMdd-HHmmssfff') + '.log')
    foreach ($process in @(Get-Process -Name RadeonSoftware -ErrorAction SilentlyContinue | Where-Object Path -eq $panel)) {
        if ($process.CloseMainWindow() -and $process.WaitForExit(3000)) { continue }
        if (-not $process.HasExited) { Stop-Process -InputObject $process -Force }
    }
    # Some AMD releases share the same file version. Force copying the verified files.
    $mode = if ($registered) { 'REINSTALL=ALL' } else { 'ADDLOCAL=ALL' }
    $arguments = '/i "{0}" {1} REINSTALLMODE=amus /passive /norestart REBOOT=ReallySuppress MSIDISABLERMRESTART=1 /L*v "{2}"' -f $msi,$mode,$msilog
    $process = Start-Process -FilePath "$env:windir\System32\msiexec.exe" -ArgumentList $arguments -Wait -PassThru
    if ($process.ExitCode -notin @(0,3010)) { throw "AMD Software MSI failed: $($process.ExitCode). Log: $msilog" }
    if ($process.ExitCode -eq 3010) { Write-Warning 'Windows Installer requested a restart. Run CHECK-AFTER-REBOOT.cmd after restarting.' }
    Assert-FileHash $panel $panelHash 'Installed AMD Software 26.11.2'
}

function Check-Installed {
    $info = Get-DeviceInfo
    $info | Format-List
    if (-not (Test-CandidateBinding $info)) { throw 'This candidate is not the active driver. No changes were made.' }
    if ($info.ProblemCode -ne 0) { throw "Device ProblemCode=$($info.ProblemCode); do not start the game yet." }
    $svc = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$($info.Service)"
    $kernel = [Environment]::ExpandEnvironmentVariables([string]$svc.ImagePath).Trim('"')
    if ($kernel.StartsWith('\??\')) { $kernel = $kernel.Substring(4) }
    if ($kernel.StartsWith('\SystemRoot\',[StringComparison]::OrdinalIgnoreCase)) { $kernel = Join-Path $env:windir $kernel.Substring(12) }
    if ($kernel.StartsWith('System32\',[StringComparison]::OrdinalIgnoreCase)) { $kernel = Join-Path $env:windir $kernel }
    Assert-FileHash $kernel 'AC79119D7A64FC2619391ED972FEBF6C740D0199FD6EBB2FABB4728775A2FC05' 'Configured R6.4 kernel'
    $reg = Get-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Control\Class\$($info.DriverKey)"
    $paths = @($reg.UserModeDriverName) + @($reg.UserModeDriverNameWow)
    foreach ($name in @('amdxc64.dll','amdxc32.dll')) {
        $p = @($paths | Where-Object { [IO.Path]::GetFileName($_) -ieq $name } | Select-Object -Unique)
        if ($p.Count -ne 1) { throw "Expected one registered path for $name" }
        Assert-FileHash $p[0] (Get-FileHash -LiteralPath (Join-Path $root "Driver\B026794\$name")).Hash "Registered $name"
    }
    $serverKey = 'Registry::HKEY_CLASSES_ROOT\CLSID\{4cf1a755-fd76-4bc7-9524-8aa0d6f7c1f5}\LocalServer32'
    $server = [Environment]::ExpandEnvironmentVariables([string](Get-Item -LiteralPath $serverKey).GetValue('')).Trim('"')
    Assert-FileHash $server (Get-FileHash -LiteralPath (Join-Path $root 'Driver\B026794\AMDADLXServ.exe')).Hash 'Registered AMD ADLX server'
    Assert-FileHash $panel $panelHash 'AMD Software 26.11.2'
    if (-not (Get-CodeIntegrityState).KernelCodeIntegrityEnabled) { throw 'Restart normally to exit the F7 session.' }
    if (Test-Path -LiteralPath $stateFile) {
        $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
        $boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToUniversalTime()
        if ($boot -le [datetime]::Parse($state.InstallStartedUtc).ToUniversalTime()) { throw 'A normal restart after installation has not been confirmed.' }
        Write-Host 'Restart after installation: confirmed.'
    } else { Write-Warning 'No install state exists; restart timing cannot be verified.' }
    Write-Host 'Installed files and device status match. Open AMD Software, then start Forza.' -ForegroundColor Green
}

function Get-CodeIntegrityState {
    if (-not ('Codex5600MFalcon2692.CodeIntegrityNative' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace Codex5600MFalcon2692 {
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

    $info = [Codex5600MFalcon2692.SystemCodeIntegrityInformation]::new()
    $info.Length = [Runtime.InteropServices.Marshal]::SizeOf([type][Codex5600MFalcon2692.SystemCodeIntegrityInformation])
    $returned = 0
    $status = [Codex5600MFalcon2692.CodeIntegrityNative]::NtQuerySystemInformation(103,[ref]$info,$info.Length,[ref]$returned)
    if ($status -ne 0) { throw "无法读取 Code Integrity，NTSTATUS 0x$('{0:X8}' -f $status)" }
    $options = [uint32]$info.CodeIntegrityOptions
    return [pscustomobject]@{
        Options                    = $options
        KernelCodeIntegrityEnabled = (($options -band 0x01) -ne 0)
        TestSigningActive          = (($options -band 0x02) -ne 0)
        HvciActive                 = (($options -band 0x0400) -ne 0)
    }
}

& (Join-Path $PSScriptRoot 'Verify-Package.ps1') -Root $root
if ($Action -eq 'Check') { Check-Installed; return }
if (-not [Environment]::Is64BitProcess) { throw 'Use 64-bit Windows PowerShell.' }
$principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Right-click the CMD entry and select Run as administrator.' }
New-Item -ItemType Directory -Path $stateRoot -Force | Out-Null
$log = Join-Path $stateRoot ("{0}-{1}.log" -f $Action,(Get-Date -Format 'yyyyMMdd-HHmmss'))
Start-Transcript -LiteralPath $log | Out-Null
try {
    $before = Get-DeviceInfo
    $before | Format-List
    if ($Action -eq 'RestoreOfficial') { Restore-OfficialR64; return }
    if ($Action -eq 'RepairApp' -or ($Action -eq 'Install' -and (Test-CandidateBinding $before))) {
        if (-not (Test-CandidateBinding $before) -or $before.ProblemCode -ne 0) {
            throw 'AMD Software repair requires the installed, running R6.4 + 26.11.2 driver from this package.'
        }
        Install-AMDSoftware -Force:($Action -eq 'RepairApp')
        return
    }
    if ($Action -eq 'Restore') {
        if (-not (Test-Path -LiteralPath $stateFile)) { throw 'No pre-install backup state. Use the Recovery instructions and included recovery ZIP files.' }
        $saved = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
        if ($saved.HardwareId -ne $targetId) { throw 'Backup hardware ID mismatch.' }
        if (-not $saved.BackupInf) { Restore-OfficialR64; return }
        $backup = [IO.Path]::GetFullPath((Join-Path $stateRoot $saved.BackupInf))
        if (-not $backup.StartsWith([IO.Path]::GetFullPath($stateRoot)+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid backup path.' }
        Assert-FileHash $backup $saved.BackupInfSHA256 'Recovery INF'
        Invoke-DriverUpdate $backup
        Assert-ActiveDriver $saved.BackupInfSHA256 'Previous-driver recovery'
        Write-Host 'Previous display driver is bound. Restart normally to confirm the restored driver.'
        return
    }
    $integrity = Get-CodeIntegrityState
    if ($integrity.KernelCodeIntegrityEnabled -or $integrity.TestSigningActive) {
        throw 'Use the one-time Windows startup option 7 / F7 to install this driver.'
    }
    if (Test-Path -LiteralPath $stateFile) { throw 'Previous install state exists. Preserve it and use a fresh extraction for a new attempt.' }
    $backupRelative = $null
    $oldHash = $null
    if ($before.InfName -match '^oem\d+\.inf$') {
        $backupName = 'Before-' + (Get-Date -Format 'yyyyMMdd-HHmmssfff')
        $backupDir = Join-Path $stateRoot $backupName
        New-Item -ItemType Directory -Path $backupDir | Out-Null
        & "$env:windir\System32\pnputil.exe" /export-driver $before.InfName $backupDir
        if ($LASTEXITCODE -ne 0) { throw 'Could not export the current driver; installation stopped.' }
        $oldHash = (Get-FileHash -LiteralPath (Join-Path "$env:windir\INF" $before.InfName)).Hash
        $exported = @(Get-ChildItem -LiteralPath $backupDir -Filter '*.inf' -Recurse -File | Where-Object { (Get-FileHash -LiteralPath $_.FullName).Hash -eq $oldHash })
        if ($exported.Count -ne 1) { throw 'The exported INF does not uniquely match the active driver.' }
        $backupRelative = $exported[0].FullName.Substring($stateRoot.Length+1)
    } elseif (-not $before.InfName -or $before.InfName -in @('display.inf','basicdisplay.inf')) {
        Write-Host 'No OEM driver is installed. The included original AMD R6.4 driver is the recovery option.'
    } else {
        throw "Unsupported starting display INF: $($before.InfName). The installation was stopped before changes."
    }
    [ordered]@{
        HardwareId=$targetId; PreviousInf=$before.InfName; BackupInf=$backupRelative
        BackupInfSHA256=$oldHash; InstallStartedUtc=[datetime]::UtcNow.ToString('o'); CandidateInfSHA256=(Get-FileHash -LiteralPath $candidate).Hash
    } | ConvertTo-Json | Set-Content -LiteralPath $stateFile -Encoding UTF8
    Write-Host 'Installing R6.4 and the complete 26.11.2 user-mode stack from the offline package.'
    $runtime = Join-Path $root 'Runtime\VC_redist.x64.exe'
    $proc = Start-Process -FilePath $runtime -ArgumentList '/install','/passive','/norestart' -Wait -PassThru
    if ($proc.ExitCode -notin @(0,1638,3010)) { throw "VC++ runtime installer failed: $($proc.ExitCode)" }
    Invoke-DriverUpdate $candidate
    $after = Get-DeviceInfo
    if (-not (Test-CandidateBinding $after)) { throw 'Windows did not bind the candidate INF. App installation was skipped.' }
    if ($after.ProblemCode -notin @(0,14)) { throw "Driver ProblemCode=$($after.ProblemCode). App installation skipped. Use RESTORE-PREVIOUS-DRIVER.cmd." }
    Write-Host 'R6.4 + 26.11.2 full user-mode driver is bound.'
    Install-AMDSoftware
    Write-Host 'Installation complete. Restart normally, run CHECK-AFTER-REBOOT.cmd, open AMD Software, then start Forza.' -ForegroundColor Green
} finally { Stop-Transcript | Out-Null }
