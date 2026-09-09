#Requires -Version 5.1

[CmdletBinding()]
param(
    [switch]$SmokeTest,
    [switch]$ValidationLifecycleTest,
    [string]$RenderPreviewPath = '',
    [string]$InitialKitPath = '',
    [ValidateSet('System','Light','Dark')]
    [string]$Theme = '',
    [ValidateSet('System','English','Chinese')]
    [string]$Language = ''
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not $SmokeTest -and -not $ValidationLifecycleTest -and [string]::IsNullOrWhiteSpace($RenderPreviewPath) -and -not (Test-IsAdministrator)) {
    try {
        $elevationArguments = @('-NoProfile','-ExecutionPolicy','Bypass','-STA','-File',("`"{0}`"" -f $PSCommandPath))
        if (-not [string]::IsNullOrWhiteSpace($InitialKitPath)) { $elevationArguments += @('-InitialKitPath',("`"{0}`"" -f $InitialKitPath)) }
        if (-not [string]::IsNullOrWhiteSpace($Theme)) { $elevationArguments += @('-Theme',$Theme) }
        if (-not [string]::IsNullOrWhiteSpace($Language)) { $elevationArguments += @('-Language',$Language) }
        $elevatedProcess = Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $elevationArguments -Wait -PassThru
        if ($elevatedProcess.ExitCode -ne 0) { throw "Elevated GUI exited with code $($elevatedProcess.ExitCode)." }
    } catch {
        [System.Windows.Forms.MessageBox]::Show("Administrator approval is required.`r`n需要管理员权限。`r`n`r`n$($_.Exception.Message)",'AMD 5600M') | Out-Null
        exit 1
    }
    return
}

Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase

$toolkitRoot = Split-Path -Parent $PSScriptRoot
$installerScript = Join-Path $toolkitRoot 'Install-AMD5600MFalcon2691Candidate.ps1'
$builderScript = Join-Path $PSScriptRoot 'Build-AMD5600MFalcon2691OfflineKit.ps1'
$profilePath = [Environment]::GetEnvironmentVariable('USERPROFILE')
if ([string]::IsNullOrWhiteSpace($profilePath)) { $profilePath = [Environment]::GetFolderPath('Personal') | Split-Path -Parent }
$localAppData = [Environment]::GetFolderPath('LocalApplicationData')
$guiStateDirectory = Join-Path $localAppData 'AMD5600MFalcon2691'
$guiPreferencesPath = Join-Path $guiStateDirectory 'gui-state.json'
$savedKit = ''
$savedTheme = 'System'
$savedLanguage = 'System'
try {
    if (Test-Path -LiteralPath $guiPreferencesPath -PathType Leaf) {
        $savedPreferences = Get-Content -Raw -LiteralPath $guiPreferencesPath | ConvertFrom-Json
        if ($null -ne $savedPreferences.PSObject.Properties['KitPath']) { $savedKit = [string]$savedPreferences.KitPath }
        if ($null -ne $savedPreferences.PSObject.Properties['ThemeMode'] -and
            [string]$savedPreferences.ThemeMode -in @('System','Light','Dark')) {
            $savedTheme = [string]$savedPreferences.ThemeMode
        }
        if ($null -ne $savedPreferences.PSObject.Properties['LanguageMode'] -and
            [string]$savedPreferences.LanguageMode -in @('System','English','Chinese')) {
            $savedLanguage = [string]$savedPreferences.LanguageMode
        }
    }
} catch { $savedKit = ''; $savedTheme = 'System'; $savedLanguage = 'System' }
if (-not [string]::IsNullOrWhiteSpace($Theme)) { $savedTheme = $Theme }
if (-not [string]::IsNullOrWhiteSpace($Language)) { $savedLanguage = $Language }
$defaultKit = if (-not [string]::IsNullOrWhiteSpace($InitialKitPath)) {
    [IO.Path]::GetFullPath($InitialKitPath)
} elseif (Test-Path -LiteralPath (Join-Path $toolkitRoot 'Falcon_Driver_26.9.1\u0203729.inf')) {
    $toolkitRoot
} elseif (-not [string]::IsNullOrWhiteSpace($savedKit) -and (Test-Path -LiteralPath $savedKit -PathType Container)) {
    $savedKit
} else {
    Join-Path $profilePath 'Downloads\AMD5600M-Falcon-26.9.1-OfflineKit'
}
$script:Process = $null
$script:StdoutTask = $null
$script:StderrTask = $null
$script:CurrentTask = ''

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="AMD Radeon Pro 5600M · Falcon 26.9.1" Height="850" Width="1160"
        MinHeight="760" MinWidth="1020" WindowStartupLocation="CenterScreen"
        Background="{DynamicResource WindowBackground}" Foreground="{DynamicResource TextPrimary}" FontFamily="Segoe UI">
  <Window.Resources>
    <SolidColorBrush x:Key="WindowBackground" Color="#090E16"/>
    <SolidColorBrush x:Key="TextPrimary" Color="#F2F5FA"/>
    <SolidColorBrush x:Key="TextSecondary" Color="#94A8BE"/>
    <SolidColorBrush x:Key="TextMuted" Color="#758DA7"/>
    <SolidColorBrush x:Key="ButtonBackground" Color="#1D2A3A"/>
    <SolidColorBrush x:Key="ButtonHover" Color="#293C52"/>
    <SolidColorBrush x:Key="ButtonText" Color="#F5F7FB"/>
    <SolidColorBrush x:Key="ButtonBorder" Color="#344A62"/>
    <SolidColorBrush x:Key="InputBackground" Color="#101925"/>
    <SolidColorBrush x:Key="InputText" Color="#EDF2F8"/>
    <SolidColorBrush x:Key="InputBorder" Color="#30445B"/>
    <SolidColorBrush x:Key="CardBackground" Color="#111A27"/>
    <SolidColorBrush x:Key="CardBorder" Color="#26384C"/>
    <SolidColorBrush x:Key="WizardBackground" Color="#17263A"/>
    <SolidColorBrush x:Key="WizardBorder" Color="#3E6285"/>
    <SolidColorBrush x:Key="SuccessBackground" Color="#153627"/>
    <SolidColorBrush x:Key="SuccessBorder" Color="#287A4D"/>
    <SolidColorBrush x:Key="SuccessText" Color="#72DFA0"/>
    <SolidColorBrush x:Key="StepText" Color="#73DFA4"/>
    <SolidColorBrush x:Key="PrimaryBackground" Color="#D94B35"/>
    <SolidColorBrush x:Key="PrimaryHover" Color="#F15C44"/>
    <SolidColorBrush x:Key="PrimaryBorder" Color="#F47761"/>
    <SolidColorBrush x:Key="PrimaryText" Color="#FFFFFF"/>
    <SolidColorBrush x:Key="ProgressBackground" Color="#192536"/>
    <SolidColorBrush x:Key="StatusTextBrush" Color="#A3B3C7"/>
    <SolidColorBrush x:Key="HardwareTextBrush" Color="#61758C"/>
    <Style TargetType="Button">
      <Setter Property="Background" Value="{DynamicResource ButtonBackground}"/><Setter Property="Foreground" Value="{DynamicResource ButtonText}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource ButtonBorder}"/><Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Padding" Value="13,9"/><Setter Property="Margin" Value="0,0,9,9"/>
      <Setter Property="Cursor" Value="Hand"/><Setter Property="FontSize" Value="13"/>
      <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="{DynamicResource ButtonHover}"/></Trigger></Style.Triggers>
    </Style>
    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
      <Setter Property="Background" Value="{DynamicResource PrimaryBackground}"/><Setter Property="Foreground" Value="{DynamicResource PrimaryText}"/><Setter Property="BorderBrush" Value="{DynamicResource PrimaryBorder}"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Style.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter Property="Background" Value="{DynamicResource PrimaryHover}"/></Trigger></Style.Triggers>
    </Style>
    <Style TargetType="TextBox"><Setter Property="Background" Value="{DynamicResource InputBackground}"/><Setter Property="Foreground" Value="{DynamicResource InputText}"/><Setter Property="BorderBrush" Value="{DynamicResource InputBorder}"/><Setter Property="CaretBrush" Value="{DynamicResource InputText}"/><Setter Property="Padding" Value="8"/></Style>
    <Style TargetType="CheckBox"><Setter Property="Foreground" Value="{DynamicResource TextPrimary}"/><Setter Property="Margin" Value="0,7,0,9"/></Style>
    <Style x:Key="Card" TargetType="Border"><Setter Property="Background" Value="{DynamicResource CardBackground}"/><Setter Property="BorderBrush" Value="{DynamicResource CardBorder}"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="10"/><Setter Property="Padding" Value="17"/><Setter Property="Margin" Value="0,0,14,14"/></Style>
  </Window.Resources>
  <Grid Margin="22">
    <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
    <Grid Grid.Row="0" Margin="0,0,0,16">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <StackPanel>
        <TextBlock Text="AMD Radeon Pro 5600M · Falcon 26.9.1" FontSize="27" FontWeight="SemiBold"/>
        <TextBlock x:Name="HeaderSubtitle" Text="Reference-validated 26.9.1 hybrid · automatic rollback / 参考机已验证的 26.9.1 混合版 · 支持自动回退" Foreground="{DynamicResource TextSecondary}" Margin="0,5,0,0"/>
      </StackPanel>
      <StackPanel Grid.Column="1" VerticalAlignment="Center" HorizontalAlignment="Right">
        <Border Background="{DynamicResource SuccessBackground}" BorderBrush="{DynamicResource SuccessBorder}" BorderThickness="1" CornerRadius="16" Padding="13,6" HorizontalAlignment="Right" Margin="0,0,0,6">
          <TextBlock Text="MacBookPro16,4 · 5600M only / MacBookPro16,4 · 仅限 5600M" Foreground="{DynamicResource SuccessText}" FontWeight="SemiBold"/>
        </Border>
        <StackPanel Orientation="Horizontal">
          <Button x:Name="OfficialLinkButton" Content="AMD original / AMD 官方原始链接" Padding="11,6" Margin="0"/>
          <Button x:Name="LanguageButton" Content="Language: System / 语言：跟随系统" Padding="11,6" Margin="9,0,0,0"/>
          <Button x:Name="ThemeButton" Content="Theme: System / 主题：跟随系统" Padding="11,6" Margin="9,0,0,0"/>
        </StackPanel>
      </StackPanel>
    </Grid>

    <Grid Grid.Row="1">
      <Border x:Name="SourceCard" Style="{StaticResource Card}" Margin="0,0,0,14">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="190"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <TextBlock Text="AMD 26.9.1 installer" VerticalAlignment="Center" Foreground="{DynamicResource TextSecondary}"/>
          <TextBox x:Name="OfficialBox" Grid.Column="1" Margin="0,0,9,8"/>
          <Button x:Name="BrowseOfficial" Grid.Column="2" Content="Browse / 浏览" Margin="0,0,0,8"/>
          <TextBlock Grid.Row="1" Text="Compatible amdkmdag.sys" VerticalAlignment="Center" Foreground="{DynamicResource TextSecondary}"/>
          <TextBox x:Name="KernelBox" Grid.Row="1" Grid.Column="1" Margin="0,0,9,8"/>
          <Button x:Name="BrowseKernel" Grid.Row="1" Grid.Column="2" Content="Browse / 浏览" Margin="0,0,0,8"/>
          <TextBlock Grid.Row="2" Text="Personal offline kit / 个人离线包" VerticalAlignment="Center" Foreground="{DynamicResource TextSecondary}"/>
          <TextBox x:Name="KitBox" Grid.Row="2" Grid.Column="1" Margin="0,0,9,0"/>
          <Button x:Name="BrowseKit" Grid.Row="2" Grid.Column="2" Content="Browse / 浏览" Margin="0"/>
        </Grid>
      </Border>
      <Border x:Name="CompletePackageBanner" Style="{StaticResource Card}" Background="{DynamicResource SuccessBackground}" BorderBrush="{DynamicResource SuccessBorder}" Margin="0,0,0,14" Visibility="Collapsed">
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <StackPanel>
            <TextBlock Text="Complete offline package detected / 已检测到完整离线安装包" Foreground="{DynamicResource SuccessText}" FontSize="16" FontWeight="SemiBold"/>
            <TextBlock x:Name="CompletePackagePath" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,5,0,0"/>
            <TextBlock Text="Driver + AMD Software + GUI are included. No additional download is required. / 已包含驱动、AMD Software 与 GUI，不需要额外下载。" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,4,0,0"/>
          </StackPanel>
          <Button x:Name="ChangeKitButton" Grid.Column="1" Content="Change / 更换" VerticalAlignment="Center" Margin="14,0,0,0"/>
        </Grid>
      </Border>
    </Grid>

    <Grid Grid.Row="2">
      <Grid.ColumnDefinitions><ColumnDefinition Width="1.03*"/><ColumnDefinition Width="0.97*"/></Grid.ColumnDefinitions>
      <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
        <StackPanel>
          <Border Style="{StaticResource Card}" Background="{DynamicResource WizardBackground}" BorderBrush="{DynamicResource WizardBorder}">
            <StackPanel>
              <TextBlock x:Name="WizardStepText" Text="Step 1 of 7 / 第 1 步，共 7 步" Foreground="{DynamicResource StepText}" FontWeight="SemiBold"/>
              <TextBlock x:Name="WizardTitle" Text="Build personal offline kit / 构建个人离线包" FontSize="22" FontWeight="SemiBold" Margin="0,7,0,0"/>
              <TextBlock x:Name="WizardDescription" Text="Select the two source files above. The GUI will verify and build everything locally. / 选择上方两个来源文件，GUI 会在本机验证并构建全部内容。" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,7,0,12"/>
              <TextBlock x:Name="WizardTimeline" Text="BUILD  →  VALIDATE  →  PREPARE  →  F7  →  INSTALL  →  RESTART  →  VERIFY" Foreground="{DynamicResource TextMuted}" FontFamily="Consolas" FontSize="11" Margin="0,0,0,12"/>
              <WrapPanel>
                <Button x:Name="NextActionButton" Style="{StaticResource Primary}" Content="Start step 1 / 开始第 1 步" FontSize="15" Padding="20,12"/>
                <Button x:Name="RefreshStateButton" Content="Refresh state / 刷新状态"/>
              </WrapPanel>
            </StackPanel>
          </Border>
          <Border x:Name="BuildInputCard" Style="{StaticResource Card}">
            <StackPanel>
              <TextBlock Text="First build inputs / 首次构建输入" FontSize="17" FontWeight="SemiBold"/>
              <TextBlock Text="Only needed when creating a private full package. / 仅在创建私人完整包时需要。" Foreground="{DynamicResource TextSecondary}" TextWrapping="Wrap" Margin="0,6,0,4"/>
              <CheckBox x:Name="EulaCheck" Content="I have read and accept the AMD EULA / 我已阅读并接受 AMD EULA"/>
              <WrapPanel>
                <Button x:Name="EulaButton" Content="Read AMD EULA / 阅读 EULA"/>
                <Button x:Name="OpenKitButton" Content="Open kit / 打开目录"/>
                <Button x:Name="GuideButton" Content="Guide / 中英指南"/>
              </WrapPanel>
            </StackPanel>
          </Border>
          <Border Style="{StaticResource Card}">
            <Expander Header="Advanced recovery controls / 高级恢复控制（正常流程无需使用）" Foreground="{DynamicResource TextSecondary}" IsExpanded="False">
              <StackPanel Margin="0,12,0,0">
                <TextBlock Text="The large recommended button above is the normal workflow. Use these only for diagnosis or recovery. / 正常安装只使用上方大按钮；以下仅供诊断或恢复。" Foreground="{DynamicResource TextMuted}" TextWrapping="Wrap" Margin="0,0,0,10"/>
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
          <ProgressBar x:Name="BusyBar" Grid.Row="1" Height="4" Margin="0,12,0,12" IsIndeterminate="False" Background="{DynamicResource ProgressBackground}" Foreground="{DynamicResource PrimaryBackground}"/>
          <TextBox x:Name="LogBox" Grid.Row="2" IsReadOnly="True" TextWrapping="NoWrap" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="12"/>
        </Grid>
      </Border>
    </Grid>

    <Grid Grid.Row="3" Margin="0,2,0,0">
      <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
      <TextBlock x:Name="StatusText" Text="Ready / 就绪" Foreground="{DynamicResource StatusTextBrush}"/>
      <TextBlock Grid.Column="1" Text="PCI\VEN_1002&amp;DEV_7360&amp;SUBSYS_021E106B&amp;REV_41" Foreground="{DynamicResource HardwareTextBrush}"/>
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
$wizardTimeline = Get-Control 'WizardTimeline'
$nextActionButton = Get-Control 'NextActionButton'
$themeButton = Get-Control 'ThemeButton'
$languageButton = Get-Control 'LanguageButton'
$sourceCard = Get-Control 'SourceCard'
$completePackageBanner = Get-Control 'CompletePackageBanner'
$completePackagePath = Get-Control 'CompletePackagePath'
$buildInputCard = Get-Control 'BuildInputCard'
$headerSubtitle = Get-Control 'HeaderSubtitle'
$taskButtons = @('NextActionButton','BuildButton','ValidateButton','PrepareButton','InstallButton','SoftwareButton','VerifyButton','RestoreButton','RollbackButton','NormalRestartButton') | ForEach-Object { Get-Control $_ }
$busyControls = $taskButtons + @('RefreshStateButton','BrowseOfficial','BrowseKernel','BrowseKit','EulaButton','OpenKitButton','GuideButton','ChangeKitButton') | ForEach-Object { if ($_ -is [string]) { Get-Control $_ } else { $_ } }
$busyControls += @($officialBox,$kernelBox,$kitBox,(Get-Control 'EulaCheck'))
$script:PackageValidated = $false
$script:GuideStage = 'Build'
$script:CurrentTaskStage = ''
$script:ThemeMode = $savedTheme
$script:EffectiveTheme = ''
$script:LanguageMode = $savedLanguage
$script:EffectiveLanguage = ''
$script:CompleteOfflineKit = $false
$script:LocalizableElements = [Collections.Generic.List[object]]::new()

function Register-LocalizableElement([object]$Element) {
    if ($Element -is [Windows.Controls.TextBlock] -and [string]$Element.Text -match ' / ') {
        $script:LocalizableElements.Add([pscustomobject]@{Element=$Element;Property='Text';Source=[string]$Element.Text})
    } elseif ($Element -is [Windows.Controls.HeaderedContentControl] -and $Element.Header -is [string] -and [string]$Element.Header -match ' / ') {
        $script:LocalizableElements.Add([pscustomobject]@{Element=$Element;Property='Header';Source=[string]$Element.Header})
    } elseif ($Element -is [Windows.Controls.ContentControl] -and $Element.Content -is [string] -and [string]$Element.Content -match ' / ') {
        $script:LocalizableElements.Add([pscustomobject]@{Element=$Element;Property='Content';Source=[string]$Element.Content})
    }
    foreach ($child in [Windows.LogicalTreeHelper]::GetChildren($Element)) {
        if ($child -is [Windows.DependencyObject]) { Register-LocalizableElement $child }
    }
}
Register-LocalizableElement $window

function Get-SystemLanguage {
    if ([Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -ieq 'zh') { return 'Chinese' }
    return 'English'
}

function Select-LocalizedText([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text) -or $Text -notmatch ' / ') { return $Text }
    $parts = $Text -split ' / ',2
    if ($script:EffectiveLanguage -eq 'Chinese') { return $parts[1] }
    return $parts[0]
}

function Apply-Language {
    $effective = if ($script:LanguageMode -eq 'System') { Get-SystemLanguage } else { $script:LanguageMode }
    $script:EffectiveLanguage = $effective
    foreach ($item in $script:LocalizableElements) {
        $item.Element.($item.Property) = Select-LocalizedText $item.Source
    }
    if ($script:LanguageMode -eq 'System') {
        $languageButton.Content = if ($effective -eq 'Chinese') { '语言：跟随系统（中文）' } else { 'Language: System (English)' }
    } elseif ($effective -eq 'Chinese') {
        $languageButton.Content = '语言：中文'
    } else {
        $languageButton.Content = 'Language: English'
    }
}

function Add-Log([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    $logBox.AppendText("$Text`r`n"); $logBox.ScrollToEnd()
}

function Get-SystemAppTheme {
    try {
        $personalize = Get-ItemProperty -LiteralPath 'Registry::HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -ErrorAction Stop
        if ($null -ne $personalize.PSObject.Properties['AppsUseLightTheme'] -and [int]$personalize.AppsUseLightTheme -eq 0) { return 'Dark' }
    } catch {}
    return 'Light'
}

function Set-ThemeBrush([string]$Name,[string]$Color) {
    $brush = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($Color))
    $brush.Freeze()
    $window.Resources[$Name] = $brush
}

function Apply-Theme {
    $effective = if ($script:ThemeMode -eq 'System') { Get-SystemAppTheme } else { $script:ThemeMode }
    $palettes = @{
        Dark = @{
            WindowBackground='#090E16';TextPrimary='#F2F5FA';TextSecondary='#AAB9CA';TextMuted='#7E93AA'
            ButtonBackground='#1D2A3A';ButtonHover='#293C52';ButtonText='#F5F7FB';ButtonBorder='#344A62'
            InputBackground='#101925';InputText='#EDF2F8';InputBorder='#30445B';CardBackground='#111A27';CardBorder='#26384C'
            WizardBackground='#17263A';WizardBorder='#3E6285';SuccessBackground='#153627';SuccessBorder='#287A4D'
            SuccessText='#72DFA0';StepText='#73DFA4';PrimaryBackground='#D94B35';PrimaryHover='#F15C44'
            PrimaryBorder='#F47761';PrimaryText='#FFFFFF';ProgressBackground='#192536';StatusTextBrush='#A3B3C7';HardwareTextBrush='#61758C'
        }
        Light = @{
            WindowBackground='#F3F6FA';TextPrimary='#172236';TextSecondary='#4D6078';TextMuted='#667A92'
            ButtonBackground='#FFFFFF';ButtonHover='#E7EDF5';ButtonText='#1B293B';ButtonBorder='#AEBCCE'
            InputBackground='#FFFFFF';InputText='#172236';InputBorder='#A9B8CA';CardBackground='#FFFFFF';CardBorder='#D0D9E5'
            WizardBackground='#EAF2FB';WizardBorder='#7EA6CF';SuccessBackground='#E3F5EA';SuccessBorder='#75B68D'
            SuccessText='#17683B';StepText='#177647';PrimaryBackground='#CF4935';PrimaryHover='#E85A43'
            PrimaryBorder='#B83B2B';PrimaryText='#FFFFFF';ProgressBackground='#D8E0EA';StatusTextBrush='#4E6178';HardwareTextBrush='#718198'
        }
    }
    foreach ($entry in $palettes[$effective].GetEnumerator()) { Set-ThemeBrush $entry.Key $entry.Value }
    $script:EffectiveTheme = $effective
    if ($script:EffectiveLanguage -eq 'Chinese') {
        if ($script:ThemeMode -eq 'System') {
            $label = if ($effective -eq 'Dark') { '深色' } else { '浅色' }
            $themeButton.Content = "主题：跟随系统（$label）"
        } elseif ($effective -eq 'Dark') {
            $themeButton.Content = '主题：深色'
        } else {
            $themeButton.Content = '主题：浅色'
        }
    } else {
        if ($script:ThemeMode -eq 'System') {
            $themeButton.Content = "Theme: System ($effective)"
        } elseif ($effective -eq 'Dark') {
            $themeButton.Content = 'Theme: Dark'
        } else {
            $themeButton.Content = 'Theme: Light'
        }
    }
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
    Add-Log ''; Add-Log ("[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'),$Name)
    $parts = @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Quote-Argument $ScriptPath)) + @($Arguments | ForEach-Object { Quote-Argument ([string]$_) })
    $info=[Diagnostics.ProcessStartInfo]::new(); $info.FileName='powershell.exe'; $info.Arguments=$parts -join ' '; $info.WorkingDirectory=$toolkitRoot
    $info.UseShellExecute=$false; $info.CreateNoWindow=$true; $info.RedirectStandardOutput=$true; $info.RedirectStandardError=$true
    $utf8NoBom=[Text.UTF8Encoding]::new($false)
    $info.StandardOutputEncoding=$utf8NoBom; $info.StandardErrorEncoding=$utf8NoBom
    $info.EnvironmentVariables['AMD5600M_GUI_UTF8']='1'
    $script:Process=[Diagnostics.Process]::new(); $script:Process.StartInfo=$info
    if(-not $script:Process.Start()){throw 'Could not start PowerShell task.'}
    # Do not attach PowerShell ScriptBlocks to OutputDataReceived/ErrorDataReceived. Those callbacks
    # execute on native pool threads without a PowerShell runspace and can crash Windows PowerShell 5.1
    # with ScriptBlock.GetContextFromTLS. Pure .NET tasks drain both pipes without invoking PS callbacks.
    $script:StdoutTask=$script:Process.StandardOutput.ReadToEndAsync()
    $script:StderrTask=$script:Process.StandardError.ReadToEndAsync()
    $script:CurrentTask=$Name; $script:CurrentTaskStage=$Stage
    Set-Busy $true ("Running / 运行中: $Name")
}

function Add-ProcessOutput([string]$Text,[string]$Prefix='') {
    if ([string]::IsNullOrWhiteSpace($Text)) { return }
    foreach ($line in ($Text -split "`r?`n")) {
        if (-not [string]::IsNullOrWhiteSpace($line)) { Add-Log ($Prefix + $line) }
    }
}

function Complete-ScriptTaskIfExited {
    if ($null -eq $script:Process -or -not $script:Process.HasExited) { return $false }
    $process=$script:Process
    $stdoutTask=$script:StdoutTask
    $stderrTask=$script:StderrTask
    try {
        $process.WaitForExit()
        $stdout=if($null-ne$stdoutTask){$stdoutTask.GetAwaiter().GetResult()}else{''}
        $stderr=if($null-ne$stderrTask){$stderrTask.GetAwaiter().GetResult()}else{''}
        $code=$process.ExitCode
    }
    finally {
        $process.Dispose()
        $script:Process=$null
        $script:StdoutTask=$null
        $script:StderrTask=$null
    }
    Add-ProcessOutput $stdout
    Add-ProcessOutput $stderr 'ERROR: '
    if($code-eq 0){
        if($script:CurrentTaskStage-eq'Validate'){$script:PackageValidated=$true}
        Add-Log ("Completed / 完成: $($script:CurrentTask)")
        Set-Busy $false 'Completed / 完成'
        Update-WizardState
    }
    else{
        Add-Log ("FAILED / 失败 (exit $code): $($script:CurrentTask)")
        Set-Busy $false 'Failed — read the log / 失败，请查看日志'
        Update-WizardState
        [Windows.MessageBox]::Show('The step failed and no error was hidden. Read the Activity log, then retry the same large button. / 本步骤失败且错误未隐藏，请查看日志后重试同一个大按钮。','AMD 5600M')|Out-Null
    }
    return $true
}
function Get-DriverRoot { Join-Path $kitBox.Text 'Falcon_Driver_26.9.1' }
function Get-ActiveInstallerScript {
    $insideKit = Join-Path $kitBox.Text 'Install-AMD5600MFalcon2691Candidate.ps1'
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
        [ordered]@{ SchemaVersion=3; KitPath=$kitBox.Text; ThemeMode=$script:ThemeMode; LanguageMode=$script:LanguageMode; SavedAt=(Get-Date).ToString('o') } |
            ConvertTo-Json | Set-Content -LiteralPath $guiPreferencesPath -Encoding UTF8
    } catch {
        Add-Log "Could not remember the kit path / 无法保存离线包路径: $($_.Exception.Message)"
    }
}

function Test-CompleteOfflineKit {
    $root = [string]$kitBox.Text
    if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path -LiteralPath $root -PathType Container)) { return $false }
    $manifest = Read-JsonFileSafe (Join-Path $root 'KIT-MANIFEST.json')
    if ($null -eq $manifest -or
        $null -eq $manifest.PSObject.Properties['PersonalOfflineKit'] -or
        -not [bool]$manifest.PersonalOfflineKit -or
        [string]$manifest.HardwareId -ine 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41') { return $false }
    foreach ($relative in @(
        'START-GUI.cmd',
        'Install-AMD5600MFalcon2691Candidate.ps1',
        'scripts\AMD5600M-GUI-2691.ps1',
        'scripts\Start-AMD5600M-GUI-2691.ps1',
        'Falcon_Driver_26.9.1\u0203729.inf',
        'Falcon_Driver_26.9.1\u0203729.cat',
        'Falcon_Driver_26.9.1\B026432\amdkmdag.sys',
        'Falcon_Driver_26.9.1\B026432\ccc2_install.exe'
    )) {
        if (-not (Test-Path -LiteralPath (Join-Path $root $relative) -PathType Leaf)) { return $false }
    }
    return $true
}

function Update-PackagePresentation {
    $script:CompleteOfflineKit = Test-CompleteOfflineKit
    if ($script:CompleteOfflineKit) {
        $sourceCard.Visibility = 'Collapsed'
        $completePackageBanner.Visibility = 'Visible'
        $buildInputCard.Visibility = 'Collapsed'
        (Get-Control 'BuildButton').Visibility = 'Collapsed'
        $completePackagePath.Text = $kitBox.Text
        $headerSubtitle.Text = Select-LocalizedText 'Reference-validated 26.9.1 hybrid · automatic rollback / 参考机已验证的 26.9.1 混合版 · 支持自动回退'
    } else {
        $sourceCard.Visibility = 'Visible'
        $completePackageBanner.Visibility = 'Collapsed'
        $buildInputCard.Visibility = 'Visible'
        (Get-Control 'BuildButton').Visibility = 'Visible'
        $headerSubtitle.Text = Select-LocalizedText 'Experimental 26.9.1 offline-kit builder / 26.9.1 实验离线包构建向导'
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

function Test-TargetAMDSoftwareInstalled {
    $windowsInstaller=$null
    try {
        $windowsInstaller=New-Object -ComObject WindowsInstaller.Installer
        $version=[string]$windowsInstaller.ProductInfo('{5E53FCB9-1883-4118-A3DD-3A04F0599DAF}','VersionString')
        return ($version -eq '2026.0821.0147.2068')
    } catch {
        return $false
    } finally {
        if($null-ne$windowsInstaller){try{[void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($windowsInstaller)}catch{}}
    }
}

function Get-GuideState {
    if (-not (Test-Path -LiteralPath (Join-Path (Get-DriverRoot) 'u0203729.inf') -PathType Leaf)) { return 'Build' }
    $stateRoot = Split-Path -Parent (Get-ActiveInstallerScript)
    $validated = Read-JsonFileSafe (Join-Path $stateRoot 'VALIDATION-STATE-2691.json')
    if ($null -ne $validated -and [string]$validated.HardwareId -ieq 'PCI\VEN_1002&DEV_7360&SUBSYS_021E106B&REV_41') { return 'Complete' }
    $rollback = Read-JsonFileSafe (Join-Path $stateRoot 'ROLLBACK-STATE-2691.json')
    if ($null -ne $rollback -and $null -ne $rollback.PSObject.Properties['CandidateInfPath']) {
        try {
            $boot=(Get-ItemProperty -LiteralPath 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management\PrefetchParameters').BootId
            if (-not (Test-TargetAMDSoftwareInstalled)) { return 'Software' }
            if ([int64]$rollback.InstallBootId -eq [int64]$boot) { return 'NormalRestart' }
            return 'Verify'
        } catch { return 'Verify' }
    }
    $ci=Get-UiCodeIntegrityState
    if($null-ne $ci -and -not $ci.KernelEnabled -and -not $ci.Hvci){return 'Install'}
    $security=Read-JsonFileSafe (Join-Path $stateRoot 'SECURITY-STATE-2691.json')
    if($null-ne $security -and $null-eq $security.PSObject.Properties['RestoredAt']){return 'Advanced'}
    if($script:PackageValidated){return 'Prepare'}
    return 'Validate'
}

function Update-WizardState {
    Update-PackagePresentation
    $stage=Get-GuideState; $script:GuideStage=$stage
    $map=@{
        Build=@('1','Build personal offline kit / 构建个人离线包','Select the official AMD installer and compatible kernel above, accept the EULA, then continue. / 选择上方官方安装器和兼容内核，接受 EULA 后继续。','Build kit / 构建离线包')
        Validate=@('2','Validate every file / 验证全部文件','The GUI will check 188 files, fixed hashes and embedded signatures. / GUI 将检查 188 个文件、固定哈希和嵌入签名。','Validate kit / 验证安装包')
        Prepare=@('3','Prepare Windows security / 准备 Windows 安全设置','Save the current Memory Integrity setting and prepare one special F7 boot. / 保存当前内存完整性设置并准备一次 F7 特殊启动。','Prepare security / 准备安全设置')
        Advanced=@('4','Restart to option 7/F7 / 重启并选择 7/F7','Save your work. In Startup Settings choose 7 or F7, then reopen this same GUI. / 保存工作，在启动设置选择 7 或 F7，之后重新打开本 GUI。','Open Advanced Startup / 进入高级启动')
        Install=@('5','Install driver and AMD Software / 安装驱动与软件','One click installs the exact driver plus Settings, DVR and WVR, with automatic checks and rollback on driver failure. / 一次点击安装精确驱动及 Settings、DVR、WVR，并自动检查。','Install everything / 一键安装全部')
        Software=@('5','Finish AMD Software / 完成 AMD Software 安装','The driver is already bound. Retry only the Settings, DVR and WVR stage; the driver will not be reinstalled. / 驱动已经绑定，仅重试 Settings、DVR 和 WVR，不会重复安装驱动。','Repair AMD Software / 修复 AMD Software')
        NormalRestart=@('6','Perform a normal restart / 执行正常重启','Installation is bound. Restart normally now—do not choose F7 this time. / 安装已绑定，现在正常重启；这次不要选择 F7。','Restart normally / 正常重启')
        Verify=@('7','Final verification / 最终验证','Verify the new boot, Code 0, HVCI, running kernel, MSI version and signed RadeonSoftware.exe. / 验证新启动、Code 0、HVCI、运行内核、MSI 和控制面板签名。','Run final verification / 执行最终验证')
        Complete=@('7','Installation verified / 安装验证完成','All required checks passed. You may open AMD Software or keep this kit for a future offline reinstall. / 所有必需检查已通过，可打开 AMD Software，并保存本包供以后离线重装。','Open AMD Software / 打开 AMD Software')
    }
    $item=$map[$stage]
    $displayStep = [int]$item[0]
    $totalSteps = 7
    if ($script:CompleteOfflineKit -and $stage -ne 'Build') {
        $displayStep--
        $totalSteps = 6
        $wizardTimeline.Text = if($script:EffectiveLanguage-eq'Chinese'){'验证  →  准备  →  F7  →  安装  →  重启  →  验证'}else{'VALIDATE  →  PREPARE  →  F7  →  INSTALL  →  RESTART  →  VERIFY'}
    } else {
        $wizardTimeline.Text = if($script:EffectiveLanguage-eq'Chinese'){'构建  →  验证  →  准备  →  F7  →  安装  →  重启  →  验证'}else{'BUILD  →  VALIDATE  →  PREPARE  →  F7  →  INSTALL  →  RESTART  →  VERIFY'}
    }
    $wizardStepText.Text=Select-LocalizedText "Step $displayStep of $totalSteps / 第 $displayStep 步，共 $totalSteps 步"
    $wizardTitle.Text=Select-LocalizedText $item[1]
    $wizardDescription.Text=Select-LocalizedText $item[2]
    $nextActionButton.Content=Select-LocalizedText $item[3]
    if($script:EffectiveLanguage-eq'Chinese'){
        $stageNames=@{Build='构建';Validate='验证安装包';Prepare='准备安全设置';Advanced='进入高级启动';Install='安装';Software='修复 AMD Software';NormalRestart='正常重启';Verify='最终验证';Complete='已完成'}
        $statusText.Text="推荐下一步：$($stageNames[$stage])"
    }else{$statusText.Text="Recommended next step: $stage"}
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
            $a=[Windows.MessageBox]::Show('This 26.9.1 hybrid passed the reference-machine reboot test, but this installation must still pass its own final verification. The GUI performs immediate checks and automatic rollback when possible. Continue? / 此 26.9.1 混合版已通过参考机重启验证，但本次安装仍须完成最终验证。GUI 会执行即时检查，并在可能时自动回退。是否继续？','Community compatibility install / 社区兼容版安装','YesNo','Warning')
            if($a-eq'Yes'){Start-ScriptTask 'Install driver + AMD Software / 一键安装全部' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Deploy','-InstallSoftware')) 'Install'}
        }
        'Software' {Start-ScriptTask 'AMD Software 26.9.1 repair / 修复软件' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-InstallSoftware')) 'Software'}
        'NormalRestart' {Request-NormalRestart}
        'Verify' {Start-ScriptTask 'Final post-reboot verification / 最终验证' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Verify')) 'Verify'}
        'Complete' {Start-Process 'C:\Program Files\AMD\CNext\CNext\RadeonSoftware.exe'}
    }
}

$script:ThemePollTicks = 0
$timer=[Windows.Threading.DispatcherTimer]::new(); $timer.Interval=[TimeSpan]::FromMilliseconds(250)
$timer.Add_Tick({
    try {
        $script:ThemePollTicks++
        if ($script:ThemePollTicks -ge 20) {
            $script:ThemePollTicks = 0
            if ($script:ThemeMode -eq 'System' -and (Get-SystemAppTheme) -ne $script:EffectiveTheme) { Apply-Theme }
            if ($script:LanguageMode -eq 'System' -and (Get-SystemLanguage) -ne $script:EffectiveLanguage) {
                Apply-Language
                Apply-Theme
                Update-WizardState
            }
        }
        [void](Complete-ScriptTaskIfExited)
    }
    catch {
        $failure="GUI task completion error / GUI 任务收尾错误：$($_.Exception.Message)"
        Add-Log $failure
        Set-Busy $false $failure
        if($null-ne$script:Process){try{$script:Process.Dispose()}catch{};$script:Process=$null}
        $script:StdoutTask=$null;$script:StderrTask=$null
        try{[Windows.MessageBox]::Show($failure,'AMD 5600M')|Out-Null}catch{}
    }
}); $timer.Start()

(Get-Control 'BrowseOfficial').Add_Click({Browse-File 'AMD installer (*.exe)|*.exe|All files (*.*)|*.*' $officialBox})
(Get-Control 'BrowseKernel').Add_Click({Browse-File 'AMD kernel (amdkmdag.sys)|amdkmdag.sys|SYS files (*.sys)|*.sys' $kernelBox})
(Get-Control 'BrowseKit').Add_Click({$d=[Forms.FolderBrowserDialog]::new();$d.Description='Select or name the offline-kit folder / 选择离线包目录';if($d.ShowDialog()-eq[Forms.DialogResult]::OK){$kitBox.Text=$d.SelectedPath;$script:PackageValidated=$false;Save-GuiPreferences;Update-WizardState}})
(Get-Control 'ChangeKitButton').Add_Click({$sourceCard.Visibility='Visible';$completePackageBanner.Visibility='Collapsed';$d=[Forms.FolderBrowserDialog]::new();$d.Description='Select another complete offline package / 选择另一个完整离线包';if($d.ShowDialog()-eq[Forms.DialogResult]::OK){$kitBox.Text=$d.SelectedPath;$script:PackageValidated=$false;Save-GuiPreferences};Update-WizardState})
(Get-Control 'OpenKitButton').Add_Click({if(-not(Test-Path -LiteralPath $kitBox.Text)){New-Item -ItemType Directory -Path $kitBox.Text -Force|Out-Null};Start-Process explorer.exe -ArgumentList ("`"{0}`"" -f $kitBox.Text)})
(Get-Control 'EulaButton').Add_Click({Start-Process 'https://www.amd.com/en/legal/eula/amd-software-eula.html'})
(Get-Control 'OfficialLinkButton').Add_Click({Start-Process 'https://www.amd.com/en/resources/support-articles/release-notes/RN-RAD-WIN-26-9-1.html'})
(Get-Control 'ThemeButton').Add_Click({
    $script:ThemeMode = switch ($script:ThemeMode) { 'System' {'Light'} 'Light' {'Dark'} default {'System'} }
    Apply-Theme
    Save-GuiPreferences
})
(Get-Control 'LanguageButton').Add_Click({
    $script:LanguageMode = switch ($script:LanguageMode) { 'System' {'English'} 'English' {'Chinese'} default {'System'} }
    Apply-Language
    Apply-Theme
    Update-WizardState
    Save-GuiPreferences
})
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
    if(-not(Test-Path -LiteralPath (Join-Path (Get-DriverRoot) 'u0203729.inf'))){[Windows.MessageBox]::Show('Build or select a complete offline kit first. / 请先构建或选择完整离线包。','AMD 5600M')|Out-Null;return}
    $a=[Windows.MessageBox]::Show('This reference-validated 26.9.1 hybrid still requires local final verification. Confirm this boot used Advanced Startup option 7/F7. Installation is followed by one NORMAL restart. / 此参考机已验证的 26.9.1 混合版仍须完成本机最终验证。确认本次启动已选择 7/F7；安装后必须正常重启一次。','Community compatibility install / 社区兼容版安装','YesNo','Warning')
    if($a-eq'Yes'){Start-ScriptTask 'Install driver + AMD Software / 一键安装' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Deploy','-InstallSoftware')) 'Install'}
})
(Get-Control 'SoftwareButton').Add_Click({Start-ScriptTask 'AMD Software 26.9.1 repair / 修复软件' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-InstallSoftware')) 'Software'})
(Get-Control 'VerifyButton').Add_Click({Start-ScriptTask 'Post-reboot verification / 重启后验证' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Verify')) 'Verify'})
(Get-Control 'RestoreButton').Add_Click({Start-ScriptTask 'Restore Memory Integrity / 恢复安全设置' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-RestoreSecurity')) 'Restore'})
(Get-Control 'RollbackButton').Add_Click({$a=[Windows.MessageBox]::Show('Restore the pre-install driver if it remains in Driver Store? / 恢复安装前驱动？','Rollback / 回退','YesNo','Warning');if($a-eq'Yes'){Start-ScriptTask 'Rollback driver / 回退驱动' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-Rollback')) 'Rollback'}})
(Get-Control 'AdvancedButton').Add_Click({Request-AdvancedRestart})
(Get-Control 'NormalRestartButton').Add_Click({Request-NormalRestart})

$window.Add_Closing({if($null-ne $script:Process -and-not $script:Process.HasExited){[Windows.MessageBox]::Show('A task is running. Keep this window open. / 任务运行中，请保持窗口打开。','AMD 5600M')|Out-Null;$_.Cancel=$true}})
Apply-Language
Apply-Theme
Update-WizardState
Add-Log (Select-LocalizedText 'Falcon 26.9.1 guided toolkit ready. / Falcon 26.9.1 安装向导已就绪。')
Add-Log (Select-LocalizedText 'Target profile: MacBookPro16,4 + DEV_7360/SUBSYS_021E106B only. This build passed the reference-machine reboot test; each installation is verified separately. / 目标硬件：仅限 MacBookPro16,4 + DEV_7360/SUBSYS_021E106B；此构建已通过参考机重启验证，每次安装仍单独验证。')
if($script:CompleteOfflineKit){Add-Log (Select-LocalizedText 'Complete offline payload detected: driver + AMD Software + GUI. No download is required. / 已检测到完整离线负载：驱动 + AMD Software + GUI，无需额外下载。')}else{Add-Log (Select-LocalizedText 'This source toolkit can build a private complete offline package. / 本源码工具可构建私人完整离线包。')}

if($ValidationLifecycleTest){
    $window.Show();$window.UpdateLayout()
    Start-ScriptTask 'Validation lifecycle test / 验证生命周期测试' (Get-ActiveInstallerScript) (Get-InstallerArgs @('-SkipFullSignatureScan')) 'Validate'
    $deadline=(Get-Date).AddMinutes(3)
    while($null-ne$script:Process-and(Get-Date)-lt$deadline){
        [Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::Background)
        Start-Sleep -Milliseconds 100
    }
    [Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::Background)
    if($null-ne$script:Process){throw 'Validation lifecycle test timed out.'}
    # 验证动作完成后，向导会根据真实机器状态重新计算下一步；已部署但尚未重启的
    # 机器应进入 NormalRestart，而全新机器通常进入 Prepare，不能把阶段写死。
    $validPostValidationStages=@('Prepare','Advanced','Install','Software','NormalRestart','Verify','Complete')
    if(-not$script:PackageValidated-or$script:GuideStage-notin$validPostValidationStages-or-not$window.IsVisible){throw "Validation lifecycle state failed: validated=$($script:PackageValidated), stage=$($script:GuideStage), visible=$($window.IsVisible)"}
    $encodingValid=$logBox.Text.Contains('静态验证通过')-and-not$logBox.Text.Contains([char]0xFFFD)-and-not$logBox.Text.Contains('����')
    if(-not$encodingValid){throw 'Validation output was not decoded as UTF-8.'}
    [pscustomobject]@{ValidationCompleted=$script:PackageValidated;GuideStage=$script:GuideStage;WindowStillVisible=$window.IsVisible;ChineseOutputValid=$encodingValid}|ConvertTo-Json -Compress
    $timer.Stop();$window.Close();return
}
if($SmokeTest){[pscustomobject]@{Title=$window.Title;TaskButtons=$taskButtons.Count;DefaultKit=$kitBox.Text;CompleteOfflineKit=$script:CompleteOfflineKit;GuideStage=$script:GuideStage;NextAction=$nextActionButton.Content;ThemeMode=$script:ThemeMode;EffectiveTheme=$script:EffectiveTheme;LanguageMode=$script:LanguageMode;EffectiveLanguage=$script:EffectiveLanguage}|ConvertTo-Json -Compress;$timer.Stop();return}
if(-not[string]::IsNullOrWhiteSpace($RenderPreviewPath)){
    $preview=[IO.Path]::GetFullPath($RenderPreviewPath);$parent=Split-Path -Parent $preview;if(-not(Test-Path $parent)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
    $window.Show();$window.UpdateLayout();$bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new([int]$window.ActualWidth,[int]$window.ActualHeight,96,96,[Windows.Media.PixelFormats]::Pbgra32);$bitmap.Render($window)
    $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new();$encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap));$stream=[IO.File]::Open($preview,[IO.FileMode]::Create);try{$encoder.Save($stream)}finally{$stream.Dispose()};$window.Close();$timer.Stop();Write-Host $preview;return
}
[void]$window.ShowDialog()
