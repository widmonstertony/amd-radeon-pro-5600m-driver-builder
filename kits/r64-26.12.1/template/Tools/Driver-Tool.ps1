#Requires -Version 5.1
[CmdletBinding()]
param([ValidateSet('Check','Install','Restore','RestoreOfficial','Restore26112','RepairApp')][string]$Action = 'Check')
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$targetId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
$candidate = Join-Path $root 'Driver\amdr64full.inf'
$stateRoot = Join-Path $root 'State'
$stateFile = Join-Path $stateRoot 'last-install.json'
$panel = Join-Path $env:ProgramFiles 'AMD\CNext\CNext\RadeonSoftware.exe'
$panelHash = 'A8C69C9B3B0E39D298937010E0BA1D0B43EB099F705A0BCE8814B7B86FF2C0C5'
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

function Restore-26112 {
    $oldHash='9263E683C2FEA3A196A88B4FE128D9E705F92974340DB540C54982A0DBAEA59D'
    $archive=Join-Path $root 'Recovery\26.11.2-Offline-Menu.7z'
    Assert-FileHash $archive '7A7E6B1DA2A3B2AEBD0197A616ED12B892B1EA60F989F6F2ABF6BBD27ADDF3E4' 'Original 26.11.2 offline kit'
    $dev=Get-DeviceInfo
    $current=if($dev.InfName -match '^oem\d+\.inf$'){(Get-FileHash "$env:windir\INF\$($dev.InfName)").Hash}
    $oldBound=$current -eq $oldHash
    if(!$oldBound){
        $ci=Get-CodeIntegrityState
        if($ci.KernelCodeIntegrityEnabled -or $ci.TestSigningActive){throw 'Use the one-time F7 startup option before restoring this unsigned INF.'}
    }
    $dest=Join-Path $stateRoot 'Rollback26112'
    if(!(Test-Path -LiteralPath $dest)){
        $dest=Join-Path $stateRoot 'Rollback26112'
        if([IO.DriveInfo]::new([IO.Path]::GetPathRoot($dest)).AvailableFreeSpace -lt 2500MB){throw 'Free 2.5 GiB on kit volume to expand rollback, or use your original 26.11.2 Full Offline Kit.'}
    }
    & "$root\Tools\7z.exe" x $archive "-o$dest" -y -bso0
    if($LASTEXITCODE -ne 0){throw 'Could not extract the rollback kit.'}
    & "$PSScriptRoot\Verify-Package.ps1" -Root $dest
    $oldInf=Join-Path $dest 'Driver\amdr64full.inf'
    Assert-FileHash $oldInf $oldHash 'Rollback INF'
    $oldMsi=Join-Path $dest 'Software\AMD-Settings-26.11.2.msi'
    Assert-FileHash $oldMsi '1655DEE236059A0DD28B10821D1D853DBFF84719C19A0A8348724559D6FCFAAD' '26.11.2 MSI'
    if(!$oldBound){Invoke-DriverUpdate $oldInf}
    Assert-ActiveDriver $oldHash '26.11.2'
    $installer=New-Object -ComObject WindowsInstaller.Installer
    $newCode='{7DD1F74A-158D-4B3B-BD3D-00B0171709FF}'
    if($installer.ProductState($newCode) -eq 5){
        $r=Start-Process "$env:windir\System32\msiexec.exe" -ArgumentList "/x $newCode /passive /norestart REBOOT=ReallySuppress" -PassThru -Wait
        if($r.ExitCode -notin @(0,3010)){throw "26.12.1 app removal failed ($($r.ExitCode)). Keep $dest for repair."}
    }
    $oldCode='{A25FC505-410B-4EC2-97D1-5724208F2F18}'
    $mode=if($installer.ProductState($oldCode) -eq 5){'REINSTALL=ALL'}else{'ADDLOCAL=ALL'}
    $r=Start-Process "$env:windir\System32\msiexec.exe" -ArgumentList ('/i "{0}" {1} REINSTALLMODE=amus /passive /norestart REBOOT=ReallySuppress' -f $oldMsi,$mode) -PassThru -Wait
    if($r.ExitCode -notin @(0,3010)){throw "Old panel install failed. Use 26.11.2 repair from $dest after restart."}
    Assert-FileHash $panel '7B4D09534778C7A6AD3E4D0A1FD6B91E1849D0923282FA3E3B6F00A0D220C143' '26.11.2 panel'
    Write-Host 'Restored 26.11.2 display and panel. Restart normally and check with the 26.11.2 kit.'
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
    $productCode = '{7DD1F74A-158D-4B3B-BD3D-00B0171709FF}'
    $windowsInstaller = New-Object -ComObject WindowsInstaller.Installer
    $registered = $windowsInstaller.ProductState($productCode) -eq 5
    if (-not $Force -and $registered -and (Test-Path -LiteralPath $panel -PathType Leaf) -and
        (Get-FileHash -LiteralPath $panel).Hash -eq $panelHash) {
        Write-Host 'AMD Software 26.12.1 is already registered and its executable matches.'
        return
    }
    $msi = Join-Path $root 'AMD-Software\payload\AMD-Settings-26.12.1.msi'
    Assert-FileHash $msi 'FBB6F043859F56DDD88D96A85D2CCB4972ECCCE4A770DA4AD4ED70E5F2E94F07' 'AMD Software offline MSI'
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
    Assert-FileHash $panel $panelHash 'Installed AMD Software 26.12.1'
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
        Assert-FileHash $p[0] (Get-FileHash -LiteralPath (Join-Path $root "Driver\B026884\$name")).Hash "Registered $name"
    }
    foreach($file in 'amdxx64.dll','amdvlk64.dll','atio6axx.dll','amdadlx64.dll','amdxcffx64.dll'){
        Assert-FileHash (Join-Path (Split-Path $kernel) $file) (Get-FileHash (Join-Path $root "Driver\B026884\$file")).Hash "DriverStore $file"
    }
    $serverKey = 'Registry::HKEY_CLASSES_ROOT\CLSID\{4cf1a755-fd76-4bc7-9524-8aa0d6f7c1f5}\LocalServer32'
    $server = [Environment]::ExpandEnvironmentVariables([string](Get-Item -LiteralPath $serverKey).GetValue('')).Trim('"')
    Assert-FileHash $server (Get-FileHash -LiteralPath (Join-Path $root 'Driver\B026884\AMDADLXServ.exe')).Hash 'Registered AMD ADLX server'
    Assert-FileHash $panel $panelHash 'AMD Software 26.12.1'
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
    if ($Action -eq 'Restore26112') { Restore-26112; return }
    if ($Action -eq 'RestoreOfficial') { Restore-OfficialR64; return }
    if ($Action -eq 'RepairApp' -or ($Action -eq 'Install' -and (Test-CandidateBinding $before))) {
        if (-not (Test-CandidateBinding $before) -or $before.ProblemCode -ne 0) {
            throw 'AMD Software repair requires the installed, running R6.4 + 26.12.1 driver from this package.'
        }
        Install-AMDSoftware -Force:($Action -eq 'RepairApp')
        return
    }
    if ($Action -eq 'Restore') {
        if (-not (Test-Path -LiteralPath $stateFile)) { throw 'No pre-install backup state. Use the Recovery instructions and included recovery ZIP files.' }
        $saved = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
        if ($saved.HardwareId -ne $targetId) { throw 'Backup hardware ID mismatch.' }
        if ($saved.BackupInfSHA256 -eq '9263E683C2FEA3A196A88B4FE128D9E705F92974340DB540C54982A0DBAEA59D') { Restore-26112; return }
        if (-not $saved.BackupInf) { Restore-OfficialR64; return }
        $backup = [IO.Path]::GetFullPath((Join-Path $stateRoot $saved.BackupInf))
        if (-not $backup.StartsWith([IO.Path]::GetFullPath($stateRoot)+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid backup path.' }
        Assert-FileHash $backup $saved.BackupInfSHA256 'Recovery INF'
        Invoke-DriverUpdate $backup
        Assert-ActiveDriver $saved.BackupInfSHA256 'Previous-driver recovery'
        Write-Host 'Previous display driver is bound. Restart normally to confirm the restored driver.'
        return
    }
    if([IO.DriveInfo]::new($env:SystemDrive).AvailableFreeSpace -lt 3GB){throw 'Free at least 3 GiB on the system drive before installing.'}
    $integrity = Get-CodeIntegrityState
    if ($integrity.KernelCodeIntegrityEnabled -or $integrity.TestSigningActive) {
        throw 'Use the one-time Windows startup option 7 / F7 to install this driver.'
    }
    if (Test-Path -LiteralPath $stateFile) { throw 'Previous install state exists. Preserve it and use a fresh extraction for a new attempt.' }
    $backupRelative = $null
    $oldHash = $null
    if ($before.InfName -match '^oem\d+\.inf$' -and
        (Get-FileHash -LiteralPath (Join-Path "$env:windir\INF" $before.InfName)).Hash -eq '9263E683C2FEA3A196A88B4FE128D9E705F92974340DB540C54982A0DBAEA59D') {
        $oldHash='9263E683C2FEA3A196A88B4FE128D9E705F92974340DB540C54982A0DBAEA59D'
        Assert-FileHash (Join-Path $root 'Recovery\26.11.2-Offline-Menu.7z') '7A7E6B1DA2A3B2AEBD0197A616ED12B892B1EA60F989F6F2ABF6BBD27ADDF3E4' 'Pinned 26.11.2 rollback'
        Write-Host 'Exact 26.11.2 INF recognized. Full rollback available offline.'
    } elseif ($before.InfName -match '^oem\d+\.inf$') {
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
    Write-Host 'Installing R6.4 and the complete 26.12.1 user-mode stack from the offline package.'
    $runtime = Join-Path $root 'Runtime\VC_redist.x64.exe'
    $proc = Start-Process -FilePath $runtime -ArgumentList '/install','/passive','/norestart' -Wait -PassThru
    if ($proc.ExitCode -notin @(0,1638,3010)) { throw "VC++ runtime installer failed: $($proc.ExitCode)" }
    Invoke-DriverUpdate $candidate
    $after = Get-DeviceInfo
    if (-not (Test-CandidateBinding $after)) { throw 'Windows did not bind the candidate INF. App installation was skipped.' }
    if ($after.ProblemCode -notin @(0,14)) { throw "Driver ProblemCode=$($after.ProblemCode). App installation skipped. Use RESTORE-PREVIOUS-DRIVER.cmd." }
    Write-Host 'R6.4 + 26.12.1 full user-mode driver is bound.'
    Install-AMDSoftware
    Write-Host 'Installation complete. Restart normally, run CHECK-AFTER-REBOOT.cmd, open AMD Software, then start Forza.' -ForegroundColor Green
} finally { Stop-Transcript | Out-Null }
