$katWorkspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))
$ErrorActionPreference = 'Stop'
$launcherSource = Join-Path $katWorkspace 'src/brave/kat/launcher/KatLauncher.cs'
$iconRoot = Join-Path $katWorkspace 'src/brave/resources/kat'
$iconOutput = Join-Path $iconRoot 'kat.ico'
$launcherOutput = Join-Path $katWorkspace '.tools/qa-launcher'
New-Item -ItemType Directory -Path $launcherOutput -Force | Out-Null
& (Join-Path $PSScriptRoot 'Export-KatIcons.ps1')
$compiler = 'C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:winexe /platform:x64 /codepage:65001 "/win32icon:$iconOutput" "/out:$launcherOutput/Kat.exe" /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:System.Runtime.Serialization.dll /r:System.Core.dll $launcherSource
if ($LASTEXITCODE -ne 0) { throw 'Kat launcher compilation failed.' }
$test = Start-Process -FilePath (Join-Path $launcherOutput 'Kat.exe') -ArgumentList @('--self-test', (Join-Path $katWorkspace 'logs')) -WindowStyle Hidden -PassThru -Wait
if ($test.ExitCode -ne 0) { throw 'Kat launcher self-test failed.' }
Get-ChildItem (Join-Path $katWorkspace 'logs') -Filter 'launcher-*' -Directory | Sort-Object LastWriteTime -Descending | Select-Object -First 1 | ForEach-Object { Get-Content (Join-Path $_.FullName 'result.txt') }
Get-Item (Join-Path $launcherOutput 'Kat.exe') | Select-Object FullName,Length
