# Safe bootstrap checks: parser and fake tools only. No installs/network/billing.
$ErrorActionPreference = 'Stop'
$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$bootstrap = Join-Path $repo 'DERLE-WINDOWS.ps1'
$tokens = $null; $errors = $null
[Management.Automation.Language.Parser]::ParseFile($bootstrap, [ref]$tokens, [ref]$errors) | Out-Null
if ($errors.Count -ne 0) { throw ($errors | Out-String) }
. $bootstrap

function Assert-True($Condition, $Message) {
    if (-not $Condition) { throw $Message }
}
function Assert-Throws([scriptblock] $Action, [string] $Text) {
    $failure = $null
    try { & $Action } catch { $failure = $_.Exception.Message }
    Assert-True ($null -ne $failure -and $failure.Contains($Text)) "Expected error containing: $Text; actual: $failure"
}
if ($env:OS -ne 'Windows_NT') {
    Assert-Throws { Start-LocalBuild } 'Windows 11 x64'
}
$global:FakeExit = 0; $global:FakeMissing = $false; $global:FakeArguments = @()
$global:FakeRevision = '84fc5cbb223bc12f83d65b647ff8a56caf779ffd'
function Get-Command {
    param([string] $Name, $ErrorAction)
    if ($Name -eq 'winget.exe') {
        if ($global:FakeMissing) { return $null }
        return [pscustomobject]@{Source = 'Invoke-FakeWinget'}
    }
    if ($Name -eq 'git.exe') { return [pscustomobject]@{Source = 'Invoke-FakeGit'} }
    throw "Unexpected command lookup: $Name"
}
function Invoke-FakeWinget {
    $global:FakeArguments = @($args)
    $global:LASTEXITCODE = $global:FakeExit
    Write-Output 'Fake installer output is displayed, not returned as a tool path.'
}
function Invoke-FakeGit {
    $global:LASTEXITCODE = 0
    if ($args[-1] -eq 'HEAD') { return $global:FakeRevision }
    return 'true'
}
function Refresh-ToolPath {}
$result = @(Install-Tool -Id 'JRSoftware.InnoSetup' -AdditionalArguments @('--version', '6.5.3'))
Assert-True ($result.Count -eq 0) 'Installer console output leaked into the SDK/tool path.'
Assert-True (($global:FakeArguments -join '|').EndsWith('--version|6.5.3')) 'Pinned Inno version lost.'
$global:FakeExit = 13
Assert-Throws { Install-Tool -Id 'Git.Git' } 'kod 13'
$global:FakeExit = 3010
Assert-Throws { Install-Tool -Id 'Git.Git' } 'yeniden baslatma'
$global:FakeMissing = $true
Assert-Throws { Install-Tool -Id 'Git.Git' } 'App Installer'
$global:FakeMissing = $false

$temporary = Join-Path ([IO.Path]::GetTempPath()) ('berilyon-bootstrap-test-' + [Guid]::NewGuid().ToString('N'))
$priorPath = $env:Path
try {
    $sdkBin = Join-Path $temporary 'flutter-3.44.7/bin'
    New-Item -ItemType Directory -Path $sdkBin -Force | Out-Null
    $expected = Join-Path $sdkBin 'flutter.bat'
    Set-Content -LiteralPath $expected -Value '@echo off'
    Assert-True ((Ensure-Flutter -Tools $temporary) -eq $expected) 'Verified Flutter SDK path not returned.'
    $output = Join-Path $temporary 'output'
    New-Item -ItemType Directory -Path $output | Out-Null
    Assert-Throws { Get-VerifiedInstaller -Output $output } 'basarili cikti'
    $installer = Join-Path $output 'Berilyon-Flutter-Preview-0.1.1.58-win-x64-Setup.exe'
    Set-Content -LiteralPath $installer -Value 'synthetic installer test fixture'
    $checksum = Join-Path $output 'SHA256SUMS.txt'
    Set-Content -LiteralPath $checksum -Value ('wronghash  ' + (Split-Path $installer -Leaf))
    Assert-Throws { Get-VerifiedInstaller -Output $output } 'SHA-256'
    $hash = (Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash.ToLowerInvariant()
    Set-Content -LiteralPath $checksum -Value ($hash + '  ' + (Split-Path $installer -Leaf))
    Assert-True ((Get-VerifiedInstaller -Output $output) -eq $installer) 'Verified installer path not returned.'
    $global:FakeRevision = 'wrong-revision'
    Assert-Throws { Ensure-Flutter -Tools $temporary } 'revizyonu'
    Assert-True (Test-Path -LiteralPath $expected) 'Mismatched SDK was overwritten or removed.'
} finally {
    $env:Path = $priorPath
    Remove-Item -LiteralPath $temporary -Recurse -Force
}
Write-Host 'Bootstrap checks passed: parse, host guard, installer output, version args, install/reboot/missing-tool errors, pinned SDK, mismatch preservation, missing artifact, hash mismatch and verified artifact.'
