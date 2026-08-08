#Requires -Version 5.1

[CmdletBinding()]
param(
    [switch]$SmokeTest,
    [string]$RenderPreviewPath = '',
    [string]$InitialKitPath = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $SmokeTest -and [string]::IsNullOrWhiteSpace($RenderPreviewPath) -and -not (Test-IsAdministrator)) {
    try {
        $elevationArguments = @('-NoProfile','-ExecutionPolicy','Bypass','-STA','-File',("`"{0}`"" -f $PSCommandPath))
        if (-not [string]::IsNullOrWhiteSpace($InitialKitPath)) { $elevationArguments += @('-InitialKitPath',("`"{0}`"" -f $InitialKitPath)) }
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $elevationArguments
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Administrator approval is required.`r`n需要管理员权限。`r`n`r`n$($_.Exception.Message)",'AMD 5600M') | Out-Null
        exit 1
    }
    return
}

Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
Add-Type -AssemblyName System.Windows.Forms

$toolkitRoot = Split-Path -Parent $PSScriptRoot
$installerScript = Join-Path $toolkitRoot 'Install-AMD5600MFalcon2671.ps1'
$builderScript = Join-Path $PSScriptRoot 'Build-AMD5600MFalcon2671OfflineKit.ps1'
$profilePath = [Environment]::GetEnvironmentVariable('USERPROFILE')
if ([string]::IsNullOrWhiteSpace($profilePath)) { $profilePath = [Environment]::GetFolderPath('Personal') | Split-Path -Parent }
$localAppData = [Environment]::GetFolderPath('LocalApplicationData')
$guiStateDirectory = Join-Path $localAppData 'AMD5600MFalcon2671'
$guiPreferencesPath = Join-Path $guiStateDirectory 'gui-state.json'
$savedKit = ''
try {
    if (Test-Path -LiteralPath $guiPreferencesPath -PathType Leaf) {
        $savedPreferences = Get-Content -Raw -LiteralPath $guiPreferencesPath | ConvertFrom-Json
        if ($null -ne $savedPreferences.PSObject.Properties['KitPath']) { $savedKit = [string]$savedPreferences.KitPath }
    }
} catch { $savedKit = '' }
$defaultKit = if (-not [string]::IsNullOrWhiteSpace($InitialKitPath)) {
    [IO.Path]::GetFullPath($InitialKitPath)
} elseif (Test-Path -LiteralPath (Join-Path $toolkitRoot 'Falcon_Driver_26.7.1\u0202642.inf')) {
    $toolkitRoot
} elseif (-not [string]::IsNullOrWhiteSpace($savedKit) -and (Test-Path -LiteralPath $savedKit -PathType Container)) {
    $savedKit
} else {
    Join-Path $profilePath 'Downloads\AMD5600M-Falcon-26.7.1-OfflineKit'
}
$script:Process = $null
$script:OutputQueue = [Collections.Concurrent.ConcurrentQueue[string]]::new()
$script:CurrentTask = ''

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="AMD Radeon Pro 5600M · Falcon 26.7.1" Height="850" Width="1160"
        MinHeight="760" MinWidth="1020" WindowStartupLocation="CenterScreen"
        Background="#090E16" Foreground="#F2F5FA" FontFamily="Segoe UI">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#1D2A3A"/><Setter Property="Foreground" Value="#F5F7FB"/>
      <Setter Property="BorderBrush" Value="#344A62"/><Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="13,9"/><Setter Property="Margin" Value="0,0,9,9"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="FontSize" Value="13"/>
      <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#293C52"/></Trigger></Style.Triggers>
    </Style>
    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="#D94B35"/><Setter Property="BorderBrush" Value="#F47761"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#F15C44"/></Trigger></Style.Triggers>
    </Style>
    <Style TargetType="TextBox"><Setter Property="Background" Value="#101925"/><Setter Property="Foreground" Value="#EDF2F8"/><Setter Property="BorderBrush" Value="#30445B"/><Setter Property="Padding" Value="8"/></Style>
    <Style TargetType="CheckBox"><Setter Property="Foreground" Value="#D7E0EA"/><Setter Property="Margin" Value="0,7,0,9"/></Style>
    <Style x:Key="Card" TargetType="Border"><Setter Property="Background" Value="#111A27"/><Setter Property="BorderBrush" Value="#26384C"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="10"/><Setter Property="Padding" Value="17"/><Setter Property="Margin" Value="0,0,14,14"/></Style>
  </Window.Resources>
  <Grid Margin="22">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid Grid.Row="0" Margin="0,0,0,16">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <StackPanel>
        <TextBlock Text="AMD Radeon Pro 5600M · Falcon 26.7.1" FontSize="27" FontWeight="SemiBold"/>
        <TextBlock Text="Guided personal offline-kit builder and installer / 个人离线包构建与安装向导" Foreground="#94A8BE" Margin="0,5,0,0"/>
      </StackPanel>
      <Border Grid.Column="1" Background="#153627" BorderBrush="#287A4D" BorderThickness="1" CornerRadius="16" Padding="13,6" VerticalAlignment="Center">
        <TextBlock Text="MacBookPro16,4 · 5600M only" Foreground="#72DFA0" FontWeight="SemiBold"/>
      </Border>
    </Grid>

    <Border Grid.Row="1" Style="{StaticResource Card}" Margin="0,0,0,14">
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition Width="190"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <TextBlock Text="AMD 26.7.1 installer" VerticalAlignment="Center" Foreground="#AEBCCD"/>
        <TextBox x:Name="OfficialBox" Grid.Column="1" Margin="0,0,9,8"/>
        <Button x:Name="BrowseOfficial" Grid.Column="2" Content="Browse / 浏览" Margin="0,0,0,8"/>
        <TextBlock Grid.Row="1" Text="Compatible amdkmdag.sys" VerticalAlignment="Center" Foreground="#AEBCCD"/>
        <TextBox x:Name="KernelBox" Grid.Row="1" Grid.Column="1" Margin="0,0,9,8"/>
        <Button x:Name="BrowseKernel" Grid.Row="1" Grid.Column="2" Content="Browse / 浏览" Margin="0,0,0,8"/>
        <TextBlock Grid.Row="2" Text="Personal offline kit / 个人离线包" VerticalAlignment="Center" Foreground="#AEBCCD"/>
        <TextBox x:Name="KitBox" Grid.Row="2" Grid.Column="1" Margin="0,0,9,0"/>
        <Button x:Name="BrowseKit" Grid.Row="2" Grid.Column="2" Content="Browse / 浏览" Margin="0"/>
      </Grid>
    </Border>

    <Grid Grid.Row="2">
      <Grid.ColumnDefinitions><ColumnDefinition Width="1.03*"/><ColumnDefinition Width="0.97*"/></Grid.ColumnDefinitions>
      <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
        <StackPanel>
          <Border Style="{StaticResource Card}" Background="#17263A" BorderBrush="#3E6285">
            <StackPanel>
              <TextBlock x:Name="WizardStepText" Text="Step 1 of 7 / 第 1 步，共 7 步" Foreground="#73DFA4" FontWeight="SemiBold"/>
              <TextBlock x:Name="WizardTitle" Text="Build personal offline kit / 构建个人离线包" FontSize="22" FontWeight="SemiBold" Margin="0,7,0,0"/>
              <TextBlock x:Name="WizardDescription" Text="Select the two source files above. The GUI will verify and build everything locally. / 选择上方两个来源文件，GUI 会在本机验证并构建全部内容。" Foreground="#B6C5D7" TextWrapping="Wrap" Margin="0,7,0,12"/>
              <TextBlock Text="BUILD  →  VALIDATE  →  PREPARE  →  F7  →  INSTALL  →  RESTART  →  VERIFY" Foreground="#758DA7" FontFamily="Consolas" FontSize="11" Margin="0,0,0,12"/>
              <WrapPanel>
                <Button x:Name="NextActionButton" Style="{StaticResource Primary}" Content="Start step 1 / 开始第 1 步" FontSize="15" Padding="20,12"/>
                <Button x:Name="RefreshStateButton" Content="Refresh state / 刷新状态"/>
              </WrapPanel>
            </StackPanel>
          </Border>
          <Border Style="{StaticResource Card}">
            <StackPanel>
              <TextBlock Text="First build inputs / 首次构建输入" FontSize="17" FontWeight="SemiBold"/>
              <TextBlock Text="Only needed once. A completed personal kit is fully offline for later Windows reinstalls. / 只需首次提供；完成后的个人包可供以后重装系统完全离线使用。" Foreground="#94A8BE" TextWrapping="Wrap" Margin="0,6,0,4"/>
              <CheckBox x:Name="EulaCheck" Content="I have read and accept the AMD EULA / 我已阅读并接受 AMD EULA"/>
              <WrapPanel>
                <Button x:Name="EulaButton" Content="Read AMD EULA / 阅读 EULA"/>
                <Button x:Name="OpenKitButton" Content="Open kit / 打开目录"/>
                <Button x:Name="GuideButton" Content="Guide / 中英指南"/>
              </WrapPanel>
            </StackPanel>
          </Border>
          <Border Style="{StaticResource Card}">
            <Expander Header="Advanced recovery controls / 高级恢复控制（正常流程无需使用）" Foreground="#AFC0D3" IsExpanded="False">
              <StackPanel Margin="0,12,0,0">
                <TextBlock Text="The large recommended button above is the normal workflow. Use these only for diagnosis or recovery. / 正常安装只使用上方大按钮；以下仅供诊断或恢复。" Foreground="#8499AF" TextWrapping="Wrap" Margin="0,0,0,10"/>
                <WrapPanel>
                  <Button x:Name="BuildButton" Content="Build / 构建"/>
                  <Button x:Name="ValidateButton" Content="Validate / 验证包"/>
                  <Button x:Name="PrepareButton" Content="Prepare / 安全准备"/>
                  <Button x:Name="AdvancedButton" Content="Advanced startup / 高级启动"/>
                  <Button x:Name="InstallButton" Content="Install all / 安装全部"/>
                  <Button x:Name="NormalRestartButton" Content="Normal restart / 正常重启"/>
                  <Button x:Name="VerifyButton" Content="Verify / 最终验证"/>
                  <Button x:Name="SoftwareButton" Content="Repair AMD Software / 修复软件"/>
                  <Button x:Name="RestoreButton" Content="Restore security / 恢复安全"/>
                  <Button x:Name="RollbackButton" Content="Rollback driver / 回退驱动"/>
                </WrapPanel>
              </StackPanel>
            </Expander>
          </Border>
        </StackPanel>
      </ScrollViewer>

      <Border Grid.Column="1" Style="{StaticResource Card}" Margin="0,0,0,14">
        <Grid>
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
          <DockPanel><TextBlock Text="Activity / 运行日志" FontSize="17" FontWeight="SemiBold"/><Button x:Name="ClearButton" DockPanel.Dock="Right" Content="Clear / 清空" Padding="9,4" Margin="8,0,0,0"/></DockPanel>
          <ProgressBar x:Name="BusyBar" Grid.Row="1" Height="4" Margin="0,12,0,12" IsIndeterminate="False" Background="#192536" Foreground="#ED5A43"/>
          <TextBox x:Name="LogBox" Grid.Row="2" IsReadOnly="True" TextWrapping="NoWrap" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12"/>
        </Grid>
      </Border>
    </Grid>

    <Grid Grid.Row="3" Margin="0,2,0,0">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <TextBlock x:Name="StatusText" Text="Ready / 就绪" Foreground="#A3B3C7"/>
      <TextBlock Grid.Column="1" Text="PCI\VEN_1002&amp;DEV_7360&amp;SUBSYS_021E106B&amp;REV_41" Foreground="#61758C"/>
    </Grid>
  </Grid>
</Window>
'@

$reader = [Xml.XmlNodeReader]::new($xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)
function Get-Control([string]$Name) { $window.FindName($Name) }

$officialBox = Get-Control 'OfficialBox'
$kernelBox = Get-Control 'KernelBox'
$kitBox = Get-Control 'KitBox'; $kitBox.Text = $defaultKit
$logBox = Get-Control 'LogBox'
$statusText = Get-Control 'StatusText'
$busyBar = Get-Control 'BusyBar'
$wizardStepText = Get-Control 'WizardStepText'
$wizardTitle = Get-Control 'WizardTitle'
$wizardDescription = Get-Control 'WizardDescription'
$nextActionButton = Get-Control 'NextActionButton'
$taskButtons = @('NextActionButton','BuildButton','ValidateButton','PrepareButton','InstallButton','SoftwareButton','VerifyButton','RestoreButton','RollbackButton','NormalRestartButton') | ForEach-Object { Get-Control $_ }
$busyControls = $taskButtons + @('RefreshStateButton','BrowseOfficial','BrowseKernel','BrowseKit','EulaButton','OpenKitButton','GuideButton') | ForEach-Object { if ($_ -is [string]) { Get-Control $_ } else { $_ } }
$busyControls += @($officialBox,$kernelBox,$kitBox,(Get-Control 'EulaCheck'))
$script:PackageValidated = $false
$script:GuideStage = 'Build'
$script:CurrentTaskStage = ''

function Add-Log([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    $logBox.AppendText("$Text`r`n"); $logBox.ScrollToEnd()
}
function Set-Busy([bool]$Busy,[string]$Message) {
    $busyControls | ForEach-Object { $_.IsEnabled = -not $Busy }
    $busyBar.IsIndeterminate = $Busy; $statusText.Text = $Message
}
function Quote-Argument([string]$Value) {
    if ($Value -notmatch '[\s"]') { return $Value }
    '"' + $Value.Replace('"','\"') + '"'
}
function Start-ScriptTask {
    param([string]$Name,[string]$ScriptPath,[string[]]$Arguments=@(),[string]$Stage='')
    if ($null -ne $script:Process -and -not $script:Process.HasExited) { [Windows.MessageBox]::Show('A task is already running. / 已有任务运行中。','AMD 5600M') | Out-Null; return }
    if (-not (Test-Path -LiteralPath $ScriptPath -PathType Leaf)) { throw "Script missing: $ScriptPath" }
    $discard=''; while($script:OutputQueue.TryDequeue([ref]$discard)){}
    Add-Log ''; Add-Log ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'),$Name)
    $parts = @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Quote-Argument $ScriptPath)) + @($Arguments | ForEach-Object { Quote-Argument ([string]$_) })
    $info=[Diagnostics.ProcessStartInfo]::new(); $info.FileName='powershell.exe'; $info.Arguments=$parts -join ' '; $info.WorkingDirectory=$toolkitRoot
    $info.UseShellExecute=$false; $info.CreateNoWindow=$true; $info.RedirectStandardOutput=$true; $info.RedirectStandardError=$true
    $info.StandardOutputEncoding=[Text.Encoding]::UTF8; $info.StandardErrorEncoding=[Text.Encoding]::UTF8
    $script:Process=[Diagnostics.Process]::new(); $script:Process.StartInfo=$info; $script:Process.EnableRaisingEvents=$true
    $script:Process.add_OutputDataReceived({param($s,$e) if($null-ne $e.Data){$script:OutputQueue.Enqueue($e.Data)}})
    $script:Process.add_ErrorDataReceived({param($s,$e) if($null-ne $e.Data){$script:OutputQueue.Enqueue('ERROR: '+$e.Data)}})
    if(-not $script:Process.Start()){throw 'Could not start PowerShell task.'}
    $script:Process.BeginOutputReadLine(); $script:Process.BeginErrorReadLine(); $script:CurrentTask=$Name; $script:CurrentTaskStage=$Stage
    Set-Busy $true ("Running / 运行中: $Name")
}
function Get-DriverRoot { Join-Path $kitBox.Text 'Falcon_Driver_26.7.1' }
function Get-ActiveInstallerScript {
    $insideKit = Join-Path $kitBox.Text 'Install-AMD5600MFalcon2671.ps1'
    if (Test-Path -LiteralPath $insideKit -PathType Leaf) { return $insideKit }
    return $installerScript
}
function Get-InstallerArgs([string[]]$Extra=@()) { @('-DriverRoot',(Get-DriverRoot)) + $Extra }
function Browse-File([string]$Filter,[Windows.Controls.TextBox]$Target) {
    $dialog=[Microsoft.Win32.OpenFileDialog]::new(); $dialog.Filter=$Filter
    if($dialog.ShowDialog()){$Target.Text=$dialog.FileName}
}

function Read-JsonFileSafe([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    try { return (Get-Content -Raw -LiteralPath $Path | ConvertFrom-Json) } catch { return $null }
}

function Save-GuiPreferences {
    try {
        New-Item -ItemType Directory -Path $guiStateDirectory -Force | Out-Null
        [ordered]@{ SchemaVersion=1; KitPath=$kitBox.Text; SavedAt=(Get-Date).ToString('o') } |
            ConvertTo-Json | Set-Content -LiteralPath $guiPreferencesPath -Encoding UTF8
    } catch {
        Add-Log "Could not remember the kit path / 无法保存离线包路径: $($_.Exception.Message)"
    }
}

function Get-UiCodeIntegrityState {
    if (-not ('AMD5600MGui.CodeIntegrityNative' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace AMD5600MGui {
    [StructLayout(LayoutKind.Sequential)]
    public struct SystemCodeIntegrityInformation { public UInt32 Length; public UInt32 CodeIntegrityOptions; }
    public static class CodeIntegrityNative {
        [DllImport("ntdll.dll")]
        public static extern Int32 NtQuerySystemInformation(Int32 cls, ref SystemCodeIntegrityInformation info, Int32 length, out Int32 returned);
    }
}
'@
    }
    $info=[AMD5600MGui.SystemCodeIntegrityInformation]::new()
    $info.Length=[Runtime.InteropServices.Marshal]::SizeOf([type][AMD5600MGui.SystemCodeIntegrityInformation])
    $returned=0
    $status=[AMD5600MGui.CodeIntegrityNative]::NtQuerySystemInformation(103,[ref]$info,$info.Length,[ref]$returned)
    if($status-ne 0){return $null}
    [pscustomobject]@{Options=[uint32]$info.CodeIntegrityOptions;KernelEnabled=(([uint32]$info.CodeIntegrityOptions-band 1)-ne 0);Hvci=(([uint32]$info.CodeIntegrityOptions-band 0x0400)-ne 0)}
}

function Get-GuideState {
    if (-not (Test-Path -LiteralPath (Join-Path (Get-DriverRoot) 'u0202642.inf') -PathType Leaf)) { return 'Build' }
    $stateRoot = Split-Path -Parent (Get-ActiveInstallerScript)
    $validated = Read-JsonFileSafe (Join-Path $stateRoot 'VALIDATION-STATE-2671.json')
    if ($null -ne $validated -and [string]$validated.HardwareId -ieq 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41') { return 'Complete' }
    $rollback = Read-JsonFileSafe (Join-Path $stateRoot 'ROLLBACK-STATE-2671.json')
    if ($null -ne $rollback -and $null -ne $rollback.PSObject.Properties['CandidateInfPath']) {
        try {
            $boot=(Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters').BootId
            if ([int64]$rollback.InstallBootId -eq [int64]$boot) { return 'NormalRestart' }
            return 'Verify'
        } catch { return 'Verify' }
    }
    $ci=Get-UiCodeIntegrityState
    if($null-ne $ci -and -not $ci.KernelEnabled -and -not $ci.Hvci){return 'Install'}
    $security=Read-JsonFileSafe (Join-Path $stateRoot 'SECURITY-STATE-2671.json')
    if($null-ne $security -and $null-eq $security.PSObject.Properties['RestoredAt']){return 'Advanced'}
    if($script:PackageValidated){return 'Prepare'}
    return 'Validate'
}

function Update-WizardState {
    $stage=Get-GuideState; $script:GuideStage=$stage
    $map=@{
        Build=@('1','Build personal offline kit / 构建个人离线包','Select the official AMD installer and compatible kernel above, accept the EULA, then continue. / 选择上方官方安装器和兼容内核，接受 EULA 后继续。','Build kit / 构建离线包')
        Validate=@('2','Validate every file / 验证全部文件','The GUI will check 188 files, fixed hashes and embedded signatures. / GUI 将检查 188 个文件、固定哈希和嵌入签名。','Validate kit / 验证安装包')
        Prepare=@('3','Prepare Windows security / 准备 Windows 安全设置','Save the current Memory Integrity setting and prepare one special F7 boot. / 保存当前内存完整性设置并准备一次 F7 特殊启动。','Prepare security / 准备安全设置')
        Advanced=@('4','Restart to option 7/F7 / 重启并选择 7/F7','Save your work. In Startup Settings choose 7 or F7, then reopen this same GUI. / 保存工作，在启动设置选择 7 或 F7，之后重新打开本 GUI。','Open Advanced Startup / 进入高级启动')
        Install=@('5','Install driver and AMD Software / 安装驱动与软件','One click installs the exact driver plus Settings, DVR and WVR, with automatic checks and rollback on driver failure. / 一次点击安装精确驱动及 Settings、DVR、WVR，并自动检查。','Install everything / 一键安装全部')
        NormalRestart=@('6','Perform a normal restart / 执行正常重启','Installation is bound. Restart normally now—do not choose F7 this time. / 安装已绑定，现在正常重启；这次不要选择 F7。','Restart normally / 正常重启')
        Verify=@('7','Final verification / 最终验证','Verify the new boot, Code 0, HVCI, running kernel, MSI version and signed RadeonSoftware.exe. / 验证新启动、Code 0、HVCI、运行内核、MSI 和控制面板签名。','Run final verification / 执行最终验证')
        Complete=@('7','Installation verified / 安装验证完成','All required checks passed. You may open AMD Software or keep this kit for a future offline reinstall. / 所有必需检查已通过，可打开 AMD Software，并保存本包供以后离线重装。','Open AMD Software / 打开 AMD Software')
    }
    $item=$map[$stage]
    $wizardStepText.Text="Step $($item[0]) of 7 / 第 $($item[0]) 步，共 7 步"
    $wizardTitle.Text=$item[1];$wizardDescription.Text=$item[2];$nextActionButton.Content=$item[3]
    $statusText.Text="Recommended next step / 推荐下一步: $stage"
}

function Request-AdvancedRestart {
    $a=[Windows.MessageBox]::Show('Save all work. Restart to Advanced Startup now, then choose option 7/F7? / 请保存工作。现在重启到高级启动，然后选择 7/F7？','Advanced Startup','YesNo','Warning')
    if($a-eq'Yes'){Start-Process shutdown.exe -ArgumentList '/r /o /t 0' -Verb RunAs}
}
function Request-NormalRestart {
    $a=[Windows.MessageBox]::Show('Restart Windows normally now? Do NOT choose F7 this time. / 现在正常重启 Windows？这次不要选择 F7。','Normal restart / 正常重启','YesNo','Warning')
    if($a-eq'Yes'){Start-Process shutdown.exe -ArgumentList '/r /t 0' -Verb RunAs}
}

function Invoke-RecommendedAction {
    switch($script:GuideStage){
        'Build' {
            if(-not(Get-Control 'EulaCheck').IsChecked){[Windows.MessageBox]::Show('Read and accept the AMD EULA first. / 请先阅读并接受 AMD EULA。','AMD EULA')|Out-Null;return}
            if([string]::IsNullOrWhiteSpace($officialBox.Text)-or[string]::IsNullOrWhiteSpace($kernelBox.Text)){[Windows.MessageBox]::Show('Select the official installer and compatible kernel above. / 请选择上方官方安装器和兼容内核。','AMD 5600M')|Out-Null;return}
            Save-GuiPreferences
            Start-ScriptTask 'Build personal offline kit / 构建个人离线包' $builderScript @('-OfficialInstallerPath',$officialBox.Text,'-CompatibleKernelPath',$kernelBox.Text,'-OutputRoot',$kitBox.Text,'-AcceptAmdEula') 'Build'
        }
        'Validate' {Start-ScriptTask 'Validate kit / 验证安装包' (Get-ActiveInstallerScript) (Get-InstallerArgs) 'Validate'}
        'Prepare' {Start-ScriptTask 'Prepare Memory Integrity / 准备安全设置' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Prepare')) 'Prepare'}
        'Advanced' {Request-AdvancedRestart}
        'Install' {
            $a=[Windows.MessageBox]::Show('The GUI will install the validated driver and AMD Software 26.7.1. Continue? / GUI 将安装已验证驱动与 AMD Software 26.7.1，是否继续？','Install / 安装','YesNo','Warning')
            if($a-eq'Yes'){Start-ScriptTask 'Install driver + AMD Software / 一键安装全部' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Deploy','-InstallSoftware')) 'Install'}
        }
        'NormalRestart' {Request-NormalRestart}
        'Verify' {Start-ScriptTask 'Final post-reboot verification / 最终验证' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Verify')) 'Verify'}
        'Complete' {Start-Process 'C:\Program Files\AMD\CNext\CNext\RadeonSoftware.exe'}
    }
}

$timer=[Windows.Threading.DispatcherTimer]::new(); $timer.Interval=[TimeSpan]::FromMilliseconds(250)
$timer.Add_Tick({
    $line=''; while($script:OutputQueue.TryDequeue([ref]$line)){Add-Log $line}
    if($null-ne $script:Process -and $script:Process.HasExited){
        $script:Process.WaitForExit()
        $line=''; while($script:OutputQueue.TryDequeue([ref]$line)){Add-Log $line}
        $code=$script:Process.ExitCode; $script:Process.Dispose(); $script:Process=$null
        if($code-eq 0){
            if($script:CurrentTaskStage-eq'Validate'){$script:PackageValidated=$true}
            Add-Log ("Completed / 完成: $($script:CurrentTask)");Set-Busy $false 'Completed / 完成';Update-WizardState
        }
        else{Add-Log ("FAILED / 失败 (exit $code): $($script:CurrentTask)");Set-Busy $false 'Failed — read the log / 失败，请查看日志';Update-WizardState;[Windows.MessageBox]::Show('The step failed and no error was hidden. Read the Activity log, then retry the same large button. / 本步骤失败且错误未隐藏，请查看日志后重试同一个大按钮。','AMD 5600M')|Out-Null}
    }
}); $timer.Start()

(Get-Control 'BrowseOfficial').Add_Click({Browse-File 'AMD installer (*.exe)|*.exe|All files (*.*)|*.*' $officialBox})
(Get-Control 'BrowseKernel').Add_Click({Browse-File 'AMD kernel (amdkmdag.sys)|amdkmdag.sys|SYS files (*.sys)|*.sys' $kernelBox})
(Get-Control 'BrowseKit').Add_Click({$d=[Forms.FolderBrowserDialog]::new();$d.Description='Select or name the offline-kit folder / 选择离线包目录';if($d.ShowDialog()-eq[Forms.DialogResult]::OK){$kitBox.Text=$d.SelectedPath;$script:PackageValidated=$false;Save-GuiPreferences;Update-WizardState}})
(Get-Control 'OpenKitButton').Add_Click({if(-not(Test-Path -LiteralPath $kitBox.Text)){New-Item -ItemType Directory -Path $kitBox.Text -Force|Out-Null};Start-Process explorer.exe -ArgumentList ("`"{0}`"" -f $kitBox.Text)})
(Get-Control 'EulaButton').Add_Click({Start-Process 'https://www.amd.com/en/legal/eula/amd-software-eula.html'})
(Get-Control 'GuideButton').Add_Click({$p=Join-Path $toolkitRoot 'README.zh-CN.md';if(Test-Path $p){Start-Process $p}else{Start-Process 'https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder'}})
(Get-Control 'ClearButton').Add_Click({$logBox.Clear()})
(Get-Control 'RefreshStateButton').Add_Click({Update-WizardState;Add-Log 'Wizard state refreshed / 向导状态已刷新。'})
(Get-Control 'NextActionButton').Add_Click({Invoke-RecommendedAction})

(Get-Control 'BuildButton').Add_Click({
    if(-not(Get-Control 'EulaCheck').IsChecked){[Windows.MessageBox]::Show('Read and accept the AMD EULA first. / 请先阅读并接受 AMD EULA。','AMD EULA')|Out-Null;return}
    if([string]::IsNullOrWhiteSpace($officialBox.Text)-or[string]::IsNullOrWhiteSpace($kernelBox.Text)){[Windows.MessageBox]::Show('Select the official installer and compatible kernel. / 请选择官方安装器和兼容内核。','AMD 5600M')|Out-Null;return}
    Save-GuiPreferences
    Start-ScriptTask 'Build personal offline kit / 构建个人离线包' $builderScript @('-OfficialInstallerPath',$officialBox.Text,'-CompatibleKernelPath',$kernelBox.Text,'-OutputRoot',$kitBox.Text,'-AcceptAmdEula') 'Build'
})
(Get-Control 'ValidateButton').Add_Click({Start-ScriptTask 'Validate kit / 验证安装包' (Get-ActiveInstallerScript) (Get-InstallerArgs) 'Validate'})
(Get-Control 'PrepareButton').Add_Click({Start-ScriptTask 'Prepare Memory Integrity / 准备安全设置' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Prepare')) 'Prepare'})
(Get-Control 'InstallButton').Add_Click({
    if(-not(Test-Path -LiteralPath (Join-Path (Get-DriverRoot) 'u0202642.inf'))){[Windows.MessageBox]::Show('Build or select a complete offline kit first. / 请先构建或选择完整离线包。','AMD 5600M')|Out-Null;return}
    $a=[Windows.MessageBox]::Show('Confirm this boot used Advanced Startup option 7/F7. The driver and AMD Software will be installed, then one NORMAL restart is required. / 确认本次启动已选择 7/F7；安装后必须正常重启一次。','Install / 安装','YesNo','Warning')
    if($a-eq'Yes'){Start-ScriptTask 'Install driver + AMD Software / 一键安装' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Deploy','-InstallSoftware')) 'Install'}
})
(Get-Control 'SoftwareButton').Add_Click({Start-ScriptTask 'AMD Software 26.7.1 repair / 修复软件' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-InstallSoftware')) 'Software'})
(Get-Control 'VerifyButton').Add_Click({Start-ScriptTask 'Post-reboot verification / 重启后验证' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Verify')) 'Verify'})
(Get-Control 'RestoreButton').Add_Click({Start-ScriptTask 'Restore Memory Integrity / 恢复安全设置' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-RestoreSecurity')) 'Restore'})
(Get-Control 'RollbackButton').Add_Click({$a=[Windows.MessageBox]::Show('Restore the pre-install driver if it remains in Driver Store? / 恢复安装前驱动？','Rollback / 回退','YesNo','Warning');if($a-eq'Yes'){Start-ScriptTask 'Rollback driver / 回退驱动' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Rollback')) 'Rollback'}})
(Get-Control 'AdvancedButton').Add_Click({Request-AdvancedRestart})
(Get-Control 'NormalRestartButton').Add_Click({Request-NormalRestart})

$window.Add_Closing({if($null-ne $script:Process -and-not $script:Process.HasExited){[Windows.MessageBox]::Show('A task is running. Keep this window open. / 任务运行中，请保持窗口打开。','AMD 5600M')|Out-Null;$_.Cancel=$true}})
Add-Log 'Falcon 26.7.1 guided toolkit ready / 向导已就绪。'
Add-Log 'Validated profile: MacBookPro16,4 + DEV_7360/SUBSYS_021E106B only.'
Add-Log 'A complete personal kit works offline after you build it once.'
Update-WizardState

if($SmokeTest){[pscustomobject]@{Title=$window.Title;TaskButtons=$taskButtons.Count;DefaultKit=$kitBox.Text;GuideStage=$script:GuideStage;NextAction=$nextActionButton.Content}|ConvertTo-Json -Compress;$timer.Stop();return}
if(-not[string]::IsNullOrWhiteSpace($RenderPreviewPath)){
    $preview=[IO.Path]::GetFullPath($RenderPreviewPath);$parent=Split-Path -Parent $preview;if(-not(Test-Path $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
    $window.Show();$window.UpdateLayout();$bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new([int]$window.ActualWidth,[int]$window.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($window)
    $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new();$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap));$stream=[IO.File]::Open($preview,[IO.FileMode]::Create);try{$encoder.Save($stream)}finally{$stream.Dispose()};$window.Close();$timer.Stop();Write-Host $preview;return
}
[void]$window.ShowDialog()
