#Requires -Version 5.1
[CmdletBinding()]
param([string]$Root)
$ErrorActionPreference = 'Stop'
if (-not $Root) { $Root = Split-Path -Parent $PSScriptRoot }
$Root = [IO.Path]::GetFullPath($Root).TrimEnd('\')
$manifest = Get-Content -LiteralPath (Join-Path $Root 'SHA256SUMS.json') -Raw | ConvertFrom-Json
if ($manifest.Count -lt 100) { throw 'Package manifest is incomplete.' }
foreach ($entry in $manifest) {
    $path = [IO.Path]::GetFullPath((Join-Path $Root $entry.Path))
    if (-not $path.StartsWith($Root + '\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid manifest path.' }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Missing file: $($entry.Path)" }
    if ((Get-Item -LiteralPath $path).Length -ne $entry.Bytes -or (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $entry.SHA256) {
        throw "Package hash mismatch: $($entry.Path)"
    }
}
Write-Host "Package integrity: PASS ($($manifest.Count) files). This is not a runtime compatibility test." -ForegroundColor Green
