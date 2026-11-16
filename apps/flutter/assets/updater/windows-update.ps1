# Invoked by Flutter's verified update adapter; $encodedJob contains JSON data.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$job = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encodedJob)) | ConvertFrom-Json
$code = -1
$errorMsg = $null
try {
    $parent = Get-Process -Id $job.processId -ErrorAction Stop
    $parentPath = $null
    try {
        $parentPath = [IO.Path]::GetFullPath($parent.Path)
    } catch {
        if ($parent.ProcessName -ine 'berilyon_flutter') {
            throw 'Updater parent process mismatch.'
        }
    }
    if ($parentPath -and $parentPath -ine [IO.Path]::GetFullPath($job.executable)) {
        throw 'Updater parent path mismatch.'
    }
    if (-not (Test-Path -LiteralPath $job.installer -PathType Leaf)) {
        throw 'Installer package missing.'
    }
    [IO.File]::WriteAllText($job.ready, 'ready')
    # Never terminate an app. The Flutter activity guard decides whether to exit.
    if (-not $parent.WaitForExit(120000)) { throw 'Application did not exit.' }
    if ((Get-FileHash -LiteralPath $job.installer -Algorithm SHA256).Hash -ine $job.sha256) {
        throw 'Installer changed before launch.'
    }
    # Ensure any lingering or tray instances are terminated before setup overwrites files
    Get-Process -Name 'berilyon_flutter' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 600

    $arguments = @('/VERYSILENT', '/SP-', '/SUPPRESSMSGBOXES', '/NORESTART',
        '/FORCECLOSEAPPLICATIONS',
        "/LOG=$($job.result).log")
    if ($job.directory) {
        $arguments += "/DIR=$($job.directory)"
    }
    $installer = Start-Process -FilePath $job.installer -ArgumentList $arguments -PassThru -Wait
    $code = $installer.ExitCode
    if ($code -ne 0) { throw "Installer did not complete (code $code)." }
}
catch {
    $errorMsg = $_.Exception.Message
    $code = $(if ($code -eq -1) { -1 } else { $code })
}
finally {
    @{exitCode=$code; finishedAtUtc=[DateTime]::UtcNow.ToString('o'); error=$errorMsg} |
        ConvertTo-Json | Set-Content -LiteralPath $job.result -Encoding UTF8
}
if (-not (Get-Process -Id $job.processId -ErrorAction SilentlyContinue)) {
    # A failed install can reopen the existing binary; no automatic retry/restart loop.
    if (Test-Path -LiteralPath $job.executable -PathType Leaf) {
        Start-Process -FilePath $job.executable -WorkingDirectory $job.directory
    }
}
