param(
  [string]$Version = '4.0.0',
  [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot),
  [string]$OutDir = '',
  [switch]$SkipIExpress
)

$ErrorActionPreference = 'Stop'
$RepoRoot = [IO.Path]::GetFullPath($RepoRoot)
if ([string]::IsNullOrWhiteSpace($OutDir)) { $OutDir = Join-Path $RepoRoot 'installers\dist' }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$BinaryDir = Join-Path $RepoRoot 'Binary'
foreach ($exe in @('zft_studio.exe', 'zft_server.exe', 'zft_cli.exe', 'zft_mcp.exe', 'zft_selftest.exe')) {
  if (-not (Test-Path -LiteralPath (Join-Path $BinaryDir $exe))) {
    throw "Missing build artifact: $BinaryDir\$exe (build first with pmmake)"
  }
}

$StageRoot = Join-Path $env:TEMP ('zft_installer_stage_' + [Guid]::NewGuid().ToString('N'))
$PayloadDir = Join-Path $StageRoot 'payload'
$SfxDir = Join-Path $StageRoot 'sfx'
New-Item -ItemType Directory -Force -Path $PayloadDir, (Join-Path $PayloadDir 'bin'), $SfxDir | Out-Null

try {
  foreach ($exe in @('zft_studio.exe', 'zft_server.exe', 'zft_cli.exe', 'zft_mcp.exe', 'zft_selftest.exe')) {
    Copy-Item -LiteralPath (Join-Path $BinaryDir $exe) -Destination (Join-Path $PayloadDir "bin\$exe") -Force
  }
  foreach ($dir in @('web', 'docs', 'assets', 'agent-kb')) {
    $src = Join-Path $RepoRoot $dir
    if (Test-Path -LiteralPath $src) {
      Copy-Item -LiteralPath $src -Destination (Join-Path $PayloadDir $dir) -Recurse -Force
    }
  }
  $lic = Join-Path $RepoRoot 'LICENSES'
  if (Test-Path -LiteralPath $lic) {
    Copy-Item -LiteralPath $lic -Destination (Join-Path $PayloadDir 'licenses') -Recurse -Force
  }
  $rootFiles = @(
    'README.md', 'README_en.md', 'LICENSE', 'NOTICE', 'THIRD_PARTY_NOTICES.md',
    'PLATFORM_COMPATIBILITY.md', 'llms.txt'
  )
  foreach ($f in $rootFiles) {
    $src = Join-Path $RepoRoot $f
    if (Test-Path -LiteralPath $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $PayloadDir $f) -Force }
  }
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'installers\deps-manifest.json') -Destination (Join-Path $PayloadDir 'deps-manifest.json') -Force
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'installers\mcp-config.example.json') -Destination (Join-Path $PayloadDir 'mcp-config.example.json') -Force
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'installers\windows\uninstall.ps1') -Destination (Join-Path $PayloadDir 'uninstall.ps1') -Force

  $PayloadZip = Join-Path $StageRoot 'payload.zip'
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [IO.Compression.ZipFile]::CreateFromDirectory($PayloadDir, $PayloadZip, [IO.Compression.CompressionLevel]::Optimal, $false)

  Copy-Item -LiteralPath $PayloadZip -Destination (Join-Path $SfxDir 'payload.zip') -Force
  Copy-Item -LiteralPath (Join-Path $RepoRoot 'installers\windows\install.ps1') -Destination (Join-Path $SfxDir 'install.ps1') -Force
  Set-Content -LiteralPath (Join-Path $SfxDir 'install.cmd') -Encoding ASCII -Value @'
@echo off
powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0install.ps1" %*
exit /b %errorlevel%
'@

  $WinZip = Join-Path $OutDir "zFileTunnel-LF_v${Version}_windows-x64-portable.zip"
  Copy-Item -LiteralPath $PayloadZip -Destination $WinZip -Force

  $SetupExe = Join-Path $OutDir "zFileTunnel-LF_v${Version}_windows-x64-setup.exe"
  if (Test-Path -LiteralPath $SetupExe) { Remove-Item -LiteralPath $SetupExe -Force }

  if (-not $SkipIExpress) {
    $sedPath = Join-Path $OutDir "zFileTunnel-LF_v${Version}_windows-x64-setup.sed"
    $sed = @"
[Version]
Class=IEXPRESS
SEDVersion=3
[Options]
PackagePurpose=InstallApp
ShowInstallProgramWindow=0
HideExtractAnimation=1
UseLongFileName=1
InsideCompressed=0
CAB_FixedSize=0
CAB_ResvCodeSigning=0
RebootMode=N
InstallPrompt=
DisplayLicense=
FinishMessage=zFileTunnel-LF $Version installed. Look for the zFileTunnel Studio shortcut in the Start Menu.
TargetName=$SetupExe
FriendlyName=zFileTunnel-LF $Version Setup
AppLaunched=cmd.exe /c "install.cmd"
PostInstallCmd=<None>
AdminQuietInstCmd=powershell.exe -NoProfile -ExecutionPolicy Bypass -File install.ps1 -Quiet
UserQuietInstCmd=powershell.exe -NoProfile -ExecutionPolicy Bypass -File install.ps1 -Quiet
SourceFiles=SourceFiles
[SourceFiles]
SourceFiles0=$SfxDir\
[SourceFiles0]
%FILE0%=
%FILE1%=
%FILE2%=
[Strings]
FILE0="install.cmd"
FILE1="install.ps1"
FILE2="payload.zip"
"@
    Set-Content -LiteralPath $sedPath -Value $sed -Encoding ASCII
    Push-Location $OutDir
    try {
      & "$env:WINDIR\System32\iexpress.exe" /N /Q $sedPath | Out-Null
    } finally {
      Pop-Location
    }
    Start-Sleep -Seconds 2
    if (-not (Test-Path -LiteralPath $SetupExe)) {
      $candidate = Join-Path $OutDir "zFileTunnel-LF_v${Version}_windows-x64-setup.EXE"
      if (Test-Path -LiteralPath $candidate) { Move-Item -LiteralPath $candidate -Destination $SetupExe -Force }
      elseif (Test-Path -LiteralPath $sedPath) {
        $maybe = [IO.Path]::ChangeExtension($sedPath, '.exe')
        if (Test-Path -LiteralPath $maybe) { Move-Item -LiteralPath $maybe -Destination $SetupExe -Force }
      }
    }
  }

  $hashLines = @()
  foreach ($f in @($WinZip, $SetupExe)) {
    if (Test-Path -LiteralPath $f) {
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