#Requires -Version 5.1

<#
.SYNOPSIS
    Downloads audited upstream sources and builds one installable Radeon Pro 5600M package.

.DESCRIPTION
    The public toolkit does not redistribute AMD driver binaries. After explicit AMD EULA
    acceptance, this script downloads AMD 26.6.1 directly from AMD, downloads the audited
    Project Falcon commit, extracts its 13 MB compatible-kernel archive, verifies exact hashes,
    and creates a single ready-to-install package. No complete bananakid package is downloaded,
    copied, or retained.
#>

[CmdletBinding()]
param(
    [string]$Workspace = '',
    [string]$OutputRoot = '',
    [string]$OfficialInstallerPath = '',
    [string]$ProjectFalconRoot = '',
    [string]$CompatibleKernelPath = '',
    [switch]$AcceptAmdEula,
    [switch]$DownloadMissing,
    [switch]$CleanupSources
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$toolkitRoot = Split-Path -Parent $PSScriptRoot
$source = [ordered]@{
    AmdUrl = 'https://drivers.amd.com/drivers/whql-amd-software-adrenalin-edition-26.6.1-win11-c.exe'
    AmdReleaseNotes = 'https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-6-1.html'
    AmdFile = 'whql-amd-software-adrenalin-edition-26.6.1-win11-c.exe'
    AmdSHA256 = 'B4B4546876A3799121A2E16A469F0C70E10D9AFB8BC7C2168488DFCD74726E6B'
    FalconCommit = 'baaa80babb28dd2ac4d90e84796429e9d4ec2cdb'
    FalconUrl = 'https://github.com/icywire/project-falcon/archive/baaa80babb28dd2ac4d90e84796429e9d4ec2cdb.zip'
    SevenZipUrl = 'https://github.com/ip7z/7zip/releases/download/26.02/7zr.exe'
    SevenZipSHA256 = '56B8CC9F4971CEF253644FAFE54063ED7FDCA551D4DEE0F8C6BAA81B855ACD72'
    KernelArchive = 'amdkmdag_30.0.21030.1003.sys.xz'
    KernelSHA256 = 'B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF'
}

function Write-Phase {
    param([string]$Text)
    Write-Host ''
    Write-Host ("==== {0} ====" -f $Text) -ForegroundColor Cyan
}

function Get-SHA256 {
    param([Parameter(Mandatory)][string]$Path)
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Assert-FileHash {
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][string]$Expected)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "File missing: $Path" }
    $actual = Get-SHA256 -Path $Path
    if ($actual -ne $Expected) { throw "SHA-256 mismatch: $Path`nExpected: $Expected`nActual:   $actual" }
}

function Invoke-VerifiedDownload {
    param(
        [Parameter(Mandatory)][string]$Uri,
        [Parameter(Mandatory)][string]$Destination,
        [Parameter(Mandatory)][string]$ExpectedSHA256
    )

    if (Test-Path -LiteralPath $Destination -PathType Leaf) {
        if ((Get-SHA256 -Path $Destination) -eq $ExpectedSHA256) {
            Write-Host "Already downloaded and verified / 已下载并验证：$Destination"
            return
        }
        throw "Existing download has an unexpected hash; remove it manually: $Destination"
    }
    if (-not $DownloadMissing) { throw "Download required but -DownloadMissing was not supplied: $Uri" }

    $parent = Split-Path -Parent $Destination
    New-Item -ItemType Directory -Path $parent -Force | Out-Null
    $partial = "$Destination.partial"
    if (Test-Path -LiteralPath $partial -PathType Leaf) { Remove-Item -LiteralPath $partial -Force }
    Write-Host "Downloading / 正在下载：$Uri"
    try {
        $downloaded = $false
        if (Get-Command Start-BitsTransfer -ErrorAction SilentlyContinue) {
            try {
                Start-BitsTransfer -Source $Uri -Destination $partial -DisplayName 'AMD Radeon Pro 5600M Toolkit'
                $downloaded = $true
            }
            catch {
                Write-Warning "BITS download failed; retrying with HTTPS / BITS 失败，改用 HTTPS 重试：$($_.Exception.Message)"
                if (Test-Path -LiteralPath $partial -PathType Leaf) { Remove-Item -LiteralPath $partial -Force }
            }
        }
        if (-not $downloaded) {
            Invoke-WebRequest -UseBasicParsing -Uri $Uri -Headers @{ Referer = $source.AmdReleaseNotes } -OutFile $partial
        }
        Assert-FileHash -Path $partial -Expected $ExpectedSHA256
        Move-Item -LiteralPath $partial -Destination $Destination
    }
    catch {
        if (Test-Path -LiteralPath $partial -PathType Leaf) { Remove-Item -LiteralPath $partial -Force }
        throw
    }
    Write-Host "Download verified / 下载验证通过：$Destination" -ForegroundColor Green
}

if ([string]::IsNullOrWhiteSpace($Workspace)) {
    $profilePath = [Environment]::GetEnvironmentVariable('USERPROFILE')
    if ([string]::IsNullOrWhiteSpace($profilePath)) { $profilePath = [Environment]::GetFolderPath('Personal') | Split-Path -Parent }
    $Workspace = Join-Path $profilePath 'Downloads\AMD5600M-Falcon-26.6.1'
}
$workspaceFull = [IO.Path]::GetFullPath($Workspace)
if ([string]::IsNullOrWhiteSpace($OutputRoot)) { $OutputRoot = Join-Path $workspaceFull 'AMD5600M-Falcon-26.6.1-Ready' }
$outputFull = [IO.Path]::GetFullPath($OutputRoot)
$downloads = Join-Path $workspaceFull 'Downloads'
$sources = Join-Path $workspaceFull 'Sources'
$toolsDirectory = Join-Path $workspaceFull 'Tools'
New-Item -ItemType Directory -Path $workspaceFull -Force | Out-Null

Write-Host "Workspace / 工作目录：$workspaceFull"
Write-Host "Output / 最终单包：$outputFull"

$builder = Join-Path $PSScriptRoot 'Build-AMD5600MFalconPackage.ps1'
if (Test-Path -LiteralPath (Join-Path $outputFull 'KIT-MANIFEST.json') -PathType Leaf) {
    Write-Host 'A ready package already exists; verifying instead of rebuilding / 已有单包，执行验证而不重复构建。'
    & $builder -OutputRoot $outputFull -VerifyExisting
    if (-not $?) { throw 'Existing package verification returned an error.' }
    return
}

Write-Phase '1/4 AMD 26.6.1 source / AMD 26.6.1 来源'
if ([string]::IsNullOrWhiteSpace($OfficialInstallerPath)) {
    if (-not $AcceptAmdEula) {
        throw "AMD download requires -AcceptAmdEula. Read first: $($source.AmdReleaseNotes)"
    }
    $OfficialInstallerPath = Join-Path $downloads $source.AmdFile
    Invoke-VerifiedDownload -Uri $source.AmdUrl -Destination $OfficialInstallerPath -ExpectedSHA256 $source.AmdSHA256
}
else {
    $OfficialInstallerPath = [IO.Path]::GetFullPath($OfficialInstallerPath)
    Assert-FileHash -Path $OfficialInstallerPath -Expected $source.AmdSHA256
}

$officialRoot = Join-Path $sources 'Official_26.6.1'
$officialInf = Join-Path $officialRoot 'u0201163.inf'
if (-not (Test-Path -LiteralPath $officialInf -PathType Leaf)) {
    if (Test-Path -LiteralPath $officialRoot) { throw "Incomplete official extraction already exists; remove it manually: $officialRoot" }
    New-Item -ItemType Directory -Path $officialRoot -Force | Out-Null
    Write-Host 'Extracting only Display2\WT6A_INF / 仅提取显示驱动负载……'
    & tar.exe -xf $OfficialInstallerPath -C $officialRoot --strip-components 4 'Packages/Drivers/Display2/WT6A_INF'
    if ($LASTEXITCODE -ne 0) { throw "tar.exe failed to extract AMD source, exit code $LASTEXITCODE" }
}

Write-Phase '2/4 Project Falcon source and compatible kernel / Falcon 来源与兼容内核'
if ([string]::IsNullOrWhiteSpace($ProjectFalconRoot)) {
    $falconZip = Join-Path $downloads ("project-falcon-{0}.zip" -f $source.FalconCommit)
    $falconExtract = Join-Path $sources ("project-falcon-{0}" -f $source.FalconCommit)
    if (-not (Test-Path -LiteralPath $falconZip -PathType Leaf)) {
        if (-not $DownloadMissing) { throw "Project Falcon download is missing: $falconZip" }
        New-Item -ItemType Directory -Path $downloads -Force | Out-Null
        Write-Host "Downloading audited Project Falcon commit / 下载已审计提交：$($source.FalconCommit)"
        Invoke-WebRequest -UseBasicParsing -Uri $source.FalconUrl -OutFile $falconZip
    }
    if (-not (Test-Path -LiteralPath $falconExtract -PathType Container)) {
        Expand-Archive -LiteralPath $falconZip -DestinationPath $falconExtract
    }
    $ProjectFalconRoot = $falconExtract
}
else {
    $ProjectFalconRoot = [IO.Path]::GetFullPath($ProjectFalconRoot)
}

if ([string]::IsNullOrWhiteSpace($CompatibleKernelPath)) {
    $kernelArchive = Get-ChildItem -LiteralPath $ProjectFalconRoot -Recurse -Filter $source.KernelArchive -File -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -eq $kernelArchive) { throw "Project Falcon compatible-kernel archive is missing: $($source.KernelArchive)" }
    $sevenZip = Join-Path $toolsDirectory '7zr.exe'
    Invoke-VerifiedDownload -Uri $source.SevenZipUrl -Destination $sevenZip -ExpectedSHA256 $source.SevenZipSHA256
    $kernelDirectory = Join-Path $sources 'CompatibleKernel'
    $CompatibleKernelPath = Join-Path $kernelDirectory 'amdkmdag_30.0.21030.1003.sys'
    if (-not (Test-Path -LiteralPath $CompatibleKernelPath -PathType Leaf)) {
        New-Item -ItemType Directory -Path $kernelDirectory -Force | Out-Null
        & $sevenZip x $kernelArchive.FullName ("-o{0}" -f $kernelDirectory) -y
        if ($LASTEXITCODE -ne 0) { throw "7zr.exe failed to extract compatible kernel, exit code $LASTEXITCODE" }
    }
}
else {
    $CompatibleKernelPath = [IO.Path]::GetFullPath($CompatibleKernelPath)
}
Assert-FileHash -Path $CompatibleKernelPath -Expected $source.KernelSHA256

Write-Phase '3/4 Verify sources and build the single package / 验证并构建单包'
& $builder -OfficialDriverRoot $officialRoot -ProjectFalconRoot $ProjectFalconRoot `
    -CompatibleKernelPath $CompatibleKernelPath -OutputRoot $outputFull
if (-not $?) { throw 'Single-package builder returned an error.' }

Write-Phase '4/4 Final verification / 最终验证'
& $builder -OutputRoot $outputFull -VerifyExisting
if (-not $?) { throw 'Final package verification returned an error.' }

if ($CleanupSources) {
    Write-Host 'Cleaning downloaded and extracted temporary sources / 清理临时来源……'
    foreach ($path in @($downloads,$sources,$toolsDirectory)) {
        $resolved = [IO.Path]::GetFullPath($path)
        if ($resolved.StartsWith($workspaceFull.TrimEnd('\') + '\',[StringComparison]::OrdinalIgnoreCase) -and
            (Test-Path -LiteralPath $resolved)) {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}

Write-Host ''
Write-Host 'Single installable package is ready / 单一可安装包已就绪：' -ForegroundColor Green
Write-Host $outputFull
