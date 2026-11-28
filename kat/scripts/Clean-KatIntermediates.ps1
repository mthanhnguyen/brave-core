[CmdletBinding(SupportsShouldProcess=$true)]
param([Parameter(Mandatory=$true)][string]$Proof)
$ErrorActionPreference = 'Stop'
$katWorkspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
$record = Get-Content -Raw -LiteralPath $Proof | ConvertFrom-Json
if ($record.passed -ne $true -or $record.sourceUnavailable -ne $true) {
    throw 'Standalone verification with the source unavailable must pass before cleanup.'
}
$bundle = [IO.Path]::GetFullPath($record.bundleRoot)
if ($bundle.StartsWith($katWorkspace + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) {
    throw 'The verified delivery bundle must be outside the build workspace.'
}
$engine = Join-Path $bundle 'Application/brave.exe'
if ((Get-FileHash -LiteralPath $engine -Algorithm SHA256).Hash.ToLowerInvariant() -ne $record.engineSha256) {
    throw 'The verified engine hash no longer matches.'
}
$manifestPath = Join-Path $bundle 'build-manifest.json'
if ((Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $record.manifestSha256) {
    throw 'The verified bundle manifest changed.'
}
$manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
foreach ($file in $manifest.files) {
    $path = [IO.Path]::GetFullPath((Join-Path $bundle $file.path))
    if (-not $path.StartsWith($bundle + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe bundle manifest entry.' }
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $file.sha256) { throw "Verified bundle changed: $($file.path)" }
}
$head = git -C (Join-Path $katWorkspace 'src/brave') rev-parse HEAD
if ($LASTEXITCODE -ne 0 -or $head -ne $record.sourceCommit) { throw 'Source commit changed after verification.' }
if (Test-Path -LiteralPath (Join-Path $katWorkspace 'src-qa-hidden')) { throw 'Restore the source directory before cleanup.' }
$active = @(Get-CimInstance Win32_Process -Filter "name='node.exe'" | Where-Object {
    $_.ExecutablePath -like ($katWorkspace + '\*') -and $_.CommandLine -like '*build/commands/scripts/build.ts*'
})
if ($active.Count) { throw 'Kat is still building; cleanup is forbidden.' }
$targets = @('src/out/Kat','src/out/clang-crashreports','src/brave/node_modules','.tools/pnpm-store','.tools/npm-cache','.tools/temp')
$deleted = [Collections.Generic.List[string]]::new()
$freeBefore = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($katWorkspace)).AvailableFreeSpace
foreach ($relative in $targets) {
    $target = [IO.Path]::GetFullPath((Join-Path $katWorkspace $relative))
    if (-not $target.StartsWith($katWorkspace + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) {
        throw "Cleanup target escaped the Kat workspace: $target"
    }
    if (-not (Test-Path -LiteralPath $target)) { continue }
    $item = Get-Item -LiteralPath $target -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Cleanup root is a link: $target" }
    for ($parent = $item.Parent; $null -ne $parent; $parent = $parent.Parent) {
        if (($parent.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Linked ancestor: $($parent.FullName)" }
    }
    if ($PSCmdlet.ShouldProcess($target,'Remove verified Kat build intermediates')) {
        # Unlink reparse points first; never recurse into their targets.
        $links = @(Get-ChildItem -LiteralPath $target -Recurse -Force -Attributes ReparsePoint)
        foreach ($link in $links) { Remove-Item -LiteralPath $link.FullName -Force }
        Remove-Item -LiteralPath $target -Recurse -Force
        $deleted.Add($target)
    }
}
if (-not $WhatIfPreference) {
    New-Item -ItemType Directory -Path (Join-Path $katWorkspace '.tools/temp') -Force | Out-Null
    $freeAfter = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($katWorkspace)).AvailableFreeSpace
    @{ deleted=$deleted.ToArray(); freeBytesBefore=$freeBefore; freeBytesAfter=$freeAfter;
        reclaimedBytes=($freeAfter-$freeBefore); proof=[IO.Path]::GetFullPath($Proof);
        preserved=@('delivery bundle','source and Git history','profiles','installed VS/SDK and project-local Node/pnpm');
        completedUtc=[DateTime]::UtcNow.ToString('o') } | ConvertTo-Json -Depth 5 |
        Set-Content -LiteralPath (Join-Path $katWorkspace 'logs/cleanup-result.json') -Encoding UTF8
}
