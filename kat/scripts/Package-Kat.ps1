param([Parameter(Mandatory=$true)][string]$Destination)
$ErrorActionPreference = 'Stop'
$katWorkspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
$buildRoot = Join-Path $katWorkspace 'src/out/Kat'
$bundle = [IO.Path]::GetFullPath($Destination)
if ($bundle.StartsWith($katWorkspace + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Place the delivery bundle outside the build workspace so source can be hidden during standalone validation.'
}
if (Test-Path -LiteralPath $bundle) { throw 'Bundle destination already exists; choose a fresh directory.' }
$engine = Join-Path $buildRoot 'brave.exe'
$sourceRoot = Join-Path $katWorkspace 'src/brave'
$sourceCommit = git -C $sourceRoot rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'Cannot identify source commit.' }
if (git -C $sourceRoot status --porcelain) { throw 'Commit Kat source changes before packaging.' }
$credits = Join-Path $buildRoot 'gen/components/resources/about_credits.html'
if (-not (Test-Path -LiteralPath $credits) -or (Get-Item -LiteralPath $credits).Length -lt 10000) {
    throw 'Build with generate_about_credits=true before packaging.'
}
$required = @('brave.exe','chrome.dll','chrome_elf.dll','icudtl.dat','resources.pak','brave_resources.pak','locales/en-US.pak')
foreach ($relative in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $buildRoot $relative) -PathType Leaf)) { throw "Missing runtime file: $relative" }
}
$version = [Diagnostics.FileVersionInfo]::GetVersionInfo($engine)
if ($version.ProductName -notlike '*Kat*') { throw 'Engine version resources do not identify Kat.' }
$application = Join-Path $bundle 'Application'
New-Item -ItemType Directory -Path $application -Force | Out-Null
$releaseFile = Join-Path $katWorkspace 'src/chrome/installer/mini_installer/chrome.release'
$section = ''
$sections = @('GENERAL','HIDPI','FFMPEG','SNAPSHOTBLOB','DXC')
$copied = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($line in Get-Content -LiteralPath $releaseFile) {
    $line = $line.Trim()
    if ($line.StartsWith('[')) { $section = $line.Trim('[',']'); continue }
    if ($section -notin $sections -or $line.Length -eq 0 -or $line.StartsWith('#')) { continue }
    $parts = $line -split ':',2
    if ($parts.Length -ne 2) { continue }
    $pattern = $parts[0].Trim()
    if ($pattern -match '(^|[\\/])\.\.([\\/]|$)' -or [IO.Path]::IsPathRooted($pattern)) { throw 'Unsafe runtime pattern.' }
    # These features are disabled in Kat's minimal build. Do not package stale baseline helpers.
    if ($pattern -match 'brave_vpn|wireguard|^tunnel\.dll$') { continue }
    $relativeDir = [regex]::Replace($parts[1].Trim(), '%\((ChromeDir|VersionDir)\)s', '').Trim('\','/')
    if ($relativeDir.Contains('%') -or $relativeDir.Contains('..') -or [IO.Path]::IsPathRooted($relativeDir)) { throw 'Unsafe runtime destination.' }
    $targetDir = Join-Path $application $relativeDir
    foreach ($file in Get-ChildItem -Path (Join-Path $buildRoot $pattern) -File -ErrorAction SilentlyContinue) {
        New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
        $target = Join-Path $targetDir $file.Name
        if ($copied.Add($target)) { Copy-Item -LiteralPath $file.FullName -Destination $target }
    }
}
foreach ($pattern in @('vcruntime*.dll','msvcp*.dll','ucrtbase.dll')) {
    foreach ($file in Get-ChildItem -Path (Join-Path $buildRoot $pattern) -File -ErrorAction SilentlyContinue) {
        Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $application $file.Name)
    }
}
foreach ($relative in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $application $relative) -PathType Leaf)) { throw "Runtime archive mapping omitted $relative" }
}
Copy-Item -LiteralPath (Join-Path $katWorkspace '.tools/qa-launcher/Kat.exe') -Destination (Join-Path $bundle 'Kat.exe')
Copy-Item -LiteralPath (Join-Path $katWorkspace 'src/brave/resources/kat/kat.ico') -Destination (Join-Path $bundle 'Kat.ico')
Copy-Item -LiteralPath (Join-Path $katWorkspace 'src/brave/LICENSE') -Destination (Join-Path $bundle 'LICENSE-MPL-2.0.txt')
Copy-Item -LiteralPath (Join-Path $katWorkspace 'src/LICENSE') -Destination (Join-Path $bundle 'LICENSE-Chromium.txt')
Copy-Item -LiteralPath $credits -Destination (Join-Path $bundle 'ThirdPartyNotices.html')
[IO.File]::WriteAllText((Join-Path $bundle 'SOURCE.txt'),
    "Kat source: https://github.com/mthanhnguyen/brave-core/tree/$sourceCommit`r`nUpstream: v1.100.59`r`nChromium: 158.0.8127.92`r`n",
    [Text.UTF8Encoding]::new($false))
$readme = @'
Kat — bản Windows thử nghiệm

Mở Kat.exe, chọn profile rồi bấm Mở Kat. Có thể tạo thêm profile bằng tên riêng.
Giữ nguyên toàn bộ thư mục Application bên cạnh Kat.exe.
Dữ liệu profile lưu tại %LOCALAPPDATA%\Kat, tách khỏi thư mục ứng dụng.
Bản thử nghiệm này chưa có tự động cập nhật.
Mã nguồn: https://github.com/mthanhnguyen/brave-core/tree/private/windows-mvp
'@
[IO.File]::WriteAllText((Join-Path $bundle 'HUONG-DAN.txt'),$readme,[Text.UTF8Encoding]::new($false))
$manifest = [ordered]@{ product='Kat'; sourceCommit=$sourceCommit;
    upstreamTag='v1.100.59'; productVersion=$version.ProductVersion; standaloneVerified=$false;
    generatedUtc=[DateTime]::UtcNow.ToString('o'); files=@() }
$manifest.files = @(Get-ChildItem -LiteralPath $bundle -File -Recurse | ForEach-Object {
    @{ path=$_.FullName.Substring($bundle.Length+1); size=$_.Length; sha256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }
})
$manifest | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $bundle 'build-manifest.json') -Encoding UTF8
Write-Output "Candidate bundle prepared: $bundle"
Write-Output 'Standalone validation is still required before delivery or cleanup.'
