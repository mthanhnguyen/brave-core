$katWorkspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
$ErrorActionPreference = 'Stop'
$launcherSource = Join-Path $katWorkspace 'src/brave/kat/launcher/KatLauncher.cs'
$iconRoot = Join-Path $katWorkspace 'src/brave/resources/kat'
$iconOutput = Join-Path $iconRoot 'kat.ico'
$launcherOutput = Join-Path $katWorkspace '.tools/qa-launcher'
New-Item -ItemType Directory -Path $launcherOutput -Force | Out-Null
Add-Type -AssemblyName System.Drawing
$source = [Drawing.Bitmap]::new((Join-Path $iconRoot 'kat-icon-concept-v1.png'))
$frames = [Collections.Generic.List[object]]::new()
try {
    foreach ($size in @(16, 24, 32, 48, 64, 128, 256)) {
        $bitmap = [Drawing.Bitmap]::new($size, $size, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics = [Drawing.Graphics]::FromImage($bitmap)
        $memory = [IO.MemoryStream]::new()
        try {
            $graphics.Clear([Drawing.Color]::Transparent)
            $graphics.CompositingMode = [Drawing.Drawing2D.CompositingMode]::SourceCopy
            $graphics.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
            $graphics.DrawImage($source, [Drawing.Rectangle]::new(0, 0, $size, $size))
            $bitmap.Save($memory, [Drawing.Imaging.ImageFormat]::Png)
            $frames.Add(@{ Size = $size; Data = $memory.ToArray() })
        } finally { $memory.Dispose(); $graphics.Dispose(); $bitmap.Dispose() }
    }
    $stream = [IO.File]::Create($iconOutput)
    $writer = [IO.BinaryWriter]::new($stream)
    try {
        $writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$frames.Count)
        $offset = 6 + 16 * $frames.Count
        foreach ($frame in $frames) {
            $dimension = if ($frame.Size -eq 256) { 0 } else { $frame.Size }
            $writer.Write([byte]$dimension); $writer.Write([byte]$dimension)
            $writer.Write([byte]0); $writer.Write([byte]0)
            $writer.Write([uint16]1); $writer.Write([uint16]32)
            $writer.Write([uint32]$frame.Data.Length); $writer.Write([uint32]$offset)
            $offset += $frame.Data.Length
        }
        foreach ($frame in $frames) { $writer.Write([byte[]]$frame.Data) }
    } finally { $writer.Dispose(); $stream.Dispose() }
} finally { $source.Dispose() }
$compiler = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:winexe /platform:x64 /codepage:65001 "/win32icon:$iconOutput" "/out:$launcherOutput/Kat.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Runtime.Serialization.dll /r:System.Core.dll $launcherSource
if ($LASTEXITCODE -ne 0) { throw 'Kat launcher compilation failed.' }
$test = Start-Process -FilePath (Join-Path $launcherOutput 'Kat.exe') -ArgumentList @('--self-test', (Join-Path $katWorkspace 'logs')) -WindowStyle Hidden -PassThru -Wait
if ($test.ExitCode -ne 0) { throw 'Kat launcher self-test failed.' }
Get-ChildItem (Join-Path $katWorkspace 'logs') -Filter 'launcher-*' -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 1 | ForEach-Object { Get-Content (Join-Path $_.FullName 'result.txt') }
Get-Item (Join-Path $launcherOutput 'Kat.exe') | Select-Object FullName,Length
