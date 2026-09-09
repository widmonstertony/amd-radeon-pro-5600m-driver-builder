#Requires -Version 5.1

[CmdletBinding()]
param(
    [string]$InitialKitPath = '',
    [switch]$Elevated,
    [switch]$SmokeTest
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$stateRoot = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'AMD5600MFalcon2691'
$logPath = Join-Path $stateRoot 'GUI-STARTUP.log'

function Write-StartupLog {
    param([Parameter(Mandatory)][string]$Message)
    try {
        if (-not (Test-Path -LiteralPath $stateRoot -PathType Container)) {
            New-Item -ItemType Directory -Path $stateRoot -Force | Out-Null
        }
        Add-Content -LiteralPath $logPath -Encoding UTF8 -Value ('{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'),$Message)
    }
    catch {
        Write-Warning "Unable to write startup log / 无法写入启动日志：$($_.Exception.Message)"
    }
}

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Assert-SafeCommandLineValue {
    param([Parameter(Mandatory)][string]$Value,[Parameter(Mandatory)][string]$Label)
    if ($Value.Contains('"')) { throw "$Label 包含不支持的双引号字符。" }
}

try {
    Add-Type -AssemblyName System.Windows.Forms
    Write-StartupLog "Bootstrap started. Elevated=$Elevated; Admin=$(Test-IsAdministrator); SmokeTest=$SmokeTest"

    $guiPath = Join-Path $PSScriptRoot 'AMD5600M-GUI-2691.ps1'
    if (-not (Test-Path -LiteralPath $guiPath -PathType Leaf)) {
        throw "GUI 脚本不存在：$guiPath"
    }
    if ([string]::IsNullOrWhiteSpace($InitialKitPath)) {
        $InitialKitPath = Split-Path -Parent $PSScriptRoot
    }
    $InitialKitPath = [IO.Path]::GetFullPath($InitialKitPath)

    if ($SmokeTest) {
        & $guiPath -SmokeTest -InitialKitPath $InitialKitPath
        Write-StartupLog 'Smoke test completed successfully.'
        exit 0
    }

    if (-not (Test-IsAdministrator)) {
        if ($Elevated) { throw '提权后的进程仍没有管理员权限。' }
        Assert-SafeCommandLineValue -Value $PSCommandPath -Label 'Bootstrap path'
        Assert-SafeCommandLineValue -Value $InitialKitPath -Label 'Kit path'
        $powerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $arguments = '-NoProfile -ExecutionPolicy Bypass -STA -File "{0}" -Elevated -InitialKitPath "{1}"' -f $PSCommandPath,$InitialKitPath
        Write-StartupLog 'Requesting administrator elevation.'
        $child = Start-Process -FilePath $powerShell -Verb RunAs -ArgumentList $arguments -Wait -PassThru
        Write-StartupLog "Elevated process exited with code $($child.ExitCode)."
        if ($child.ExitCode -ne 0) { throw "管理员 GUI 启动失败，退出码 $($child.ExitCode)。" }
        exit 0
    }

    Write-StartupLog 'Launching the GUI in the administrator process.'
    & $guiPath -InitialKitPath $InitialKitPath
    Write-StartupLog 'GUI closed normally.'
    exit 0
}
catch {
    $details = $_ | Out-String
    try { Write-StartupLog ("STARTUP FAILURE`r`n" + $details.Trim()) } catch { }
    if (-not $SmokeTest) {
        try {
            [Windows.Forms.MessageBox]::Show(
                "Falcon 26.9.1 GUI failed to start.`r`nGUI 启动失败。`r`n`r`n$($_.Exception.Message)`r`n`r`nLog / 日志：$logPath",
                'AMD Radeon Pro 5600M',
                [Windows.Forms.MessageBoxButtons]::OK,
                [Windows.Forms.MessageBoxIcon]::Error
            ) | Out-Null
        } catch { }
    }
    Write-Error $details
    exit 1
}
