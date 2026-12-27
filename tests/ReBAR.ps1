#Requires -Version 5.1
# Decode synthetic memory descriptors and use only an isolated HKCU key for writes.
. (Join-Path $PSScriptRoot '..\kits\r64-26.11.2\template\Tools\ReBAR.ps1')

function Assert-Rejection([scriptblock]$Run, [string]$Message) {
    try { & $Run | Out-Null } catch {
        if ($_.Exception.Message -like $Message) { return }
        throw
    }
    throw "Missing expected failure: $Message"
}

$files = @('26.11.2','26.12.1') | ForEach-Object {
    (Get-FileHash (Join-Path $PSScriptRoot "..\kits\r64-$_\template\Tools\ReBAR.ps1")).Hash
}
if ($files[0] -ne $files[1]) { throw 'Kits must ship the same standalone detector.' }
Initialize-RebarReader
function New-MemoryFixture([uint32]$Kind, [uint64]$Start, [uint64]$End) {
    $data = [byte[]]::new(32)
    [BitConverter]::GetBytes($Start).CopyTo($data,8)
    [BitConverter]::GetBytes($End).CopyTo($data,16)
    [R64Memory.Reader]::Decode($Kind,$data)
}
# Issue #5. The 8 GiB allocation ends immediately before a separate 2 MiB region.
$large = New-MemoryFixture 7 0x4000000000 0x41FFFFFFFF
$extra = New-MemoryFixture 1 0x4200000000 0x42001FFFFF
$small = New-MemoryFixture 1 0x10000000 0x1FFFFFFF
$adjacent = New-MemoryFixture 1 0x20000000 0x201FFFFF
if ((Get-LargestAllocatedRange @($extra,$large)) -ne 8GB -or $extra.Bytes -ne 2MB) { throw 'Large mapping lost' }
if ((Get-LargestAllocatedRange @($small,$adjacent)) -ne 256MB) { throw 'Ordinary allocations merged' }
if ((New-MemoryFixture 1 0 536870911).Bytes -ne 512MB) { throw 'Inclusive endpoint lost' }
if ($null -ne (New-MemoryFixture 2 0 536870911)) { throw 'Non-memory resource accepted' }
Assert-Rejection { [R64Memory.Reader]::Decode(7,[byte[]]::new(20)) } '*Short memory descriptor*'
Assert-Rejection { New-MemoryFixture 7 100 99 } '*Reversed memory range*'
Assert-Rejection { Get-LargestAllocatedRange @() } '*No allocated GPU memory*'
$testPath = 'Software\AMD5600M-Test-' + [guid]::NewGuid().ToString('N')
$key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($testPath)
try {
    $key.SetValue('KMD_RebarControlMode', 0, 'DWord')
    $key.SetValue('OtherSetting', 99, 'DWord')
    Assert-Rejection { Invoke-RebarAction $key Enable 'GPU1' 258MB 100 } '*large GPU memory range*'
    if ($key.ValueCount -ne 2) { throw 'Unexpected writes for a small BAR.' }
    Invoke-RebarAction $key Check 'GPU1' $large.Bytes 100 | Out-Null
    if ($key.ValueCount -ne 2) { throw 'Check modified the registry.' }
    Invoke-RebarAction $key Enable 'GPU1' $large.Bytes 100
    foreach ($name in $names) {
        if ($key.GetValue($name) -ne 1 -or $key.GetValueKind($name) -ne 'DWord') { throw "Bad override: $name" }
    }
    Assert-Rejection { Invoke-RebarAction $key Enable 'GPU1' 8GB 100 } '*already recorded*'
    Assert-Rejection { Invoke-RebarAction $key Restore 'GPU2' 0 0 } '*different device*'
    Invoke-RebarAction $key Check 'GPU1' 8GB 200 | Out-Null
    $key.SetValue('KMD_RebarControlMode', 0, 'DWord')
    Assert-Rejection { Invoke-RebarAction $key Check 'GPU1' 8GB 200 } '*KMD_RebarControlMode did not persist*'
    Invoke-RebarAction $key Restore 'GPU1' 0 0
    if ($key.ValueCount -ne 2 -or $key.GetValue('KMD_RebarControlMode') -ne 0 -or $key.GetValue('OtherSetting') -ne 99) {
        throw 'Restore did not preserve absent, zero and unrelated values.'
    }
    # Issue #5 after the detector update. Keep old three-value backups restorable.
    $key.SetValue('KMD_RebarControlSupport', 1, 'DWord')
    $key.SetValue('KMD_EnableReBarForLegacyASIC', 1, 'DWord')
    $key.SetValue('DisableWorkstation', 1, 'DWord')
    Assert-Rejection { Invoke-RebarAction $key TestSAM 'GPU1' 8GB 200 Disabled } '*already set*'
    $key.DeleteValue('DisableWorkstation')
    Assert-Rejection { Invoke-RebarAction $key TestSAM 'GPU1' 256MB 200 Disabled } '*large GPU memory*'
    Assert-Rejection { Invoke-RebarAction $key TestSAM 'GPU1' 4GB 200 Disabled } '*8 GiB*'
    Assert-Rejection { Invoke-RebarAction $key TestSAM 'GPU1' 8GB 200 Enabled } '*already reports SAM enabled*'
    $key.SetValue('KMD_RebarControlSupport', 0, 'DWord')
    Assert-Rejection { Invoke-RebarAction $key TestSAM 'GPU1' 8GB 200 Disabled } '*1/1/0*'
    $key.SetValue('KMD_RebarControlSupport', 1, 'DWord')
    if ($key.ValueCount -ne 4) { throw 'Rejected trial left a backup or profile.' }
    Invoke-RebarAction $key TestSAM 'GPU1' 8GB 200 Disabled
    if ($key.GetValue('DisableWorkstation') -ne 1 -or $key.GetValue('KMD_RebarControlMode') -ne 1) { throw 'Trial values missing' }
    Assert-Rejection { Invoke-RebarAction $key TestSAM 'GPU1' 8GB 200 Disabled } '*already recorded*'
    Assert-Rejection { Invoke-RebarAction $key Check 'GPU1' 8GB 300 Disabled } '*AMD reports SAM Disabled*'
    Assert-Rejection { Invoke-RebarAction $key Check 'GPU1' 8GB 300 Unsupported } '*AMD reports SAM Unsupported*'
    $key.SetValue('KMD_RebarControlMode', 0, 'DWord')
    Assert-Rejection { Invoke-RebarAction $key Check 'GPU1' 8GB 300 Disabled } '*did not persist*'
    Invoke-RebarAction $key Check 'GPU1' 8GB 300 Enabled | Out-Null
    Invoke-RebarAction $key Restore 'GPU1' 0 0
    if ($key.ValueCount -ne 4 -or $null -ne $key.GetValue('DisableWorkstation') -or $key.GetValue('KMD_RebarControlMode') -ne 0) {
        throw 'Trial failed to restore the original state'
    }
    $key.SetValue('DisableWorkstation', 0, 'DWord')
    Invoke-RebarAction $key TestSAM 'GPU1' 8GB 300 Disabled
    Invoke-RebarAction $key Restore 'GPU1' 0 0
    if ($key.GetValue('DisableWorkstation') -ne 0) { throw 'Original workstation value lost' }
    $legacy = @{Device='GPU1'; Boot=100; Values=(Read-RebarValues $key)} | ConvertTo-Json -Compress
    $key.SetValue($backupName,$legacy,'String')
    $key.SetValue('DisableWorkstation',1,'DWord')
    Invoke-RebarAction $key Restore 'GPU1' 0 0
    if ($key.GetValue('DisableWorkstation') -ne 1) { throw 'Legacy restore changed unrelated setting' }
    $key.SetValue('KMD_RebarControlSupport', 'unexpected', 'String')
    Assert-Rejection { Invoke-RebarAction $key Enable 'GPU1' 8GB 300 } '*Expected DWORD*'
    Write-Host 'ReBAR policy and rollback checks passed.'
} finally {
    $key.Dispose()
    [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey($testPath)
}
