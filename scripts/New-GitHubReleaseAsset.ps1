#Requires -Version 5.1

[CmdletBinding()]
param(
    [string]$Version = 'v26.7.1-toolkit.1',
    [string]$OutputDirectory = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) { $OutputDirectory = Join-Path $repoRoot 'dist' }
$dist = [IO.Path]::GetFullPath($OutputDirectory)
if (-not (Test-Path -LiteralPath $dist)) { New-Item -ItemType Directory -Path $dist | Out-Null }
$assetName = "AMD5600M-Falcon-26.7.1-Toolkit-$Version.zip"
$assetPath = Join-Path $dist $assetName
$checksumPath = Join-Path $dist 'SHA256SUMS-26.7.1.txt'
if (Test-Path -LiteralPath $assetPath) { throw "Release asset already exists: $assetPath" }

$staging = Join-Path ([IO.Path]::GetTempPath()) ('AMD5600M-2671-Release-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $staging | Out-Null
try {
    $relativeFiles = @(
        'README.md','README.zh-CN.md','RELEASE_NOTES.md','RELEASE_NOTES.zh-CN.md','NOTICE.md','LICENSE',
        'START.cmd','START-GUI.cmd','Install-AMD5600MFalcon2671.ps1',
        'scripts\AMD5600M-GUI.ps1','scripts\Build-AMD5600MFalcon2671OfflineKit.ps1','scripts\New-GitHubReleaseAsset.ps1',
        'docs\GUI-GUIDE.md','docs\GUI-GUIDE.zh-CN.md','docs\REINSTALL.md','docs\SECURITY-AND-ANTICHEAT.md',
        'config\candidate-package-26.7.1.json'
    )
    foreach ($relative in $relativeFiles) {
        $source = Join-Path $repoRoot $relative
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Release source missing: $relative" }
        $destination = Join-Path $staging $relative
        $parent = Split-Path -Parent $destination
        if (-not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
        Copy-Item -LiteralPath $source -Destination $destination
    }

    $forbidden = @(Get-ChildItem -LiteralPath $staging -Recurse -File | Where-Object {
        $_.Extension -in @('.sys','.dll','.cat','.pfx','.p12','.cer','.exe','.msi','.ax','.ocx')
    })
    if ($forbidden.Count) { throw "Forbidden AMD/binary/certificate file in public asset: $($forbidden.FullName -join ', ')" }

    $files = @(Get-ChildItem -LiteralPath $staging -Recurse -File | ForEach-Object {
        [pscustomobject]@{ Path=$_.FullName.Substring($staging.Length).TrimStart('\'); Length=$_.Length; SHA256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
    })
    [pscustomobject]@{
        SchemaVersion=1; Version=$Version; CreatedAt=(Get-Date).ToString('o'); ContainsDriverBinaries=$false
        SupportedHardwareId='PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'; Files=$files
    } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $staging 'RELEASE-MANIFEST.json') -Encoding UTF8
    Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $assetPath -CompressionLevel Optimal
}
finally {
    if ((Test-Path -LiteralPath $staging) -and $staging.StartsWith([IO.Path]::GetTempPath(),[StringComparison]::OrdinalIgnoreCase)) { Remove-Item -LiteralPath $staging -Recurse -Force }
}

$assetHash = (Get-FileHash -LiteralPath $assetPath -Algorithm SHA256).Hash
"$assetHash  $assetName" | Set-Content -LiteralPath $checksumPath -Encoding ASCII
[pscustomobject]@{ Asset=$assetPath; SHA256=$assetHash; Checksums=$checksumPath }
