#Requires -Version 5.1
[CmdletBinding()]
param([ValidateSet('Check','Enable','TestSAM','Restore')][string]$Action = 'Check')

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
    // Read-only ADLX SDK interfaces. Never call deprecated SetEnabled.
    public static class Sam {
        [DllImport("amdadlx64.dll", CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern int ADLXQueryFullVersion(out ulong version);
        [DllImport("amdadlx64.dll", CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern int ADLXInitialize(ulong version, out IntPtr system);
        [DllImport("amdadlx64.dll", CallingConvention=CallingConvention.Cdecl)]
        [DefaultDllImportSearchPaths(DllImportSearchPath.System32)]
        static extern int ADLXTerminate();
        delegate int Get(IntPtr obj, out IntPtr result);
        delegate int At(IntPtr obj, uint index, out IntPtr result);
        delegate uint Count(IntPtr obj);
        delegate int Query(IntPtr obj, [MarshalAs(UnmanagedType.LPWStr)] string iid, out IntPtr result);
        delegate int Feature(IntPtr services, IntPtr gpu, out IntPtr result);
        delegate int Flag(IntPtr obj, out byte value);
        delegate int Release(IntPtr obj);
        static T Call<T>(IntPtr obj, int slot) where T: class {
            if (obj == IntPtr.Zero) throw new InvalidOperationException("Missing ADLX interface");
            var fn=Marshal.ReadIntPtr(Marshal.ReadIntPtr(obj), IntPtr.Size*slot);
            return Marshal.GetDelegateForFunctionPointer(fn,typeof(T)) as T;
        }
        static void Drop(IntPtr obj) { if(obj!=IntPtr.Zero) Call<Release>(obj,1)(obj); }
        static void Require(int rc,string step) {
            if(rc!=0) throw new InvalidOperationException(step+" returned ADLX status "+rc);
        }
        public static string Read(string hardware) {
            ulong version;
            IntPtr sys, list=IntPtr.Zero,tune=IntPtr.Zero,svc=IntPtr.Zero;
            Require(ADLXQueryFullVersion(out version),"Version");
            Require(ADLXInitialize(version,out sys),"Initialize");
            try {
                Require(Call<Get>(sys,1)(sys,out list),"GetGPUs");
                Require(Call<Get>(sys,8)(sys,out tune),"GetGPUTuningServices");
                Require(Call<Query>(tune,2)(tune,"IADLXGPUTuningServices1",out svc),"QueryInterface");
                uint count=Call<Count>(list,3)(list);
                for(uint i=0;i<count;i++) {
                    IntPtr gpu=IntPtr.Zero, sam=IntPtr.Zero, id;
                    try {
                        Require(Call<At>(list,11)(list,i,out gpu),"At_GPUList");
                        Require(Call<Get>(gpu,9)(gpu,out id),"PNPString");
                        string pnp=Marshal.PtrToStringAnsi(id) ?? "";
                        if(!pnp.Equals(hardware,StringComparison.OrdinalIgnoreCase) &&
                           !pnp.StartsWith(hardware+"\\",StringComparison.OrdinalIgnoreCase)) continue;
                        Require(Call<Feature>(svc,18)(svc,gpu,out sam),"GetSmartAccessMemory");
                        byte supported,enabled;
                        Require(Call<Flag>(sam,3)(sam,out supported),"IsSupported");
                        if(supported==0) return "Unsupported";
                        Require(Call<Flag>(sam,4)(sam,out enabled),"IsEnabled");
                        return enabled==0 ? "Disabled" : "Enabled";
                    } finally { Drop(sam); Drop(gpu); }
                }
                throw new InvalidOperationException("No exact ADLX PNP match");
            } finally { Drop(svc); Drop(tune); Drop(list); ADLXTerminate(); }
        }
    }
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

function Get-AMDMemoryState {
    try {
        Initialize-RebarReader
        return [R64Memory.Sam]::Read($hardwareId)
    } catch {
        Write-Warning "AMD SAM status unavailable. $($_.Exception.GetBaseException().Message)"
        return 'Unknown'
    }
}

function Read-RebarValues($key, $fields = $names) {
    $values = [ordered]@{}
    foreach ($name in $fields) {
        $value = $key.GetValue($name, $null, 'DoNotExpandEnvironmentNames')
        if ($null -ne $value -and $key.GetValueKind($name) -ne 'DWord') {
            throw "Unexpected registry type for $name. Expected DWORD."
        }
        $values[$name] = $value
    }
    return [pscustomobject]$values
}

function Write-RebarValues($key, $values, $fields = $names) {
    foreach ($name in $fields) {
        if ($null -eq $values.$name) { $key.DeleteValue($name, $false) }
        else { $key.SetValue($name, [int]$values.$name, 'DWord') }
    }
    $actual = Read-RebarValues $key $fields
    foreach ($name in $fields) {
        if ($actual.$name -ne $values.$name) { throw "Driver rejected the write to $name." }
    }
}

function Invoke-RebarAction($key, $operation, $instance, $bytes, $boot, $sam = 'Unknown') {
    if ($operation -notin 'Check','Enable','TestSAM','Restore') { throw 'Invalid action' }
    $saved = $key.GetValue($backupName, $null, 'DoNotExpandEnvironmentNames')
    $fields = $names
    $profile = 'Enable'
    if ($null -ne $saved) {
        $snapshot = $saved | ConvertFrom-Json
        if ($snapshot.Device -ne $instance) { throw 'Backup belongs to a different device.' }
        # Toolkit 2 snapshots have no Profile and cover only the original three values.
        if ($snapshot.PSObject.Properties['Profile']) {
            $profile = $snapshot.Profile
            if ($profile -notin 'Enable','TestSAM') { throw 'Invalid backup profile.' }
        }
        if ($profile -eq 'TestSAM') { $fields = $names + 'DisableWorkstation' }
        foreach ($name in $fields) {
            $value = $snapshot.Values.$name
            if ($null -ne $value -and $value -isnot [int] -and $value -isnot [long]) {
                throw "Invalid backup value for $name."
            }
        }
    }
    if ($operation -eq 'Check') {
        $current = Read-RebarValues $key ($names + 'DisableWorkstation')
        $current | Format-List
        Write-Host "AMD SmartAccess Memory (ADLX): $sam"
        if ($bytes -lt 512MB) { Write-Warning 'Small GPU mapping. Enable and TestSAM are blocked.' }
        if ($bytes -ge 512MB -and $current.KMD_RebarControlMode -eq 0) {
            if ($sam -eq 'Enabled') {
                Write-Host 'AMD reports SAM enabled despite ControlMode=0. Leave the driver settings alone.'
            } elseif ($null -eq $saved -and $bytes -eq 8GB -and
                      $current.KMD_RebarControlSupport -eq 1 -and $current.KMD_EnableReBarForLegacyASIC -eq 1) {
                if ($current.DisableWorkstation -eq 1) {
                    Write-Warning 'The compatibility flag is already set. Do not repeat writes. Report the ADLX result on issue #5.'
                } else {
                    Write-Warning '8 GiB mapped with ControlMode=0. TestSAM is an optional experiment. It may change workstation features.'
                }
            } else {
                Write-Warning 'ControlMode is zero with a large mapping. Check AMD Software separately.'
            }
        }
        if ($null -eq $saved) { Write-Host 'No toolkit override recorded.'; return }
        Write-Host "Saved profile: $profile"
        if ($boot -le $snapshot.Boot) { Write-Warning 'Restart Windows normally, then repeat Check.'; return }
        if ($bytes -lt 512MB) { throw 'Large mapping no longer present. Restore the saved settings.' }
        if ($sam -eq 'Enabled') { Write-Host 'AMD reports SAM enabled after restart.'; return }
        foreach ($name in $fields) {
            if ($current.$name -ne 1) { throw "$name did not persist after restart. Use Restore and report the Check output on issue #5." }
        }
        if ($sam -in 'Disabled','Unsupported') {
            throw "Registry settings persisted but AMD reports SAM $sam. Restore the saved settings. Do not repeat the override."
        }
        Write-Warning 'Registry settings persisted. SAM status is unknown. Confirm in AMD Software.'
        return
    }
    if ($operation -ne 'Restore') {
        if ($bytes -lt 512MB) { throw 'Enable requires a large GPU memory range configured by firmware (at least 512 MiB).' }
        if ($null -ne $saved) { throw 'Override already recorded. Run Check or Restore before retrying.' }
        if ($sam -eq 'Enabled') { throw 'AMD already reports SAM enabled. No changes made.' }
        $desired = [pscustomobject]@{ KMD_RebarControlSupport = 1; KMD_EnableReBarForLegacyASIC = 1; KMD_RebarControlMode = 1 }
        if ($operation -eq 'TestSAM') {
            if ($bytes -ne 8GB) { throw 'TestSAM requires the 8 GiB mapping reported in issue #5.' }
            $fields = $names + 'DisableWorkstation'
            $desired | Add-Member -NotePropertyName DisableWorkstation -NotePropertyValue 1
        }
        $current = Read-RebarValues $key $fields
        if ($operation -eq 'TestSAM') {
            if ($current.KMD_RebarControlSupport -ne 1 -or $current.KMD_EnableReBarForLegacyASIC -ne 1 -or
                $current.KMD_RebarControlMode -ne 0) { throw 'TestSAM requires the 1/1/0 state in issue #5.' }
            if ($null -ne $current.DisableWorkstation -and $current.DisableWorkstation -ne 0) {
                throw 'Workstation flag already set or unexpected. No change possible with this profile.'
            }
            Write-Warning 'Testing the 26.9.1 workstation setting on the current R6.4 kernel. No guarantee of SAM support.'
        }
        $record = @{ Device = $instance; Boot = $boot; Values = $current; Profile = $operation } | ConvertTo-Json -Compress
        $key.SetValue($backupName, $record, 'String')
        $key.Flush()
    } else {
        if ($null -eq $saved) { throw 'No toolkit backup on this adapter.' }
        $current = Read-RebarValues $key $fields
        $desired = $snapshot.Values
    }
    try {
        Write-RebarValues $key $desired $fields
        $key.Flush()
    } catch {
        Write-RebarValues $key $current $fields
        if ($operation -ne 'Restore') { $key.DeleteValue($backupName) }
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
$sam = 'Unknown'
if ($Action -ne 'Restore') {
    if ($Action -eq 'Check') { Show-RebarDiagnostics $target.Device }
    if ($target.Device.ConfigManagerErrorCode -ne 0) { throw 'The display adapter is not running normally.' }
    $bytes = Get-LargestRange $target.Device
    Write-Host "Largest GPU memory range: $($bytes / 1MB) MiB"
    $sam = Get-AMDMemoryState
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
        Invoke-RebarAction $key $Action $id $bytes $boot $sam
    } finally { $key.Dispose() }
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
