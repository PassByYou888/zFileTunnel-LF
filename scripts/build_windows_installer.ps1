#requires -Version 5.1
<#
.SYNOPSIS
  Builds the zFileTunnel-LF Windows deliverables: Inno Setup 6 installer + portable zip + SHA256SUMS.

.DESCRIPTION
  1. Stages bin\ (6 exes incl. zft_server_gui.exe + z_ipc_64.dll), web\, docs\, assets\ (incl. assets\icons\ui), agent-kb\,
     licenses\, root docs and manifests into a temporary folder.
  2. Packs the staged folder into zFileTunnel-LF_v<Version>_windows-x64-portable.zip.
  3. Compiles installers\windows\zFileTunnel-LF.iss with Inno Setup 6 (ISCC.exe) into
     zFileTunnel-LF_v<Version>_windows-x64-setup.exe. Unlike the legacy IExpress SFX, the Inno Setup
     installer ships z_ipc_64.dll and assets\icons\ui, shows a real wizard/progress and supports
     /VERYSILENT /SUPPRESSMSGBOXES /NORESTART.

.PARAMETER BuildDir
  Folder containing zft_studio.exe, zft_server_gui.exe, zft_server.exe, zft_cli.exe, zft_mcp.exe, zft_selftest.exe and
  z_ipc_64.dll. Defaults to <repo>\Binary, falling back to %TEMP%\zft_build.

.PARAMETER OutDir
  Output folder for setup.exe / portable.zip / SHA256SUMS. Defaults to <repo>\installers\dist.
#>
param(
  [string]$Version = '5.2.2',
  [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot),
  [string]$BuildDir = '',
  [string]$OutDir = '',
  [string]$Iscc = '',
  [switch]$SkipSetup
)

$ErrorActionPreference = 'Stop'
$RepoRoot = [IO.Path]::GetFullPath($RepoRoot)
if ([string]::IsNullOrWhiteSpace($OutDir)) { $OutDir = Join-Path $RepoRoot 'installers\dist' }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$RequiredFiles = @('zft_studio.exe', 'zft_server_gui.exe', 'zft_server.exe', 'zft_cli.exe', 'zft_mcp.exe', 'zft_selftest.exe', 'z_ipc_64.dll')
function Test-BuildDir([string]$Dir) {
  if ([string]::IsNullOrWhiteSpace($Dir)) { return $false }
  foreach ($f in $RequiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $Dir $f) -PathType Leaf)) { return $false }
  }
  return $true
}

if ([string]::IsNullOrWhiteSpace($BuildDir)) {
  $candidates = @((Join-Path $RepoRoot 'Binary'), (Join-Path $env:TEMP 'zft_build'))
  foreach ($c in $candidates) {
    if (Test-BuildDir $c) { $BuildDir = $c; break }
  }
  if ([string]::IsNullOrWhiteSpace($BuildDir)) { $BuildDir = $candidates[0] }
}
if (-not (Test-BuildDir $BuildDir)) {
  $missing = @()
  foreach ($f in $RequiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $BuildDir $f) -PathType Leaf)) { $missing += $f }
  }
  throw ("Build folder is incomplete: {0} (missing: {1}). Run build.ps1 first or pass -BuildDir." -f $BuildDir, ($missing -join ', '))
}

$IssPath = Join-Path $RepoRoot 'installers\windows\zFileTunnel-LF.iss'
if (-not (Test-Path -LiteralPath $IssPath -PathType Leaf)) { throw "Missing Inno Setup script: $IssPath" }

if ([string]::IsNullOrWhiteSpace($Iscc)) {
  $sysDrive = if ($env:SystemDrive) { $env:SystemDrive } else { 'C:' }
  $candidates = @(
    (Join-Path $sysDrive 'Tools\InnoSetup6\ISCC.exe'),
    (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
  )
  foreach ($c in $candidates) {
    if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { $Iscc = $c; break }
  }
  if ([string]::IsNullOrWhiteSpace($Iscc)) {
    $cmd = Get-Command iscc.exe -ErrorAction SilentlyContinue
    if ($null -ne $cmd) { $Iscc = $cmd.Source }
  }
}
if (-not $SkipSetup -and ([string]::IsNullOrWhiteSpace($Iscc) -or -not (Test-Path -LiteralPath $Iscc -PathType Leaf))) {
  throw 'Inno Setup 6 (ISCC.exe) not found. Install Inno Setup 6, pass its path via -Iscc <path>, or use -SkipSetup.'
}

$StageRoot = Join-Path $env:TEMP ('zft_installer_stage_' + [Guid]::NewGuid().ToString('N'))
$StageDir = Join-Path $StageRoot 'stage'
New-Item -ItemType Directory -Force -Path $StageDir, (Join-Path $StageDir 'bin') | Out-Null

try {
  foreach ($f in $RequiredFiles) {
    Copy-Item -LiteralPath (Join-Path $BuildDir $f) -Destination (Join-Path $StageDir "bin\$f") -Force
  }
  foreach ($dir in @('web', 'docs', 'assets', 'agent-kb')) {
    $src = Join-Path $RepoRoot $dir
    if (Test-Path -LiteralPath $src) {
      Copy-Item -LiteralPath $src -Destination (Join-Path $StageDir $dir) -Recurse -Force
    }
  }
  $lic = Join-Path $RepoRoot 'LICENSES'
  if (Test-Path -LiteralPath $lic) {
    Copy-Item -LiteralPath $lic -Destination (Join-Path $StageDir 'licenses') -Recurse -Force
  }
  foreach ($f in @('README.md', 'README_en.md', 'LICENSE', 'NOTICE', 'THIRD_PARTY_NOTICES.md', 'PLATFORM_COMPATIBILITY.md', 'llms.txt')) {
    $src = Join-Path $RepoRoot $f
    if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $StageDir $f) -Force }
  }
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'installers\deps-manifest.json') -Destination (Join-Path $StageDir 'deps-manifest.json') -Force
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'installers\mcp-config.example.json') -Destination (Join-Path $StageDir 'mcp-config.example.json') -Force

  $buildInfo = [ordered]@{
    product = 'zFileTunnel-LF'
    version = $Version
    builtAt = (Get-Date).ToString('o')
    installer = 'Inno Setup 6'
    files = @($RequiredFiles)
  }
  $buildInfo | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $StageDir 'build-info.json') -Encoding UTF8

  $WinZip = Join-Path $OutDir "zFileTunnel-LF_v${Version}_windows-x64-portable.zip"
  if (Test-Path -LiteralPath $WinZip) { Remove-Item -LiteralPath $WinZip -Force }
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [IO.Compression.ZipFile]::CreateFromDirectory($StageDir, $WinZip, [IO.Compression.CompressionLevel]::Optimal, $false)

  $SetupExe = Join-Path $OutDir "zFileTunnel-LF_v${Version}_windows-x64-setup.exe"
  if (Test-Path -LiteralPath $SetupExe) { Remove-Item -LiteralPath $SetupExe -Force }
  if (-not $SkipSetup) {
    $isccOut = & $Iscc "/DStageDir=$StageDir" "/DOutputDir=$OutDir" "/DVersion=$Version" $IssPath 2>&1
    $code = $LASTEXITCODE
    if ($code -ne 0 -or -not (Test-Path -LiteralPath $SetupExe -PathType Leaf)) {
      $isccOut | Select-Object -Last 25 | ForEach-Object { Write-Host ("[iscc] {0}" -f $_.ToString()) }
      throw "ISCC failed (exit $code) or did not produce $SetupExe"
    }
  }

  $hashLines = @()
  foreach ($f in @($SetupExe, $WinZip)) {
    if (Test-Path -LiteralPath $f -PathType Leaf) {
      $h = (Get-FileHash -LiteralPath $f -Algorithm SHA256).Hash.ToLower()
      $size = (Get-Item -LiteralPath $f).Length
      $hashLines += "$h  $(Split-Path -Leaf $f)"
      Write-Host ("Built {0} ({1:N1} MB) sha256={2}" -f (Split-Path -Leaf $f), ($size / 1MB), $h)
    } else {
      Write-Warning "Not produced: $f"
    }
  }
  if ($hashLines.Count -gt 0) {
    Set-Content -LiteralPath (Join-Path $OutDir "SHA256SUMS-windows-v${Version}.txt") -Value $hashLines -Encoding ASCII
  }
} finally {
  Remove-Item -LiteralPath $StageRoot -Recurse -Force -ErrorAction SilentlyContinue
}