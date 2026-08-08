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
    $arguments = @('-NoProfile','-ExecutionPolicy','Bypass','-STA','-File',("`"{0}`"" -f $PSCommandPath))
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $arguments
    return
}

Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
Add-Type -AssemblyName System.Windows.Forms

$toolkitRoot = Split-Path -Parent $PSScriptRoot
$userProfilePath = [Environment]::GetEnvironmentVariable('USERPROFILE')
if ([string]::IsNullOrWhiteSpace($userProfilePath)) { $userProfilePath = [Environment]::GetFolderPath('Personal') | Split-Path -Parent }
$defaultWorkspace = Join-Path $userProfilePath 'Downloads\AMD5600M-Falcon-26.6.1'
$defaultReady = Join-Path $defaultWorkspace 'AMD5600M-Falcon-26.6.1-Ready'
$script:Process = $null
$script:OutputQueue = [Collections.Concurrent.ConcurrentQueue[string]]::new()
$script:CurrentTask = ''

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="AMD Radeon Pro 5600M Falcon Toolkit" Height="790" Width="1080"
        MinHeight="720" MinWidth="960" WindowStartupLocation="CenterScreen"
        Background="#0B1018" Foreground="#EEF2F8" FontFamily="Segoe UI">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Background" Value="#202B3B"/><Setter Property="Foreground" Value="#F6F8FC"/>
      <Setter Property="BorderBrush" Value="#33445C"/><Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="13,9"/><Setter Property="Margin" Value="0,0,10,10"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="FontSize" Value="13"/>
      <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#2C3B50"/></Trigger></Style.Triggers>
    </Style>
    <Style x:Key="PrimaryButton" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="#D94A35"/><Setter Property="BorderBrush" Value="#F2705C"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="#F05B43"/></Trigger></Style.Triggers>
    </Style>
    <Style TargetType="TextBox"><Setter Property="Background" Value="#111A27"/><Setter Property="Foreground" Value="#EEF2F8"/><Setter Property="BorderBrush" Value="#33445C"/><Setter Property="Padding" Value="8"/></Style>
    <Style TargetType="CheckBox"><Setter Property="Foreground" Value="#D6DEEA"/><Setter Property="Margin" Value="0,7,0,8"/></Style>
    <Style x:Key="Card" TargetType="Border"><Setter Property="Background" Value="#121A26"/><Setter Property="BorderBrush" Value="#263449"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="10"/><Setter Property="Padding" Value="18"/><Setter Property="Margin" Value="0,0,14,14"/></Style>
  </Window.Resources>
  <Grid Margin="24">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid Grid.Row="0" Margin="0,0,0,18">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <StackPanel>
        <TextBlock Text="AMD Radeon Pro 5600M · Falcon 26.6.1" FontSize="27" FontWeight="SemiBold"/>
        <TextBlock Text="单包下载、构建、驱动 + AMD Software 安装 / Single-package download, build and install" Foreground="#93A4BA" FontSize="13" Margin="0,5,0,0"/>
      </StackPanel>
      <Border Grid.Column="1" Background="#183728" BorderBrush="#2E7D52" BorderThickness="1" CornerRadius="16" Padding="13,6" VerticalAlignment="Center">
        <TextBlock x:Name="AdminBadge" Text="Administrator / 管理员" Foreground="#77E1A4" FontWeight="SemiBold"/>
      </Border>
    </Grid>

    <Border Grid.Row="1" Style="{StaticResource Card}" Margin="0,0,0,14">
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition Width="150"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <TextBlock Text="工作目录 / Workspace" VerticalAlignment="Center" Foreground="#AAB8CB"/>
        <TextBox x:Name="WorkspaceBox" Grid.Column="1" Margin="0,0,10,8"/>
        <Button x:Name="BrowseWorkspaceButton" Grid.Column="2" Content="浏览 / Browse" Margin="0,0,0,8"/>
        <TextBlock Grid.Row="1" Text="最终单包 / Ready kit" VerticalAlignment="Center" Foreground="#AAB8CB"/>
        <TextBox x:Name="ReadyBox" Grid.Row="1" Grid.Column="1" Margin="0,0,10,0"/>
        <Button x:Name="OpenFolderButton" Grid.Row="1" Grid.Column="2" Content="打开 / Open" Margin="0"/>
      </Grid>
    </Border>

    <Grid Grid.Row="2">
      <Grid.ColumnDefinitions><ColumnDefinition Width="1.02*"/><ColumnDefinition Width="0.98*"/></Grid.ColumnDefinitions>
      <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
      <StackPanel>
        <Border Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="1  下载并构建 / Download &amp; build" FontSize="17" FontWeight="SemiBold"/>
            <TextBlock Text="直接从 AMD 与 Project Falcon 下载，经固定哈希验证后只生成一套驱动。" Foreground="#93A4BA" TextWrapping="Wrap" Margin="0,6,0,5"/>
            <CheckBox x:Name="EulaCheck" Content="我已阅读并接受 AMD EULA / I have read and accept the AMD EULA"/>
            <CheckBox x:Name="CleanupCheck" Content="成功后删除下载与解压临时文件 / Delete temporary sources after success" IsChecked="False"/>
            <WrapPanel>
              <Button x:Name="PrepareButton" Style="{StaticResource PrimaryButton}" Content="下载 + 构建单包 / Download + Build"/>
              <Button x:Name="AmdNotesButton" Content="AMD 官方说明 / Release notes"/>
            </WrapPanel>
          </StackPanel>
        </Border>
        <Border Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="2  安装 / Install" FontSize="17" FontWeight="SemiBold"/>
            <TextBlock Text="首次绑定改签 INF 前，需要本次启动从高级启动选择 7/F7。不会写入永久 testsigning。" Foreground="#F2BD77" TextWrapping="Wrap" Margin="0,6,0,10"/>
            <WrapPanel>
              <Button x:Name="AdvancedBootButton" Content="重启到高级启动 / Advanced startup"/>
              <Button x:Name="InstallButton" Style="{StaticResource PrimaryButton}" Content="一键安装驱动 + AMD Software"/>
              <Button x:Name="SoftwareButton" Content="仅安装 AMD Software"/>
            </WrapPanel>
          </StackPanel>
        </Border>
        <Border Style="{StaticResource Card}">
          <StackPanel>
            <TextBlock Text="3  验证与恢复 / Verify &amp; recover" FontSize="17" FontWeight="SemiBold"/>
            <WrapPanel Margin="0,10,0,0">
              <Button x:Name="ValidateButton" Content="静态验证 / Validate package"/>
              <Button x:Name="VerifyButton" Content="重启后验证 / Verify after reboot"/>
              <Button x:Name="SecurityButton" Content="安全状态 / Security audit"/>
              <Button x:Name="RollbackButton" Content="卸载 Falcon / Uninstall"/>
            </WrapPanel>
          </StackPanel>
        </Border>
      </StackPanel>
      </ScrollViewer>

      <Border Grid.Column="1" Style="{StaticResource Card}" Margin="0,0,0,14">
        <Grid>
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
          <DockPanel>
            <TextBlock Text="运行日志 / Activity" FontSize="17" FontWeight="SemiBold"/>
            <Button x:Name="ClearLogButton" Content="清空 / Clear" DockPanel.Dock="Right" Padding="9,4" Margin="8,0,0,0"/>
          </DockPanel>
          <ProgressBar x:Name="BusyBar" Grid.Row="1" Height="4" Margin="0,12,0,12" IsIndeterminate="False" Background="#1A2635" Foreground="#ED5A43"/>
          <TextBox x:Name="LogBox" Grid.Row="2" IsReadOnly="True" TextWrapping="NoWrap" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12"/>
        </Grid>
      </Border>
    </Grid>

    <Grid Grid.Row="3" Margin="0,3,0,0">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <TextBlock x:Name="StatusText" Text="就绪 / Ready" Foreground="#9FB0C4" VerticalAlignment="Center"/>
      <TextBlock Grid.Column="1" Text="MacBookPro16,4 · PCI\VEN_1002&amp;DEV_7360&amp;SUBSYS_021E106B" Foreground="#65778E"/>
    </Grid>
  </Grid>
</Window>
'@

$reader = [Xml.XmlNodeReader]::new($xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)
function Get-Control([string]$Name) { $window.FindName($Name) }

$workspaceBox = Get-Control 'WorkspaceBox'; $workspaceBox.Text = $defaultWorkspace
$readyBox = Get-Control 'ReadyBox'; $readyBox.Text = $defaultReady
$logBox = Get-Control 'LogBox'
$statusText = Get-Control 'StatusText'
$busyBar = Get-Control 'BusyBar'
$allTaskButtons = @('PrepareButton','ValidateButton','InstallButton','SoftwareButton','VerifyButton','SecurityButton','RollbackButton') | ForEach-Object { Get-Control $_ }

function Add-Log([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    $logBox.AppendText("$Text`r`n")
    $logBox.ScrollToEnd()
}

function Set-Busy([bool]$Busy, [string]$Message) {
    $allTaskButtons | ForEach-Object { $_.IsEnabled = -not $Busy }
    $busyBar.IsIndeterminate = $Busy
    $statusText.Text = $Message
}

function Quote-Argument([string]$Value) {
    if ($Value -notmatch '[\s"]') { return $Value }
    return '"' + ($Value.Replace('\','\').Replace('"','\"')) + '"'
}

function Start-ScriptTask {
    param([string]$Name, [string]$ScriptPath, [string[]]$Arguments = @())
    if ($null -ne $script:Process -and -not $script:Process.HasExited) {
        [System.Windows.MessageBox]::Show('已有任务正在运行 / A task is already running.','AMD 5600M') | Out-Null
        return
    }
    if (-not (Test-Path -LiteralPath $ScriptPath -PathType Leaf)) { throw "Script missing: $ScriptPath" }
    $discarded = ''
    while ($script:OutputQueue.TryDequeue([ref]$discarded)) { }
    Add-Log ""
    Add-Log ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'),$Name)
    $parts = @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Quote-Argument $ScriptPath)) + @($Arguments | ForEach-Object { Quote-Argument ([string]$_) })
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = 'powershell.exe'
    $info.Arguments = $parts -join ' '
    $info.WorkingDirectory = $toolkitRoot
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = [Text.Encoding]::UTF8
    $info.StandardErrorEncoding = [Text.Encoding]::UTF8
    $script:Process = [Diagnostics.Process]::new()
    $script:Process.StartInfo = $info
    $script:Process.EnableRaisingEvents = $true
    $script:Process.add_OutputDataReceived({ param($sender,$eventArgs) if ($null -ne $eventArgs.Data) { $script:OutputQueue.Enqueue($eventArgs.Data) } })
    $script:Process.add_ErrorDataReceived({ param($sender,$eventArgs) if ($null -ne $eventArgs.Data) { $script:OutputQueue.Enqueue("ERROR: $($eventArgs.Data)") } })
    if (-not $script:Process.Start()) { throw 'Could not start PowerShell task.' }
    $script:Process.BeginOutputReadLine(); $script:Process.BeginErrorReadLine()
    $script:CurrentTask = $Name
    Set-Busy $true ("运行中 / Running: {0}" -f $Name)
}

$timer = [Windows.Threading.DispatcherTimer]::new()
$timer.Interval = [TimeSpan]::FromMilliseconds(250)
$timer.Add_Tick({
    $line = ''
    while ($script:OutputQueue.TryDequeue([ref]$line)) { Add-Log $line }
    if ($null -ne $script:Process -and $script:Process.HasExited) {
        $exitCode = $script:Process.ExitCode
        $script:Process.Dispose(); $script:Process = $null
        if ($exitCode -eq 0) {
            Add-Log ("完成 / Completed: {0}" -f $script:CurrentTask)
            Set-Busy $false '完成 / Completed'
        }
        else {
            Add-Log ("失败 / Failed (exit {0}): {1}" -f $exitCode,$script:CurrentTask)
            Set-Busy $false ("失败 / Failed: {0}" -f $script:CurrentTask)
        }
    }
})
$timer.Start()

(Get-Control 'BrowseWorkspaceButton').Add_Click({
    $dialog = [System.Windows.Forms.FolderBrowserDialog]::new()
    $dialog.Description = 'Workspace / 选择工作目录'
    if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $workspaceBox.Text = $dialog.SelectedPath
        $readyBox.Text = Join-Path $dialog.SelectedPath 'AMD5600M-Falcon-26.6.1-Ready'
    }
})
(Get-Control 'OpenFolderButton').Add_Click({
    $target = if (Test-Path -LiteralPath $readyBox.Text) { $readyBox.Text } else { $workspaceBox.Text }
    if (-not (Test-Path -LiteralPath $target)) { New-Item -ItemType Directory -Path $target -Force | Out-Null }
    Start-Process explorer.exe -ArgumentList ("`"{0}`"" -f $target)
})
(Get-Control 'AmdNotesButton').Add_Click({ Start-Process 'https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-6-1.html' })
(Get-Control 'ClearLogButton').Add_Click({ $logBox.Clear() })

(Get-Control 'PrepareButton').Add_Click({
    if (-not (Get-Control 'EulaCheck').IsChecked) {
        [System.Windows.MessageBox]::Show('请先阅读并勾选接受 AMD EULA。`nPlease read and accept the AMD EULA first.','AMD EULA') | Out-Null
        return
    }
    $args = @('-Workspace',$workspaceBox.Text,'-OutputRoot',$readyBox.Text,'-AcceptAmdEula','-DownloadMissing')
    if ((Get-Control 'CleanupCheck').IsChecked) { $args += '-CleanupSources' }
    Start-ScriptTask 'Download + Build / 下载并构建' (Join-Path $PSScriptRoot 'Prepare-AMD5600MSlimKit.ps1') $args
})

function Get-InstallerArguments([string[]]$Extra = @()) {
    @('-DriverRoot',(Join-Path $readyBox.Text 'Falcon_Driver_26.6.1')) + $Extra
}
(Get-Control 'ValidateButton').Add_Click({ Start-ScriptTask 'Validate / 静态验证' (Join-Path $toolkitRoot 'Install-AMD5600MFalcon2661.ps1') (Get-InstallerArguments) })
(Get-Control 'VerifyButton').Add_Click({ Start-ScriptTask 'Verify / 重启后验证' (Join-Path $toolkitRoot 'Install-AMD5600MFalcon2661.ps1') (Get-InstallerArguments @('-Verify')) })
(Get-Control 'SoftwareButton').Add_Click({ Start-ScriptTask 'Install AMD Software / 安装控制面板' (Join-Path $toolkitRoot 'Install-AMD5600MFalcon2661.ps1') (Get-InstallerArguments @('-InstallSoftware')) })
(Get-Control 'SecurityButton').Add_Click({ Start-ScriptTask 'Security audit / 安全状态' (Join-Path $PSScriptRoot 'Test-AMD5600MSecurity.ps1') @() })
(Get-Control 'RollbackButton').Add_Click({
    $answer = [System.Windows.MessageBox]::Show('卸载 Falcon 并恢复安装前驱动（若仍存在）？`nUninstall Falcon and restore the previous driver if available?','Confirm / 确认','YesNo','Warning')
    if ($answer -eq 'Yes') { Start-ScriptTask 'Uninstall Falcon / 卸载' (Join-Path $toolkitRoot 'Install-AMD5600MFalcon2661.ps1') @('-Rollback') }
})
(Get-Control 'InstallButton').Add_Click({
    if (-not (Test-Path -LiteralPath (Join-Path $readyBox.Text 'Falcon_Driver_26.6.1\u0201163.inf') -PathType Leaf)) {
        [System.Windows.MessageBox]::Show('请先完成“下载 + 构建单包”。`nBuild the ready package first.','AMD 5600M') | Out-Null
        return
    }
    $answer = [System.Windows.MessageBox]::Show('确认本次启动已经通过高级启动选择 7/F7 禁用签名强制？`nConfirm this boot used Advanced Startup option 7/F7?','Install / 安装','YesNo','Warning')
    if ($answer -eq 'Yes') { Start-ScriptTask 'Driver + AMD Software / 驱动与控制面板' (Join-Path $toolkitRoot 'Install-AMD5600MFalcon2661.ps1') (Get-InstallerArguments @('-Deploy','-InstallSoftware')) }
})
(Get-Control 'AdvancedBootButton').Add_Click({
    $answer = [System.Windows.MessageBox]::Show('现在重启到 Windows 高级启动？请先保存所有工作。`nRestart to Windows Advanced Startup now? Save your work first.','Restart / 重启','YesNo','Warning')
    if ($answer -eq 'Yes') { Start-Process shutdown.exe -ArgumentList '/r /o /t 0' -Verb RunAs }
})

$window.Add_Closing({
    if ($null -ne $script:Process -and -not $script:Process.HasExited) {
        $answer = [System.Windows.MessageBox]::Show('任务仍在运行。关闭界面不会安全取消下载或构建。`nA task is still running. Keep the window open.','Task running / 任务运行中','OK','Warning')
        $_.Cancel = $true
    }
})

Add-Log 'Falcon 26.6.1 single-package toolkit / 单包工具已就绪。'
Add-Log 'No complete bananakid rollback package is required / 不需要完整 bananakid 回退包。'

if ($SmokeTest) {
    [pscustomobject]@{ Title=$window.Title; Controls=$allTaskButtons.Count; Workspace=$workspaceBox.Text; Ready=$readyBox.Text } | ConvertTo-Json -Compress
    $timer.Stop()
    return
}

if (-not [string]::IsNullOrWhiteSpace($RenderPreviewPath)) {
    $preview = [IO.Path]::GetFullPath($RenderPreviewPath)
    $previewParent = Split-Path -Parent $preview
    if (-not (Test-Path -LiteralPath $previewParent)) { New-Item -ItemType Directory -Path $previewParent -Force | Out-Null }
    $window.Show()
    $window.UpdateLayout()
    $width = [int][Math]::Ceiling($window.ActualWidth)
    $height = [int][Math]::Ceiling($window.ActualHeight)
    $bitmap = [Windows.Media.Imaging.RenderTargetBitmap]::new($width,$height,96,96,[Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($window)
    $encoder = [Windows.Media.Imaging.PngBitmapEncoder]::new()
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $stream = [IO.File]::Open($preview,[IO.FileMode]::Create)
    try { $encoder.Save($stream) } finally { $stream.Dispose() }
    $window.Close()
    $timer.Stop()
    Write-Host $preview
    return
}

[void]$window.ShowDialog()
