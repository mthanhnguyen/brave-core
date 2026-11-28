$katWorkspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
# Dot-source this script to select the project-local build tools.
$ErrorActionPreference = 'Stop'
$privateNodeRoot = Join-Path $katWorkspace '.tools/node-v26.13.1-win-x64'
$privatePnpmBin = Join-Path $katWorkspace '.tools/pnpm/node_modules/.bin'
if (-not (Test-Path -LiteralPath (Join-Path $privateNodeRoot 'node.exe'))) {
    throw 'Project-local Node 26.13.1 is missing.'
}
if (-not (Test-Path -LiteralPath (Join-Path $privatePnpmBin 'pnpm.cmd'))) {
    throw 'Project-local pnpm 11.28.11 is missing.'
}
$privateGitRoot = 'C:\Program Files\Git\cmd'
# A stray quote in the inherited PATH breaks cmd.exe command lookup.
$privateBasePath = ($env:PATH -split ';' | ForEach-Object { $_.Trim('"') }) -join ';'
$env:PATH = $privateNodeRoot + ';' + $privatePnpmBin + ';' + $privateGitRoot + ';' + $privateBasePath
$env:npm_config_cache = Join-Path $katWorkspace '.tools/npm-cache'
$env:DEPOT_TOOLS_WIN_TOOLCHAIN = '0'
$env:vs2026_install = Join-Path $katWorkspace '.tools/vs2026'
$env:TEMP = Join-Path $katWorkspace '.tools/temp'
$env:TMP = $env:TEMP
node --version
pnpm.cmd --version
