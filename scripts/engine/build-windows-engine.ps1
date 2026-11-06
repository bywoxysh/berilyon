#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $EngineCheckout,
    [int] $Jobs = 4
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'Custom Flutter Windows engine requires a Windows x64 build host.' }
if ($Jobs -lt 1 -or $Jobs -gt 64) { throw 'Jobs must be between 1 and 64.' }
$lock = Get-Content (Join-Path $PSScriptRoot 'engine-lock.json') -Raw | ConvertFrom-Json
$checkout = (Resolve-Path $EngineCheckout).Path
$ninja = Join-Path $checkout 'third_party/ninja/ninja.exe'
if (-not (Test-Path $ninja)) { throw 'Pinned Ninja missing; run gclient sync first.' }
$patch = Join-Path $PSScriptRoot 'windows-software-rendering.patch'
# Pinned Flutter tools call git.bat explicitly. Current depot_tools no longer
# supplies it, while Git for Windows supplies git.exe. Keep this shim local.
$compat = Join-Path ([IO.Path]::GetTempPath()) ('qubecord-engine-git-' + [Guid]::NewGuid().ToString('N'))
$previousPath = $env:PATH
$gitExe = (Get-Command git.exe -ErrorAction Stop).Source
New-Item -ItemType Directory -Path $compat | Out-Null
Set-Content -Encoding ascii (Join-Path $compat 'git.bat') ("@echo off`r`n" + '"' + $gitExe + '" %*' + "`r`n")
$env:PATH = "$compat;$env:PATH"
Push-Location $checkout
try {
    $head = (& git rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $head -ne $lock.frameworkRevision) {
        throw 'Engine checkout must match the pinned Flutter framework revision. See DONANIM-IVMESI.md.'
    }
    $engineStamp = (Get-Content 'bin/internal/engine.version' -Raw).Trim()
    if ($engineStamp -ne $lock.engineRevision) { throw 'Pinned engine revision does not match.' }
    & git apply --check $patch 2>$null
    if ($LASTEXITCODE -eq 0) {
        & git apply $patch
        if ($LASTEXITCODE -ne 0) { throw 'Engine patch failed.' }
    } else {
        & git apply --reverse --check $patch
        if ($LASTEXITCODE -ne 0) { throw 'Engine patch conflicts. Do not apply to another SDK version.' }
    }
    Push-Location 'engine/src'
    try {
        & python flutter/tools/gn --runtime-mode release --no-lto
        if ($LASTEXITCODE -ne 0) { throw 'GN generation failed. Bootstrap gclient and Visual Studio first.' }
        & $ninja -C out/host_release -j $Jobs flutter_windows
        if ($LASTEXITCODE -ne 0) { throw 'Engine compilation failed.' }
        $output = (Resolve-Path 'out/host_release').Path
        $files = [ordered]@{}
        foreach ($name in @('flutter_windows.dll')) {
            $file = Join-Path $output $name
            if (-not (Test-Path $file)) { throw "Missing engine output: $name" }
            $files[$name] = (Get-FileHash -Algorithm SHA256 $file).Hash.ToLowerInvariant()
        }
        [ordered]@{
            flutterVersion = $lock.flutterVersion
            frameworkRevision = $lock.frameworkRevision
            engineRevision = $lock.engineRevision
            patchVersion = $lock.patchVersion
            patchSha256 = (Get-FileHash -Algorithm SHA256 $patch).Hash.ToLowerInvariant()
            files = $files
        } | ConvertTo-Json -Depth 4 | Set-Content -Encoding utf8 (Join-Path $output 'qubecord-engine.json')
        Write-Host "Custom graphics engine prepared: $output"
    } finally { Pop-Location }
} finally {
    Pop-Location
    $env:PATH = $previousPath
    Remove-Item -LiteralPath $compat -Recurse -Force
}
