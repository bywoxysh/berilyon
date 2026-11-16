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

function Find-VisualStudio {
    param([switch] $Complete)
    $where = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
    if (-not (Test-Path -LiteralPath $where)) { return $null }
    $arguments = @('-latest', '-products', '*', '-version', '[17.0,18.0)', '-property', 'installationPath')
    if ($Complete) {
        $arguments += @('-requires', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
            'Microsoft.VisualStudio.Component.VC.ATL', 'Microsoft.VisualStudio.Component.VC.CMake.Project')
    }
    $found = @(& $where @arguments)
    if ($LASTEXITCODE -ne 0 -or $found.Count -eq 0) { return $null }
    return [string]$found[0]
}

function Ensure-VisualStudio {
    $complete = Find-VisualStudio -Complete
    if ($complete) { return $complete }
    $existing = Find-VisualStudio
    if ($existing) {
        # The installed VS edition needs components added, rather than silently
        # skipping it as already installed through winget.
        $setup = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/setup.exe'
        $workload = 'Microsoft.VisualStudio.Workload.NativeDesktop'
        if ($existing -match 'BuildTools') { $workload = 'Microsoft.VisualStudio.Workload.VCTools' }
        $arguments = 'modify --installPath "{0}" --add {1} --includeRecommended --add Microsoft.VisualStudio.Component.VC.ATL --add Microsoft.VisualStudio.Component.VC.CMake.Project --passive --norestart' -f $existing, $workload
        Write-Host 'Visual Studio C++, Windows SDK, CMake ve ATL bilesenleri hazirlaniyor. Windows yonetici izni sorabilir.'
        $process = Start-Process -FilePath $setup -ArgumentList $arguments -Verb RunAs -Wait -PassThru
        if ($process.ExitCode -eq 3010) { throw 'Windows yeniden baslatilmali. Sonra DERLE-WINDOWS.cmd dosyasini tekrar acin.' }
        if ($process.ExitCode -ne 0) { throw "Visual Studio bilesen kurulumu durdu: $($process.ExitCode)." }
    } else {
        Install-Tool -Id 'Microsoft.VisualStudio.2022.BuildTools' -Override '--wait --passive --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended --add Microsoft.VisualStudio.Component.VC.ATL --add Microsoft.VisualStudio.Component.VC.CMake.Project'
    }
    $complete = Find-VisualStudio -Complete
    if (-not $complete) { throw 'Visual Studio 2022 C++, ATL veya CMake kurulumu dogrulanamadi.' }
    return $complete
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
    $output = Join-Path $repo 'dist-release/flutter/windows/preview/0.1.1.58'
    if (Test-Path -LiteralPath $output) {
        Get-VerifiedInstaller -Output $output | Out-Null
        Write-Host 'Mevcut +58 kurulum dosyasinin SHA-256 degeri dogrulandi. Uzerine yazilmadi.'
        Start-Process explorer.exe -ArgumentList ('"{0}"' -f $output)
        return
    }
    Write-Host 'Berilyon +58: kurulum araclari, testler ve Windows paketi hazirlaniyor.'
    Write-Host 'Ilk kurulum birkac GB indirebilir. Cikan Windows yonetici izni ekranlarini onaylayin.'
    Write-Host 'Kaynak kodlarini duzenlemeyin; pencereyi islem bitene kadar acik tutun.'
    Refresh-ToolPath
    if (-not (Get-Command git.exe -ErrorAction SilentlyContinue)) { Install-Tool -Id 'Git.Git' }
    if (-not (Get-Command pwsh.exe -ErrorAction SilentlyContinue)) { Install-Tool -Id 'Microsoft.PowerShell' }
    $iscc = Ensure-InnoSetup
    $visualStudio = Ensure-VisualStudio
    $env:Path = (Join-Path $visualStudio 'Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin') + ';' + $env:Path
    $tools = Join-Path $env:LOCALAPPDATA 'BerilyonBuildTools'
    New-Item -ItemType Directory -Path $tools -Force | Out-Null
    $flutter = Ensure-Flutter -Tools $tools
    $powershell = (Get-Command pwsh.exe -ErrorAction Stop).Source
    $build = Join-Path $repo 'scripts/build-flutter-windows.ps1'
    Write-Host 'Hazirlik tamamlandi. Flutter testleri, Windows derlemesi ve native DSP testleri calisacak.'
    & $powershell -NoProfile -ExecutionPolicy Bypass -File $build -Flutter $flutter -Iscc $iscc -WithoutAutomaticUpdates
    if ($LASTEXITCODE -ne 0) { throw "Windows derlemesi tamamlanamadi (kod $LASTEXITCODE). Gunluk dosyasini paylasin." }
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
