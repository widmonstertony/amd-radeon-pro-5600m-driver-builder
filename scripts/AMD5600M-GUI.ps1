#Requires -Version 5.1

[CmdletBinding()]
param(
    [switch]$SmokeTest,
    [string]$RenderPreviewPath = ''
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
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-STA','-File',("`"{0}`"" -f $PSCommandPath))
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
$defaultKit = if (Test-Path -LiteralPath (Join-Path $toolkitRoot 'Falcon_Driver_26.7.1\u0202642.inf')) { $toolkitRoot } else { Join-Path $profilePath 'Downloads\AMD5600M-Falcon-26.7.1-OfflineKit' }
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
          <Border Style="{StaticResource Card}">
            <StackPanel>
              <TextBlock Text="A · Build once / 首次构建" FontSize="17" FontWeight="SemiBold"/>
              <TextBlock Text="Creates your complete reusable kit locally. GitHub does not contain AMD binaries. / 在本机生成可永久保存的完整包；GitHub 不含 AMD 二进制。" Foreground="#94A8BE" TextWrapping="Wrap" Margin="0,6,0,4"/>
              <CheckBox x:Name="EulaCheck" Content="I have read and accept the AMD EULA / 我已阅读并接受 AMD EULA"/>
              <WrapPanel>
                <Button x:Name="BuildButton" Style="{StaticResource Primary}" Content="Build personal offline kit / 构建个人离线包"/>
                <Button x:Name="EulaButton" Content="AMD EULA"/>
                <Button x:Name="OpenKitButton" Content="Open kit / 打开目录"/>
              </WrapPanel>
            </StackPanel>
          </Border>
          <Border Style="{StaticResource Card}">
            <StackPanel>
              <TextBlock Text="B · Prepare once / 安装准备" FontSize="17" FontWeight="SemiBold"/>
              <TextBlock Text="Temporarily turns off Memory Integrity configuration, then opens Advanced Startup. Choose 7/F7. / 临时关闭内存完整性配置，然后进入高级启动并选择 7/F7。" Foreground="#F0BD78" TextWrapping="Wrap" Margin="0,6,0,10"/>
              <WrapPanel>
                <Button x:Name="ValidateButton" Content="Validate kit / 验证安装包"/>
                <Button x:Name="PrepareButton" Content="1. Prepare security / 准备安全设置"/>
                <Button x:Name="AdvancedButton" Content="2. Advanced startup / 高级启动"/>
              </WrapPanel>
            </StackPanel>
          </Border>
          <Border Style="{StaticResource Card}">
            <StackPanel>
              <TextBlock Text="C · Install and verify / 安装与验证" FontSize="17" FontWeight="SemiBold"/>
              <TextBlock Text="After choosing 7/F7, reopen this GUI and install. Then perform one normal restart and verify. / 选择 7/F7 后重新打开本界面安装，再正常重启一次并验证。" Foreground="#94A8BE" TextWrapping="Wrap" Margin="0,6,0,10"/>
              <WrapPanel>
                <Button x:Name="InstallButton" Style="{StaticResource Primary}" Content="3. Install driver + AMD Software / 一键安装"/>
                <Button x:Name="SoftwareButton" Content="AMD Software only / 仅软件"/>
                <Button x:Name="VerifyButton" Content="4. Verify after reboot / 重启后验证"/>
              </WrapPanel>
              <WrapPanel>
                <Button x:Name="RestoreButton" Content="Restore Memory Integrity / 恢复安全设置"/>
                <Button x:Name="RollbackButton" Content="Rollback driver / 回退驱动"/>
                <Button x:Name="GuideButton" Content="Guide / 中英指南"/>
              </WrapPanel>
            </StackPanel>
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
$taskButtons = @('BuildButton','ValidateButton','PrepareButton','InstallButton','SoftwareButton','VerifyButton','RestoreButton','RollbackButton') | ForEach-Object { Get-Control $_ }

function Add-Log([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    $logBox.AppendText("$Text`r`n"); $logBox.ScrollToEnd()
}
function Set-Busy([bool]$Busy,[string]$Message) {
    $taskButtons | ForEach-Object { $_.IsEnabled = -not $Busy }
    $busyBar.IsIndeterminate = $Busy; $statusText.Text = $Message
}
function Quote-Argument([string]$Value) {
    if ($Value -notmatch '[\s"]') { return $Value }
    '"' + $Value.Replace('"','\"') + '"'
}
function Start-ScriptTask {
    param([string]$Name,[string]$ScriptPath,[string[]]$Arguments=@())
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
    $script:Process.BeginOutputReadLine(); $script:Process.BeginErrorReadLine(); $script:CurrentTask=$Name
    Set-Busy $true ("Running / 运行中: $Name")
}
function Get-DriverRoot { Join-Path $kitBox.Text 'Falcon_Driver_26.7.1' }
function Get-InstallerArgs([string[]]$Extra=@()) { @('-DriverRoot',(Get-DriverRoot)) + $Extra }
function Browse-File([string]$Filter,[Windows.Controls.TextBox]$Target) {
    $dialog=[Microsoft.Win32.OpenFileDialog]::new(); $dialog.Filter=$Filter
    if($dialog.ShowDialog()){$Target.Text=$dialog.FileName}
}

$timer=[Windows.Threading.DispatcherTimer]::new(); $timer.Interval=[TimeSpan]::FromMilliseconds(250)
$timer.Add_Tick({
    $line=''; while($script:OutputQueue.TryDequeue([ref]$line)){Add-Log $line}
    if($null-ne $script:Process -and $script:Process.HasExited){
        $code=$script:Process.ExitCode; $script:Process.Dispose(); $script:Process=$null
        if($code-eq 0){Add-Log ("Completed / 完成: $($script:CurrentTask)");Set-Busy $false 'Completed / 完成'}
        else{Add-Log ("FAILED / 失败 (exit $code): $($script:CurrentTask)");Set-Busy $false 'Failed — read the log / 失败，请查看日志';[Windows.MessageBox]::Show('The task failed. Read the Activity log; no error is hidden. / 任务失败，请查看运行日志。','AMD 5600M')|Out-Null}
    }
}); $timer.Start()

(Get-Control 'BrowseOfficial').Add_Click({Browse-File 'AMD installer (*.exe)|*.exe|All files (*.*)|*.*' $officialBox})
(Get-Control 'BrowseKernel').Add_Click({Browse-File 'AMD kernel (amdkmdag.sys)|amdkmdag.sys|SYS files (*.sys)|*.sys' $kernelBox})
(Get-Control 'BrowseKit').Add_Click({$d=[Forms.FolderBrowserDialog]::new();$d.Description='Select or name the offline-kit folder / 选择离线包目录';if($d.ShowDialog()-eq[Forms.DialogResult]::OK){$kitBox.Text=$d.SelectedPath}})
(Get-Control 'OpenKitButton').Add_Click({if(-not(Test-Path -LiteralPath $kitBox.Text)){New-Item -ItemType Directory -Path $kitBox.Text -Force|Out-Null};Start-Process explorer.exe -ArgumentList ("`"{0}`"" -f $kitBox.Text)})
(Get-Control 'EulaButton').Add_Click({Start-Process 'https://www.amd.com/en/legal/eula/amd-software-eula.html'})
(Get-Control 'GuideButton').Add_Click({$p=Join-Path $toolkitRoot 'README.zh-CN.md';if(Test-Path $p){Start-Process $p}else{Start-Process 'https://github.com/widmonstertony/amd-radeon-pro-5600m-driver-builder'}})
(Get-Control 'ClearButton').Add_Click({$logBox.Clear()})

(Get-Control 'BuildButton').Add_Click({
    if(-not(Get-Control 'EulaCheck').IsChecked){[Windows.MessageBox]::Show('Read and accept the AMD EULA first. / 请先阅读并接受 AMD EULA。','AMD EULA')|Out-Null;return}
    if([string]::IsNullOrWhiteSpace($officialBox.Text)-or[string]::IsNullOrWhiteSpace($kernelBox.Text)){[Windows.MessageBox]::Show('Select the official installer and compatible kernel. / 请选择官方安装器和兼容内核。','AMD 5600M')|Out-Null;return}
    Start-ScriptTask 'Build personal offline kit / 构建个人离线包' $builderScript @('-OfficialInstallerPath',$officialBox.Text,'-CompatibleKernelPath',$kernelBox.Text,'-OutputRoot',$kitBox.Text,'-AcceptAmdEula')
})
(Get-Control 'ValidateButton').Add_Click({Start-ScriptTask 'Validate kit / 验证安装包' $installerScript (Get-InstallerArgs)})
(Get-Control 'PrepareButton').Add_Click({Start-ScriptTask 'Prepare Memory Integrity / 准备安全设置' $installerScript (Get-InstallerArgs @('-Prepare'))})
(Get-Control 'InstallButton').Add_Click({
    if(-not(Test-Path -LiteralPath (Join-Path (Get-DriverRoot) 'u0202642.inf'))){[Windows.MessageBox]::Show('Build or select a complete offline kit first. / 请先构建或选择完整离线包。','AMD 5600M')|Out-Null;return}
    $a=[Windows.MessageBox]::Show('Confirm this boot used Advanced Startup option 7/F7. The driver and AMD Software will be installed, then one NORMAL restart is required. / 确认本次启动已选择 7/F7；安装后必须正常重启一次。','Install / 安装','YesNo','Warning')
    if($a-eq'Yes'){Start-ScriptTask 'Install driver + AMD Software / 一键安装' $installerScript (Get-InstallerArgs @('-Deploy','-InstallSoftware'))}
})
(Get-Control 'SoftwareButton').Add_Click({Start-ScriptTask 'AMD Software 26.7.1 / 仅安装软件' $installerScript (Get-InstallerArgs @('-InstallSoftware'))})
(Get-Control 'VerifyButton').Add_Click({Start-ScriptTask 'Post-reboot verification / 重启后验证' $installerScript (Get-InstallerArgs @('-Verify'))})
(Get-Control 'RestoreButton').Add_Click({Start-ScriptTask 'Restore Memory Integrity / 恢复安全设置' $installerScript (Get-InstallerArgs @('-RestoreSecurity'))})
(Get-Control 'RollbackButton').Add_Click({$a=[Windows.MessageBox]::Show('Restore the pre-install driver if it remains in Driver Store? / 恢复安装前驱动？','Rollback / 回退','YesNo','Warning');if($a-eq'Yes'){Start-ScriptTask 'Rollback driver / 回退驱动' $installerScript (Get-InstallerArgs @('-Rollback'))}})
(Get-Control 'AdvancedButton').Add_Click({$a=[Windows.MessageBox]::Show('Save all work. Restart to Advanced Startup now? / 请保存工作，现在重启到高级启动？','Advanced Startup','YesNo','Warning');if($a-eq'Yes'){Start-Process shutdown.exe -ArgumentList '/r /o /t 0' -Verb RunAs}})

$window.Add_Closing({if($null-ne $script:Process -and-not $script:Process.HasExited){[Windows.MessageBox]::Show('A task is running. Keep this window open. / 任务运行中，请保持窗口打开。','AMD 5600M')|Out-Null;$_.Cancel=$true}})
Add-Log 'Falcon 26.7.1 guided toolkit ready / 向导已就绪。'
Add-Log 'Validated profile: MacBookPro16,4 + DEV_7360/SUBSYS_021E106B only.'
Add-Log 'A complete personal kit works offline after you build it once.'

if($SmokeTest){[pscustomobject]@{Title=$window.Title;TaskButtons=$taskButtons.Count;DefaultKit=$kitBox.Text}|ConvertTo-Json -Compress;$timer.Stop();return}
if(-not[string]::IsNullOrWhiteSpace($RenderPreviewPath)){
    $preview=[IO.Path]::GetFullPath($RenderPreviewPath);$parent=Split-Path -Parent $preview;if(-not(Test-Path $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
    $window.Show();$window.UpdateLayout();$bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new([int]$window.ActualWidth,[int]$window.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($window)
    $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new();$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap));$stream=[IO.File]::Open($preview,[IO.FileMode]::Create);try{$encoder.Save($stream)}finally{$stream.Dispose()};$window.Close();$timer.Stop();Write-Host $preview;return
}
[void]$window.ShowDialog()
