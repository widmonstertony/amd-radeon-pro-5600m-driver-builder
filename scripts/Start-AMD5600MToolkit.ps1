#Requires -Version 5.1

[CmdletBinding()]
param(
    [ValidateSet('Menu','Validate','Deploy','Verify','Rollback','Security','HvciStatus','Build')]
    [string]$Action = 'Menu'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$toolkitRoot = Split-Path -Parent $PSScriptRoot
$installer = Join-Path $toolkitRoot 'Install-AMD5600MFalcon2661.ps1'
$falconRoot = Join-Path $toolkitRoot 'Falcon_Driver_26.6.1'
$baselineRoot = Join-Path $toolkitRoot 'Bananakid_24.12.1'

function Invoke-Build {
    $official = Read-Host 'Official AMD 26.6.1 extracted path / AMD 官方解压目录'
    $falcon = Read-Host 'Project Falcon repository path / Project Falcon 仓库目录'
    $baseline = Read-Host 'bananakid 24.12.1 package path / bananakid 包目录'
    $output = Read-Host 'New output directory / 新离线包输出目录'
    & (Join-Path $PSScriptRoot 'Build-AMD5600MFalconPackage.ps1') `
        -OfficialDriverRoot $official -ProjectFalconRoot $falcon `
        -BananakidRoot $baseline -OutputRoot $output
}

function Test-PayloadPresent {
    (Test-Path -LiteralPath (Join-Path $falconRoot 'u0201163.inf') -PathType Leaf) -and
    (Test-Path -LiteralPath (Join-Path $baselineRoot 'Driver\amdgpu.inf') -PathType Leaf)
}

function Invoke-ToolkitAction {
    param([Parameter(Mandatory)][string]$Selected)

    if ($Selected -eq 'Build') { Invoke-Build; return }
    if ($Selected -eq 'Security') { & (Join-Path $PSScriptRoot 'Test-AMD5600MSecurity.ps1'); return }
    if ($Selected -eq 'HvciStatus') { & (Join-Path $PSScriptRoot 'Set-AMD5600MMemoryIntegrity.ps1') -Action Status; return }
    if (-not (Test-PayloadPresent)) {
        throw 'Driver payload is absent. Run BUILD-PACKAGE.cmd first / 未找到驱动负载，请先运行 BUILD-PACKAGE.cmd。'
    }
    $arguments = @('-DriverRoot',$falconRoot,'-BananakidRoot',$baselineRoot)
    switch ($Selected) {
        'Validate' { & $installer @arguments }
        'Deploy'   { & $installer @arguments -Deploy }
        'Verify'   { & $installer @arguments -Verify }
        'Rollback' { & $installer @arguments -Rollback }
        default    { throw "Unknown action: $Selected" }
    }
}

if ($Action -ne 'Menu') {
    Invoke-ToolkitAction -Selected $Action
    return
}

while ($true) {
    Write-Host ''
    Write-Host 'AMD Radeon Pro 5600M Falcon 26.6.1 Toolkit' -ForegroundColor Cyan
    Write-Host '1  Validate package / 验证驱动包'
    Write-Host '2  Deploy driver / 安装驱动（需要管理员和本次 F7 启动）'
    Write-Host '3  Verify after reboot / 重启后验证'
    Write-Host '4  Roll back / 回退到 bananakid 基准'
    Write-Host '5  Security audit / 安全审计'
    Write-Host '6  HVCI status / 内存完整性状态'
    Write-Host '7  Build offline kit / 从本地来源构建离线包'
    Write-Host 'Q  Quit / 退出'
    $choice = (Read-Host 'Choose / 请选择').Trim().ToUpperInvariant()
    $selected = switch ($choice) {
        '1' { 'Validate' }
        '2' { 'Deploy' }
        '3' { 'Verify' }
        '4' { 'Rollback' }
        '5' { 'Security' }
        '6' { 'HvciStatus' }
        '7' { 'Build' }
        'Q' { return }
        default { Write-Warning 'Invalid selection / 选择无效'; continue }
    }
    try { Invoke-ToolkitAction -Selected $selected }
    catch { Write-Error $_; return }
}
