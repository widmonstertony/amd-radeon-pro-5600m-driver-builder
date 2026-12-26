#Requires -Version 5.1
function Measure-ClockResidency {
    param([Parameter(Mandatory)][object[]]$Samples,[double]$SkipSeconds=0)
    if($Samples.Count -lt 2){throw 'Need at least two timestamped samples.'}
    $start=[double]$Samples[0].QpcMs+1000*$SkipSeconds
    $total=0.0
    $above=0.0
    $busy=0.0
    $busyAbove=0.0
    $pairs=0
    $clocks=@(for($i=1;$i -lt $Samples.Count;$i++){
        $a=$Samples[$i-1]
        $b=$Samples[$i]
        $dt=[double]$b.QpcMs-[double]$a.QpcMs
        if($dt -le 0 -or $dt -gt 2500 -or [double]$a.QpcMs -lt $start){continue}
        if($a.AC -ne 'True' -or $b.AC -ne 'True' -or $a.FG -ne 'True' -or $b.FG -ne 'True'){continue}
        if($a.Width -ne $b.Width -or $a.Height -ne $b.Height -or [int]$a.Width -le 0){continue}
        if("$($a.MHz)" -notmatch '^\d+$' -or "$($b.MHz)" -notmatch '^\d+$'){continue}
        $pairs++
        $total+=$dt
        if([int]$a.MHz -gt 1000){$above+=$dt}
        if([double]$a.GPU -ge 90){
            $busy+=$dt
            if([int]$a.MHz -gt 1000){$busyAbove+=$dt}
        }
        [int]$a.MHz
    })
    $clocks=@($clocks | Sort-Object)
    [pscustomobject]@{
        SkipSeconds=$SkipSeconds
        ValidIntervals=$pairs
        ForegroundSeconds=[math]::Round($total/1000,2)
        Above1000Pct=if($total){[math]::Round(100*$above/$total,2)}else{$null}
        BusySeconds=[math]::Round($busy/1000,2)
        BusyAbove1000Pct=if($busy){[math]::Round(100*$busyAbove/$busy,2)}else{$null}
        MedianMHz=if($pairs){($clocks[[math]::Floor(($pairs-1)/2)]+$clocks[[math]::Floor($pairs/2)])/2}else{$null}
        MinimumMHz=if($pairs){$clocks[0]}else{$null}
    }
}
