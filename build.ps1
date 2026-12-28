#requires -Version 5.1
<#
.SYNOPSIS
  Builds every zFileTunnel-LF demo with Free Pascal 3.2.2 / Lazarus.

.DESCRIPTION
  Console programs (zft_server, zft_cli, zft_selftest, zft_mcp) are compiled directly
  with fpc, each into its own unit output directory to avoid FPC internal error
  200510011. The LCL GUIs (zft_studio, zft_server_gui) are built through lazbuild using the
  pmmake-generated .lpi. All search paths are derived from the repository root.

.PARAMETER OutDir
  Output directory. Defaults to %TEMP%\zft_build.

.PARAMETER FpcPath
  Full path to fpc.exe. When omitted, looks under LazarusDir, the default
  Lazarus install folders and PATH.

.PARAMETER LazbuildPath
  Full path to lazbuild.exe. When omitted, derived from FpcPath or PATH.

.PARAMETER Clean
  Remove per-demo unit folders before building.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\build.ps1
#>
param(
    [string]$OutDir = '',
    [string]$FpcPath = '',
    [string]$LazbuildPath = '',
    [switch]$Clean
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConsoleDemos = @('zft_server', 'zft_cli', 'zft_selftest', 'zft_mcp')
$GuiDemos = @('zft_studio', 'zft_server_gui')

if ([string]::IsNullOrWhiteSpace($OutDir)) {
    if ($env:OS -eq 'Windows_NT') {
        $OutDir = Join-Path ([System.IO.Path]::GetTempPath()) 'zft_build'
    }
    else {
        $OutDir = Join-Path $RepoRoot 'bin'
    }
}

function Get-RepoPath {
    param([Parameter(Mandatory = $true)][string]$Relative)
    $full = [System.IO.Path]::GetFullPath((Join-Path $RepoRoot $Relative))
    $root = [System.IO.Path]::GetFullPath($RepoRoot).TrimEnd('\', '/')
    $sep = [System.IO.Path]::DirectorySeparatorChar
    if (-not $full.StartsWith($root + $sep, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw ("Refusing path outside repository: {0}" -f $full)
    }
    return $full
}

$requiredRel = @(
    'source\Z.FileTunnel.Crypto.pas',
    'source\Z.FileTunnel.Protocol.pas',
    'source\Z.FileTunnel.Service.pas',
    'source\Z.FileTunnel.LingoFuse.pas',
    'source\Z.FileTunnel.Client.pas',
    'source\Z.FileTunnel.MCP.pas',
    'dep\lingofuse\Z.LingoFuse_Export.pas',
    'dep\zNetV2\source\Z.Core.pas',
    'dep\zNetV2\source\Z.Define.inc',
    'dep\zIPC\source\z_ipc_api.h'
)
foreach ($rel in $requiredRel) {
    $p = Get-RepoPath $rel
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) {
        throw ("Vendored file missing: {0}. Clone the whole repository." -f $rel)
    }
}

function Get-LazarusRoots {
    $roots = @()
    if (-not [string]::IsNullOrWhiteSpace($env:LazarusDir)) { $roots += $env:LazarusDir }
    foreach ($base in @($env:SystemDrive, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        if (-not [string]::IsNullOrWhiteSpace($base)) { $roots += (Join-Path $base 'lazarus') }
    }
    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        $roots += (Join-Path $env:LOCALAPPDATA 'Programs\Lazarus')
    }
    return $roots
}

if ([string]::IsNullOrWhiteSpace($FpcPath)) {
    foreach ($root in (Get-LazarusRoots)) {
        foreach ($rel in @('fpc\3.2.2\bin\x86_64-win64\fpc.exe', 'fpc\3.2.2\bin\i386-win32\fpc.exe')) {
            $c = Join-Path $root $rel
            if (Test-Path -LiteralPath $c -PathType Leaf) { $FpcPath = $c; break }
        }
        if (-not [string]::IsNullOrWhiteSpace($FpcPath)) { break }
    }
    if ([string]::IsNullOrWhiteSpace($FpcPath)) {
        $cmd = Get-Command fpc -ErrorAction SilentlyContinue
        if ($null -ne $cmd) { $FpcPath = $cmd.Source }
    }
}
if ([string]::IsNullOrWhiteSpace($FpcPath) -or -not (Test-Path -LiteralPath $FpcPath -PathType Leaf)) {
    throw 'fpc was not found. Pass -FpcPath <path-to-fpc>. FPC 3.2.2 is the validated compiler.'
}

if ([string]::IsNullOrWhiteSpace($LazbuildPath)) {
    $dir = Split-Path -Parent $FpcPath
    for ($up = 0; $up -lt 6 -and -not [string]::IsNullOrWhiteSpace($dir); $up++) {
        $c = Join-Path $dir 'lazbuild.exe'
        if (Test-Path -LiteralPath $c -PathType Leaf) { $LazbuildPath = $c; break }
        $parent = Split-Path -Parent $dir
        if ($parent -eq $dir) { break }
        $dir = $parent
    }
    if ([string]::IsNullOrWhiteSpace($LazbuildPath)) {
        foreach ($root in (Get-LazarusRoots)) {
            $c = Join-Path $root 'lazbuild.exe'
            if (Test-Path -LiteralPath $c -PathType Leaf) { $LazbuildPath = $c; break }
        }
    }
    if ([string]::IsNullOrWhiteSpace($LazbuildPath)) {
        $cmd = Get-Command lazbuild -ErrorAction SilentlyContinue
        if ($null -ne $cmd) { $LazbuildPath = $cmd.Source }
    }
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$srcDir = Get-RepoPath 'source'
$zNetSrc = Get-RepoPath 'dep\zNetV2\source'
$zNetSecSrc = Get-RepoPath 'dep\zNetV2\source\sec'
$zIpcSrc = Get-RepoPath 'dep\zIPC\source'
$lfSrc = Get-RepoPath 'dep\lingofuse'

$dll = Get-RepoPath 'dep\zNetV2\binary\z_ipc_64.dll'
if (Test-Path -LiteralPath $dll -PathType Leaf) {
    Copy-Item -LiteralPath $dll -Destination (Join-Path $OutDir 'z_ipc_64.dll') -Force
}

# LCL GUIs resolve their UI icon set from assets\ui next to the executable.
# Keep direct build outputs runnable without manually copying assets.
$assets = Get-RepoPath 'assets'
if (Test-Path -LiteralPath $assets -PathType Container) {
    $assetsDst = Join-Path $OutDir 'assets'
    if (Test-Path -LiteralPath $assetsDst) { Remove-Item -LiteralPath $assetsDst -Recurse -Force }
    Copy-Item -LiteralPath $assets -Destination $assetsDst -Recurse -Force
}

$failed = @()
foreach ($name in $ConsoleDemos) {
    $lpr = Join-Path $RepoRoot ("demos\{0}\{0}.lpr" -f $name)
    $unitDir = Join-Path $OutDir ("units_{0}" -f $name)
    if ($Clean -and (Test-Path -LiteralPath $unitDir)) { Remove-Item -LiteralPath $unitDir -Recurse -Force }
    New-Item -ItemType Directory -Force -Path $unitDir | Out-Null
    $exePath = Join-Path $OutDir ("{0}.exe" -f $name)
    if (Test-Path -LiteralPath $exePath) { Remove-Item -LiteralPath $exePath -Force }
    $fpcArgs = @(
        '-Mdelphi', '-O2',
        ('-Fu{0}' -f $srcDir),
        ('-Fu{0}' -f $zNetSrc),
        ('-Fu{0}' -f $zNetSecSrc),
        ('-Fu{0}' -f $lfSrc),
        ('-Fi{0}' -f $zNetSrc),
        ('-Fi{0}' -f $zIpcSrc),
        ('-Fi{0}' -f $lfSrc),
        ('-FU{0}' -f $unitDir),
        ('-FE{0}' -f $OutDir),
        ('-o{0}' -f $exePath),
        $lpr
    )
    Write-Host ("[build] {0}" -f $name)
    $fpcOut = & $FpcPath @fpcArgs 2>&1
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exePath -PathType Leaf)) {
        Write-Host ("[fail ] {0} (fpc exit {1})" -f $name, $LASTEXITCODE)
        $fpcOut | Select-Object -Last 12 | ForEach-Object { Write-Host ("        {0}" -f $_.ToString()) }
        $failed += $name
    }
    else {
        Write-Host ("[ok   ] {0} -> {1}" -f $name, $exePath)
    }
}

foreach ($name in $GuiDemos) {
    $lpi = Join-Path $RepoRoot ("demos\{0}\{0}.lpi" -f $name)
    Write-Host ("[build] {0} (lcl, lazbuild)" -f $name)
    if ([string]::IsNullOrWhiteSpace($LazbuildPath) -or -not (Test-Path -LiteralPath $lpi -PathType Leaf)) {
        Write-Host ("[fail ] {0} (lazbuild or .lpi missing; run pmmake demos\pmmake.pms first)" -f $name)
        $failed += $name
        continue
    }
    Push-Location (Split-Path -Parent $lpi)
    try {
        & $LazbuildPath --build-all --bm=Release (Split-Path -Leaf $lpi) | Out-Null
        $code = $LASTEXITCODE
    }
    finally { Pop-Location }
    $builtExe = Join-Path $RepoRoot ("Binary\{0}.exe" -f $name)
    if ($code -ne 0 -or -not (Test-Path -LiteralPath $builtExe -PathType Leaf)) {
        Write-Host ("[fail ] {0} (lazbuild exit {1})" -f $name, $code)
        $failed += $name
        continue
    }
    $dst = Join-Path $OutDir ("{0}.exe" -f $name)
    Copy-Item -LiteralPath $builtExe -Destination $dst -Force
    Write-Host ("[ok   ] {0} -> {1}" -f $name, $dst)
}

if ($failed.Count -gt 0) {
    Write-Host ("Build failed for: {0}" -f ($failed -join ', '))
    exit 1
}
Write-Host ("All demo(s) built in {0}" -f $OutDir)
Write-Host ("Self test: {0}" -f (Join-Path $OutDir 'zft_selftest.exe'))
exit 0