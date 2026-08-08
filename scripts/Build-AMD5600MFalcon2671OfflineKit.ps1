#Requires -Version 5.1

<#
.SYNOPSIS
    Builds a reusable Falcon 26.7.1 offline kit for one validated Radeon Pro 5600M profile.

.DESCRIPTION
    This public script contains no AMD driver payload. It accepts an AMD 26.7.1 installer and
    a compatible AMD-signed 30.0.21030.1003 amdkmdag.sys already held by the user, verifies exact
    SHA-256 values, extracts the official display payload, applies the audited Falcon INF delta,
    and creates a complete personal offline kit. The output can be kept for a later Windows reinstall.

    The output is restricted to MacBookPro16,4 with:
      PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41
#>

[CmdletBinding()]
param(
    [string]$OfficialInstallerPath = '',
    [string]$CompatibleKernelPath = '',
    [Parameter(Mandatory)][string]$OutputRoot,
    [switch]$AcceptAmdEula,
    [switch]$VerifyExisting
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$repoRoot = Split-Path -Parent $PSScriptRoot
$expected = [ordered]@{
    HardwareId             = 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41'
    OfficialInstallerHash  = 'DA1B956335334446597CAEBDCABDE77AD54C7DE167BA4B1795A77FE00CDBABDF'
    OfficialInfHash        = 'DB19B332B256668C0BE3C45C789FC6207A039DAF3C5E2C9C33C19DCBB22F5DFC'
    OfficialCatHash        = 'D5BD01E8354B01D00C0BB62C176237220C07B53E74B053ED98DBE711F607D795'
    CompatibleKernelHash   = 'B4D8F52B89FE585438E3FFE011770524D93015C130E102E2C020CAAF4489B8FF'
    BuiltInfHash           = '68CBB19122CFD3B00E7C81AAC98710E77EF3155925A4996179D46AB29444069C'
    InfName                = 'u0202642.inf'
    CatName                = 'u0202642.cat'
    PayloadDirectory       = 'B026261'
    KernelVersion          = '30.0.21030.1003'
    FileCount              = 188
}

function Get-SHA256 {
    param([Parameter(Mandatory)][string]$Path)
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
}

function Assert-ExactFile {
    param([string]$Path,[string]$SHA256,[string]$Label)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "$Label 不存在 / is missing: $Path" }
    $actual = Get-SHA256 -Path $Path
    if ($actual -ne $SHA256) { throw "$Label SHA-256 不匹配 / mismatch.`nExpected: $SHA256`nActual:   $actual" }
}

function Replace-Exact {
    param([string]$Text,[string]$Old,[string]$New,[int]$ExpectedCount = 1)
    $count = ([regex]::Matches($Text,[regex]::Escape($Old))).Count
    if ($count -ne $ExpectedCount) { throw "INF 补丁锚点计数异常 / patch anchor count: expected $ExpectedCount, got $count.`n$Old" }
    $Text.Replace($Old,$New)
}

function Add-FalconRegToSection {
    param([string]$Text,[string]$Section,[string]$ExistingAddReg,[string]$NewLine)
    $header = "[$Section]`r`n"
    $start = $Text.IndexOf($header,[StringComparison]::Ordinal)
    if ($start -lt 0) { throw "INF section missing: [$Section]" }
    $next = $Text.IndexOf("`r`n[",$start + $header.Length,[StringComparison]::Ordinal)
    if ($next -lt 0) { $next = $Text.Length }
    $length = $next - $start
    $sectionText = $Text.Substring($start,$length)
    $anchor = $ExistingAddReg + "`r`nDelReg = ati2mtag_RemoveDeviceSettings"
    $patched = Replace-Exact $sectionText $anchor ($ExistingAddReg + "`r`n" + $NewLine + "`r`nDelReg = ati2mtag_RemoveDeviceSettings") 1
    $Text.Substring(0,$start) + $patched + $Text.Substring($next)
}

function ConvertTo-FalconInf {
    param([Parameter(Mandatory)][string]$OfficialInf,[Parameter(Mandatory)][string]$Destination)

    $ansi = [Text.Encoding]::GetEncoding(1252)
    $text = $ansi.GetString([IO.File]::ReadAllBytes($OfficialInf))
    $nl = "`r`n"

    $text = Replace-Exact $text 'DriverVer=07/23/2026, 32.0.21045.1000' ('DriverVer=05/29/2026, 30.0.21030.1003' + $nl + ';;DriverVer=07/23/2026, 32.0.21045.1000')

    $devices = @(
        ';; falcon',
        '"AMD Radeon Pro 5700 XT" = ati2mtag_Navi10, PCI\VEN_1002&DEV_7319&SUBSYS_021B106B&REV_40',
        '"AMD Radeon Pro 5700" = ati2mtag_Navi10, PCI\VEN_1002&DEV_731B&SUBSYS_021A106B&REV_40',
        '"AMD Radeon Pro 5500M" = ati2mtag_Navi14, PCI\VEN_1002&DEV_7340&SUBSYS_020F106B&REV_40',
        '"AMD Radeon Pro 5300M" = ati2mtag_Navi14, PCI\VEN_1002&DEV_7340&SUBSYS_0210106B&REV_43',
        '"AMD Radeon Pro 5500 XT" = ati2mtag_Navi14, PCI\VEN_1002&DEV_7340&SUBSYS_0218106B&REV_41',
        '"AMD Radeon Pro 5300" = ati2mtag_Navi14, PCI\VEN_1002&DEV_7340&SUBSYS_0219106B&REV_47',
        '"AMD Radeon Pro 5600M" = ati2mtag_Navi10, PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41',
        '"AMD Radeon Pro W5700X" = ati2mtag_Navi10, PCI\VEN_1002&DEV_7310&SUBSYS_0212106B&REV_00',
        '"AMD Radeon Pro W5500X" = ati2mtag_Navi14, PCI\VEN_1002&DEV_7340&SUBSYS_021D106B&REV_00',
        '"AMD Radeon Pro W6900X" = ati2mtag_Navi21, PCI\VEN_1002&DEV_73A2&SUBSYS_021F106B&REV_00',
        '"AMD Radeon Pro W6800X" = ati2mtag_Navi21, PCI\VEN_1002&DEV_73AB&SUBSYS_0220106B&REV_00',
        '"AMD Radeon Pro W6800X Duo" = ati2mtag_Navi21, PCI\VEN_1002&DEV_73AB&SUBSYS_0222106B&REV_00',
        '"AMD Radeon PRO W6600X" = ati2mtag_Navi23, PCI\VEN_1002&DEV_73E0&SUBSYS_0224106B&REV_00',
        ';; org'
    ) -join $nl
    $text = Replace-Exact $text ('[ATI.Mfg.NTamd64.10.0.1..19044]' + $nl) ('[ATI.Mfg.NTamd64.10.0.1..19044]' + $nl + $devices + $nl)

    $text = Add-FalconRegToSection $text 'ati2mtag_Navi10' 'AddReg = ati2mtag_DSUMD_GFX10_1' 'AddReg = falcon_navi'
    $text = Add-FalconRegToSection $text 'ati2mtag_Navi14' 'AddReg = ati2mtag_DSUMD_GFX10_1' 'AddReg = falcon_navi'
    $text = Add-FalconRegToSection $text 'ati2mtag_Navi21' 'AddReg = ati2mtag_DSUMD_GFX10_3Plus' 'AddReg = falcon_navi'
    $text = Add-FalconRegToSection $text 'ati2mtag_Navi23' 'AddReg = ati2mtag_DSUMD_GFX10_3Plus' 'AddReg = falcon_navi'

    foreach ($entry in @(
        @{ Line='ExcludeID = PCI\VEN_1002&DEV_7340&SUBSYS_020F106B'; Count=3 },
        @{ Line='ExcludeID = PCI\VEN_1002&DEV_7340&SUBSYS_0210106B'; Count=3 },
        @{ Line='ExcludeID = PCI\VEN_1002&DEV_7310&SUBSYS_0212106B'; Count=3 },
        @{ Line='ExcludeID = PCI\VEN_1002&DEV_73A2&SUBSYS_021F106B&REV_00'; Count=1 }
    )) { $text = Replace-Exact $text $entry.Line (';; ' + $entry.Line) $entry.Count }

    $text = Replace-Exact $text ('amdgcf.dat' + $nl) (';; amdgcf.dat' + $nl) 1
    $text = Replace-Exact $text ('amdgcf.dat=1' + $nl) (';; amdgcf.dat=1' + $nl) 1
    $text = Replace-Exact $text 'amduw23g-202642-d7da17c3' 'amduw23g-201163-242f9a0a' 12

    $bdf1 = @(';; falcon','HKR,,BDFDE18C9FEF94EFFDBE, %REG_BINARY%,59,2C,06,D3','HKR,,BDFDE48CE6EF94EFFDBF, %REG_BINARY%,67,59,07,53','HKR,,BDFDE58CE4EF94EFFDBF, %REG_BINARY%,52,2A,06,87','HKR,,BDFDED8CEFEF94EFFDFF, %REG_BINARY%,61,8E,07,36') -join $nl
    $bdf2 = @(';; falcon','HKR,,BDFDE68CBFEF94EFFDB8, %REG_BINARY%,52,0E,06,83','HKR,,BDFDE78CBFEF94EFFDBE, %REG_BINARY%,67,45,07,51','HKR,,BDFDEF8CBFEF94EFFDBC, %REG_BINARY%,59,14,06,D0','HKR,,BDFDF08CBFEF94EFFDBF, %REG_BINARY%,59,24,06,D2','HKR,,BDFDE28CBFEF94EFFDFF, %REG_BINARY%,61,7E,07,34') -join $nl
    $bdf3 = @(';; falcon','HKR,,BDFDDD8C54EF94EFFDFF, %REG_BINARY%,82,4C,08,80','HKR,,BDFDDF8C54EF94EFFDFF, %REG_BINARY%,61,9F,07,38','HKR,,BDFDE08C5DEF94EFFDFF, %REG_BINARY%,61,A7,07,39') -join $nl
    $bdf4 = @(';; falcon','HKR,,BDFDDB8C1FEF94EFFDFF, %REG_BINARY%,5E,6F,06,F6') -join $nl
    $text = Replace-Exact $text ('HKR,,BDFCE18CEDEFD7EFFDFF, %REG_BINARY%,59,F6,06,DE' + $nl) ('HKR,,BDFCE18CEDEFD7EFFDFF, %REG_BINARY%,59,F6,06,DE' + $nl + $bdf1 + $nl)
    $text = Replace-Exact $text ('HKR,,BDF6318CBFEFD7EFFD3E, %REG_BINARY%,87,7D,08,D6' + $nl) ('HKR,,BDF6318CBFEFD7EFFD3E, %REG_BINARY%,87,7D,08,D6' + $nl + $bdf2 + $nl)
    $text = Replace-Exact $text ('HKR,,BDFAFB8C5AEFBCEFFD3F, %REG_BINARY%,5C,9E,06,D4' + $nl) ('HKR,,BDFAFB8C5AEFBCEFFD3F, %REG_BINARY%,5C,9E,06,D4' + $nl + $bdf3 + $nl)
    $text = Replace-Exact $text ('HKR,,BDFA2C8C00EFBCEFFD3E, %REG_BINARY%,5C,53,06,CC' + $nl) ('HKR,,BDFA2C8C00EFBCEFFD3E, %REG_BINARY%,5C,53,06,CC' + $nl + $bdf4 + $nl)

    $falcon = @(
        ';; falcon','[falcon_navi]',
        'HKR,,DalDPSkipPowerOff,%REG_DWORD%,1','HKR,,DalFeatureBacklightControl,%REG_DWORD%,0',
        'HKR,,DALNonStandardModesBCD1,%REG_BINARY%,20,48,12,80,00,00,00,60,19,20,12,00,00,00,00,60,23,04,14,40,00,00,00,60,17,92,11,20,00,00,00,60,37,58,22,40,00,00,00,60',
        'HKR,,DalPSRFeatureEnable,%REG_DWORD%,0','HKR,,DisableWorkstation,%REG_DWORD%,1','HKR,,KMD_BootCampPlatform,%REG_DWORD%,1',
        'HKR,,KMD_EnableBrightnessInterface2,%REG_DWORD%,0','HKR,,KMD_MPOSupport,%REG_DWORD%,0','HKR,,PP_Apple_Bootcamp_Enable,%REG_DWORD%,1',
        'HKR,,PP_EnableLoadFalconSmcFirmware,%REG_DWORD%,1','HKR,,PP_Falcon_QuickTransition_Enable,%REG_DWORD%,1','HKR,,PP_VariBrightFeatureEnable,%REG_DWORD%,0',
        ';; part 2','HKR,,mobile_runtime_component_NA,%REG_SZ%,false','HKR,,MobileLinkOverCloudAuth_NA,%REG_DWORD%,0','HKR,,ReportAnalytics,%REG_DWORD%,0',''
    ) -join $nl
    $text = Replace-Exact $text ('[ati2mtag_RemoveDeviceSettings]' + $nl) ($falcon + $nl + '[ati2mtag_RemoveDeviceSettings]' + $nl)

    [IO.File]::WriteAllBytes($Destination,$ansi.GetBytes($text))
    Assert-ExactFile -Path $Destination -SHA256 $expected.BuiltInfHash -Label 'Falcon 26.7.1 INF'
}

function Test-OfflineKit {
    param([Parameter(Mandatory)][string]$Root)
    $driver = Join-Path $Root 'Falcon_Driver_26.7.1'
    $inf = Join-Path $driver $expected.InfName
    $cat = Join-Path $driver $expected.CatName
    $kernel = Join-Path $driver "$($expected.PayloadDirectory)\amdkmdag.sys"
    Assert-ExactFile $inf $expected.BuiltInfHash 'Falcon INF'
    Assert-ExactFile $cat $expected.OfficialCatHash 'AMD CAT'
    Assert-ExactFile $kernel $expected.CompatibleKernelHash 'Compatible kernel'
    $count = @(Get-ChildItem -LiteralPath $driver -Recurse -File).Count
    if ($count -ne $expected.FileCount) { throw "驱动文件数异常：$count，预期 $($expected.FileCount)。" }
    if ((Get-Item -LiteralPath $kernel).VersionInfo.FileVersion -ne $expected.KernelVersion -or (Get-AuthenticodeSignature -LiteralPath $kernel).Status -ne 'Valid') {
        throw '兼容内核版本或 AMD 嵌入签名无效。'
    }
    $forbidden = @(Get-ChildItem -LiteralPath $Root -Recurse -File | Where-Object { $_.Extension -in @('.pfx','.p12') })
    if ($forbidden.Count) { throw '离线包包含私钥容器，拒绝继续。' }
    [pscustomobject]@{ Root=[IO.Path]::GetFullPath($Root); DriverFiles=$count; InfSHA256=Get-SHA256 $inf; KernelSHA256=Get-SHA256 $kernel }
}

$output = [IO.Path]::GetFullPath($OutputRoot)

if ($VerifyExisting) {
    Test-OfflineKit -Root $output | Format-List
    Write-Host '个人离线包验证通过 / Personal offline kit verified.' -ForegroundColor Green
    return
}
if (-not $AcceptAmdEula) { throw '必须先阅读 AMD EULA 并传入 -AcceptAmdEula。https://www.amd.com/en/legal/eula/amd-software-eula.html' }
if ([string]::IsNullOrWhiteSpace($OfficialInstallerPath) -or [string]::IsNullOrWhiteSpace($CompatibleKernelPath)) {
    throw '构建时必须指定 -OfficialInstallerPath 和 -CompatibleKernelPath。'
}
$officialInstaller = [IO.Path]::GetFullPath($OfficialInstallerPath)
$kernelSource = [IO.Path]::GetFullPath($CompatibleKernelPath)
if (Test-Path -LiteralPath $output) { throw "输出目录已经存在，拒绝覆盖 / output exists: $output" }
Assert-ExactFile $officialInstaller $expected.OfficialInstallerHash 'AMD 26.7.1 installer'
Assert-ExactFile $kernelSource $expected.CompatibleKernelHash 'Compatible kernel'
if ((Get-Item -LiteralPath $kernelSource).VersionInfo.FileVersion -ne $expected.KernelVersion -or (Get-AuthenticodeSignature -LiteralPath $kernelSource).Status -ne 'Valid') {
    throw '兼容内核必须是版本 30.0.21030.1003 且带有效 AMD 嵌入签名。'
}

$temporary = Join-Path ([IO.Path]::GetTempPath()) ('AMD5600M-2671-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temporary | Out-Null
try {
    Write-Host '正在从 AMD 安装器提取 Display/WT6A_INF（可能需要数分钟）……'
    & tar.exe -xf $officialInstaller -C $temporary --strip-components 4 'Packages/Drivers/Display/WT6A_INF'
    if ($LASTEXITCODE -ne 0) { throw "tar.exe 提取失败，退出码 $LASTEXITCODE。" }
    $officialInf = Join-Path $temporary $expected.InfName
    $officialCat = Join-Path $temporary $expected.CatName
    Assert-ExactFile $officialInf $expected.OfficialInfHash 'Official INF'
    Assert-ExactFile $officialCat $expected.OfficialCatHash 'Official CAT'

    New-Item -ItemType Directory -Path $output | Out-Null
    $driverDestination = Join-Path $output 'Falcon_Driver_26.7.1'
    New-Item -ItemType Directory -Path $driverDestination | Out-Null
    Get-ChildItem -LiteralPath $temporary -Force | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $driverDestination -Recurse }
    ConvertTo-FalconInf -OfficialInf (Join-Path $driverDestination $expected.InfName) -Destination (Join-Path $driverDestination $expected.InfName)
    Copy-Item -LiteralPath $kernelSource -Destination (Join-Path $driverDestination "$($expected.PayloadDirectory)\amdkmdag.sys") -Force

    foreach ($file in @('Install-AMD5600MFalcon2671.ps1','README.md','README.zh-CN.md','RELEASE_NOTES.md','RELEASE_NOTES.zh-CN.md','START.cmd','START-GUI.cmd','LICENSE','NOTICE.md')) {
        $source = Join-Path $repoRoot $file
        if (Test-Path -LiteralPath $source -PathType Leaf) { Copy-Item -LiteralPath $source -Destination $output }
    }
    foreach ($directory in @('scripts','docs','config')) { New-Item -ItemType Directory -Path (Join-Path $output $directory) -Force | Out-Null }
    foreach ($relative in @(
        'scripts\AMD5600M-GUI.ps1','scripts\Build-AMD5600MFalcon2671OfflineKit.ps1',
        'docs\GUI-GUIDE.md','docs\GUI-GUIDE.zh-CN.md','docs\REINSTALL.md','docs\SECURITY-AND-ANTICHEAT.md',
        'config\candidate-package-26.7.1.json'
    )) {
        $source = Join-Path $repoRoot $relative
        if (Test-Path -LiteralPath $source -PathType Leaf) { Copy-Item -LiteralPath $source -Destination (Join-Path $output $relative) }
    }

    $validation = Test-OfflineKit -Root $output
    $files = @(Get-ChildItem -LiteralPath $output -Recurse -File | ForEach-Object {
        [pscustomobject]@{ Path=$_.FullName.Substring($output.Length).TrimStart('\'); Length=$_.Length; SHA256=Get-SHA256 $_.FullName }
    })
    [pscustomobject]@{
        SchemaVersion=1; CreatedAt=(Get-Date).ToString('o'); PersonalOfflineKit=$true; Redistributable=$false
        Machine='Apple MacBookPro16,4'; HardwareId=$expected.HardwareId; DisplayVersion='32.0.21045.1000'; KernelVersion=$expected.KernelVersion
        Validation=$validation; Files=$files
    } | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath (Join-Path $output 'KIT-MANIFEST.json') -Encoding UTF8
}
catch {
    Write-Warning "构建失败：$($_.Exception.Message)"
    Write-Warning "未完成目录已保留供检查：$output"
    throw
}
finally {
    if ((Test-Path -LiteralPath $temporary) -and $temporary.StartsWith([IO.Path]::GetTempPath(),[StringComparison]::OrdinalIgnoreCase)) {
        Remove-Item -LiteralPath $temporary -Recurse -Force
    }
}

Test-OfflineKit -Root $output | Format-List
Write-Host '完整个人离线包已创建。请自行保存；不要将其中 AMD 文件上传到公开 Release。' -ForegroundColor Green
Write-Host $output
