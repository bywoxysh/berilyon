# Invoked by Flutter's verified update adapter; $encodedJob contains JSON data.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$job = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($encodedJob)) | ConvertFrom-Json
$code = -1
try {
    $parent = Get-Process -Id $job.processId -ErrorAction Stop
    if ($parent.Path -ine $job.executable) { throw 'Updater parent mismatch.' }
    $initialHash = (Get-FileHash -LiteralPath $job.installer -Algorithm SHA256).Hash
    if ($initialHash -ine $job.sha256) { throw 'Installer integrity failed.' }
    [IO.File]::WriteAllText($job.ready, 'ready')
    # Never terminate an app. The Flutter activity guard decides whether to exit.
    if (-not $parent.WaitForExit(120000)) { throw 'Application did not exit.' }
    if ((Get-FileHash -LiteralPath $job.installer -Algorithm SHA256).Hash -ine $job.sha256) {
        throw 'Installer changed before launch.'
    }
    $arguments = @('/VERYSILENT', '/SP-', '/SUPPRESSMSGBOXES', '/NORESTART',
        '/NOCLOSEAPPLICATIONS', '/NOFORCECLOSEAPPLICATIONS', '/NORESTARTAPPLICATIONS',
        ('/DIR="' + $job.directory + '"'))
    $installer = Start-Process -FilePath $job.installer -ArgumentList $arguments -PassThru -Wait
    $code = $installer.ExitCode
    if ($code -ne 0) { throw 'Installer did not complete.' }
}
catch {
    # Persist a bounded result without request URLs, credentials, or stack traces.
    $code = $(if ($code -eq -1) { -1 } else { $code })
}
finally {
    @{exitCode=$code; finishedAtUtc=[DateTime]::UtcNow.ToString('o')} |
        ConvertTo-Json | Set-Content -LiteralPath $job.result -Encoding UTF8
}
if (-not (Get-Process -Id $job.processId -ErrorAction SilentlyContinue)) {
    # A failed install can reopen the existing binary; no automatic retry/restart loop.
    if (Test-Path -LiteralPath $job.executable -PathType Leaf) {
        Start-Process -FilePath $job.executable -WorkingDirectory $job.directory
    }
}
