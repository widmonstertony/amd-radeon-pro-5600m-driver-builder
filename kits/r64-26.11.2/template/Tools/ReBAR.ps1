#Requires -Version 5.1
[CmdletBinding()]
param([ValidateSet('Check','Enable','Restore')][string]$Action = 'Check')

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$hardwareId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
$infHash = '9263E683C2FEA3A196A88B4FE128D9E705F92974340DB540C54982A0DBAEA59D'
$names = @('KMD_RebarControlSupport','KMD_EnableReBarForLegacyASIC','KMD_RebarControlMode')
$backupName = 'AMD5600M_R64_ReBAR_Backup_v1'

function Get-RebarTarget {
    $devices = @(Get-CimInstance Win32_PnPEntity -Filter "PNPClass='Display' AND Present=True" |
        Where-Object { $hardwareId -in $_.HardwareID })
    if ($devices.Count -ne 1) { throw 'Expected one present Apple Radeon Pro 5600M REV_41.' }
    $device = $devices[0]
    $driver = (Get-PnpDeviceProperty -InstanceId $device.DeviceID -KeyName DEVPKEY_Device_Driver).Data
    if ($driver -notmatch '^\{4d36e968-e325-11ce-bfc1-08002be10318\}\\\d{4}$') {
        throw 'Invalid display adapter registry path.'
    }
    $path = "SYSTEM\CurrentControlSet\Control\Class\$driver"
    $inf = (Get-ItemProperty -LiteralPath "HKLM:\$path" -Name InfPath).InfPath
    if ($inf -notmatch '^oem\d+\.inf$' -or
        (Get-FileHash -LiteralPath "$env:windir\INF\$inf" -Algorithm SHA256).Hash -ne $infHash) {
        throw 'Expected the R6.4 + 26.11.2 Offline Menu Edition or Full Offline Kit driver.'
    }
    [pscustomobject]@{ Device = $device; Path = $path; Inf = $inf }
}

function Get-LargestRange($device) {
    $largest = 0
    $ranges = Get-CimAssociatedInstance -InputObject $device -Association Win32_PnPAllocatedResource -ResultClassName Win32_DeviceMemoryAddress
    foreach ($range in $ranges) {
        if ($null -eq $range.StartingAddress -or $null -eq $range.EndingAddress) { continue }
        $size = [decimal]$range.EndingAddress - [decimal]$range.StartingAddress + 1
        if ($size -gt $largest) { $largest = $size }
    }
    return $largest
}

function Read-RebarValues($key) {
    $values = [ordered]@{}
    foreach ($name in $names) {
        $value = $key.GetValue($name, $null, 'DoNotExpandEnvironmentNames')
        if ($null -ne $value -and $key.GetValueKind($name) -ne 'DWord') {
            throw "Unexpected registry type for $name. Expected DWORD."
        }
        $values[$name] = $value
    }
    return [pscustomobject]$values
}

function Write-RebarValues($key, $values) {
    foreach ($name in $names) {
        if ($null -eq $values.$name) { $key.DeleteValue($name, $false) }
        else { $key.SetValue($name, [int]$values.$name, 'DWord') }
    }
    $actual = Read-RebarValues $key
    foreach ($name in $names) {
        if ($actual.$name -ne $values.$name) { throw "Driver rejected the write to $name." }
    }
}

function Invoke-RebarAction($key, $operation, $instance, $bytes, $boot) {
    $current = Read-RebarValues $key
    $saved = $key.GetValue($backupName, $null, 'DoNotExpandEnvironmentNames')
    if ($null -ne $saved) {
        $snapshot = $saved | ConvertFrom-Json
        if ($snapshot.Device -ne $instance) { throw 'Backup belongs to a different device.' }
        foreach ($name in $names) {
            $value = $snapshot.Values.$name
            if ($null -ne $value -and $value -isnot [int] -and $value -isnot [long]) {
                throw "Invalid backup value for $name."
            }
        }
    }
    if ($operation -eq 'Check') {
        $current | Format-List
        if ($bytes -lt 512MB) { Write-Warning 'No 512 MiB or larger memory range detected for this GPU. Enable is blocked.' }
        if ($null -eq $saved) { Write-Host 'No toolkit override recorded.'; return }
        if ($boot -le $snapshot.Boot) { Write-Warning 'Restart Windows normally, then repeat Check.'; return }
        foreach ($name in $names) {
            if ($current.$name -ne 1) { throw "$name did not persist after restart. Use Restore and report the Check output on issue #5." }
        }
        Write-Host 'All three settings persisted. Confirm SmartAccess Memory in AMD Software.'
        return
    }
    if ($operation -eq 'Enable') {
        # WMI can merge adjacent resources, e.g. a 256 MiB BAR and a 2 MiB region.
        if ($bytes -lt 512MB) { throw 'Enable requires a large GPU memory range configured by firmware (at least 512 MiB).' }
        if ($null -ne $saved) { throw 'Override already recorded. Run Check or Restore before retrying.' }
        $record = @{ Device = $instance; Boot = $boot; Values = $current } | ConvertTo-Json -Compress
        $key.SetValue($backupName, $record, 'String')
        $key.Flush()
        $desired = [pscustomobject]@{ KMD_RebarControlSupport = 1; KMD_EnableReBarForLegacyASIC = 1; KMD_RebarControlMode = 1 }
    } else {
        if ($null -eq $saved) { throw 'No toolkit backup on this adapter.' }
        $desired = $snapshot.Values
    }
    try {
        Write-RebarValues $key $desired
    } catch {
        Write-RebarValues $key $current
        if ($operation -eq 'Enable') { $key.DeleteValue($backupName) }
        throw
    }
    if ($operation -eq 'Restore') { $key.DeleteValue($backupName) }
    Write-Host "$operation saved. Restart Windows normally, then run Check."
}

if ($MyInvocation.InvocationName -eq '.') { return }
if (-not [Environment]::Is64BitProcess) { throw 'Use 64-bit Windows PowerShell.' }
$write = $Action -ne 'Check'
if ($write) {
    $principal = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run as administrator.' }
}
$target = Get-RebarTarget
$id = $target.Device.DeviceID
Write-Host "R6.4 + 26.11.2 / $($target.Inf) / $($target.Path)"
$bytes = 0
$boot = 0
if ($Action -ne 'Restore') {
    if ($target.Device.ConfigManagerErrorCode -ne 0) { throw 'The display adapter is not running normally.' }
    $bytes = Get-LargestRange $target.Device
    Write-Host "Largest GPU memory range: $($bytes / 1MB) MiB"
    $boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToUniversalTime().Ticks
}
$mutex = [Threading.Mutex]::new($false, 'Global\AMD5600M_R64_ReBAR')
$locked = $false
try {
    try { $locked = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { throw 'Another ReBAR operation is running.' }
    $key = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($target.Path, $write)
    if ($null -eq $key) { throw 'Cannot open the display adapter registry key.' }
    try {
        if ($key.GetValue('InfPath') -ne $target.Inf) { throw 'Display driver changed during detection.' }
        Invoke-RebarAction $key $Action $id $bytes $boot
    } finally { $key.Dispose() }
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
