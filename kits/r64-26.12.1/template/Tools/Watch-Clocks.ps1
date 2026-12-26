#Requires -Version 5.1
[CmdletBinding()]
param([ValidateRange(10,1800)][int]$Seconds=960)
$ErrorActionPreference='Stop'
. "$PSScriptRoot\ClockReport.ps1"
if(![Environment]::Is64BitProcess){throw 'Use 64-bit PowerShell.'}
function Test-ExternalPower {
    $batteries=@(Get-CimInstance -Namespace root\wmi -ClassName BatteryStatus)
    return ($batteries.Count -eq 1 -and $batteries[0].PowerOnline -eq $true)
}
if(!(Test-ExternalPower)){throw 'AC power is required for this test.'}
$games=@(Get-Process -Name b1-Win64-Shipping -ErrorAction SilentlyContinue | Where-Object {$_.MainWindowHandle -ne [intptr]::Zero})
if($games.Count -ne 1){throw 'Load one Black Myth Wukong save first.'}
$game=$games[0]
$hwnd=$game.MainWindowHandle
if(!('Metrics5600' -as [type])){Add-Type -Path "$PSScriptRoot\Metrics.cs"}
if(!('ClockWindow5600' -as [type])){
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class ClockWindow5600 {
 [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
 [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h,[Out]int[] r);
 [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
}
'@
}
$folder=Join-Path (Split-Path $PSScriptRoot) ('State\Clocks-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
New-Item -ItemType Directory -Path $folder | Out-Null
$csv=Join-Path $folder 'sensors.csv'
Write-Host "Return to the game in 8 seconds. Keep the same view for $Seconds seconds. Output $folder"
Start-Sleep -Seconds 8
$rect=[int[]]::new(4)
$sensor=[Metrics5600]::new()
$old=[ClockWindow5600]::SetThreadDpiAwarenessContext([intptr](-4))
try {
    $timer=[Diagnostics.Stopwatch]::StartNew()
    while($timer.Elapsed.TotalSeconds -lt $Seconds){
        if($game.HasExited -or !(Test-ExternalPower)){throw 'Game closed or AC disconnected. Stopped.'}
        if(![ClockWindow5600]::GetWindowRect($hwnd,$rect)){throw 'Window closed.'}
        $a=$sensor.Sample()
        $q=[Diagnostics.Stopwatch]::GetTimestamp()*1000.0/[Diagnostics.Stopwatch]::Frequency
        $fg=[ClockWindow5600]::GetForegroundWindow() -eq $hwnd
        $cpu=Get-CimInstance Win32_PerfFormattedData_Counters_ProcessorInformation -Filter "Name='_Total'"
        [pscustomobject]@{
            QpcMs=$q; FG=$fg; AC=$true; Width=$rect[2]-$rect[0]; Height=$rect[3]-$rect[1]
            GPU=$a[4]; MHz=$a[5]; MemoryMHz=$a[6]; Temp=$a[7]; Hotspot=$a[8]; GPUW=$a[9]
            CPU_Actual=$cpu.ActualFrequency; CPU_Limit=$cpu.PercentPerformanceLimit
        } | Export-Csv $csv -Append -NoTypeInformation
        Start-Sleep -Milliseconds 700
    }
} finally {
    [void][ClockWindow5600]::SetThreadDpiAwarenessContext($old)
    $sensor.Dispose()
}
$samples=@(Import-Csv $csv)
$result=@(Measure-ClockResidency $samples; Measure-ClockResidency $samples -SkipSeconds 600)
$result | ConvertTo-Json | Set-Content "$folder\clocks.json" -Encoding UTF8
$result | Format-List
if(!$result[0].ValidIntervals){throw 'No valid AC foreground GPU data. Check sensors and window focus.'}
if($result[1].ForegroundSeconds -lt 60){Write-Warning 'Less than 60 s of valid foreground data after minute 10. Do not infer sustained performance.'}
