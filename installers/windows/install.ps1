param(
  [switch]$Quiet,
  [string]$InstallDir = ""
)

$ErrorActionPreference = 'Stop'
$ProductName = 'zFileTunnel-LF'
$Version = '4.0.0'
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$Payload = Join-Path $Here 'payload.zip'
$LogPath = Join-Path $env:TEMP 'zFileTunnel-LF-install.log'

function Log([string]$Message) {
  $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
  Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8
  if (-not $Quiet) { Write-Host $line }
}

try {
  if ([string]::IsNullOrWhiteSpace($InstallDir)) {
    $InstallDir = Join-Path $env:LOCALAPPDATA 'Programs\zFileTunnel-LF'
  }
  $InstallDir = [IO.Path]::GetFullPath($InstallDir)
  $BinDir = Join-Path $InstallDir 'bin'
  Log "Installing $ProductName $Version into $InstallDir"

  if (-not (Test-Path -LiteralPath $Payload)) {
    throw "Installer payload not found: $Payload"
  }

  foreach ($name in @('zft_studio', 'zft_server', 'zft_cli', 'zft_mcp')) {
    Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object {
      try { $_.Kill() } catch {}
    }
  }

  New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
  $Stage = Join-Path $env:TEMP ('zft_setup_' + [Guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path $Stage | Out-Null
  try {
    Expand-Archive -LiteralPath $Payload -DestinationPath $Stage -Force
    $payloadRoot = $Stage
    if (-not (Test-Path -LiteralPath (Join-Path $payloadRoot 'bin'))) {
      $candidate = Get-ChildItem -LiteralPath $Stage -Directory | Select-Object -First 1
      if ($candidate) { $payloadRoot = $candidate.FullName }
    }
    foreach ($dir in @('bin', 'web', 'docs', 'licenses', 'assets', 'agent-kb')) {
      $src = Join-Path $payloadRoot $dir
      if (Test-Path -LiteralPath $src) {
        $dst = Join-Path $InstallDir $dir
        if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
        Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
      }
    }
    foreach ($file in @('README.md', 'README_en.md', 'LICENSE', 'NOTICE', 'THIRD_PARTY_NOTICES.md', 'PLATFORM_COMPATIBILITY.md', 'llms.txt', 'deps-manifest.json', 'mcp-config.example.json', 'uninstall.ps1')) {
      $src = Join-Path $payloadRoot $file
      if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $InstallDir $file) -Force
      }
    }
  } finally {
    Remove-Item -LiteralPath $Stage -Recurse -Force -ErrorAction SilentlyContinue
  }

  foreach ($exe in @('zft_studio.exe', 'zft_server.exe', 'zft_cli.exe', 'zft_mcp.exe', 'zft_selftest.exe')) {
    $p = Join-Path $BinDir $exe
    if (-not (Test-Path -LiteralPath $p)) { throw "Missing installed file: $p" }
  }
  Log 'Payload extracted and verified.'
  foreach ($kb in @('agent-kb\README.md', 'agent-kb\Z-AGENTHUB.md', 'agent-kb\TOOLS.md', 'agent-kb\mcp-config.z-agenthub.json')) {
    if (-not (Test-Path -LiteralPath (Join-Path $InstallDir $kb))) { throw "Missing agent knowledge file: $kb" }
  }

  $Wsh = New-Object -ComObject WScript.Shell
  $StartMenu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\zFileTunnel-LF'
  New-Item -ItemType Directory -Force -Path $StartMenu | Out-Null
  $StudioExe = Join-Path $BinDir 'zft_studio.exe'

  $shortcut = $Wsh.CreateShortcut((Join-Path $StartMenu 'zFileTunnel Studio.lnk'))
  $shortcut.TargetPath = $StudioExe
  $shortcut.WorkingDirectory = $BinDir
  $shortcut.IconLocation = "$StudioExe,0"
  $shortcut.Description = 'zFileTunnel-LF encrypted file tunnel studio'
  $shortcut.Save()

  $ReadmeShortcut = $Wsh.CreateShortcut((Join-Path $StartMenu 'README.lnk'))
  $ReadmeShortcut.TargetPath = Join-Path $InstallDir 'README.md'
  $ReadmeShortcut.Save()

  $AgentKbReadme = Join-Path $InstallDir 'agent-kb\README.md'
  if (Test-Path -LiteralPath $AgentKbReadme) {
    $KbShortcut = $Wsh.CreateShortcut((Join-Path $StartMenu 'Agent KB (Z-AgentHub).lnk'))
    $KbShortcut.TargetPath = $AgentKbReadme
    $KbShortcut.Save()
  }

  $uninstallCmd = Join-Path $InstallDir 'uninstall.ps1'
  $UninstallShortcut = $Wsh.CreateShortcut((Join-Path $StartMenu 'Uninstall zFileTunnel-LF.lnk'))
  $UninstallShortcut.TargetPath = 'powershell.exe'
  $UninstallShortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$uninstallCmd`""
  $UninstallShortcut.WorkingDirectory = $InstallDir
  $UninstallShortcut.Save()

  $Desktop = [Environment]::GetFolderPath('Desktop')
  if (-not [string]::IsNullOrWhiteSpace($Desktop)) {
    $ds = $Wsh.CreateShortcut((Join-Path $Desktop 'zFileTunnel Studio.lnk'))
    $ds.TargetPath = $StudioExe
    $ds.WorkingDirectory = $BinDir
    $ds.IconLocation = "$StudioExe,0"
    $ds.Save()
  }
  Log 'Shortcuts created.'

  $RegPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\zFileTunnel-LF'
  New-Item -Path $RegPath -Force | Out-Null
  Set-ItemProperty -Path $RegPath -Name 'DisplayName' -Value "$ProductName $Version"
  Set-ItemProperty -Path $RegPath -Name 'DisplayVersion' -Value $Version
  Set-ItemProperty -Path $RegPath -Name 'Publisher' -Value 'PassByYou888'
  Set-ItemProperty -Path $RegPath -Name 'InstallLocation' -Value $InstallDir
  Set-ItemProperty -Path $RegPath -Name 'DisplayIcon' -Value "$StudioExe,0"
  Set-ItemProperty -Path $RegPath -Name 'UninstallString' -Value "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$uninstallCmd`""
  Set-ItemProperty -Path $RegPath -Name 'NoModify' -Value 1 -Type DWord
  Set-ItemProperty -Path $RegPath -Name 'NoRepair' -Value 1 -Type DWord
  Set-ItemProperty -Path $RegPath -Name 'EstimatedSize' -Value ([int]((Get-ChildItem -LiteralPath $InstallDir -Recurse -File | Measure-Object Length -Sum).Sum / 1024)) -Type DWord

  @{
    product = $ProductName
    version = $Version
    installDir = $InstallDir
    installedAt = (Get-Date).ToString('o')
  } | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $InstallDir 'install.json') -Encoding UTF8

  Log "Installation complete. Run '$StudioExe' or use the Start Menu shortcut."
  exit 0
} catch {
  Log ("Install failed: " + $_.Exception.Message)
  if (-not $Quiet) {
    try {
      Add-Type -AssemblyName PresentationFramework
      [System.Windows.MessageBox]::Show("Installation failed:`n" + $_.Exception.Message, "$ProductName $Version Setup") | Out-Null
    } catch {}
  }
  exit 1
}