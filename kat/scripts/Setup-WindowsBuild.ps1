#Requires -RunAsAdministrator
$katWorkspace = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../..'))

$ErrorActionPreference = 'Stop'
$setupRoot = $katWorkspace
$setupLogs = Join-Path $setupRoot 'logs'
New-Item -ItemType Directory -Path $setupLogs -Force | Out-Null
$env:TEMP = Join-Path $setupRoot '.tools/temp'
$env:TMP = $env:TEMP
$setupState = @{ phase = 'starting'; exitCode = $null; updated = [DateTime]::UtcNow.ToString('o') }
function Save-SetupState {
    $setupState.updated = [DateTime]::UtcNow.ToString('o')
    $setupState | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $setupLogs 'setup-state.json') -Encoding UTF8
}
try {
    Start-Transcript -LiteralPath (Join-Path $setupLogs 'setup-windows-transcript.txt') -Append
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
    $before = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
    @{ AllowDevelopmentWithoutDevLicense = $before.AllowDevelopmentWithoutDevLicense } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $setupLogs 'developer-mode-before.json') -Encoding UTF8
    New-Item -Path $key -Force | Out-Null
    New-ItemProperty -LiteralPath $key -Name AllowDevelopmentWithoutDevLicense -PropertyType DWord -Value 1 -Force | Out-Null
    foreach ($installer in @('vs_buildtools.exe', 'winsdksetup.exe')) {
        $signature = Get-AuthenticodeSignature -LiteralPath (Join-Path $setupRoot ".tools/installers/$installer")
        if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'Microsoft Corporation') {
            throw "Untrusted installer: $installer"
        }
    }
    $setupState.phase = 'installing-vs2026'
    Save-SetupState
    $vsPath = Join-Path $setupRoot '.tools/vs2026'
    $vsArgs = @('--quiet', '--norestart', '--wait', '--nocache', '--installPath', $vsPath,
        '--add', 'Microsoft.VisualStudio.Workload.VCTools',
        '--add', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
        '--add', 'Microsoft.VisualStudio.Component.VC.ATLMFC')
    $vsProcess = Start-Process -FilePath (Join-Path $setupRoot '.tools/installers/vs_buildtools.exe') -ArgumentList $vsArgs -WindowStyle Hidden -PassThru -Wait
    $setupState.vsExitCode = $vsProcess.ExitCode
    if ($vsProcess.ExitCode -notin @(0, 3010)) { throw "Visual Studio installer exited $($vsProcess.ExitCode)" }
    $setupState.phase = 'installing-sdk'
    Save-SetupState
    $sdkArgs = @('/quiet', '/norestart', '/ceip', 'off', '/features', '+', '/log', (Join-Path $setupLogs 'winsdk-install.log'))
    $sdkProcess = Start-Process -FilePath (Join-Path $setupRoot '.tools/installers/winsdksetup.exe') -ArgumentList $sdkArgs -WindowStyle Hidden -PassThru -Wait
    $setupState.sdkExitCode = $sdkProcess.ExitCode
    if ($sdkProcess.ExitCode -notin @(0, 3010)) { throw "SDK installer exited $($sdkProcess.ExitCode)" }
    $setupState.phase = 'complete'
    $setupState.exitCode = 0
    $setupState.rebootRequired = ($vsProcess.ExitCode -eq 3010 -or $sdkProcess.ExitCode -eq 3010)
    Save-SetupState
} catch {
    $setupState.phase = 'failed'
    $setupState.exitCode = 1
    $setupState.error = $_.Exception.Message
    Save-SetupState
    Write-Error $_
} finally {
    Stop-Transcript -ErrorAction SilentlyContinue
}
