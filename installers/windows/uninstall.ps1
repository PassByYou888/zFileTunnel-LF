param(
  [switch]$Quiet,
  [string]$InstallDir = ""
)

$ErrorActionPreference = 'Continue'
$ProductName = 'zFileTunnel-LF'
if ([string]::IsNullOrWhiteSpace($InstallDir)) {
  $InstallDir = Split-Path -Parent $MyInvocation.MyCommand.Path
}
$InstallDir = [IO.Path]::GetFullPath($InstallDir)
$LogPath = Join-Path $env:TEMP 'zFileTunnel-LF-uninstall.log'

function Log([string]$Message) {
  $line = "[{0}] {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
  Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8
  if (-not $Quiet) { Write-Host $line }
}

try {
  Log "Uninstalling $ProductName from $InstallDir"
  foreach ($name in @('zft_studio', 'zft_server', 'zft_cli', 'zft_mcp')) {
    Get-Process -Name $name -ErrorAction SilentlyContinue | ForEach-Object {
      try { $_.Kill() } catch {}
    }
  }

  $StartMenu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\zFileTunnel-LF'
  if (Test-Path -LiteralPath $StartMenu) {
    Remove-Item -LiteralPath $StartMenu -Recurse -Force
  }
  $Desktop = [Environment]::GetFolderPath('Desktop')
  if (-not [string]::IsNullOrWhiteSpace($Desktop)) {
    $lnk = Join-Path $Desktop 'zFileTunnel Studio.lnk'
    if (Test-Path -LiteralPath $lnk) { Remove-Item -LiteralPath $lnk -Force }
  }
  $RegPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\zFileTunnel-LF'
  if (Test-Path $RegPath) { Remove-Item -Path $RegPath -Recurse -Force }

  $self = Join-Path $InstallDir 'uninstall.ps1'
  $current = $MyInvocation.MyCommand.Path
  $installAbs = [IO.Path]::GetFullPath($InstallDir)
  $localPrograms = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs'))
  if ($installAbs.StartsWith($localPrograms, [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $InstallDir)) {
    if ($current -and ([IO.Path]::GetFullPath($current) -eq $self)) {
      $cmd = "Start-Sleep -Milliseconds 800; Remove-Item -LiteralPath '$($installAbs.Replace("'", "''"))' -Recurse -Force -ErrorAction SilentlyContinue"
      Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoProfile', '-WindowStyle', 'Hidden', '-Command', $cmd) -WindowStyle Hidden
    } else {
      Remove-Item -LiteralPath $InstallDir -Recurse -Force -ErrorAction SilentlyContinue
    }
  } else {
    Log 'Refusing to delete a directory outside LOCALAPPDATA\Programs; shortcuts and registry entry were removed.'
  }
  Log 'Uninstall complete.'
  exit 0
} catch {
  Log ("Uninstall failed: " + $_.Exception.Message)
  exit 1
}