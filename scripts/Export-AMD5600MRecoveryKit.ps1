#Requires -Version 5.1

<#
.SYNOPSIS
    把已经验证的 Falcon 26.6.1 驱动、bananakid 回退包和本仓库脚本导出成离线恢复包。

.DESCRIPTION
    离线包用于 Windows 重装后复用，不需要依赖 Git 或网络。脚本验证关键 SHA-256，
    拒绝覆盖已有目标目录，并为导出的每个文件生成 SHA-256 清单。
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$FalconBuildRoot,
    [Parameter(Mandatory)][string]$BananakidRoot,
    [Parameter(Mandatory)][string]$Destination
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$expectedKernelHash = 'B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF'
$expectedInfHash = '44EA13368E6BC1530864DF6EF7A2D061FBEBE391B9756F1E0B638838E9B8218D'
$repoRoot = Split-Path -Parent $PSScriptRoot

function Resolve-FalconDriverRoot {
    param([string]$Root)
    $resolved = [IO.Path]::GetFullPath($Root)
    $child = Join-Path $resolved 'Falcon_Driver_26.6.1'
    if (Test-Path -LiteralPath (Join-Path $child 'u0201163.inf') -PathType Leaf) { return $child }
    if (Test-Path -LiteralPath (Join-Path $resolved 'u0201163.inf') -PathType Leaf) { return $resolved }
    throw "找不到 Falcon_Driver_26.6.1\u0201163.inf：$resolved"
}

$falconDriver = Resolve-FalconDriverRoot -Root $FalconBuildRoot
$baseRoot = [IO.Path]::GetFullPath($BananakidRoot)
$destinationRoot = [IO.Path]::GetFullPath($Destination)
if (Test-Path -LiteralPath $destinationRoot) {
    throw "目标已经存在，拒绝覆盖：$destinationRoot"
}

$falconInf = Join-Path $falconDriver 'u0201163.inf'
$falconKernel = Join-Path $falconDriver 'B026079\amdkmdag.sys'
$baseInf = Join-Path $baseRoot 'Driver\amdgpu.inf'
$baseKernel = Join-Path $baseRoot 'Driver\amd64\amdkmdag.sys'
foreach ($required in @($falconInf,$falconKernel,$baseInf,$baseKernel)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) { throw "缺少必需文件：$required" }
}
if ((Get-FileHash -LiteralPath $falconInf -Algorithm SHA256).Hash -ne $expectedInfHash) {
    throw 'Falcon INF 哈希不是已验证版本。'
}
if ((Get-FileHash -LiteralPath $falconKernel -Algorithm SHA256).Hash -ne $expectedKernelHash -or
    (Get-FileHash -LiteralPath $baseKernel -Algorithm SHA256).Hash -ne $expectedKernelHash) {
    throw 'Falcon 或 bananakid 内核哈希不是已验证版本。'
}

New-Item -ItemType Directory -Path $destinationRoot | Out-Null
try {
    Copy-Item -LiteralPath $falconDriver -Destination (Join-Path $destinationRoot 'Falcon_Driver_26.6.1') -Recurse
    $baseDestination = Join-Path $destinationRoot 'Bananakid_24.12.1'
    New-Item -ItemType Directory -Path $baseDestination | Out-Null
    Copy-Item -LiteralPath (Join-Path $baseRoot 'Driver') -Destination $baseDestination -Recurse

    Copy-Item -LiteralPath (Join-Path $repoRoot 'Install-AMD5600MFalcon2661.ps1') -Destination $destinationRoot
    Copy-Item -LiteralPath (Join-Path $repoRoot 'README.md') -Destination $destinationRoot
    Copy-Item -LiteralPath $PSScriptRoot -Destination (Join-Path $destinationRoot 'scripts') -Recurse
    if (Test-Path -LiteralPath (Join-Path $repoRoot 'docs')) {
        Copy-Item -LiteralPath (Join-Path $repoRoot 'docs') -Destination (Join-Path $destinationRoot 'docs') -Recurse
    }

    $startHere = @'
AMD Radeon Pro 5600M Falcon 26.6.1 离线恢复包

1. 阅读 README.md 和 docs\REINSTALL.md。
2. 先运行：.\Install-AMD5600MFalcon2661.ps1（仅静态验证）。
3. 部署需要从 Windows 高级启动选择 7/F7，一次性关闭驱动签名强制。
4. 管理员 PowerShell：.\Install-AMD5600MFalcon2661.ps1 -Deploy
5. 重启后：.\Install-AMD5600MFalcon2661.ps1 -Verify
6. 不要导入来源不明的根证书，不要永久开启 testsigning。
'@
    $startHere | Set-Content -LiteralPath (Join-Path $destinationRoot 'START-HERE.txt') -Encoding UTF8

    $manifest = @(Get-ChildItem -LiteralPath $destinationRoot -Recurse -File | ForEach-Object {
        [pscustomobject]@{
            Path = $_.FullName.Substring($destinationRoot.Length).TrimStart('\')
            Length = $_.Length
            SHA256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
        }
    })
    [pscustomobject]@{
        CreatedAt = (Get-Date).ToString('o')
        HardwareId = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
        FalconVersion = '26.6.1 / 32.0.21043.12001'
        KernelVersion = '30.0.21030.1003'
        Files = $manifest
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $destinationRoot 'KIT-MANIFEST.json') -Encoding UTF8
}
catch {
    Write-Warning "导出未完成：$($_.Exception.Message)"
    Write-Warning "为防误删，脚本保留未完成目录供人工检查：$destinationRoot"
    throw
}

Write-Host "离线恢复包已创建：$destinationRoot" -ForegroundColor Green
Write-Host '建议把整个目录复制到外置 SSD，并保留 KIT-MANIFEST.json。'
