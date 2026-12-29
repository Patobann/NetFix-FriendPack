#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$TestName = '',
    [string]$Path = '',
    [switch]$SkipR4Checks,
    [string]$PesterVersion = ''
)

$ErrorActionPreference = 'Stop'

try {
    $utf8 = [Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $utf8
    [Console]::InputEncoding = $utf8
} catch {}

$testsDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $testsDir
. (Join-Path $testsDir 'TestHelpers.ps1')

function Get-R4EnvironmentSnapshot {
    param([string]$RepoRoot)

    $svcRegPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\NetFixFriendPack2'
    $regSnap = 'ABSENT'
    if (Test-Path -LiteralPath $svcRegPath) {
        try {
            $p = Get-ItemProperty -LiteralPath $svcRegPath -ErrorAction Stop
            $regSnap = "PRESENT|Start=$($p.Start)|ImagePath=$($p.ImagePath)"
        } catch {
            $regSnap = "ERROR|$($_.Exception.Message)"
        }
    }

    $scmSnap = 'ABSENT'
    try {
        $svc = Get-Service -Name 'NetFixFriendPack2' -ErrorAction SilentlyContinue
        if ($svc) {
            $scmSnap = "PRESENT|Status=$($svc.Status)|StartType=$($svc.StartType)"
            $svc.Dispose()
        } elseif ($regSnap -ne 'ABSENT') { $scmSnap = 'UNAVAILABLE' }
    } catch {
        $scmSnap = "UNAVAILABLE|$($_.Exception.Message)"
    }

    $progFilesRoot = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'NetFix FriendPack 2'
    $stateFile = Join-Path $progFilesRoot 'state.json'
    $stateSnap = 'ABSENT'
    if ([IO.File]::Exists($stateFile)) {
        try {
            $fi = Get-Item -LiteralPath $stateFile -ErrorAction Stop
            $stateSnap = "PRESENT|Hash=$((Get-FileHash -LiteralPath $stateFile -Algorithm SHA256 -ErrorAction Stop).Hash)|Len=$($fi.Length)|Mtime=$($fi.LastWriteTimeUtc.ToString('o'))"
        } catch {
            $stateSnap = "UNREADABLE|$($_.Exception.Message)"
        }
    }

    $tagsSnap = ''
    $gitStatusSnap = ''
    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    if ($gitCmd -and [IO.Directory]::Exists((Join-Path $RepoRoot '.git'))) {
        $tagsSnap = ((& git -C $RepoRoot tag -l 2>$null) -join "`n")
        $gitStatusSnap = ((& git -C $RepoRoot status --porcelain 2>$null) -join "`n")
    }

    $distDir = Join-Path $RepoRoot 'dist'
    $distSnap = 'ABSENT'
    if ([IO.Directory]::Exists($distDir)) {
        $distPrefix = ([IO.Path]::GetFullPath($distDir).TrimEnd('\') + '\')
        $distEntries = @(Get-ChildItem -LiteralPath $distDir -Recurse -File -ErrorAction SilentlyContinue |
            Sort-Object FullName |
            ForEach-Object {
                $rel = $_.FullName.Substring($distPrefix.Length)
                "$rel|$($_.Length)|$($_.LastWriteTimeUtc.ToString('o'))"
            })
        $distSnap = $distEntries -join "`n"
    }

    return [pscustomobject]@{
        ServiceRegistry = $regSnap
        ServiceScm      = $scmSnap
        LiveStateFile   = $stateSnap
        GitTags         = $tagsSnap
        GitStatus       = $gitStatusSnap
        DistSnapshot    = $distSnap
    }
}

function Invoke-R4StaticChecks {
    param([string]$RepoRoot)

    $failures = [Collections.Generic.List[string]]::new()
    $psDirs = @('scripts', 'tools', 'tests')
    foreach ($dirName in $psDirs) {
        $dir = Join-Path $RepoRoot $dirName
        if (-not [IO.Directory]::Exists($dir)) { continue }
        foreach ($f in (Get-ChildItem -LiteralPath $dir -Filter '*.ps1' -File | Sort-Object Name)) {
            $res = Test-FileEncodingAndAst -Path $f.FullName -Kind 'PS1' -CheckSafetyRules
            if (-not $res.Ok) {
                foreach ($err in $res.Errors) { $failures.Add($err) }
            }
        }
    }

    foreach ($bat in (Get-ChildItem -LiteralPath $RepoRoot -Filter '*.bat' -File | Sort-Object Name)) {
        $res = Test-FileEncodingAndAst -Path $bat.FullName -Kind 'BAT' -CheckSafetyRules
        if (-not $res.Ok) {
            foreach ($err in $res.Errors) { $failures.Add($err) }
        }
    }

    return $failures.ToArray()
}

$preSnap = $null
$r4Errors = [Collections.Generic.List[string]]::new()

if (-not $SkipR4Checks) {
    $staticFails = @(Invoke-R4StaticChecks -RepoRoot $repoRoot)
    foreach ($sf in $staticFails) { $r4Errors.Add("Static R4/Encoding check: $sf") }
    $preSnap = Get-R4EnvironmentSnapshot -RepoRoot $repoRoot
    if ($preSnap.ServiceScm -like 'UNAVAILABLE*') {
        Write-Warning 'Windows SCM status unavailable. The test can only compare registry and state.json for the live service.'
    }
}

$targets = @()
if ($Path) {
    $resolved = Resolve-Path -LiteralPath $Path -ErrorAction Stop
    $targets = @($resolved.Path)
} else {
    $targets = @(Get-ChildItem -LiteralPath $testsDir -Filter '*.Tests.ps1' -File | Sort-Object Name | ForEach-Object { $_.FullName })
}

if (-not $targets -or $targets.Count -eq 0) {
    Write-Host '[FAIL] No *.Tests.ps1 files found to execute.' -ForegroundColor Red
    if ($r4Errors.Count -gt 0) {
        foreach ($e in $r4Errors) { Write-Host "  - $e" -ForegroundColor Red }
    }
    exit 1
}

$moduleArgs = @{ Name = 'Pester'; ErrorAction = 'Stop' }
if ($PesterVersion) {
    $moduleArgs.RequiredVersion = [version]$PesterVersion
} elseif (Get-Module -ListAvailable -Name Pester | Where-Object { $_.Version -eq [version]'3.4.0' }) {
    # Штатный Pester Windows PowerShell, тот же набор проверок, что и при сборке в CI.
    $moduleArgs.RequiredVersion = [version]'3.4.0'
}
Import-Module @moduleArgs
$pesterMod = Get-Module Pester
Write-Host "[INFO] Running $($targets.Count) test file(s) with Pester $($pesterMod.Version)..." -ForegroundColor Cyan

$pesterResult = $null
$savedProgressPref = $ProgressPreference
$savedErrPref = $ErrorActionPreference
try {
    $ProgressPreference = 'SilentlyContinue'
    $ErrorActionPreference = 'Continue'
    if ($pesterMod.Version.Major -lt 5) {
        $invokeArgs = @{
            Script   = $targets
            PassThru = $true
        }
        if ($TestName) { $invokeArgs['TestName'] = $TestName }
        $pesterResult = Invoke-Pester @invokeArgs
    } else {
        $cfg = New-PesterConfiguration
        $cfg.Run.Path = $targets
        $cfg.Run.PassThru = $true
        if ($TestName) { $cfg.Filter.FullName = $TestName }
        $pesterResult = Invoke-Pester -Configuration $cfg
    }
} finally {
    $ProgressPreference = $savedProgressPref
    $ErrorActionPreference = $savedErrPref
    if (-not $SkipR4Checks -and $null -ne $preSnap) {
        $postSnap = Get-R4EnvironmentSnapshot -RepoRoot $repoRoot
        if ($postSnap.ServiceRegistry -cne $preSnap.ServiceRegistry) {
            $r4Errors.Add("Live NetFixFriendPack2 registry changed! Before=$($preSnap.ServiceRegistry) After=$($postSnap.ServiceRegistry)")
        }
        if ($postSnap.ServiceScm -cne $preSnap.ServiceScm) {
            $r4Errors.Add("Live NetFixFriendPack2 SCM state changed! Before=$($preSnap.ServiceScm) After=$($postSnap.ServiceScm)")
        }
        if ($postSnap.LiveStateFile -cne $preSnap.LiveStateFile) {
            $r4Errors.Add("Live state.json changed! Before=$($preSnap.LiveStateFile) After=$($postSnap.LiveStateFile)")
        }
        if ($postSnap.GitTags -cne $preSnap.GitTags) {
            $r4Errors.Add("Git tags changed during test run!")
        }
        if ($postSnap.DistSnapshot -cne $preSnap.DistSnapshot) {
            $r4Errors.Add("dist/ directory contents changed during test run!")
        }
        if ($postSnap.GitStatus -cne $preSnap.GitStatus) {
            $r4Errors.Add("Repository working tree dirtied during test run!")
        }
    }
}

$failed = 0
$total = 0
if ($pesterResult) {
    $failed = [int]$pesterResult.FailedCount
    $total = [int]$pesterResult.TotalCount
}

if ($r4Errors.Count -gt 0) {
    Write-Host ''
    Write-Host '[FAIL] R4 Invariant Violations Detected:' -ForegroundColor Red
    foreach ($err in $r4Errors) {
        Write-Host "  - $err" -ForegroundColor Red
    }
    exit 2
}

if ($total -eq 0 -or $failed -gt 0 -or ($pesterMod.Version.Major -ge 5 -and $pesterResult.Result -ne 'Passed')) {
    Write-Host "[FAIL] Pester finished: Total=$total, Failed=$failed" -ForegroundColor Red
    exit 1
}

$checks = if ($SkipR4Checks) { ' (R4 checks skipped)' } else { ' and R4 invariant checks' }
Write-Host "[OK] All $total Pester test(s)$checks passed." -ForegroundColor Green
exit 0
