#Requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory)][string] $BuildDirectory)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

& cmake --build $BuildDirectory --config Release --target berilyon_voice_filter_test
if ($LASTEXITCODE -ne 0) { throw "Native DSP test compilation failed with exit code $LASTEXITCODE." }
$executables = @(Get-ChildItem -LiteralPath $BuildDirectory -Filter 'berilyon_voice_filter_test.exe' -File -Recurse |
    Where-Object { $_.Directory.Name -eq 'Release' })
if ($executables.Count -ne 1) { throw 'Expected exactly one Release native DSP test executable.' }
& $executables[0].FullName
if ($LASTEXITCODE -ne 0) { throw "Native DSP regression test failed with exit code $LASTEXITCODE." }
