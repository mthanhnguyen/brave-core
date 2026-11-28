param([ValidateSet('Baseline', 'Minimal')][string]$Stage = 'Baseline', [switch]$IncludeInstallerTests,
    [ValidateRange(1,8)][int]$Jobs = 6)
$ErrorActionPreference = 'Stop'
$katWorkspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
. (Join-Path $PSScriptRoot 'Enter-BuildEnv.ps1')
# Brave only forwards --ninja j to Siso when remote execution is enabled.
$env:SISO_LIMITS = "local=$Jobs"
$env:NINJA_CORE_LIMIT = "$Jobs"
$env:NINJA_CORE_MULTIPLIER = '1'
$sourceRoot = Join-Path $katWorkspace 'src/brave'
$buildLog = Join-Path $katWorkspace ('logs/build-' + $Stage.ToLowerInvariant() + '.log')
$drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($katWorkspace))
if ($drive.AvailableFreeSpace -lt 25GB) { throw 'Fewer than 25 GB free before build. No build started.' }
$options = @('build/commands/scripts/build.ts', 'Static', '-C', 'Kat', '--skip_signing',
    '--gn', 'symbol_level:0', '--gn', 'blink_symbol_level:0', '--gn', 'v8_symbol_level:0',
    '--gn', 'use_thin_lto:false', '--gn', 'enable_updater:false',
    '--gn', 'concurrent_links:1', '--gn', 'generate_about_credits:true', '--ninja', "j:$Jobs", '--quiet')
if ($Stage -eq 'Minimal') {
    $options += @('--gn', 'enable_brave_rewards:false', '--gn', 'enable_brave_wallet:false',
        '--gn', 'enable_brave_news:false', '--gn', 'enable_ai_chat:false',
        '--gn', 'enable_brave_vpn_v1:false', '--gn', 'enable_brave_vpn_v2:false')
}
if ($IncludeInstallerTests) { $options += @('--target', 'brave,brave_installer_unittests') }
@{ stage = $Stage; command = @('node') + $options; source = $sourceRoot;
    limits = $env:SISO_LIMITS; started = [DateTime]::UtcNow.ToString('o'); freeBytes = $drive.AvailableFreeSpace } |
    ConvertTo-Json -Depth 4 | Set-Content -LiteralPath ($buildLog + '.command.json') -Encoding UTF8
Push-Location $sourceRoot
try {
    & node @options *> $buildLog
    $buildExit = $LASTEXITCODE
} finally { Pop-Location }
Get-Content -LiteralPath $buildLog -Tail 30
if ($buildExit -ne 0) { throw "Kat $Stage build failed with exit $buildExit. See $buildLog" }
