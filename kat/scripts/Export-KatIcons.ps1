$ErrorActionPreference = 'Stop'
$braveRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$iconRoot = Join-Path $braveRoot 'resources/kat'
$iconOutput = Join-Path $iconRoot 'kat.ico'
Add-Type -AssemblyName System.Drawing
# Approved edit of the original mark; keep the original PNG for provenance.
$source = [Drawing.Bitmap]::new((Join-Path $iconRoot 'kat-icon-refined-v2.png'))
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
} finally { $source.Dispose() }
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

$frameBySize = @{}
foreach ($frame in $frames) { $frameBySize[$frame.Size] = $frame.Data }
foreach ($size in @(24, 48, 64, 128, 256)) {
    [IO.File]::WriteAllBytes((Join-Path $braveRoot "app/theme/brave/product_logo_$size.png"), $frameBySize[$size])
}
[IO.File]::WriteAllBytes((Join-Path $braveRoot 'app/theme/brave/product_logo_128_development.png'), $frameBySize[128])
foreach ($scale in @(1, 2)) {
    foreach ($logicalSize in @(16, 32)) {
        foreach ($suffix in @('', '_development')) {
            $target = Join-Path $braveRoot "app/theme/default_$($scale * 100)_percent/brave/product_logo_$logicalSize$suffix.png"
            if (-not (Test-Path -LiteralPath $target -PathType Leaf)) {
                if ($suffix -eq '') { throw "Missing Chromium icon resource: $target" }
                continue
            }
            [IO.File]::WriteAllBytes($target, $frameBySize[$logicalSize * $scale])
        }
    }
}
foreach ($name in @('brave.ico', 'brave_development.ico', 'brave_file.ico')) {
    Copy-Item -LiteralPath $iconOutput -Destination (Join-Path $braveRoot "app/theme/brave/win/$name")
}
Write-Output 'Kat approved icon exported: seven ICO sizes and release/development PNG resources at 100/200%.'
