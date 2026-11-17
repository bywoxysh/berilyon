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
    # Visual Studio scenarios use fake setup/query responses. They neither run
    # installers nor inspect a real Visual Studio installation on this host.
    . $bootstrap
    $global:FakeVs = $null; $global:FakeVsComplete = $false
    $global:FakeVsInstallRegisters = $true; $global:FakeVsInstallComplete = $false
    $global:FakeVsRepairCompletes = $true; $global:FakeVsRepairCode = 0
    $global:FakeVsInstallCount = 0; $global:FakeVsRepairCount = 0
    $global:FakeVsQueries = @(); $global:FakeVsRepairArguments = ''
    $global:FakeVsTemplate = [pscustomobject]@{
        installationPath = (Join-Path $temporary 'custom VS tools')
        installationVersion = '17.14.36912.1'
        productId = 'Microsoft.VisualStudio.Product.BuildTools'
        channelId = 'VisualStudio.17.Release'
        isComplete = $false; isLaunchable = $false; isRebootRequired = $false
    }
    function Get-VisualStudioInstances {
        param([string[]] $Requires = @(), [switch] $All, [string] $Version)
        $global:FakeVsQueries += [pscustomobject]@{All = [bool]$All; Requires = $Requires}
        if (-not $global:FakeVs) { return }
        if ($Requires -contains 'Microsoft.VisualStudio.Workload.NativeDesktop' -and
            $global:FakeVs.productId -eq 'Microsoft.VisualStudio.Product.BuildTools') { return }
        if ($Requires -contains 'Microsoft.VisualStudio.Workload.VCTools' -and
            $global:FakeVs.productId -ne 'Microsoft.VisualStudio.Product.BuildTools') { return }
        if ($All -or $global:FakeVsComplete) { return $global:FakeVs }
    }
    function Install-Tool {
        param([string] $Id, [string] $Override = '', [string[]] $AdditionalArguments = @())
        Assert-True ($Id -eq 'Microsoft.VisualStudio.2022.BuildTools') 'Unexpected VS install package.'
        Assert-True ($Override.Contains('--wait')) 'Initial bootstrapper must wait for installation.'
        $global:FakeVsInstallCount++
        if ($global:FakeVsInstallRegisters) {
            $global:FakeVs = $global:FakeVsTemplate
            $global:FakeVsComplete = $global:FakeVsInstallComplete
        }
    }
    function Write-FakeAtlFiles {
        param($Instance, [string] $Version = '14.44.35207')
        $config = Join-Path $Instance.installationPath 'VC/Auxiliary/Build'
        New-Item -ItemType Directory -Path $config -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $config 'Microsoft.VCToolsVersion.default.txt') -Value $Version
        $root = Join-Path $Instance.installationPath "VC/Tools/MSVC/$Version/atlmfc"
        foreach ($file in @('include/atlstr.h', 'include/atlbase.h', 'lib/x64/atls.lib')) {
            $path = Join-Path $root $file
            New-Item -ItemType Directory -Path (Split-Path $path -Parent) -Force | Out-Null
            Set-Content -LiteralPath $path -Value 'synthetic ATL fixture'
        }
    }
    function Start-Process {
        param($FilePath, $ArgumentList, $WorkingDirectory, $Verb, [switch] $Wait, [switch] $PassThru)
        Assert-True ($FilePath.EndsWith('Microsoft Visual Studio/Installer/setup.exe')) 'Wrong VS maintenance installer.'
        Assert-True ($Wait -and $PassThru) 'VS installer was not awaited.'
        Assert-True ($WorkingDirectory -ne (Split-Path $FilePath -Parent)) 'Cannot run installer from its own folder.'
        Assert-True (-not $ArgumentList.Contains('--wait')) 'setup.exe does not support --wait.'
        Assert-True (-not $ArgumentList.Contains('--force')) 'Other developer processes must not be force-closed.'
        $global:FakeVsRepairCount++
        $global:FakeVsRepairArguments = $ArgumentList
        if ($global:FakeVsRepairCompletes -and $global:FakeVsRepairCode -eq 0) {
            $global:FakeVsComplete = $true
            Write-FakeAtlFiles -Instance $global:FakeVs
        }
        return [pscustomobject]@{ExitCode = $global:FakeVsRepairCode}
    }
    $oldProgramFiles = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)', 'Process')
    try {
        [Environment]::SetEnvironmentVariable('ProgramFiles(x86)', $temporary, 'Process')
        $setupDirectory = Join-Path $temporary 'Microsoft Visual Studio/Installer'
        New-Item -ItemType Directory -Path $setupDirectory -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $setupDirectory 'setup.exe') -Value 'synthetic setup fixture'
        $global:FakeVs = $global:FakeVsTemplate; $global:FakeVsComplete = $true
        Write-FakeAtlFiles -Instance $global:FakeVs
        $result = @(Ensure-VisualStudio)
        Assert-True ($result.Count -eq 1 -and $result[0] -eq $global:FakeVs.installationPath) 'VS path must be a single clean string.'
        Assert-True ($global:FakeVsInstallCount -eq 0 -and $global:FakeVsRepairCount -eq 0) 'Complete installation was modified.'

        # Reproduce the user log: winget says success, components are incomplete.
        $global:FakeVs = $null; $global:FakeVsComplete = $false
        Assert-True ((Ensure-VisualStudio) -eq $global:FakeVsTemplate.installationPath) 'First incomplete installation was not fixed in the same run.'
        Assert-True ($global:FakeVsInstallCount -eq 1 -and $global:FakeVsRepairCount -eq 1) 'Expected exactly one initial installation and one component addition.'
        Assert-True ($global:FakeVsRepairArguments.Contains(('--installPath "{0}"' -f $global:FakeVsTemplate.installationPath))) 'Custom installation path quoting lost.'
        Assert-True ($global:FakeVsRepairArguments.Contains('--add Microsoft.VisualStudio.Workload.VCTools')) 'Build Tools custom directory selected the wrong workload.'
        Assert-True ($global:FakeVsRepairArguments.Contains('--channelId VisualStudio.17.Release')) 'Installation channel lost.'
        foreach ($component in @(Get-VisualStudioComponents)) {
            Assert-True ($global:FakeVsRepairArguments.Contains("--add $component")) "Missing explicit component: $component"
        }
        Assert-True (@($global:FakeVsQueries | Where-Object { $_.All -and $_.Requires.Count -eq 1 }).Count -ge 3) 'Individual component diagnostics not queried.'

        # An incomplete registered instance is repaired without reinstalling VS.
        $global:FakeVsComplete = $false
        $global:FakeVs.productId = 'Microsoft.VisualStudio.Product.Community'
        Ensure-VisualStudio | Out-Null
        Assert-True ($global:FakeVsInstallCount -eq 1 -and $global:FakeVsRepairCount -eq 2) 'Existing incomplete instance was reinstalled.'
        Assert-True ($global:FakeVsRepairArguments.Contains('--add Microsoft.VisualStudio.Workload.NativeDesktop')) 'Full VS selected the wrong workload.'
        $global:FakeVs.isRebootRequired = $true
        Assert-Throws { Ensure-VisualStudio } 'yeniden baslat'
        Assert-True ($global:FakeVsRepairCount -eq 2) 'Reboot-pending installation was modified.'
        $global:FakeVs.isRebootRequired = $false
        $global:FakeVsComplete = $false; $global:FakeVsRepairCompletes = $false
        Assert-Throws { Ensure-VisualStudio } 'hala dogrulanamadi'
        Assert-True ($global:FakeVsRepairCount -eq 3) 'Failed verification must not loop component installation.'
        $global:FakeVsRepairCode = 3010
        Assert-Throws { Ensure-VisualStudio } 'yeniden baslat'
        $global:FakeVsRepairCode = 1618
        Assert-Throws { Ensure-VisualStudio } 'Baska bir kurulum'
        $global:FakeVsRepairCode = 5
        Assert-Throws { Ensure-VisualStudio } 'kod 5'
        $global:FakeVsRepairCode = 0; $global:FakeVsRepairCompletes = $true
        $global:FakeVs = $null; $global:FakeVsInstallRegisters = $false
        Assert-Throws { Ensure-VisualStudio } 'kurulumu kayitli degil'
        $global:FakeVsTemplate.productId = 'Microsoft.VisualStudio.Product.BuildTools'
        $global:FakeVsInstallRegisters = $true; $global:FakeVsInstallComplete = $true
        $before = $global:FakeVsRepairCount
        Assert-True ((Ensure-VisualStudio) -eq $global:FakeVsTemplate.installationPath) 'Complete new installation was not accepted.'
        Assert-True ($global:FakeVsRepairCount -eq $before) 'Successful first installation unnecessarily modified.'
        # Reproduce the actual C1083 failure: metadata claims ATL is installed,
        # but the header for the DEFAULT compiler is absent. Another toolset's
        # ATL must not hide the missing file or skip the component operation.
        $before = $global:FakeVsRepairCount
        $atl = Join-Path $global:FakeVs.installationPath 'VC/Tools/MSVC/14.44.35207/atlmfc'
        Remove-Item -LiteralPath (Join-Path $atl 'include/atlstr.h')
        Assert-True (-not (Test-VisualStudioAtlFiles -Instance $global:FakeVs)) 'Missing atlstr.h accepted from registration alone.'
        Assert-True ($null -eq (Get-ReadyVisualStudio)) 'Incomplete ATL files passed readiness.'
        Ensure-VisualStudio | Out-Null
        Assert-True ($global:FakeVsRepairCount -eq $before + 1) 'Missing ATL file did not trigger component installation.'
        Assert-True ($global:FakeVsRepairArguments.Contains('--add Microsoft.VisualStudio.Component.VC.14.44.17.14.ATL')) 'Matching versioned ATL component not requested.'
        $versionFile = Join-Path $global:FakeVs.installationPath 'VC/Auxiliary/Build/Microsoft.VCToolsVersion.default.txt'
        Set-Content -LiteralPath $versionFile -Value '14.43.00000'
        Assert-True (-not (Test-VisualStudioAtlFiles -Instance $global:FakeVs)) 'ATL from another MSVC version was accepted.'
        Set-Content -LiteralPath $versionFile -Value '../../unexpected'
        Assert-True ($null -eq (Get-VisualStudioToolsetVersion -Instance $global:FakeVs)) 'Invalid MSVC version was used as a path.'
        Write-FakeAtlFiles -Instance $global:FakeVs
        Remove-Item -LiteralPath (Join-Path $atl 'lib/x64/atls.lib')
        Assert-True (-not (Test-VisualStudioAtlFiles -Instance $global:FakeVs)) 'Missing x64 ATL library accepted.'
        Write-FakeAtlFiles -Instance $global:FakeVs
        # Flutter prefers a full IDE over Build Tools, even if only Build
        # Tools has ATL. Never report the unrelated installation as ready.
        $singleInstanceQuery = (Get-Item Function:Get-VisualStudioInstances).ScriptBlock
        $global:FakeFullIde = [pscustomobject]@{
            installationPath = (Join-Path $temporary 'full VS IDE')
            installationVersion = '17.14.36912.1'
            productId = 'Microsoft.VisualStudio.Product.Community'
            channelId = 'VisualStudio.17.Release'
        }
        $global:FakeFullIdeAtl = $false
        function Get-VisualStudioInstances {
            param([string[]] $Requires = @(), [switch] $All, [string] $Version)
            foreach ($instance in @($global:FakeVs, $global:FakeFullIde)) {
                $buildTools = $instance.productId -eq 'Microsoft.VisualStudio.Product.BuildTools'
                if ($Requires -contains 'Microsoft.VisualStudio.Workload.NativeDesktop' -and $buildTools) { continue }
                if ($Requires -contains 'Microsoft.VisualStudio.Workload.VCTools' -and -not $buildTools) { continue }
                if ($Requires -contains 'Microsoft.VisualStudio.Component.VC.ATL' -and -not $buildTools -and
                    -not $global:FakeFullIdeAtl) { continue }
                $instance
            }
        }
        try {
            Assert-True ((Get-FlutterVisualStudio).installationPath -eq $global:FakeFullIde.installationPath) 'Full IDE preference differs from Flutter.'
            Assert-True ($null -eq (Get-ReadyVisualStudio)) 'ATL in another IDE incorrectly passed readiness.'
            $global:FakeFullIdeAtl = $true
            Assert-True ($null -eq (Get-ReadyVisualStudio)) 'ATL registration without files in preferred IDE was accepted.'
            Write-FakeAtlFiles -Instance $global:FakeFullIde
            Assert-True ((Get-ReadyVisualStudio).installationPath -eq $global:FakeFullIde.installationPath) 'Preferred IDE with usable ATL was not accepted.'
        } finally {
            Set-Item Function:Get-VisualStudioInstances -Value $singleInstanceQuery
        }
        $oldGenerator = $env:CMAKE_GENERATOR
        $oldInstance = $env:CMAKE_GENERATOR_INSTANCE
        try {
            foreach ($version in @('16.11.1.0', '17.14.1.0', '18.0.1.0')) {
                $global:FakeVs.installationVersion = $version
                Set-CMakeVisualStudio -InstallationPath $global:FakeVs.installationPath
                $expectedGenerator = switch (([Version]$version).Major) {
                    16 { 'Visual Studio 16 2019' }; 17 { 'Visual Studio 17 2022' }; 18 { 'Visual Studio 18 2026' }
                }
                Assert-True ($env:CMAKE_GENERATOR -eq $expectedGenerator) 'CMake generator does not match Flutter-selected Visual Studio.'
                Assert-True ($env:CMAKE_GENERATOR_INSTANCE -eq $global:FakeVs.installationPath) 'CMake instance not set together with generator.'
            }
            $before = $env:CMAKE_GENERATOR
            Assert-Throws { Set-CMakeVisualStudio -InstallationPath 'other IDE' } 'secimi degisti'
            Assert-True ($env:CMAKE_GENERATOR -eq $before) 'Mismatched IDE changed generator environment.'
            $global:FakeVs.installationVersion = '19.0.1.0'
            Assert-Throws { Set-CMakeVisualStudio -InstallationPath $global:FakeVs.installationPath } 'Desteklenmeyen'
            Assert-True ($env:CMAKE_GENERATOR -eq $before) 'Unknown VS version changed generator environment.'
        } finally {
            $env:CMAKE_GENERATOR = $oldGenerator
            $env:CMAKE_GENERATOR_INSTANCE = $oldInstance
        }
    } finally {
        [Environment]::SetEnvironmentVariable('ProgramFiles(x86)', $oldProgramFiles, 'Process')
    }
    # Reproduce Community-vs-Insiders cache reuse without deleting sources,
    # generated project files, SDKs, other architectures or finished packages.
    $installation = Join-Path $temporary 'verified Community'
    Write-FakeAtlFiles -Instance ([pscustomobject]@{installationPath = $installation})
    $activeCompiler = "$installation/VC/Tools/MSVC/14.44.35207/bin/Hostx64/x64/cl.exe"
    function New-CacheFixture {
        param([string] $Name, [string] $Instance, [string] $Compiler, [string] $Generator = 'Visual Studio 18 2026')
        $repoPath = Join-Path $temporary $Name
        $buildPath = Join-Path $repoPath 'apps/flutter/build/windows/x64'
        foreach ($folder in @($buildPath, (Join-Path $repoPath 'apps/flutter/windows'),
            (Join-Path $repoPath 'apps/flutter/build/windows/arm64'), (Join-Path $repoPath 'dist-release'))) {
            New-Item -ItemType Directory -Path $folder -Force | Out-Null
        }
        Set-Content -LiteralPath (Join-Path $buildPath 'generated.vcxproj') -Value 'preserve generated project'
        Set-Content -LiteralPath (Join-Path $repoPath 'apps/flutter/windows/source.cpp') -Value 'preserve source'
        Set-Content -LiteralPath (Join-Path $repoPath 'apps/flutter/build/windows/arm64/other.txt') -Value 'preserve other architecture'
        Set-Content -LiteralPath (Join-Path $repoPath 'dist-release/existing.exe') -Value 'preserve installer'
        Set-Content -LiteralPath (Join-Path $buildPath 'CMakeCache.txt') -Value @(
            "CMAKE_GENERATOR:INTERNAL=$Generator", "CMAKE_GENERATOR_INSTANCE:INTERNAL=$Instance",
            "CMAKE_CXX_COMPILER:FILEPATH=$Compiler", "CMAKE_HOME_DIRECTORY:INTERNAL=$repoPath/apps/flutter/windows")
        return $repoPath
    }
    $compatible = New-CacheFixture -Name 'compatible-cache' -Instance ($installation.ToUpperInvariant().Replace('/', '\') + ',version=18.0.1.0') -Compiler $activeCompiler
    Prepare-WindowsBuildCache -Repo $compatible -InstallationPath $installation -Generator 'Visual Studio 18 2026'
    Assert-True (Test-Path (Join-Path $compatible 'apps/flutter/build/windows/x64/CMakeCache.txt')) 'Compatible cache was moved.'
    foreach ($case in @('foreign-instance', 'foreign-compiler', 'wrong-generator', 'old-msvc-version', 'compiler-description-only')) {
        $instance = $installation; $compiler = $activeCompiler; $generator = 'Visual Studio 18 2026'
        if ($case -eq 'foreign-instance') { $instance = 'C:/VS/Insiders'; $compiler = 'C:/VS/Insiders/VC/Tools/MSVC/14.52/bin/Hostx64/x64/cl.exe' }
        if ($case -eq 'foreign-compiler') { $compiler = 'C:/VS/Insiders/VC/Tools/MSVC/14.52/bin/Hostx64/x64/cl.exe' }
        if ($case -eq 'wrong-generator') { $generator = 'Visual Studio 17 2022' }
        if ($case -eq 'old-msvc-version') { $compiler = "$installation/VC/Tools/MSVC/14.43.00000/bin/Hostx64/x64/cl.exe" }
        $fixture = New-CacheFixture -Name $case -Instance $instance -Compiler $compiler -Generator $generator
        if ($case -eq 'compiler-description-only') {
            $cache = Join-Path $fixture 'apps/flutter/build/windows/x64/CMakeCache.txt'
            Get-Content -LiteralPath $cache | Where-Object { $_ -notlike 'CMAKE_CXX_COMPILER:*' } |
                Set-Content -LiteralPath (Join-Path (Split-Path $cache -Parent) 'new-cache.txt')
            Move-Item -LiteralPath (Join-Path (Split-Path $cache -Parent) 'new-cache.txt') -Destination $cache -Force
            $directory = Join-Path $fixture 'apps/flutter/build/windows/x64/CMakeFiles/4.2.0-msvc6'
            New-Item -ItemType Directory -Path $directory -Force | Out-Null
            Set-Content -LiteralPath (Join-Path $directory 'CMakeCXXCompiler.cmake') -Value 'set(CMAKE_CXX_COMPILER "C:/VS/Insiders/VC/Tools/MSVC/14.52/bin/Hostx64/x64/cl.exe")'
        }
        Prepare-WindowsBuildCache -Repo $fixture -InstallationPath $installation -Generator 'Visual Studio 18 2026'
        Assert-True (-not (Test-Path (Join-Path $fixture 'apps/flutter/build/windows/x64'))) "Mismatched cache was reused: $case"
        $backups = @(Get-ChildItem -LiteralPath (Join-Path $fixture 'apps/flutter/build/windows') -Directory -Filter 'x64-onceki-*')
        Assert-True ($backups.Count -eq 1) "Expected exactly one preserved cache: $case"
        Assert-True ((Get-Content -LiteralPath (Join-Path $backups[0].FullName 'generated.vcxproj')) -eq 'preserve generated project') 'Generated project lost during cache rotation.'
        foreach ($file in @('apps/flutter/windows/source.cpp', 'apps/flutter/build/windows/arm64/other.txt', 'dist-release/existing.exe')) {
            Assert-True (Test-Path (Join-Path $fixture $file)) "Unrelated file moved: $file"
        }
        Prepare-WindowsBuildCache -Repo $fixture -InstallationPath $installation -Generator 'Visual Studio 18 2026'
        Assert-True (@(Get-ChildItem -LiteralPath (Join-Path $fixture 'apps/flutter/build/windows') -Directory -Filter 'x64-onceki-*').Count -eq 1) 'Cache rotation was not idempotent.'
    }
    # A real child shell verifies stream capture. It only prints synthetic
    # markers and exits; it never runs Flutter, installers or network commands.
    $child = Join-Path $temporary 'synthetic-build.ps1'
    Set-Content -LiteralPath $child -Value @'
param([string] $Flutter, [string] $Iscc, [switch] $WithoutAutomaticUpdates)
Write-Output 'BUILD_STDOUT_PROBE'
[Console]::Error.WriteLine('BUILD_STDERR_PROBE')
exit ([int]$env:BERILYON_TEST_CHILD_EXIT)
'@
    $shell = [Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
    $streamLog = Join-Path $temporary 'stream-capture.log'
    $oldChildExit = $env:BERILYON_TEST_CHILD_EXIT
    $beforePreference = $ErrorActionPreference
    try {
        Start-Transcript -LiteralPath $streamLog -Force | Out-Null
        try {
            $env:BERILYON_TEST_CHILD_EXIT = '0'
            Invoke-WindowsBuildProcess -PowerShell $shell -BuildScript $child -Flutter 'fake' -Iscc 'fake'
            $env:BERILYON_TEST_CHILD_EXIT = '17'
            Assert-Throws { Invoke-WindowsBuildProcess -PowerShell $shell -BuildScript $child -Flutter 'fake' -Iscc 'fake' } 'kod 17'
        } finally { Stop-Transcript | Out-Null }
        $captured = Get-Content -LiteralPath $streamLog -Raw
        Assert-True ($captured.Contains('BUILD_STDOUT_PROBE')) 'Child stdout missing from transcript.'
        Assert-True ($captured.Contains('BUILD_STDERR_PROBE')) 'Child stderr missing from transcript.'
        Assert-True ($captured.Contains('cikis kodu: 0') -and $captured.Contains('cikis kodu: 17')) 'Child exit codes not preserved.'
        Assert-True ($ErrorActionPreference -eq $beforePreference) 'Stream capture changed caller error policy.'
    } finally {
        $env:BERILYON_TEST_CHILD_EXIT = $oldChildExit
    }
} finally {
    $env:Path = $priorPath
    Remove-Item -LiteralPath $temporary -Recurse -Force
}
Write-Host 'Bootstrap checks passed: parse, host guard, installer output, version args, install/reboot/missing-tool errors, pinned SDK, mismatch preservation, missing artifact, hash mismatch, verified artifact, Inno install roots/registry/PATH, post-install rediscovery and reuse; Visual Studio existing/new/incomplete installations, component addition, custom edition/path, failed verification, reboot, busy installer and exit codes; real ATL file checks, missing header/library, wrong toolset, invalid toolset version and Flutter IDE preference across multiple installations; matching CMake generator/instance pair and invalid selection preservation; real child stdout/stderr transcript capture and success/failure exit codes; mismatched CMake instance/compiler/generator/toolset cache preservation and compatible cache reuse.'
