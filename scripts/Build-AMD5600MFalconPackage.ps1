#Requires -Version 5.1

<#
.SYNOPSIS
    Builds a ready-to-install offline kit from user-supplied source packages.

.DESCRIPTION
    No AMD binaries are distributed with the public release. This script verifies and combines:
      1. the extracted official AMD 26.6.1 WT6A_INF payload;
      2. Project Falcon's exact 5600M INF/CAT;
      3. one verified AMD 22.6.1 / 30.0.21030.1003 compatible kernel.

    The output contains one Falcon driver package, this toolkit, and a full SHA-256 manifest.
    It does not duplicate or retain a complete bananakid rollback package. Existing output
    directories are never overwritten.
#>

[CmdletBinding()]
param(
    [string]$OfficialDriverRoot = '',
    [string]$ProjectFalconRoot = '',
    [string]$CompatibleKernelPath = '',
    [string]$OutputRoot = '',
    [switch]$ValidateSourcesOnly,
    [switch]$VerifyExisting
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$toolkitRoot = Split-Path -Parent $PSScriptRoot
$expected = [ordered]@{
    OfficialInfSHA256   = '5100D774A0FF67E1164D79061B7166D2CDC70C3E3A84A631D16A823707D94652'
    OfficialCatSHA256   = '3DE64004A2B58579267D965AA9B99D15FEF08D00F6CCF2C0FAEF22C219E61BA1'
    OfficialKernelHash  = '79AE113DF4EA446C01FA4F3300501D6E6854CB61A4A0F453BF5A7A4767EB1EB7'
    FalconSourceInfHash = '423CD6BC3A52413707EA65B1D828B046B3E29233C6E0C022D27C37B96EF01620'
    FalconBuiltInfHash  = '44EA13368E6BC1530864DF6EF7A2D061FBEBE391B9756F1E0B638838E9B8218D'
    FalconCatHash       = 'E287AAC386AA4DC3684DB14AB76D94811CC32381B969FF2629618B4AB8A422E1'
    CompatibleKernelHash = 'B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF'
    FalconFiles         = 188
}

function Get-SHA256 {
    param([Parameter(Mandatory)][string]$Path)
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Resolve-OfficialDriverRoot {
    param([Parameter(Mandatory)][string]$Root)

    $resolved = [IO.Path]::GetFullPath($Root)
    if (-not (Test-Path -LiteralPath $resolved -PathType Container)) { throw "Official source does not exist: $resolved" }
    $candidates = @()
    if (Test-Path -LiteralPath (Join-Path $resolved 'u0201163.inf') -PathType Leaf) {
        $candidates += Get-Item -LiteralPath (Join-Path $resolved 'u0201163.inf')
    }
    $candidates += @(Get-ChildItem -LiteralPath $resolved -Recurse -Filter 'u0201163.inf' -File -ErrorAction SilentlyContinue)
    foreach ($inf in @($candidates | Sort-Object FullName -Unique)) {
        $candidateRoot = $inf.Directory.FullName
        $cat = Join-Path $candidateRoot 'u0201163.cat'
        $kernel = Join-Path $candidateRoot 'B026079\amdkmdag.sys'
        if ((Test-Path -LiteralPath $cat -PathType Leaf) -and
            (Test-Path -LiteralPath $kernel -PathType Leaf) -and
            (Get-SHA256 $inf.FullName) -eq $expected.OfficialInfSHA256 -and
            (Get-SHA256 $cat) -eq $expected.OfficialCatSHA256 -and
            (Get-SHA256 $kernel) -eq $expected.OfficialKernelHash) {
            return $candidateRoot
        }
    }
    throw 'Could not find the exact official AMD 26.6.1 WT6A_INF payload.'
}

function Resolve-FalconSource {
    param([Parameter(Mandatory)][string]$Root)

    $resolved = [IO.Path]::GetFullPath($Root)
    $candidateRoots = @(
        $resolved,
        (Join-Path $resolved 'falcon_drivers\AMD-26.6.1_5600M')
    ) | Select-Object -Unique
    foreach ($candidate in $candidateRoots) {
        $inf = Join-Path $candidate 'u0201163.inf'
        $cat = Join-Path $candidate 'u0201163.cat'
        if ((Test-Path -LiteralPath $inf -PathType Leaf) -and
            (Test-Path -LiteralPath $cat -PathType Leaf) -and
            (Get-SHA256 $inf) -eq $expected.FalconSourceInfHash -and
            (Get-SHA256 $cat) -eq $expected.FalconCatHash) {
            return [pscustomobject]@{ Root = $candidate; Inf = $inf; Cat = $cat }
        }
    }
    throw 'Could not find the exact Project Falcon 26.6.1 5600M INF/CAT source.'
}

function Resolve-CompatibleKernel {
    param([Parameter(Mandatory)][string]$RequestedPath)

    $resolved = [IO.Path]::GetFullPath($RequestedPath)
    $candidates = @()
    if (Test-Path -LiteralPath $resolved -PathType Leaf) {
        $candidates += Get-Item -LiteralPath $resolved
    }
    elseif (Test-Path -LiteralPath $resolved -PathType Container) {
        foreach ($relative in @('amdkmdag.sys','Driver\amd64\amdkmdag.sys','B026079\amdkmdag.sys')) {
            $candidate = Join-Path $resolved $relative
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { $candidates += Get-Item -LiteralPath $candidate }
        }
        $candidates += @(Get-ChildItem -LiteralPath $resolved -Recurse -Filter 'amdkmdag.sys' -File -ErrorAction SilentlyContinue)
    }
    else {
        throw "Compatible kernel source does not exist: $resolved"
    }

    foreach ($candidate in @($candidates | Sort-Object FullName -Unique)) {
        if ((Get-SHA256 $candidate.FullName) -eq $expected.CompatibleKernelHash -and
            $candidate.VersionInfo.FileVersion -eq '30.0.21030.1003' -and
            (Get-AuthenticodeSignature -LiteralPath $candidate.FullName).Status -eq 'Valid') {
            return $candidate.FullName
        }
    }
    throw 'Could not find the verified AMD 30.0.21030.1003 compatible kernel.'
}

function Test-OfflineKit {
    param([Parameter(Mandatory)][string]$Root)

    $falcon = Join-Path $Root 'Falcon_Driver_26.6.1'
    $checks = [ordered]@{
        FalconInf = Join-Path $falcon 'u0201163.inf'
        FalconCat = Join-Path $falcon 'u0201163.cat'
        FalconKernel = Join-Path $falcon 'B026079\amdkmdag.sys'
    }
    foreach ($path in $checks.Values) {
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Offline kit is missing: $path" }
    }
    if ((Get-SHA256 $checks.FalconInf) -ne $expected.FalconBuiltInfHash) { throw 'Built Falcon INF hash mismatch.' }
    if ((Get-SHA256 $checks.FalconCat) -ne $expected.FalconCatHash) { throw 'Built Falcon CAT hash mismatch.' }
    if ((Get-SHA256 $checks.FalconKernel) -ne $expected.CompatibleKernelHash) { throw 'Built Falcon kernel hash mismatch.' }
    $falconFileCount = @(Get-ChildItem -LiteralPath $falcon -Recurse -File).Count
    if ($falconFileCount -ne $expected.FalconFiles) {
        throw "Falcon payload contains $falconFileCount files; expected $($expected.FalconFiles)."
    }
    $forbidden = @(Get-ChildItem -LiteralPath $Root -Recurse -File | Where-Object { $_.Extension -in '.pfx','.p12' })
    if ($forbidden.Count -gt 0) { throw 'Offline kit unexpectedly contains a private-key container.' }
    [pscustomobject]@{
        Root = [IO.Path]::GetFullPath($Root)
        FalconFiles = $falconFileCount
        FalconBytes = (Get-ChildItem -LiteralPath $falcon -Recurse -File | Measure-Object Length -Sum).Sum
        KernelSHA256 = Get-SHA256 $checks.FalconKernel
        InfSHA256 = Get-SHA256 $checks.FalconInf
        CatSHA256 = Get-SHA256 $checks.FalconCat
    }
}

if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path (Get-Location) 'AMD5600M-Falcon-26.6.1-OfflineKit'
}
$output = [IO.Path]::GetFullPath($OutputRoot)

if ($VerifyExisting) {
    Test-OfflineKit -Root $output | Format-List
    Write-Host 'Existing offline kit verification passed / 现有离线包验证通过。' -ForegroundColor Green
    return
}

if ([string]::IsNullOrWhiteSpace($OfficialDriverRoot)) { $OfficialDriverRoot = Read-Host 'Official AMD 26.6.1 extracted WT6A_INF or parent path / AMD 官方解压目录' }
if ([string]::IsNullOrWhiteSpace($ProjectFalconRoot)) { $ProjectFalconRoot = Read-Host 'Project Falcon repository path / Project Falcon 仓库目录' }
if ([string]::IsNullOrWhiteSpace($CompatibleKernelPath)) {
    $CompatibleKernelPath = Read-Host 'Compatible amdkmdag.sys path / 兼容内核文件路径'
}

$official = Resolve-OfficialDriverRoot -Root $OfficialDriverRoot
$falconSource = Resolve-FalconSource -Root $ProjectFalconRoot
$compatibleKernel = Resolve-CompatibleKernel -RequestedPath $CompatibleKernelPath
if ($ValidateSourcesOnly) {
    [pscustomobject]@{
        OfficialDriverRoot = $official
        ProjectFalconRoot = $falconSource.Root
        CompatibleKernel = $compatibleKernel
        ExpectedBuiltInfSHA256 = $expected.FalconBuiltInfHash
        CompatibleKernelSHA256 = $expected.CompatibleKernelHash
    } | Format-List
    Write-Host 'All source-package checks passed / 全部来源包验证通过。' -ForegroundColor Green
    return
}
if (Test-Path -LiteralPath $output) { throw "Output already exists; refusing to overwrite: $output" }

Write-Host "Official payload: $official"
Write-Host "Falcon source:   $($falconSource.Root)"
Write-Host "Compatible core: $compatibleKernel"
Write-Host "Output:          $output"

New-Item -ItemType Directory -Path $output | Out-Null
try {
    $falconDestination = Join-Path $output 'Falcon_Driver_26.6.1'
    New-Item -ItemType Directory -Path $falconDestination | Out-Null
    Get-ChildItem -LiteralPath $official -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $falconDestination -Recurse
    }

    # The audited CAT was generated for LF-normalized bytes. Preserve the exact byte-level form.
    $ansi = [Text.Encoding]::GetEncoding(1252)
    $sourceInfText = $ansi.GetString([IO.File]::ReadAllBytes($falconSource.Inf)).Replace("`r`n", "`n")
    [IO.File]::WriteAllBytes((Join-Path $falconDestination 'u0201163.inf'), $ansi.GetBytes($sourceInfText))
    Copy-Item -LiteralPath $falconSource.Cat -Destination (Join-Path $falconDestination 'u0201163.cat') -Force
    Copy-Item -LiteralPath $compatibleKernel -Destination (Join-Path $falconDestination 'B026079\amdkmdag.sys') -Force

    foreach ($file in @('Install-AMD5600MFalcon2661.ps1','README.md','README.zh-CN.md','START.cmd','START-GUI.cmd','BUILD-PACKAGE.cmd','LICENSE','NOTICE.md')) {
        $source = Join-Path $toolkitRoot $file
        if (Test-Path -LiteralPath $source -PathType Leaf) { Copy-Item -LiteralPath $source -Destination $output }
    }
    foreach ($directory in @('scripts','docs','config')) {
        $source = Join-Path $toolkitRoot $directory
        if (Test-Path -LiteralPath $source -PathType Container) { Copy-Item -LiteralPath $source -Destination (Join-Path $output $directory) -Recurse }
    }

    $validation = Test-OfflineKit -Root $output
    $manifestFiles = @(Get-ChildItem -LiteralPath $output -Recurse -File | ForEach-Object {
        [pscustomobject]@{
            Path = $_.FullName.Substring($output.Length).TrimStart('\')
            Length = $_.Length
            SHA256 = Get-SHA256 $_.FullName
        }
    })
    [pscustomobject]@{
        SchemaVersion = 1
        CreatedAt = (Get-Date).ToString('o')
        HardwareId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
        FalconVersion = '26.6.1 / 32.0.21043.12001'
        KernelVersion = '30.0.21030.1003'
        Validation = $validation
        Files = $manifestFiles
    } | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $output 'KIT-MANIFEST.json') -Encoding UTF8
}
catch {
    Write-Warning "Build stopped: $($_.Exception.Message)"
    Write-Warning "The incomplete directory was preserved for inspection: $output"
    throw
}

Write-Host ''
Write-Host 'Ready-to-install offline kit created / 可安装离线包已创建：' -ForegroundColor Green
Write-Host $output
Write-Host 'Open START.cmd. Installation still requires a one-time F7 boot session.' -ForegroundColor Yellow
