#Requires -Version 5.1
# Only exercise the policy and snapshot code against a temporary HKCU key.
. (Join-Path $PSScriptRoot '..\kits\r64-26.11.2\template\Tools\ReBAR.ps1')

function Assert-Rejection([scriptblock]$Run, [string]$Message) {
    try { & $Run | Out-Null } catch {
        if ($_.Exception.Message -like $Message) { return }
        throw
    }
    throw "Missing expected failure: $Message"
}

$testPath = 'Software\AMD5600M-Test-' + [guid]::NewGuid().ToString('N')
$key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($testPath)
try {
    $key.SetValue('KMD_RebarControlMode', 0, 'DWord')
    $key.SetValue('OtherSetting', 99, 'DWord')
    Assert-Rejection { Invoke-RebarAction $key Enable 'GPU1' 258MB 100 } '*large GPU memory range*'
    if ($key.ValueCount -ne 2) { throw 'Unexpected writes for a small BAR.' }
    Invoke-RebarAction $key Enable 'GPU1' 8GB 100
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
    $key.SetValue('KMD_RebarControlSupport', 'unexpected', 'String')
    Assert-Rejection { Invoke-RebarAction $key Enable 'GPU1' 8GB 300 } '*Expected DWORD*'
    Write-Host 'ReBAR policy and rollback checks passed.'
} finally {
    $key.Dispose()
    [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey($testPath)
}
