#Requires -Version 5.1
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

function Refresh-ToolPath {
    $paths = @(
        [Environment]::GetEnvironmentVariable('Path', 'Machine'),
        [Environment]::GetEnvironmentVariable('Path', 'User'),
        $env:Path,
        (Join-Path $env:ProgramFiles 'Git/cmd'),
        (Join-Path $env:ProgramFiles 'PowerShell/7')
    )
    $env:Path = $paths -join ';'
}

function Install-Tool {
    param([string] $Id, [string] $Override = '', [string[]] $AdditionalArguments = @())
    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        throw 'Windows Uygulama Yukleyicisi (App Installer) guncellenmeli. Microsoft Store uzerinden guncelleyip bu dosyayi tekrar calistirin.'
    }
    Write-Host "Gerekli arac hazirlaniyor: $Id"
    $arguments = @('install', '--id', $Id, '--exact', '--source', 'winget',
        '--accept-source-agreements', '--accept-package-agreements')
    if ($Override) { $arguments += @('--override', $Override) }
    $arguments += $AdditionalArguments
    & $winget.Source @arguments | Out-Host
    $code = $LASTEXITCODE
    if ($code -eq 3010) {
        throw 'Kurulum yeniden baslatma istiyor. Windows yeniden basladiktan sonra DERLE-WINDOWS.cmd dosyasini tekrar acin.'
    }
    if ($code -ne 0) { throw "Arac kurulumu tamamlanamadi: $Id (kod $code)." }
    Refresh-ToolPath
}

function Get-InnoSetupDirectories {
    # winget can install per-user or into 64-bit Program Files. Check only
    # known directories and Inno's uninstall entries, without disk recursion.
    foreach ($variable in @('ProgramFiles(x86)', 'ProgramFiles', 'ProgramW6432')) {
        $root = [Environment]::GetEnvironmentVariable($variable, 'Process')
        if ($root) { Join-Path $root 'Inno Setup 6' }
    }
    if ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA 'Programs/Inno Setup 6' }
    foreach ($registry in @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup*',
        'HKCU:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup*',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup*',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\Inno Setup*'
    )) {
        foreach ($entry in @(Get-ItemProperty -Path $registry -ErrorAction SilentlyContinue)) {
            if ($null -eq $entry) { continue }
            $location = $entry.PSObject.Properties['InstallLocation']
            $version = $entry.PSObject.Properties['DisplayVersion']
            if ($location -and $location.Value -and $version -and $version.Value -like '6.*') {
                [string]$location.Value
            }
        }
    }
}

function Find-InnoSetup {
    $command = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    if ($command -and (Test-Path -LiteralPath $command.Source -PathType Leaf)) {
        return $command.Source
    }
    foreach ($directory in @(Get-InnoSetupDirectories | Select-Object -Unique)) {
        $compiler = Join-Path $directory 'ISCC.exe'
        if (Test-Path -LiteralPath $compiler -PathType Leaf) { return $compiler }
    }
    return $null
}

function Ensure-InnoSetup {
    $compiler = Find-InnoSetup
    if (-not $compiler) {
        Install-Tool -Id 'JRSoftware.InnoSetup' -AdditionalArguments @('--version', '6.5.3')
        # Rediscover the actual install location after winget completes.
        $compiler = Find-InnoSetup
    }
    if (-not $compiler) { throw 'Inno Setup 6 kurulumu tamamlandi ancak ISCC.exe konumu dogrulanamadi.' }
    Write-Host "Inno Setup derleyicisi: $compiler"
    return $compiler
}

function Get-VisualStudioInstances {
    param([string[]] $Requires = @(), [switch] $All, [string] $Version = '[17.0,18.0)')
    # VS ships vswhere at this fixed location, including for custom product
    # install paths. The downstream packager uses the same locator.
    $where = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    if (-not (Test-Path -LiteralPath $where -PathType Leaf)) { return }
    $arguments = @('-products', '*', '-version', $Version, '-format', 'json', '-nologo')
    # Default vswhere queries hide incomplete installations. They must remain
    # visible for component installation, but cannot pass the readiness check.
    if ($All) { $arguments += '-all' }
    if ($Requires.Count -gt 0) { $arguments += '-requires'; $arguments += $Requires }
    $json = @(& $where @arguments) -join [Environment]::NewLine
    if ($LASTEXITCODE -ne 0) { throw "Visual Studio sorgusu basarisiz (vswhere kod $LASTEXITCODE)." }
    if (-not $json.Trim()) { return }
    $json | ConvertFrom-Json | ForEach-Object { $_ }
}

function Get-VisualStudioComponents {
    return @('Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
        'Microsoft.VisualStudio.Component.VC.ATL', 'Microsoft.VisualStudio.Component.VC.CMake.Project')
}

function Get-FlutterVisualStudio {
    # Flutter 3.44.7 prefers a stable full IDE with NativeDesktop, then stable
    # Build Tools with VCTools. It does not require ATL when choosing an IDE.
    # Check the same instance, even if another installation already has ATL.
    foreach ($workload in @('Microsoft.VisualStudio.Workload.NativeDesktop', 'Microsoft.VisualStudio.Workload.VCTools')) {
        $requirements = @($workload, 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
            'Microsoft.VisualStudio.Component.VC.CMake.Project')
        $instances = @(Get-VisualStudioInstances -Version '16.0' -Requires $requirements)
        if ($instances.Count -gt 0) { return $instances[0] }
    }
    return $null
}

function Get-VisualStudioToolsetVersion {
    param($Instance)
    $file = Join-Path $Instance.installationPath 'VC/Auxiliary/Build/Microsoft.VCToolsVersion.default.txt'
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return $null }
    $version = (Get-Content -LiteralPath $file -Raw).Trim()
    if ($version -notmatch '^14\.\d+\.\d+(\.\d+)?$') { return $null }
    return $version
}

function Test-VisualStudioAtlFiles {
    param($Instance)
    $version = Get-VisualStudioToolsetVersion -Instance $Instance
    if (-not $version) {
        Write-Host ("MSVC varsayilan arac surumu okunamadi: " + $Instance.installationPath)
        return $false
    }
    Write-Host ("Secilen Visual Studio: " + $Instance.installationPath)
    Write-Host "MSVC arac surumu: $version"
    $root = Join-Path $Instance.installationPath "VC/Tools/MSVC/$version/atlmfc"
    $valid = $true
    foreach ($file in @('include/atlstr.h', 'include/atlbase.h', 'lib/x64/atls.lib')) {
        $path = Join-Path $root $file
        $present = Test-Path -LiteralPath $path -PathType Leaf
        Write-Host ("ATL dosyasi mevcut: {0} - {1}" -f $present, $path)
        if (-not $present) { $valid = $false }
    }
    return $valid
}

function Get-ReadyVisualStudio {
    $preferred = Get-FlutterVisualStudio
    if (-not $preferred) { return $null }
    $matches = @(Get-VisualStudioInstances -Version '16.0' -Requires @(Get-VisualStudioComponents) |
        Where-Object { $_.installationPath -eq $preferred.installationPath })
    if ($matches.Count -eq 0 -or -not (Test-VisualStudioAtlFiles -Instance $preferred)) { return $null }
    return $preferred
}

function Set-CMakeVisualStudio {
    param([string] $InstallationPath)
    $instance = Get-FlutterVisualStudio
    if (-not $instance -or $instance.installationPath -ne $InstallationPath) {
        throw 'Flutter Visual Studio secimi degisti. DERLE-WINDOWS.cmd dosyasini tekrar acin.'
    }
    $major = ([Version]$instance.installationVersion).Major
    $generators = @{16 = 'Visual Studio 16 2019'; 17 = 'Visual Studio 17 2022'; 18 = 'Visual Studio 18 2026'}
    if (-not $generators.ContainsKey($major)) { throw "Desteklenmeyen Visual Studio ana surumu: $major" }
    # CMake applies the INSTANCE environment default only when GENERATOR is
    # also set, even though Flutter passes an explicit matching -G argument.
    $env:CMAKE_GENERATOR = $generators[$major]
    $env:CMAKE_GENERATOR_INSTANCE = $InstallationPath
}

function ConvertTo-CMakePath {
    param([string] $Value)
    return $Value.Trim().Trim('"').Replace('\', '/').TrimEnd('/')
}

function Set-CMakeInstanceToolchain {
    param([string] $Tools, [string] $InstallationPath)
    $path = ConvertTo-CMakePath $InstallationPath
    if (-not $path -or $path.Contains(']==]') -or $path -match '[\r\n]') {
        throw 'Visual Studio yolu CMake toolchain icin uygun degil.'
    }
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        $digest = [BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($path))).Replace('-', '').ToLowerInvariant()
    } finally { $hash.Dispose() }
    $directory = Join-Path $Tools 'cmake'
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    $file = Join-Path $directory ("visual-studio-" + $digest.Substring(0, 16) + '.cmake')
    # Toolchains are read even when Flutter passes -G explicitly. CMake may
    # have created an EMPTY INTERNAL instance entry already. Initialize only
    # that empty value; never overwrite an existing nonempty instance.
    $content = "# Berilyon local Windows build: verified Visual Studio instance.`n" +
        "if(NOT CMAKE_GENERATOR_INSTANCE)`n" +
        "  set(CMAKE_GENERATOR_INSTANCE [==[$path]==] CACHE INTERNAL `"Verified Berilyon Visual Studio installation`" FORCE)`n" +
        "endif()`n"
    [IO.File]::WriteAllText($file, $content, (New-Object Text.UTF8Encoding($false)))
    $env:CMAKE_TOOLCHAIN_FILE = $file
    Write-Host "CMake toolchain dosyasi: $file"
    Write-Host "CMake dogrudan kurulum secimi: $path"
}

function Prepare-WindowsBuildCache {
    param([string] $Repo, [string] $InstallationPath, [string] $Generator)
    $build = Join-Path $Repo 'apps/flutter/build/windows/x64'
    $cache = Join-Path $build 'CMakeCache.txt'
    if (-not (Test-Path -LiteralPath $cache -PathType Leaf)) { return }
    $entries = @{}
    foreach ($line in Get-Content -LiteralPath $cache) {
        if ($line -match '^([^:#=]+):[^=]+=(.*)$') { $entries[$Matches[1]] = $Matches[2] }
    }
    $expected = ConvertTo-CMakePath $InstallationPath
    $instance = ''; $compiler = ''; $cachedGenerator = ''; $source = ''
    if ($entries.ContainsKey('CMAKE_GENERATOR_INSTANCE')) { $instance = $entries['CMAKE_GENERATOR_INSTANCE'] }
    if ($entries.ContainsKey('CMAKE_CXX_COMPILER')) { $compiler = $entries['CMAKE_CXX_COMPILER'] }
    if ($entries.ContainsKey('CMAKE_GENERATOR')) { $cachedGenerator = $entries['CMAKE_GENERATOR'] }
    if ($entries.ContainsKey('CMAKE_HOME_DIRECTORY')) { $source = $entries['CMAKE_HOME_DIRECTORY'] }
    # Some CMake versions keep the compiler only in the generated compiler
    # description, not in CMakeCache.txt. Inspect version directories only.
    if (-not $compiler) {
        $files = Join-Path $build 'CMakeFiles'
        if (Test-Path -LiteralPath $files -PathType Container) {
            foreach ($directory in @(Get-ChildItem -LiteralPath $files -Directory |
                Where-Object { $_.Name -match '^\d+\.\d+(\.\d+)?(-[A-Za-z0-9_.-]+)?$' } | Sort-Object LastWriteTimeUtc -Descending)) {
                $description = Join-Path $directory.FullName 'CMakeCXXCompiler.cmake'
                if (-not (Test-Path -LiteralPath $description -PathType Leaf)) { continue }
                $text = Get-Content -LiteralPath $description -Raw
                if ($text -match 'set\(CMAKE_CXX_COMPILER "([^"]+)"\)') { $compiler = $Matches[1]; break }
            }
        }
    }
    Write-Host "CMake onbellek kurulum secimi: $instance"
    Write-Host "CMake onbellek derleyicisi: $compiler"
    $reasons = @()
    $cachedPath = ConvertTo-CMakePath (($instance -split ',version=', 2)[0])
    if (-not $cachedPath -or -not $cachedPath.Equals($expected, [StringComparison]::OrdinalIgnoreCase)) {
        $reasons += 'Visual Studio kurulumu uyusmuyor veya secim kaydi eksik'
    }
    if ($cachedGenerator -ne $Generator) { $reasons += 'CMake generatoru uyusmuyor' }
    if ($source -and -not (ConvertTo-CMakePath $source).Equals(
        (ConvertTo-CMakePath (Join-Path $Repo 'apps/flutter/windows')), [StringComparison]::OrdinalIgnoreCase)) {
        $reasons += 'kaynak klasorunun konumu degismis'
    }
    $version = Get-VisualStudioToolsetVersion -Instance ([pscustomobject]@{installationPath = $InstallationPath})
    $tools = "$expected/VC/Tools/MSVC/"
    if ($version) { $tools += "$version/" }
    if ($compiler -and -not (ConvertTo-CMakePath $compiler).StartsWith($tools, [StringComparison]::OrdinalIgnoreCase)) {
        $reasons += 'MSVC derleyicisi secilen kurulum/arac surumuyle uyusmuyor'
    }
    if ($reasons.Count -eq 0) {
        Write-Host 'CMake onbellegi secilen Visual Studio ile uyumlu; tekrar kullanilacak.'
        return
    }
    # Never edit an initialized CMake instance in place. Preserve the entire
    # generated x64 tree and let CMake configure a fresh one with our env pair.
    # Sources, Flutter SDK, pub cache and completed installers are outside it.
    $backup = Join-Path (Split-Path $build -Parent) ('x64-onceki-' +
        (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    Write-Host ("Eski CMake onbellegi ayriliyor: " + ($reasons -join '; '))
    Move-Item -LiteralPath $build -Destination $backup -ErrorAction Stop
    Write-Host "Onceki derleme dosyalari silinmeden korundu: $backup"
}

function Write-VisualStudioStatus {
    param($Instance)
    Write-Host 'Visual Studio 2022 kurulum tanilamasi:'
    if (-not $Instance) {
        $where = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
        Write-Host ("vswhere mevcut: " + (Test-Path -LiteralPath $where -PathType Leaf))
        Write-Host 'Kayitli Visual Studio 2022 kurulumu bulunamadi (tamamlanmamis kurulumlar da arandi).'
        return
    }
    foreach ($name in @('installationPath', 'installationVersion', 'productId', 'channelId',
        'isComplete', 'isLaunchable', 'isRebootRequired')) {
        $property = $Instance.PSObject.Properties[$name]
        if ($property) { Write-Host ("{0}: {1}" -f $name, $property.Value) }
    }
    foreach ($component in @(Get-VisualStudioComponents)) {
        $matches = @(Get-VisualStudioInstances -All -Version '16.0' -Requires @($component) |
            Where-Object { $_.installationPath -eq $Instance.installationPath })
        $state = 'EKSIK'
        if ($matches.Count -gt 0) { $state = 'kayitli' }
        Write-Host ("{0}: {1}" -f $component, $state)
    }
}

function Assert-VisualStudioRestart {
    param($Instance)
    if ($Instance) {
        $restart = $Instance.PSObject.Properties['isRebootRequired']
        if ($restart -and $restart.Value -eq $true) {
            throw 'Visual Studio kurulumu Windows yeniden baslatilmali diyor. Bilgisayari yeniden baslatip DERLE-WINDOWS.cmd dosyasini tekrar acin.'
        }
    }
}

function Ensure-VisualStudio {
    $required = @(Get-VisualStudioComponents)
    $complete = Get-ReadyVisualStudio
    if ($complete) {
        Assert-VisualStudioRestart -Instance $complete
        Write-Host ("Visual Studio C++, ATL ve CMake dogrulandi: " + $complete.installationPath)
        return [string]$complete.installationPath
    }
    $existing = Get-FlutterVisualStudio
    if (-not $existing) { $existing = Get-VisualStudioInstances -All | Select-Object -First 1 }
    if (-not $existing) {
        Install-Tool -Id 'Microsoft.VisualStudio.2022.BuildTools' -Override '--wait --passive --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 --add Microsoft.VisualStudio.Component.VC.ATL --add Microsoft.VisualStudio.Component.VC.CMake.Project'
        $complete = Get-ReadyVisualStudio
        if ($complete) {
            Assert-VisualStudioRestart -Instance $complete
            Write-Host ("Visual Studio C++, ATL ve CMake dogrulandi: " + $complete.installationPath)
            return [string]$complete.installationPath
        }
        # A successful winget exit alone does not prove all components are
        # present. Rediscover even an incomplete instance and add them once.
        $existing = Get-VisualStudioInstances -All | Select-Object -First 1
    }
    Write-VisualStudioStatus -Instance $existing
    if (-not $existing) {
        throw 'Visual Studio yukleyicisi basarili dondu ancak 2022 kurulumu kayitli degil. Visual Studio Installer uygulamasindaki kurulum durumunu kontrol edin. Derlemeye gecilmedi.'
    }
    Assert-VisualStudioRestart -Instance $existing
    $setup = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/setup.exe'
    if (-not (Test-Path -LiteralPath $setup -PathType Leaf)) { throw "Visual Studio Installer bulunamadi: $setup" }
    $workload = 'Microsoft.VisualStudio.Workload.NativeDesktop'
    # Product metadata is authoritative; a custom Build Tools directory need
    # not contain the word BuildTools.
    if ($existing.productId -eq 'Microsoft.VisualStudio.Product.BuildTools') {
        $workload = 'Microsoft.VisualStudio.Workload.VCTools'
    }
    $channel = $existing.channelId
    if ($channel -notmatch '^VisualStudio\.(17|18)\.[A-Za-z0-9.]+$') {
        throw "Visual Studio 2022 kurulum kanali dogrulanamadi: $channel"
    }
    $arguments = 'modify --installPath "{0}" --channelId {1} --add {2} --includeRecommended' -f $existing.installationPath, $channel, $workload
    foreach ($component in $required) { $arguments += " --add $component" }
    # The versioned ATL ID explicitly targets the VS 2022 17.14 v143
    # toolset when generic ATL registration exists but its files are missing.
    $toolset = Get-VisualStudioToolsetVersion -Instance $existing
    if ($toolset -like '14.44.*') {
        $arguments += ' --add Microsoft.VisualStudio.Component.VC.14.44.17.14.ATL'
    }
    $arguments += ' --passive --norestart'
    Write-Host 'Visual Studio mevcut kurulumuna eksik C++, Windows SDK, ATL ve CMake bilesenleri ekleniyor. Indirme uzun surebilir.'
    # setup.exe does not accept --wait. Start-Process waits for it and its
    # children on Windows. Never force-close another developer process.
    $process = Start-Process -FilePath $setup -ArgumentList $arguments -WorkingDirectory $PSScriptRoot -Verb RunAs -Wait -PassThru
    Write-Host ("Visual Studio bilesen kurulumu cikis kodu: " + $process.ExitCode)
    if ($process.ExitCode -in @(3010, 1641)) { throw 'Windows yeniden baslatilmali. Sonra DERLE-WINDOWS.cmd dosyasini tekrar acin.' }
    if ($process.ExitCode -in @(1618, 1001)) { throw 'Baska bir kurulum calisiyor. Visual Studio Installer isleminin bitmesini bekleyip DERLE-WINDOWS.cmd dosyasini tekrar acin.' }
    if ($process.ExitCode -ne 0) { throw "Visual Studio bilesen kurulumu durdu (kod $($process.ExitCode)). Ayrintilar Windows gecici klasorundeki dd_setup gunluklerindedir." }
    $complete = Get-ReadyVisualStudio
    if (-not $complete) {
        Write-VisualStudioStatus -Instance $existing
        throw 'Visual Studio 2022 bilesen ekleme tamamlandi ancak C++, ATL/CMake kaydi veya ATL dosyalari hala dogrulanamadi. Yukaridaki tanilamayi paylasin. Derlemeye gecilmedi.'
    }
    Assert-VisualStudioRestart -Instance $complete
    Write-Host ("Visual Studio C++, ATL ve CMake dogrulandi: " + $complete.installationPath)
    return [string]$complete.installationPath
}

function Ensure-Flutter {
    param([string] $Tools)
    $version = '3.44.7'
    # Official Flutter tag 3.44.7, also used by the validated +58 Linux source.
    $revision = '84fc5cbb223bc12f83d65b647ff8a56caf779ffd'
    $sdk = Join-Path $Tools "flutter-$version"
    $flutter = Join-Path $sdk 'bin/flutter.bat'
    $git = (Get-Command git.exe -ErrorAction Stop).Source
    if (-not (Test-Path -LiteralPath $sdk)) {
        Write-Host "Flutter $version resmi kaynaktan hazirlaniyor. Indirme biraz surebilir."
        & $git clone --depth 1 --branch $version https://github.com/flutter/flutter.git $sdk | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'Flutter SDK indirilemedi. Internet baglantisini kontrol edip tekrar deneyin.' }
    }
    & $git -C $sdk rev-parse --is-inside-work-tree | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Flutter SDK klasoru tamamlanmamis: $sdk. Klasoru baska yere tasiyip tekrar deneyin." }
    $actual = & $git -C $sdk rev-parse HEAD
    if ($LASTEXITCODE -ne 0 -or $actual.Trim() -ne $revision -or -not (Test-Path -LiteralPath $flutter)) {
        throw 'Flutter kaynak revizyonu beklenen 3.44.7 surumuyle uyusmuyor. Mevcut SDK otomatik degistirilmedi.'
    }
    $env:Path = (Join-Path $sdk 'bin') + ';' + $env:Path
    return $flutter
}

function Get-VerifiedInstaller {
    param([string] $Output)
    $installer = Join-Path $Output 'Berilyon-Flutter-Preview-0.1.1.58-win-x64-Setup.exe'
    $checksumFile = Join-Path $Output 'SHA256SUMS.txt'
    if (-not (Test-Path -LiteralPath $installer) -or -not (Test-Path -LiteralPath $checksumFile)) {
        throw 'Derleme basarili cikti vermedi. EXE olusturulmus gibi raporlanmadi.'
    }
    $name = Split-Path $installer -Leaf
    $line = @(Get-Content -LiteralPath $checksumFile | Where-Object { $_ -match ('  ' + [regex]::Escape($name) + '$') })
    $digest = (Get-FileHash -LiteralPath $installer -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($line.Count -ne 1 -or ($line[0] -split '  ', 2)[0] -ne $digest) { throw 'Kurulum dosyasi SHA-256 dogrulamasi basarisiz.' }
    return $installer
}

function Invoke-WindowsBuildProcess {
    param([string] $PowerShell, [string] $BuildScript, [string] $Flutter, [string] $Iscc)
    if (-not (Test-Path -LiteralPath $PowerShell -PathType Leaf) -or
        -not (Test-Path -LiteralPath $BuildScript -PathType Leaf)) {
        throw 'Windows derleme araci veya paket betigi bulunamadi.'
    }
    # Windows PowerShell 5.1 does not reliably transcribe a native child's
    # stderr unless it is redirected. Native stderr then becomes error records;
    # Continue is local to this function so those lines cannot abort the pipe.
    # Failure is decided explicitly from the process exit code after draining
    # BOTH streams, never by whether a compiler wrote warnings to stderr.
    $ErrorActionPreference = 'Continue'
    $PSNativeCommandUseErrorActionPreference = $false
    $global:LASTEXITCODE = 1
    & $PowerShell -NoProfile -ExecutionPolicy Bypass -File $BuildScript -Flutter $Flutter -Iscc $Iscc -WithoutAutomaticUpdates 2>&1 |
        ForEach-Object { Write-Host ([string]$_) }
    $code = $LASTEXITCODE
    Write-Host "Windows paket islemi cikis kodu: $code"
    if ($code -ne 0) { throw "Windows derlemesi tamamlanamadi (kod $code). Gunluk dosyasini paylasin." }
}

function Start-LocalBuild {
    $os = [Environment]::OSVersion.Version
    if ($env:OS -ne 'Windows_NT' -or $os.Build -lt 22000 -or
        [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString() -ne 'X64') {
        throw 'Bu baslatici Windows 11 x64 ve uzeri icindir.'
    }
    $repo = $PSScriptRoot
    $pubspec = Join-Path $repo 'apps/flutter/pubspec.yaml'
    if (-not (Test-Path -LiteralPath $pubspec) -or
        -not ((Get-Content -LiteralPath $pubspec -Raw) -match '(?m)^version:\s*0\.1\.1\+58\s*$')) {
        throw 'Bu dosya +58 kaynak arsivinin icinde calistirilmali. ZIP dosyasina Tumunu ayikla deyip yeniden acin.'
    }
    $atlConfig = Join-Path $repo 'apps/flutter/windows/cmake/BerilyonAtl.cmake'
    $windowsConfig = Join-Path $repo 'apps/flutter/windows/CMakeLists.txt'
    if (-not (Test-Path -LiteralPath $atlConfig -PathType Leaf) -or
        -not ((Get-Content -LiteralPath $windowsConfig -Raw).Contains('berilyon_configure_atl(flutter_secure_storage_windows_plugin)'))) {
        throw 'ATL duzeltmesi kaynak paketinde yok. Guncel ZIP paketinin tamamini yeni bir klasore ayiklayin. Yalniz DERLE-WINDOWS.ps1 dosyasini degistirmek bu surum icin yeterli degil.'
    }
    $output = Join-Path $repo 'dist-release/flutter/windows/preview/0.1.1.58'
    if (Test-Path -LiteralPath $output) {
        Get-VerifiedInstaller -Output $output | Out-Null
        Write-Host 'Mevcut +58 kurulum dosyasinin SHA-256 degeri dogrulandi. Uzerine yazilmadi.'
        Start-Process explorer.exe -ArgumentList ('"{0}"' -f $output)
        return
    }
    Write-Host 'Berilyon +58: kurulum araclari, testler ve Windows paketi hazirlaniyor.'
    Write-Host 'Yerel baslatici: CMake-toolchain-8'
    Write-Host 'Ilk kurulum birkac GB indirebilir. Cikan Windows yonetici izni ekranlarini onaylayin.'
    Write-Host 'Kaynak kodlarini duzenlemeyin; pencereyi islem bitene kadar acik tutun.'
    Refresh-ToolPath
    if (-not (Get-Command git.exe -ErrorAction SilentlyContinue)) { Install-Tool -Id 'Git.Git' }
    if (-not (Get-Command pwsh.exe -ErrorAction SilentlyContinue)) { Install-Tool -Id 'Microsoft.PowerShell' }
    $iscc = Ensure-InnoSetup
    $visualStudio = Ensure-VisualStudio
    # Flutter chooses the generator version; CMake must use the same verified
    # instance rather than picking a different IDE without ATL.
    Set-CMakeVisualStudio -InstallationPath $visualStudio
    Prepare-WindowsBuildCache -Repo $repo -InstallationPath $visualStudio -Generator $env:CMAKE_GENERATOR
    $env:Path = (Join-Path $visualStudio 'Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin') + ';' + $env:Path
    $tools = Join-Path $env:LOCALAPPDATA 'BerilyonBuildTools'
    New-Item -ItemType Directory -Path $tools -Force | Out-Null
    Set-CMakeInstanceToolchain -Tools $tools -InstallationPath $visualStudio
    $flutter = Ensure-Flutter -Tools $tools
    $powershell = (Get-Command pwsh.exe -ErrorAction Stop).Source
    $build = Join-Path $repo 'scripts/build-flutter-windows.ps1'
    Write-Host 'Hazirlik tamamlandi. Flutter testleri, Windows derlemesi ve native DSP testleri calisacak.'
    Invoke-WindowsBuildProcess -PowerShell $powershell -BuildScript $build -Flutter $flutter -Iscc $iscc
    $installer = Get-VerifiedInstaller -Output $output
    Write-Host 'BASARILI: +58 Windows test kurulum dosyasi olustu.' -ForegroundColor Green
    Write-Host $installer
    Start-Process explorer.exe -ArgumentList ('"{0}"' -f $output)
}

# Dot-sourcing only loads functions for bootstrap validation without installing
# anything, touching billing, requesting credentials or starting services.
if ($MyInvocation.InvocationName -eq '.') { return }
# Flutter plugin builds need symlink privilege. Use a user-approved elevated
# process for this run, rather than changing Developer Mode or global policy.
if ($env:OS -eq 'Windows_NT') {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Write-Host 'Derleme icin Windows yonetici izni gerekiyor. Acilan izin ekranini onaylayin.'
        try {
            $arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $PSCommandPath
            $process = Start-Process powershell.exe -ArgumentList $arguments -Verb RunAs -Wait -PassThru
            exit $process.ExitCode
        } catch {
            Write-Host ('Windows yonetici izni alinamadi: ' + $_.Exception.Message) -ForegroundColor Red
            exit 1
        }
    }
}
$desktop = [Environment]::GetFolderPath('Desktop')
if (-not $desktop) { $desktop = $env:TEMP }
$log = Join-Path $desktop ('Berilyon-Derleme-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
$recording = $false
try {
    Start-Transcript -LiteralPath $log -Force | Out-Null
    $recording = $true
    Start-LocalBuild
} catch {
    Write-Host ("HATA: " + $_.Exception.Message) -ForegroundColor Red
    Write-Host "Bu gunluk dosyasini paylasin: $log"
    exit 1
} finally {
    if ($recording) { Stop-Transcript | Out-Null }
}
