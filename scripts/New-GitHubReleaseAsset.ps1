#Requires -Version 5.1

[CmdletBinding()]
param(
    [string]$Version = 'v26.6.1-toolkit.2',
    [string]$OutputDirectory = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($OutputDirectory)) { $OutputDirectory = Join-Path $repoRoot 'dist' }
$dist = [IO.Path]::GetFullPath($OutputDirectory)
if (-not (Test-Path -LiteralPath $dist)) { New-Item -ItemType Directory -Path $dist | Out-Null }
$assetName = "AMD5600M-Falcon-26.6.1-Toolkit-$Version.zip"
$assetPath = Join-Path $dist $assetName
$checksumPath = Join-Path $dist 'SHA256SUMS.txt'
if (Test-Path -LiteralPath $assetPath) { throw "Release asset already exists: $assetPath" }

$staging = Join-Path ([IO.Path]::GetTempPath()) ("AMD5600M-Release-{0}" -f [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $staging | Out-Null
try {
    foreach ($file in @('README.md','README.zh-CN.md','RELEASE_NOTES.md','RELEASE_NOTES.zh-CN.md','NOTICE.md','LICENSE','START.cmd','START-GUI.cmd','BUILD-PACKAGE.cmd','Install-AMD5600MFalcon2661.ps1')) {
        Copy-Item -LiteralPath (Join-Path $repoRoot $file) -Destination $staging
    }
    foreach ($directory in @('scripts','docs','config')) {
        Copy-Item -LiteralPath (Join-Path $repoRoot $directory) -Destination (Join-Path $staging $directory) -Recurse
    }
    $forbidden = @(Get-ChildItem -LiteralPath $staging -Recurse -File | Where-Object {
        $_.Extension -in '.sys','.dll','.cat','.pfx','.p12','.cer','.exe'
    })
    if ($forbidden.Count -gt 0) { throw "Forbidden binary/certificate found in public asset: $($forbidden.FullName -join ', ')" }

    $files = @(Get-ChildItem -LiteralPath $staging -Recurse -File | ForEach-Object {
        [pscustomobject]@{
            Path = $_.FullName.Substring($staging.Length).TrimStart('\')
            Length = $_.Length
            SHA256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
        }
    })
    [pscustomobject]@{
        SchemaVersion = 1
        Version = $Version
        CreatedAt = (Get-Date).ToString('o')
        ContainsDriverBinaries = $false
        Files = $files
    } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $staging 'RELEASE-MANIFEST.json') -Encoding UTF8

    Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $assetPath -CompressionLevel Optimal
}
finally {
    if ((Test-Path -LiteralPath $staging) -and $staging.StartsWith([IO.Path]::GetTempPath(), [StringComparison]::OrdinalIgnoreCase)) {
        Remove-Item -LiteralPath $staging -Recurse -Force
    }
}

$assetHash = (Get-FileHash -LiteralPath $assetPath -Algorithm SHA256).Hash
"$assetHash  $assetName" | Set-Content -LiteralPath $checksumPath -Encoding ASCII
[pscustomobject]@{ Asset = $assetPath; SHA256 = $assetHash; Checksums = $checksumPath }
