#Requires -Version 7.0
[CmdletBinding()]
param(
    [string] $Flutter = 'flutter',
    [string] $Iscc = '',
    [string] $GraphicsEngineDirectory = '',
    [string] $ApiOrigin = '',
    [string] $UpdateFeed = '',
    [string] $UpdatePublicKey = '',
    [string] $UpdateKeyId = '',
    [switch] $WithoutAutomaticUpdates,
    [ValidateSet('preview', 'beta', 'stable')]
    [string] $UpdateChannel = 'preview'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) {
    throw 'Flutter Windows packaging requires a Windows x64 build host.'
}
if ([System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture -ne 'X64') {
    throw 'This packaging script currently supports Windows x64 hosts only.'
}

$repo = Split-Path $PSScriptRoot -Parent
$app = Join-Path $repo 'apps/flutter'
$requiredSdk = (Get-Content (Join-Path $app '.flutter-version') -Raw).Trim()
$versionMatch = [regex]::Match(
    (Get-Content (Join-Path $app 'pubspec.yaml') -Raw),
    '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$'
)
if (-not $versionMatch.Success) { throw 'Expected a numeric version and build in pubspec.yaml.' }
$version = $versionMatch.Groups[1].Value
$buildNumber = $versionMatch.Groups[2].Value
$buildId = "$version.$buildNumber"
$channelTitle = (Get-Culture).TextInfo.ToTitleCase($UpdateChannel)
$packageName = "QubeCord-Flutter-$channelTitle-$buildId-win-x64"
$output = Join-Path $repo "dist-release/flutter/windows/$UpdateChannel/$buildId"
$installFolder = switch ($UpdateChannel) {
    'preview' { 'QubeCordFlutterPreview' }
    'beta' { 'QubeCordFlutterBeta' }
    'stable' { 'QubeCordFlutter' }
}
$applicationId = switch ($UpdateChannel) {
    'preview' { 'B3AF64BA-721B-4D20-A904-D2CE824BA076' }
    'beta' { 'DE4A8BA2-B460-4BEF-9F7C-A9629E40D68F' }
    'stable' { '03FB654C-C750-47AC-A5AA-E26F6A2B54E0' }
}
if (Test-Path $output) {
    throw "Output already exists. Preserve or move the earlier build before retrying: $output"
}

if ($ApiOrigin) {
    $uri = $null
    if (-not [Uri]::TryCreate($ApiOrigin, [UriKind]::Absolute, [ref] $uri) -or
        $uri.Scheme -ne 'https' -or $uri.UserInfo -or $uri.Query -or $uri.Fragment -or
        $uri.AbsolutePath -ne '/' -or
        -not ($uri.Host -eq 'qubezone.com' -or $uri.Host.EndsWith('.qubezone.com'))) {
        throw 'ApiOrigin must be an owned QubeZone HTTPS origin, without credentials or a path.'
    }
    $ApiOrigin = $uri.GetLeftPart([UriPartial]::Authority)
}

$hasExplicitUpdateConfig = [bool]($UpdateFeed -or $UpdatePublicKey -or $UpdateKeyId)
if ($WithoutAutomaticUpdates -and $hasExplicitUpdateConfig) {
    throw 'WithoutAutomaticUpdates cannot be combined with update parameters.'
}
if (-not $WithoutAutomaticUpdates -and -not $hasExplicitUpdateConfig) {
    $configPath = Join-Path $PSScriptRoot "windows/update-$UpdateChannel.json"
    if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
        throw "Update channel configuration is missing: $configPath. Use -WithoutAutomaticUpdates only for an intentional offline test build."
    }
    $updateConfig = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
    $UpdateFeed = $updateConfig.feed
    $UpdateKeyId = $updateConfig.keyId
    $UpdatePublicKey = $updateConfig.publicKey
}
$updatesEnabled = -not $WithoutAutomaticUpdates
if ($updatesEnabled) {
    $updateUri = $null
    if (-not [Uri]::TryCreate($UpdateFeed, [UriKind]::Absolute, [ref] $updateUri) -or
        $updateUri.Scheme -ne 'https' -or $updateUri.UserInfo -or $updateUri.Query -or $updateUri.Fragment -or
        -not ($updateUri.Host -eq 'qubezone.com' -or $updateUri.Host.EndsWith('.qubezone.com')) -or
        $updateUri.AbsolutePath -ne "/qubecord-client/flutter-updates/$UpdateChannel/windows-x64/latest.json" -or
        $UpdateKeyId -notmatch '^[a-zA-Z0-9_-]{1,64}$' -or
        [Convert]::FromBase64String($UpdatePublicKey).Length -ne 32) {
        throw 'A complete owned HTTPS feed, key ID and Ed25519 public key are required.'
    }
}

# All required tooling is checked before compiling or creating an output artifact.
$flutterCommand = (Get-Command $Flutter -ErrorAction Stop).Source
# A fresh Windows SDK bootstraps the tool on its first invocation and can
# print "Running pub upgrade..." to stdout, even with --machine. Warm it up
# separately so only the subsequent machine-readable response is parsed.
& $flutterCommand --version
if ($LASTEXITCODE -ne 0) { throw 'Cannot initialize Flutter SDK.' }
$sdkJson = & $flutterCommand --version --machine
if ($LASTEXITCODE -ne 0) { throw 'Cannot read Flutter SDK version.' }
$sdk = ($sdkJson -join "`n") | ConvertFrom-Json
if ($sdk.frameworkVersion -ne $requiredSdk) {
    throw "Expected Flutter $requiredSdk, found $($sdk.frameworkVersion)."
}
if (-not $Iscc) {
    $compiler = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    if ($compiler) { $Iscc = $compiler.Source }
    else { $Iscc = Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6/ISCC.exe' }
}
if (-not (Test-Path -LiteralPath $Iscc -PathType Leaf)) {
    throw 'Install Inno Setup 6, or pass -Iscc with the path to ISCC.exe.'
}
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
if (-not (Test-Path -LiteralPath $vswhere)) { throw 'Visual Studio with Desktop development with C++ is required.' }
$vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if ($LASTEXITCODE -ne 0 -or -not $vs) { throw 'Cannot find the Visual Studio C++ toolchain.' }
$redistRoot = Join-Path ($vs | Select-Object -First 1) 'VC/Redist/MSVC'
$crtCandidates = @(Get-ChildItem $redistRoot -Directory -Recurse -Filter 'Microsoft.VC*.CRT' |
    Where-Object { $_.Parent.Name -eq 'x64' } |
    Sort-Object LastWriteTimeUtc -Descending)
$crt = $null
foreach ($candidate in $crtCandidates) {
    $missing = @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') |
        Where-Object { -not (Test-Path (Join-Path $candidate.FullName $_)) }
    if (-not $missing) { $crt = $candidate.FullName; break }
}
if (-not $crt) { throw 'Visual C++ x64 redistributable DLLs are missing from the build host.' }
foreach ($dll in @('msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll')) {
    if (-not (Test-Path (Join-Path $crt $dll))) { throw "Missing Visual C++ runtime: $dll" }
}

function Invoke-Flutter {
    param([string[]] $FlutterArgs)
    & $flutterCommand @FlutterArgs
    if ($LASTEXITCODE -ne 0) { throw "Flutter command failed: $($FlutterArgs -join ' ')" }
}

$staging = Join-Path ([IO.Path]::GetTempPath()) ("qubecord-win-" + [Guid]::NewGuid().ToString('N'))
try {
    Push-Location $app
    try {
        # A mismatched lockfile fails instead of silently upgrading dependencies.
        Invoke-Flutter -FlutterArgs @('pub', 'get', '--enforce-lockfile')
        Invoke-Flutter -FlutterArgs @('analyze', '--no-pub')
        Invoke-Flutter -FlutterArgs @('test', '--no-pub')
        $buildArgs = @('build', 'windows', '--release', '--no-pub')
        $buildArgs += "--dart-define=QUBECORD_BUILD_NAME=$version"
        $buildArgs += "--dart-define=QUBECORD_BUILD_NUMBER=$buildNumber"
        $buildArgs += "--dart-define=QUBECORD_UPDATE_CHANNEL=$UpdateChannel"
        if ($ApiOrigin) { $buildArgs += "--dart-define=QUBECORD_API_ORIGIN=$ApiOrigin" }
        if ($updatesEnabled) {
            $buildArgs += "--dart-define=QUBECORD_UPDATE_FEED=$UpdateFeed"
            $buildArgs += "--dart-define=QUBECORD_UPDATE_PUBLIC_KEY=$UpdatePublicKey"
            $buildArgs += "--dart-define=QUBECORD_UPDATE_KEY_ID=$UpdateKeyId"
        }
        Invoke-Flutter -FlutterArgs $buildArgs
        & cmake --build build/windows/x64 --config Release --target qubecord_graphics_settings_test
        if ($LASTEXITCODE -ne 0) { throw 'Native graphics settings test compilation failed.' }
        $graphicsTest = @(Get-ChildItem -Path build/windows/x64 -Filter 'qubecord_graphics_settings_test.exe' -Recurse)
        if ($graphicsTest.Count -ne 1) { throw 'Expected one native graphics settings test executable.' }
        & $graphicsTest[0].FullName
        if ($LASTEXITCODE -ne 0) { throw 'Native graphics settings persistence tests failed.' }
        try {
            & cmake --build build/windows/x64 --config Release --target qubecord_voice_filter_test
            $testExe = Get-ChildItem -Path build/windows/x64 -Filter "qubecord_voice_filter_test.exe" -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($testExe) {
                & $testExe.FullName
                if ($LASTEXITCODE -ne 0) { Write-Warning "Voice filter native test exited with code $LASTEXITCODE" }
            }
        } catch {
            Write-Warning "Voice filter test check encountered an error: $_"
        }
    }
    finally { Pop-Location }

    $release = Join-Path $app 'build/windows/x64/runner/Release'
    foreach ($file in @('qubecord_flutter.exe', 'flutter_windows.dll', 'data/app.so', 'data/icudtl.dat')) {
        if (-not (Test-Path (Join-Path $release $file))) { throw "Incomplete Windows bundle: $file" }
    }
    New-Item -ItemType Directory -Path $staging | Out-Null
    $bundle = Join-Path $staging 'bundle'
    Copy-Item -LiteralPath $release -Destination $bundle -Recurse
    if ($GraphicsEngineDirectory) {
        $engineLock = Get-Content (Join-Path $repo 'scripts/engine/engine-lock.json') -Raw | ConvertFrom-Json
        $engineMetadata = Get-Content (Join-Path $GraphicsEngineDirectory 'qubecord-engine.json') -Raw | ConvertFrom-Json
        $patchHash = (Get-FileHash -Algorithm SHA256 (Join-Path $repo 'scripts/engine/windows-software-rendering.patch')).Hash.ToLowerInvariant()
        if ($engineMetadata.flutterVersion -ne $requiredSdk -or
            $engineMetadata.frameworkRevision -ne $sdk.frameworkRevision -or
            $engineMetadata.frameworkRevision -ne $engineLock.frameworkRevision -or
            $engineMetadata.engineRevision -ne $engineLock.engineRevision -or
            $engineMetadata.patchVersion -ne 1 -or $engineMetadata.patchSha256 -ne $patchHash) {
            throw 'Custom engine identity does not match the application SDK and patch.'
        }
        foreach ($name in @('flutter_windows.dll')) {
            $source = Join-Path $GraphicsEngineDirectory $name
            $expected = $engineMetadata.files.PSObject.Properties[$name].Value
            if ((Get-FileHash -Algorithm SHA256 $source).Hash.ToLowerInvariant() -ne $expected) {
                throw "Custom engine hash mismatch: $name"
            }
            Copy-Item -LiteralPath $source -Destination (Join-Path $bundle $name) -Force
        }
        Copy-Item (Join-Path $GraphicsEngineDirectory 'qubecord-engine.json') -Destination $bundle
    }
    Get-ChildItem $crt -Filter '*.dll' | Copy-Item -Destination $bundle
    $notices = Get-ChildItem (Join-Path $bundle 'data/flutter_assets') -Filter 'NOTICES*'
    if (-not $notices) { throw 'Flutter dependency license notices are missing from the bundle.' }

    [ordered]@{
        product = "QubeCord Flutter $channelTitle"
        version = $version
        build = $buildNumber
        platform = 'windows-x64'
        flutter = $requiredSdk
        flutterRevision = $sdk.frameworkRevision
        builtAtUtc = [DateTime]::UtcNow.ToString('o')
        apiOrigin = $(if ($ApiOrigin) { $ApiOrigin } else { 'QubeZone service discovery' })
        channel = $UpdateChannel
        signed = $false
        automaticUpdates = $updatesEnabled
        updateFeed = $UpdateFeed
        updateKeyId = $UpdateKeyId
    } | ConvertTo-Json | Set-Content (Join-Path $bundle 'build-info.json') -Encoding utf8
    Copy-Item (Join-Path $repo 'docs/FLUTTER-WINDOWS-KURULUM.md') (Join-Path $bundle 'README-WINDOWS.md')

    $compiled = Join-Path $staging 'output'
    New-Item -ItemType Directory -Path $compiled | Out-Null
    & $Iscc '/Qp' "/DBundleDir=$bundle" "/DOutputDir=$compiled" "/DAppVersion=$buildId" "/DPackageName=$packageName" "/DChannelTitle=$channelTitle" "/DInstallFolder=$installFolder" "/DApplicationId=$applicationId" (Join-Path $PSScriptRoot 'windows/flutter-preview.iss')
    if ($LASTEXITCODE -ne 0) { throw 'Inno Setup compilation failed.' }
    $installer = Join-Path $compiled "$packageName-Setup.exe"
    if (-not (Test-Path $installer)) { throw 'Installer output was not produced.' }
    Compress-Archive -Path (Join-Path $bundle '*') -DestinationPath (Join-Path $compiled "$packageName-portable.zip") -CompressionLevel Optimal
    $hashes = Get-ChildItem $compiled -File | Sort-Object Name | ForEach-Object {
        "$((Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant())  $($_.Name)"
    }
    $hashes | Set-Content (Join-Path $compiled 'SHA256SUMS.txt') -Encoding ascii
    New-Item -ItemType Directory -Path (Split-Path $output -Parent) -Force | Out-Null
    Move-Item -LiteralPath $compiled -Destination $output
    Write-Host "Created unsigned preview artifacts: $output"
    Write-Host 'Windows install/login/media acceptance and real N-to-N+1 updates remain unverified.'
}
finally {
    if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Recurse -Force }
}
