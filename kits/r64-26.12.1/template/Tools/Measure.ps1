#Requires -Version 5.1
param([ValidatePattern('^[\w.-]+\.exe$')][string]$Game='b1-Win64-Shipping.exe',[ValidateRange(2,600)][int]$Seconds=60,[int]$Delay=8)
$ErrorActionPreference='Stop'
$exe=Join-Path $PSScriptRoot 'PresentMon-2.6.1-x64.exe'
if((Get-FileHash $exe).Hash -ne '809C339627136CB618B1C702A330045614D90BED42A9A4C74F0D817D8142845A'){throw 'PresentMon hash mismatch'}
$folder=Join-Path (Split-Path $PSScriptRoot) ('State\Capture-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
New-Item -ItemType Directory -Path $folder|Out-Null
& "$PSScriptRoot\MPO.ps1" -Action Check |Out-File "$folder\display.json" -Encoding utf8
Add-Type -Path "$PSScriptRoot\Metrics.cs"
$sensor=$null
try{$sensor=[Metrics5600]::new()}catch{Write-Warning "ADLX unavailable: $_"}
try {
  Write-Host "Return to $Game. Recording $Seconds seconds after $Delay seconds. Output: $folder"
  Start-Sleep -Seconds $Delay
  $frames=Join-Path $folder 'frames.csv'
  $cmd='--process_name {0} --timed {1} --terminate_after_timed --no_track_input --no_console_stats --session_name R64_{2} --output_file "{3}" --qpc_time_ms' -f $Game,$Seconds,$PID,$frames
  $p=Start-Process -FilePath $exe -ArgumentList $cmd -WindowStyle Hidden -PassThru -RedirectStandardError "$folder\PresentMon.log"
  $null=$p.Handle
  $t=[Diagnostics.Stopwatch]::StartNew()
  while(!$p.HasExited -and $t.Elapsed.TotalSeconds -lt ($Seconds+1)){
    if($sensor){
      $a=$sensor.Sample()
      [pscustomobject]@{QpcMs=([Diagnostics.Stopwatch]::GetTimestamp()*1000.0/[Diagnostics.Stopwatch]::Frequency);LocalTime=(Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff');ElapsedMs=$t.ElapsedMilliseconds;GPUPercent=$a[4];MHz=$a[5];MemoryMHz=$a[6];TempC=$a[7];HotspotC=$a[8];GPUWatts=$a[9];BoardWatts=$a[10];VRAM_MB=$a[12]} | Export-Csv -Path "$folder\gpu.csv" -NoTypeInformation -Append
    }
    Start-Sleep -Milliseconds 500
  }
  if(!$p.WaitForExit(15000)){throw "PresentMon timed out. See $folder\PresentMon.log"}
  $p.WaitForExit()
  if($null -ne $p.ExitCode -and $p.ExitCode -ne 0){throw "PresentMon exit $($p.ExitCode). See $folder\PresentMon.log"}
  if(!(Test-Path $frames)){throw "No frames for $Game. Check game process and run as administrator."}
  $r=@(Import-Csv $frames)
  if($r.Count -lt 2){throw "No frame sample for $Game"}
  $r=($r|Group-Object ProcessID,SwapChainAddress|Sort-Object Count -Descending|Select-Object -First 1).Group
  if($r[0].PSObject.Properties.Name -contains 'MsGPUBusy'){
    $r=@($r|Select-Object PresentMode,@{n='GPUBusy';e={$_.MsGPUBusy}},@{n='GPUWait';e={$_.MsGPUWait}},@{n='DisplayedTime';e={$_.MsBetweenDisplayChange}})
  }
  function Percentile($field,$q){
    $values=@($r|Where-Object {$_.$field -match '^[\d.]+$'}|ForEach-Object {[double]$_.$field}|Sort-Object)
    if($values.Count){return [double]$values[[math]::Floor(($values.Count-1)*$q)]}
    return $null
  }
  $displayed=@($r|Where-Object {$_.DisplayedTime -match '^[\d.]+$' -and [double]$_.DisplayedTime -gt 0})
  if(!$displayed.Count){throw 'Missing display timing. Check the PresentMon CSV.'}
  $ms=($displayed|Measure-Object DisplayedTime -Sum).Sum
  [ordered]@{Game=$Game;Samples=$r.Count;DisplayedFPS=if($ms -gt 0){[math]::Round(1000*$displayed.Count/$ms,2)};BusyMedianMs=Percentile GPUBusy .5;WaitMedianMs=Percentile GPUWait .5;DisplayP99Ms=Percentile DisplayedTime .99;Modes=@($r|Group-Object PresentMode|Select-Object Count,Name)}|ConvertTo-Json -Depth 4|Tee-Object -FilePath "$folder\summary.json"
} finally {if($sensor){$sensor.Dispose()}}
