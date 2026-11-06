#Requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][string] $Installer)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Windows startup smoke test requires Windows.' }
$destination = Join-Path $env:RUNNER_TEMP ('qubecord-graphics-smoke-' + [Guid]::NewGuid().ToString('N'))
$setup = Start-Process -FilePath (Resolve-Path $Installer).Path -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/NOICONS', "/DIR=`"$destination`"") -Wait -PassThru
if ($setup.ExitCode -ne 0) { throw "Candidate installation failed: $($setup.ExitCode)" }
$exe = Join-Path $destination 'qubecord_flutter.exe'
if (-not (Test-Path $exe)) { throw 'Installed executable missing.' }
# The existing installer launches the app after a silent install. Stop only
# this isolated candidate before selecting each startup mode.
foreach ($started in @(Get-Process -Name qubecord_flutter -ErrorAction SilentlyContinue)) {
    if ($started.Path -eq $exe) {
        $started.Kill($true)
        $started.WaitForExit()
    }
    $started.Dispose()
}
$key = 'HKCU:\Software\QubeCord\Graphics'
$prior = Get-ItemProperty -LiteralPath $key -Name HardwareAcceleration -ErrorAction SilentlyContinue
$hadValue = $null -ne $prior
$results = @()
try {
    New-Item -Path $key -Force | Out-Null
    foreach ($enabled in @(1, 0)) {
        New-ItemProperty -LiteralPath $key -Name HardwareAcceleration -PropertyType DWord -Value $enabled -Force | Out-Null
        $process = Start-Process -FilePath $exe -WorkingDirectory $destination -PassThru
        try {
            $deadline = [DateTime]::UtcNow.AddSeconds(60)
            $visible = $false
            do {
                Start-Sleep -Seconds 1
                $process.Refresh()
                if ($process.HasExited) { throw "Candidate exited in graphics mode $enabled with $($process.ExitCode)" }
                $visible = $process.MainWindowHandle -ne 0
            } until ($visible -or [DateTime]::UtcNow -gt $deadline)
            if (-not $visible) { throw "Candidate did not present its first window in graphics mode $enabled" }
            Start-Sleep -Seconds 5
            $process.Refresh()
            if ($process.HasExited) { throw "Candidate crashed after first frame in graphics mode $enabled" }
            $results += [ordered]@{ hardwareAcceleration = [bool]$enabled; firstWindow = $true; survived = $true }
        } finally {
            if (-not $process.HasExited) { $process.Kill($true); $process.WaitForExit() }
            $process.Dispose()
        }
    }
} finally {
    if ($hadValue) {
        New-ItemProperty -LiteralPath $key -Name HardwareAcceleration -PropertyType DWord -Value $prior.HardwareAcceleration -Force | Out-Null
    } else {
        Remove-ItemProperty -LiteralPath $key -Name HardwareAcceleration -ErrorAction SilentlyContinue
    }
}
$results | ConvertTo-Json | Set-Content -Encoding utf8 (Join-Path (Split-Path (Resolve-Path $Installer).Path) 'graphics-startup.json')
Write-Host 'Both graphics startup modes presented a window. Real GPU usage and call/video acceptance remain separate checks.'
