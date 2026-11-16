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
$global:FakeInnoCommand = $null; $global:FakeCreateCompiler = $null; $global:FakeInstallCount = 0
$global:FakeRevision = '84fc5cbb223bc12f83d65b647ff8a56caf779ffd'
function Get-Command {
    param([string] $Name, $ErrorAction)
    if ($Name -eq 'winget.exe') {
        if ($global:FakeMissing) { return $null }
        return [pscustomobject]@{Source = 'Invoke-FakeWinget'}
    }
    if ($Name -eq 'ISCC.exe') { return $global:FakeInnoCommand }
    if ($Name -eq 'git.exe') { return [pscustomobject]@{Source = 'Invoke-FakeGit'} }
    throw "Unexpected command lookup: $Name"
}
function Invoke-FakeWinget {
    $global:FakeInstallCount++
    $global:FakeArguments = @($args)
    if ($global:FakeExit -eq 0 -and $global:FakeCreateCompiler) {
        Set-Content -LiteralPath $global:FakeCreateCompiler -Value 'synthetic Inno compiler fixture'
    }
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
    # Verify all candidate roots, including user installs and custom registry
    # paths. Registry reads are fake; no host registry or tool install is used.
    $savedEnvironment = @{}
    foreach ($variable in @('ProgramFiles(x86)', 'ProgramFiles', 'ProgramW6432', 'LOCALAPPDATA')) {
        $savedEnvironment[$variable] = [Environment]::GetEnvironmentVariable($variable, 'Process')
        [Environment]::SetEnvironmentVariable($variable, (Join-Path $temporary $variable), 'Process')
    }
    $global:FakeRegistryLocation = Join-Path $temporary 'custom registry installation'
    function Get-ItemProperty {
        param($Path, $ErrorAction)
        return @(
            [pscustomobject]@{InstallLocation = $global:FakeRegistryLocation; DisplayVersion = '6.5.3'},
            [pscustomobject]@{InstallLocation = 'wrong major'; DisplayVersion = '7.0.0'},
            [pscustomobject]@{DisplayVersion = '6.5.3'}
        )
    }
    try {
        $directories = @(Get-InnoSetupDirectories)
        foreach ($variable in @('ProgramFiles(x86)', 'ProgramFiles', 'ProgramW6432')) {
            $expectedDirectory = Join-Path ([Environment]::GetEnvironmentVariable($variable, 'Process')) 'Inno Setup 6'
            Assert-True ($directories -contains $expectedDirectory) "Missing install root: $variable"
        }
        $userDirectory = Join-Path $env:LOCALAPPDATA 'Programs/Inno Setup 6'
        Assert-True ($directories -contains $userDirectory) 'Per-user Inno directory not searched.'
        Assert-True ($directories -contains $global:FakeRegistryLocation) 'Custom registry install location lost.'
        Assert-True (-not ($directories -contains 'wrong major')) 'Wrong major version from registry accepted.'
    } finally {
        foreach ($variable in $savedEnvironment.Keys) {
            [Environment]::SetEnvironmentVariable($variable, $savedEnvironment[$variable], 'Process')
        }
    }
    # Installation succeeds in a different directory than the legacy x86 path:
    # Ensure-InnoSetup must rediscover it, then avoid reinstalling on retry.
    $global:FakeInnoDirectories = @((Join-Path $temporary 'legacy missing path'), $userDirectory)
    function Get-InnoSetupDirectories { return $global:FakeInnoDirectories }
    New-Item -ItemType Directory -Path $userDirectory -Force | Out-Null
    $compiler = Join-Path $userDirectory 'ISCC.exe'
    $global:FakeCreateCompiler = $compiler
    $global:FakeExit = 0; $global:FakeInstallCount = 0
    $found = @(Ensure-InnoSetup)
    Assert-True ($found.Count -eq 1 -and $found[0] -eq $compiler) 'New per-user install not rediscovered as a single compiler path.'
    Assert-True ($global:FakeInstallCount -eq 1) 'Expected one initial Inno install.'
    Assert-True ((Ensure-InnoSetup) -eq $compiler) 'Existing user installation not reused.'
    Assert-True ($global:FakeInstallCount -eq 1) 'Existing Inno was unnecessarily reinstalled.'
    $global:FakeInnoDirectories = @()
    $global:FakeInnoCommand = [pscustomobject]@{Source = $compiler}
    Assert-True ((Find-InnoSetup) -eq $compiler) 'PATH compiler not found.'
    $global:FakeInnoCommand = [pscustomobject]@{Source = 'missing compiler'}
    Assert-True ($null -eq (Find-InnoSetup)) 'Nonexistent PATH compiler accepted.'
    $global:FakeCreateCompiler = $null
    Assert-Throws { Ensure-InnoSetup } 'konumu dogrulanamadi'
    $global:FakeRevision = 'wrong-revision'
    Assert-Throws { Ensure-Flutter -Tools $temporary } 'revizyonu'
    Assert-True (Test-Path -LiteralPath $expected) 'Mismatched SDK was overwritten or removed.'
} finally {
    $env:Path = $priorPath
    Remove-Item -LiteralPath $temporary -Recurse -Force
}
Write-Host 'Bootstrap checks passed: parse, host guard, installer output, version args, install/reboot/missing-tool errors, pinned SDK, mismatch preservation, missing artifact, hash mismatch, verified artifact, Inno install roots/registry/PATH, post-install rediscovery and reuse.'
