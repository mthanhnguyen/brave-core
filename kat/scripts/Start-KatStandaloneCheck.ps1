param([Parameter(Mandatory=$true)][string]$Bundle)
$ErrorActionPreference = 'Stop'
$katWorkspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
$bundleRoot = [IO.Path]::GetFullPath($Bundle)
$source = [IO.Path]::GetFullPath((Join-Path $katWorkspace 'src'))
$hidden = [IO.Path]::GetFullPath((Join-Path $katWorkspace 'src-qa-hidden'))
$logs = Join-Path $katWorkspace 'logs'
$runId = [Guid]::NewGuid().ToString('N')
$signal = Join-Path $logs ("standalone-gui-$runId.json")
$statePath = Join-Path $logs 'standalone-state.json'
$proofPath = Join-Path $bundleRoot 'standalone-verification.json'
$node = Join-Path $katWorkspace '.tools/node-v26.13.1-win-x64/node.exe'
$qaTools = Join-Path $katWorkspace '.tools/qa'
$fixture = Join-Path $logs 'verify-browser.mjs'
$manifestPath = Join-Path $bundleRoot 'build-manifest.json'
$sourceCommit = git -C (Join-Path $source 'brave') rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'Cannot identify the source commit.' }
if (Test-Path -LiteralPath $hidden) { throw 'A hidden source directory already exists.' }
foreach ($path in @($source,$hidden)) {
    if (-not $path.StartsWith($katWorkspace + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Source move would leave the Kat workspace.'
    }
}
if (((Get-Item -LiteralPath $source).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
    throw 'Source root must not be a link.'
}
if ($bundleRoot.StartsWith($katWorkspace + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) {
    throw 'Standalone bundle must be outside the build workspace.'
}
$manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
if ($manifest.sourceCommit -ne $sourceCommit) { throw 'Bundle and source commits differ.' }
foreach ($file in $manifest.files) {
    $target = [IO.Path]::GetFullPath((Join-Path $bundleRoot $file.path))
    if (-not $target.StartsWith($bundleRoot + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe manifest entry.' }
    if ((Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant() -ne $file.sha256) { throw "Bundle changed: $($file.path)" }
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'verify-browser.mjs') -Destination $fixture
if (-not (Test-Path -LiteralPath (Join-Path $qaTools 'node_modules/puppeteer-core/package.json'))) {
    throw 'Install the pinned kat/qa package into .tools/qa before standalone verification.'
}
$state = @{ phase='starting'; runId=$runId; bundleRoot=$bundleRoot; signalPath=$signal; sourceUnavailable=$false }
$moved = $false
try {
    # The entire source and output tree is unavailable throughout both checks.
    Move-Item -LiteralPath $source -Destination $hidden
    $moved = $true
    $state.sourceUnavailable = $true
    $state.phase = 'testing-browser'
    $state | ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding UTF8
    & $node $fixture $bundleRoot $logs $qaTools
    if ($LASTEXITCODE -ne 0) { throw 'Headless browser storage/independence tests failed.' }
    $state.phase = 'awaiting-gui-check'
    $state.deadlineUtc = [DateTime]::UtcNow.AddMinutes(10).ToString('o')
    $state | ConvertTo-Json | Set-Content -LiteralPath $statePath -Encoding UTF8
    Start-Process -FilePath (Join-Path $bundleRoot 'Kat.exe') | Out-Null
    Write-Output "GUI verification signal: $signal"
    while (-not (Test-Path -LiteralPath $signal)) {
        if ([DateTime]::UtcNow -gt [DateTime]::Parse($state.deadlineUtc)) { throw 'GUI verification timed out; source will be restored.' }
        Start-Sleep -Seconds 1
    }
    $gui = Get-Content -Raw -LiteralPath $signal | ConvertFrom-Json
    if ($gui.guiPassed -ne $true -or $gui.httpsLoaded -ne $true -or $gui.settingsLoaded -ne $true -or $gui.shieldsPanelOpened -ne $true) {
        throw 'GUI verification did not pass all required checks.'
    }
    $manifest.standaloneVerified = $true
    $manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $manifestPath -Encoding UTF8
    @{ passed=$true; sourceUnavailable=$true; sourceCommit=$sourceCommit; bundleRoot=$bundleRoot;
        engineSha256=(Get-FileHash -LiteralPath (Join-Path $bundleRoot 'Application/brave.exe') -Algorithm SHA256).Hash.ToLowerInvariant();
        manifestSha256=(Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash.ToLowerInvariant();
        gui=$gui; runId=$runId; completedUtc=[DateTime]::UtcNow.ToString('o') } |
        ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $proofPath -Encoding UTF8
    $state.phase = 'passed'
} catch {
    $state.phase = 'failed'
    $state.error = $_.Exception.Message
    @{ passed=$false; sourceUnavailable=$moved; error=$state.error; runId=$runId } |
        ConvertTo-Json | Set-Content -LiteralPath $proofPath -Encoding UTF8
    throw
} finally {
    if ($moved -and (Test-Path -LiteralPath $hidden)) {
        if (Test-Path -LiteralPath $source) { throw 'Cannot restore source because original path is occupied.' }
        Move-Item -LiteralPath $hidden -Destination $source
        $state.sourceUnavailable = $false
    }
    $state | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statePath -Encoding UTF8
}
