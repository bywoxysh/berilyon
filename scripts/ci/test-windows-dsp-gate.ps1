#Requires -Version 7.0
# Exercise the real packaging gate without compiling the app or running media.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$helper = Join-Path $PSScriptRoot 'test-windows-dsp.ps1'
$fixture = Join-Path ([IO.Path]::GetTempPath()) ('berilyon-dsp-gate-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $fixture | Out-Null
$ok = Join-Path $fixture 'pass.ps1'
$fail = Join-Path $fixture 'fail.ps1'
'$global:LASTEXITCODE = 0' | Set-Content -LiteralPath $ok
'$global:LASTEXITCODE = 7' | Set-Content -LiteralPath $fail
$global:BerilyonDspProbeBuildExit = 0
$global:BerilyonDspProbeCandidates = @()
function cmake { $global:LASTEXITCODE = $global:BerilyonDspProbeBuildExit }
function Get-ChildItem { $global:BerilyonDspProbeCandidates }
function Candidate([string] $path) { [pscustomobject]@{ Directory = [pscustomobject]@{ Name = 'Release' }; FullName = $path } }
function Expect-Rejection([string] $description, [string] $expected) {
    $message = ''
    try { & $helper -BuildDirectory $fixture } catch { $message = $_.Exception.Message }
    if (-not $message.Contains($expected)) { throw "${description}: expected '$expected', got '$message'." }
    Write-Host "PASS: $description"
}
try {
    $global:BerilyonDspProbeBuildExit = 3
    Expect-Rejection 'CMake nonzero stops packaging' 'compilation failed'
    $global:BerilyonDspProbeBuildExit = 0
    Expect-Rejection 'Missing DSP executable stops packaging' 'exactly one'
    $global:BerilyonDspProbeCandidates = @((Candidate $ok), (Candidate $ok))
    Expect-Rejection 'Ambiguous DSP executable stops packaging' 'exactly one'
    $global:BerilyonDspProbeCandidates = @((Candidate $fail))
    Expect-Rejection 'Failing DSP executable stops packaging' 'regression test failed'
    $global:BerilyonDspProbeCandidates = @((Candidate $ok))
    & $helper -BuildDirectory $fixture
    Write-Host 'PASS: Successful DSP check permits packaging'
}
finally {
    Remove-Item -LiteralPath $fixture -Recurse -Force
    Remove-Variable BerilyonDspProbeBuildExit, BerilyonDspProbeCandidates -Scope Global
}
