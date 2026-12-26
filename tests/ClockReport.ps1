#Requires -Version 5.1
$ErrorActionPreference='Stop'
. "$PSScriptRoot\..\kits\r64-26.12.1\template\Tools\ClockReport.ps1"
function New-TestSample($ms,$mhz,$gpu=99,$fg='True',$ac='True',$width=1600){
    [pscustomobject]@{QpcMs=$ms;MHz=$mhz;GPU=$gpu;FG=$fg;AC=$ac;Width=$width;Height=900}
}
$rows=@(
    New-TestSample 0 1100
    New-TestSample 1000 1000 70
    New-TestSample 3000 995
    New-TestSample 4100 1100 99 False
    New-TestSample 5100 1200 99 True False
    New-TestSample 6100 1200
    New-TestSample 7100 900 90 True True 3072
    New-TestSample 601000 600
    New-TestSample 602000 1100
    New-TestSample 603000 ''
)
$result=Measure-ClockResidency $rows
if($result.ValidIntervals -ne 3 -or $result.ForegroundSeconds -ne 4 -or $result.Above1000Pct -ne 25 -or
   $result.BusySeconds -ne 2 -or $result.BusyAbove1000Pct -ne 50 -or $result.MedianMHz -ne 1000){throw 'Interval handling failed'}
$warm=Measure-ClockResidency $rows -SkipSeconds 600
if($warm.Above1000Pct -ne 0 -or $warm.ForegroundSeconds -ne 1 -or $warm.MedianMHz -ne 600){throw 'Warm data failed'}
$empty=Measure-ClockResidency $rows -SkipSeconds 900
if($null -ne $empty.Above1000Pct -or $null -ne $empty.MinimumMHz){throw 'Missing data reported as a number'}
Write-Output 'Clock report tests passed.'
