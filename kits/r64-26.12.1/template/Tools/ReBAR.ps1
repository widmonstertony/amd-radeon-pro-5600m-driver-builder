#Requires -Version 5.1
[CmdletBinding()]
param([ValidateSet('Check','Enable','Restore')][string]$Action = 'Check')

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$hardwareId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
$drivers = @{
    '9263E683C2FEA3A196A88B4FE128D9E705F92974340DB540C54982A0DBAEA59D' = '26.11.2'
    'E59FC0A35BF6D431E6735B7F37683C653E148911B8769A290D29977A63A8E2DF' = '26.12.1'
}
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
    if ($inf -notmatch '^oem\d+\.inf$') { throw 'Expected an installed OEM INF.' }
    $version = $drivers[(Get-FileHash -LiteralPath "$env:windir\INF\$inf" -Algorithm SHA256).Hash]
    if (!$version) { throw 'Expected the R6.4 + 26.11.2 or 26.12.1 display driver.' }
    [pscustomobject]@{ Device = $device; Path = $path; Inf = $inf; Version = $version }
}

# Keep this script standalone so existing kits can run it without replacing manifest-pinned files.
function Initialize-RebarReader {
    if ('R64Memory.Reader' -as [type]) { return }
    Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

namespace R64Memory {
    public sealed class Range {
        public uint Type;
        public ulong Start, End;
        public long Bytes;
    }
    public static class Reader {
        const uint AllocLogConf = 2, All = 0, Mem = 1, MemLarge = 7;
        const int NoMore = 15;
        [DllImport("cfgmgr32.dll", CharSet=CharSet.Unicode)]
        static extern int CM_Locate_DevNodeW(out uint dev, string id, uint flags);
        [DllImport("cfgmgr32.dll")]
        static extern int CM_Get_First_Log_Conf(out IntPtr conf, uint dev, uint flags);
        [DllImport("cfgmgr32.dll")]
        static extern int CM_Get_Next_Res_Des(out IntPtr next, IntPtr prev, uint type, out uint kind, uint flags);
        [DllImport("cfgmgr32.dll")]
        static extern int CM_Get_Res_Des_Data_Size(out uint size, IntPtr desc, uint flags);
        [DllImport("cfgmgr32.dll")]
        static extern int CM_Get_Res_Des_Data(IntPtr desc, [Out] byte[] data, uint size, uint flags);
        [DllImport("cfgmgr32.dll")] static extern int CM_Free_Res_Des_Handle(IntPtr desc);
        [DllImport("cfgmgr32.dll")] static extern int CM_Free_Log_Conf_Handle(IntPtr conf);
        static void Check(int rc) {
            if (rc != 0) throw new InvalidOperationException("CfgMgr32 status " + rc);
        }
        public static Range Decode(uint kind, byte[] data) {
            // cfgmgr32.h MEM_DES and MEM_LARGE_DES have the same two 64-bit allocated endpoints.
            if (kind != Mem && kind != MemLarge) return null;
            if (data == null || data.Length < 32) throw new ArgumentException("Short memory descriptor");
            ulong low = BitConverter.ToUInt64(data, 8), high = BitConverter.ToUInt64(data, 16);
            if (high < low) throw new ArgumentException("Reversed memory range");
            long bytes = checked((long)(high - low) + 1);
            return new Range { Type=kind, Start=low, End=high, Bytes=bytes };
        }
        public static Range[] Allocated(string instance) {
            uint dev, kind, size;
            IntPtr conf, next;
            Check(CM_Locate_DevNodeW(out dev, instance, 0));
            Check(CM_Get_First_Log_Conf(out conf, dev, AllocLogConf));
            IntPtr prev = conf;
            try {
                var result = new List<Range>();
                while (true) {
                    int rc = CM_Get_Next_Res_Des(out next, prev, All, out kind, 0);
                    if (rc == NoMore) break;
                    Check(rc);
                    if (prev != conf) CM_Free_Res_Des_Handle(prev);
                    prev = next;
                    if (kind != Mem && kind != MemLarge) continue;
                    Check(CM_Get_Res_Des_Data_Size(out size, prev, 0));
                    if (size < 32 || size > 1048576) throw new ArgumentException("Invalid memory descriptor size");
                    byte[] data = new byte[size];
                    Check(CM_Get_Res_Des_Data(prev, data, size, 0));
                    result.Add(Decode(kind, data));
                }
                return result.ToArray();
            } finally {
                if (prev != conf) CM_Free_Res_Des_Handle(prev);
                CM_Free_Log_Conf_Handle(conf);
            }
        }
    }
}
'@
}

function Get-LargestAllocatedRange($ranges) {
    [long]$largest = 0
    foreach ($range in $ranges) {
        if ($null -eq $range) { continue }
        $kind = if ($range.Type -eq 7) { 'MemLarge' } else { 'Mem' }
        Write-Host ('CfgMgr32 {0} 0x{1:X16}-0x{2:X16} ({3} MiB)' -f $kind,$range.Start,$range.End,($range.Bytes / 1MB))
        if ($range.Bytes -gt $largest) { $largest = $range.Bytes }
    }
    if (!$largest) { throw 'No allocated GPU memory descriptors available. Cannot determine BAR size.' }
    return $largest
}

function Get-LargestRange($device) {
    Initialize-RebarReader
    return Get-LargestAllocatedRange ([R64Memory.Reader]::Allocated($device.DeviceID))
}

function Show-RebarDiagnostics($device) {
    Write-Host "Display adapter problem code: $($device.ConfigManagerErrorCode)"
    # Inspect the visible dialog only. Do not collect unrelated window titles or stop services.
    $owners = @(Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.MainWindowTitle -eq 'System Settings Change'
    })
    foreach ($owner in $owners) { Write-Warning "System Settings Change window owner: $($owner.ProcessName)" }
    if ($owners.Count -eq 0) { Write-Host 'No visible System Settings Change window detected in this session.' }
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
        if ($bytes -ge 512MB) {
            Write-Host 'Large mapping present. This does not establish AMD SmartAccess Memory status.'
            if ($current.KMD_RebarControlMode -eq 0) {
                Write-Warning 'ControlMode is zero despite the large mapping. Check GPU-Z and AMD Software separately.'
            }
        }
        if ($null -eq $saved) { Write-Host 'No toolkit override recorded.'; return }
        if ($boot -le $snapshot.Boot) { Write-Warning 'Restart Windows normally, then repeat Check.'; return }
        foreach ($name in $names) {
            if ($current.$name -ne 1) { throw "$name did not persist after restart. Use Restore and report the Check output on issue #5." }
        }
        Write-Host 'All three settings persisted. Confirm SmartAccess Memory in AMD Software.'
        return
    }
    if ($operation -eq 'Enable') {
        # Never add adjacent allocations or infer the BAR from VRAM or registry settings.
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
Write-Host "R6.4 + $($target.Version) / $($target.Inf) / $($target.Path)"
$bytes = 0
$boot = 0
if ($Action -ne 'Restore') {
    if ($Action -eq 'Check') { Show-RebarDiagnostics $target.Device }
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
