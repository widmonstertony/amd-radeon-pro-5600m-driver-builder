#Requires -Version 5.1
param([ValidateSet('Check','Default','Restore')][string]$Action='Check')
$ErrorActionPreference='Stop'
if(![Environment]::Is64BitProcess){throw 'Use x64 PowerShell'}
$root=Split-Path $PSScriptRoot
$state=Join-Path $root State
New-Item -ItemType Directory -Force -Path $state | Out-Null
if(!('Hardware5600' -as [type])){Add-Type -Path "$PSScriptRoot\Hardware.cs"}
$id='PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
$g=@(Get-CimInstance Win32_PnPEntity -Filter "PNPClass='Display' AND Present=True" | Where-Object {$id -in $_.HardwareID})
if($g.Count -ne 1){throw 'Need one Apple 5600M REV_41'}
$device=$g[0].DeviceID
$driver=(Get-PnpDeviceProperty -InstanceId $device -KeyName DEVPKEY_Device_Driver).Data
if($driver -notmatch '^\{4d36e968-e325-11ce-bfc1-08002be10318\}\\\d{4}$'){throw 'Unexpected display class key'}
$path="SYSTEM\CurrentControlSet\Control\Class\$driver"
$name='KMD_MPOSupport'
$inf=(Get-ItemProperty -LiteralPath "HKLM:\$path" -Name InfPath).InfPath
if($inf -notmatch '^oem\d+\.inf$'){throw 'Invalid OEM INF'}
$hash=(Get-FileHash -LiteralPath "$env:windir\INF\$inf").Hash
if($hash -notin @('9263E683C2FEA3A196A88B4FE128D9E705F92974340DB540C54982A0DBAEA59D','E59FC0A35BF6D431E6735B7F37683C653E148911B8769A290D29977A63A8E2DF')){throw 'Unexpected INF'}
$backup=Join-Path $state "MPO-$hash.json"
$boot=(Get-CimInstance Win32_OperatingSystem).LastBootUpTime.ToUniversalTime().Ticks
$key=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($path,($Action -ne 'Check'))
if(!$key){throw 'Registry key unavailable'}
try {
 if($key.GetValue('InfPath') -ne $inf){throw 'Driver changed'}
 $old=$key.GetValue($name)
 if($null -ne $old -and $key.GetValueKind($name) -ne 'DWord'){throw 'Unexpected MPO type'}
 if($Action -ne 'Restore'){
    $dx=[Hardware5600]::Display()
    $bar=[Hardware5600]::Largest($device)
    $globalMode=(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' -ErrorAction SilentlyContinue).OverlayTestMode
    $tdr=Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers'
    $data=[ordered]@{Date=[datetime]::UtcNow.ToString('o');Boot=$boot;Device=$device;Key=$driver;Inf=$inf;Hash=$hash;Bundle=$key.GetValue('RadeonSoftwareVersion');MPO=$old;Output='DXGI adapter 0 / output 0';HardwareComposition=$dx[0];Overlays=$dx[1];GlobalOverride=$globalMode;LargestMiB=$bar/1MB;TdrDelay=$tdr.TdrDelay;TdrDdiDelay=$tdr.TdrDdiDelay}
    $json=$data|ConvertTo-Json
    $json | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $state ("Result-"+(Get-Date -Format 'yyyyMMdd-HHmmssfff')+'.json'))
    $json
 }
 if($Action -eq 'Check'){
    if(Test-Path -LiteralPath $backup){
       $first=Get-Content -LiteralPath $backup -Raw | ConvertFrom-Json
       if($first.Boot -ge $boot){Write-Warning 'Restart normally before comparing.'}
       else {Write-Host "Before: flags $($first.HardwareComposition), overlays $($first.Overlays). Now: flags $($dx[0]), overlays $($dx[1])."}
    }
    return
 }
 if($Action -eq 'Default'){
    if($null -eq $old){Write-Host 'Default policy already selected';return}
    if($old -ne 0 -or $g[0].ConfigManagerErrorCode -ne 0){throw 'Expected disabled MPO and healthy device'}
    if(Test-Path -LiteralPath $backup){throw 'Backup exists. Restore first.'}
    $json | Out-File -LiteralPath $backup -Encoding utf8 -NoClobber
    if((Get-Content -LiteralPath $backup -Raw|ConvertFrom-Json).Hash -ne $hash){throw 'Backup verification failed'}
    $key.DeleteValue($name)
    $key.Flush()
    if($null -ne $key.GetValue($name)){throw 'Failed to remove override'}
 }else{
    $saved=Get-Content -LiteralPath $backup -Raw|ConvertFrom-Json
    if($saved.Device -ne $device -or $saved.Key -ne $driver -or $saved.Hash -ne $hash -or $saved.MPO -ne 0 -or $null -eq $saved.MPO){throw 'Backup mismatch'}
    $key.SetValue($name,0,'DWord')
    $key.Flush()
    if($key.GetValue($name) -ne 0){throw 'Restore failed'}
    Move-Item -LiteralPath $backup -Destination ($backup+'.restored-'+(Get-Date -Format 'yyyyMMdd-HHmmssfff'))
 }
 Write-Host 'Saved. Restart normally, then run MPO-CHECK. No automatic restart.'
} finally {$key.Dispose()}
