#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Version = '',
    [string]$Repo = '',
    [string]$Notes = '',
    [string]$OutDir = '',
    [switch]$UpdateSourceFiles
)
$ErrorActionPreference = 'Stop'

$packRoot = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $packRoot 'dist' }

$utf8Bom = [Text.UTF8Encoding]::new($true)
$utf8NoBom = [Text.UTF8Encoding]::new($false)

function Write-TextStrict([string]$Path, [string]$Text, [bool]$WithBom) {
    $norm = ($Text -replace "`r`n", "`n" -replace "`r", "`n") -replace "`n", "`r`n"
    $enc = if ($WithBom) { $utf8Bom } else { $utf8NoBom }
    [IO.File]::WriteAllText($Path, $norm, $enc)
}

function Get-Sha256Lower([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
}

$scriptPath = Join-Path $packRoot 'scripts\NetFix.ps1'
if (-not [IO.File]::Exists($scriptPath)) { throw "Не найден $scriptPath" }

# 1. Determine version
$psText = [IO.File]::ReadAllText($scriptPath, $utf8Bom)
if (-not $Version) {
    if ($psText -match '(?m)^\$script:AppVersion=''(\d{1,4}\.\d{1,4}\.\d{1,4})''') {
        $Version = $Matches[1]
    } else {
        throw 'Не удалось определить $script:AppVersion в scripts\NetFix.ps1. Укажите -Version X.Y.Z'
    }
}
$Version = $Version.Trim().TrimStart('v')
if ($Version -cnotmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}$') {
    throw "Неверный формат версии '$Version'. Ожидается X.Y.Z (например 2.2.0)."
}
$tag = "v$Version"

# 2. Determine GitHub repo (parameter -> UPDATE-REPO.txt -> git remote origin)
$repoFile = Join-Path $packRoot 'UPDATE-REPO.txt'
if (-not $Repo -and [IO.File]::Exists($repoFile)) {
    foreach ($ln in [IO.File]::ReadAllLines($repoFile, $utf8NoBom)) {
        $t = $ln.Trim()
        if ($t -and -not $t.StartsWith('#')) { $Repo = $t; break }
    }
}
if (-not $Repo) {
    $gitCmd = Get-Command git -ErrorAction SilentlyContinue
    if ($gitCmd) {
        try {
            $remote = (& git -C $packRoot remote get-url origin 2>$null)
            if ($LASTEXITCODE -eq 0 -and $remote -match 'github\.com[:/]([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(?:\.git)?$') {
                $Repo = $Matches[1]
            }
        } catch {}
    }
}
if ($Repo) {
    $Repo = ($Repo.Trim() -replace '^https?://github\.com/', '').Trim('/') -replace '\.git$', ''
    if ($Repo -cnotmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') {
        throw "Неверный формат -Repo '$Repo'. Ожидается owner/repo."
    }
}

# 3. Prepare clean staging copy of runtime pack files
$stageParent = Join-Path ([IO.Path]::GetTempPath()) ('netfix-build-' + [guid]::NewGuid().ToString('N'))
$folderName = "NetFix-FriendPack-$Version"
$stagePack = Join-Path $stageParent $folderName
[void][IO.Directory]::CreateDirectory($stagePack)

try {
    $runtimeRootFiles = @(
        'START.bat', 'INSTALL.bat', 'CHECK.bat', 'OPTIONS.bat', 'UPDATE.bat', 'UNDO.bat',
        'README.txt', 'LICENSE.txt', 'UPDATE-REPO.txt'
    )
    foreach ($f in $runtimeRootFiles) {
        $src = Join-Path $packRoot $f
        if (-not [IO.File]::Exists($src)) { throw "Отсутствует обязательный файл: $f" }
        [IO.File]::Copy($src, (Join-Path $stagePack $f), $true)
    }
    [void][IO.Directory]::CreateDirectory((Join-Path $stagePack 'scripts'))
    [IO.File]::Copy($scriptPath, (Join-Path $stagePack 'scripts\NetFix.ps1'), $true)

    $payloadSrc = Join-Path $packRoot 'payload'
    if (-not [IO.Directory]::Exists($payloadSrc)) { throw 'Отсутствует папка payload.' }
    $payloadPrefix = ([IO.Path]::GetFullPath($payloadSrc).TrimEnd('\') + '\')
    $payloadFiles = @(Get-ChildItem -LiteralPath $payloadSrc -Recurse -File | Sort-Object FullName)
    foreach ($pf in $payloadFiles) {
        $rel = $pf.FullName.Substring($payloadPrefix.Length)
        $dst = Join-Path (Join-Path $stagePack 'payload') $rel
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
        [IO.File]::Copy($pf.FullName, $dst, $true)
    }

    # 4. Write UPDATE-REPO.txt in staging (if Repo specified)
    $stageRepoFile = Join-Path $stagePack 'UPDATE-REPO.txt'
    if ($Repo) {
        $repoContent = @(
            '# GitHub-репозиторий для обновлений NetFix FriendPack (формат owner/repo)'
            $Repo
        ) -join "`r`n"
        Write-TextStrict $stageRepoFile ($repoContent + "`r`n") $false
    } else {
        Write-TextStrict $stageRepoFile ([IO.File]::ReadAllText($stageRepoFile, $utf8NoBom)) $false
    }

    # 5. Refresh $script:AppVersion and $script:Files hashes inside staged NetFix.ps1
    $stageScript = Join-Path $stagePack 'scripts\NetFix.ps1'
    $sText = [IO.File]::ReadAllText($stageScript, $utf8Bom)
    $verRx = [regex]::new('(?m)^\$script:AppVersion=''[^'']+''')
    $sText = $verRx.Replace($sText, [Text.RegularExpressions.MatchEvaluator]{ param($m) "`$script:AppVersion='$Version'" }, 1)

    $hashLines = [Collections.Generic.List[string]]::new()
    $stagePayloadRoot = Join-Path $stagePack 'payload'
    $stagePayloadPrefix = ([IO.Path]::GetFullPath($stagePayloadRoot).TrimEnd('\') + '\')
    $orderedPayload = @(Get-ChildItem -LiteralPath $stagePayloadRoot -Recurse -File | Sort-Object { $_.FullName.Substring($stagePayloadPrefix.Length) })
    foreach ($pf in $orderedPayload) {
        $rel = $pf.FullName.Substring($stagePayloadPrefix.Length)
        $h = Get-Sha256Lower $pf.FullName
        $hashLines.Add("    '$rel' = '$h'")
    }
    $newFilesBlock = "`$script:Files=[ordered]@{`r`n" + ($hashLines -join "`r`n") + "`r`n}"
    $filesPattern = '(?s)\$script:Files=\[ordered\]@\{.*?\r?\n\}'
    if ($sText -notmatch $filesPattern) { throw 'Не найден блок $script:Files в scripts\NetFix.ps1.' }
    $filesRx = [regex]::new($filesPattern)
    $sText = $filesRx.Replace($sText, [Text.RegularExpressions.MatchEvaluator]{ param($m) $newFilesBlock }, 1)
    Write-TextStrict $stageScript $sText $true

    # Enforce strict encodings/line-endings and sync version labels on .bat files
    $titleVerRx = [regex]::new('(?m)^(title NetFix FriendPack )\d+(?:\.\d+){1,2}( - .+)$')
    $headerVerRx = [regex]::new('(?m)^(echo NetFix FriendPack )\d+(?:\.\d+){1,2}( / .+)$')
    foreach ($bat in @('START.bat','INSTALL.bat','CHECK.bat','OPTIONS.bat','UPDATE.bat','UNDO.bat')) {
        $bp = Join-Path $stagePack $bat
        $bText = [IO.File]::ReadAllText($bp, $utf8NoBom)
        $bText = $titleVerRx.Replace($bText, [Text.RegularExpressions.MatchEvaluator]{ param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value })
        if ($bat -eq 'START.bat') {
            $bText = $headerVerRx.Replace($bText, [Text.RegularExpressions.MatchEvaluator]{ param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value })
        }
        Write-TextStrict $bp $bText $false
    }
    Write-TextStrict (Join-Path $stagePack 'README.txt') ([IO.File]::ReadAllText((Join-Path $stagePack 'README.txt'), $utf8Bom)) $true

    # 6. AST parse check on staged NetFix.ps1
    $tokens = $null; $parseErrors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($stageScript, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors.Count -gt 0) {
        throw ("AST errors in NetFix.ps1: " + (($parseErrors | ForEach-Object { $_.Message }) -join '; '))
    }

    # 7. Generate SHA256SUMS.txt (UTF-8 no BOM, CRLF, forward slashes)
    $stagePrefix = ([IO.Path]::GetFullPath($stagePack).TrimEnd('\') + '\')
    $allFiles = @(Get-ChildItem -LiteralPath $stagePack -Recurse -File | Where-Object { $_.Name -ine 'SHA256SUMS.txt' } | Sort-Object { $_.FullName.Substring($stagePrefix.Length).Replace('\','/') })
    $sumLines = [Collections.Generic.List[string]]::new()
    foreach ($f in $allFiles) {
        $relFwd = $f.FullName.Substring($stagePrefix.Length).Replace('\', '/')
        $sumLines.Add((Get-Sha256Lower $f.FullName) + '  ' + $relFwd)
    }
    $sumsPath = Join-Path $stagePack 'SHA256SUMS.txt'
    Write-TextStrict $sumsPath (($sumLines -join "`r`n") + "`r`n") $false

    # 8. Optionally write updated NetFix.ps1, UPDATE-REPO.txt, and SHA256SUMS.txt back to repo root
    if ($UpdateSourceFiles) {
        [IO.File]::Copy($stageScript, $scriptPath, $true)
        [IO.File]::Copy($stageRepoFile, $repoFile, $true)
        [IO.File]::Copy($sumsPath, (Join-Path $packRoot 'SHA256SUMS.txt'), $true)
        foreach ($syncFile in @('START.bat','INSTALL.bat','CHECK.bat','OPTIONS.bat','UPDATE.bat','UNDO.bat','README.txt')) {
            [IO.File]::Copy((Join-Path $stagePack $syncFile), (Join-Path $packRoot $syncFile), $true)
        }
    }

    # 9. Run staged NetFix.ps1 -Action Verify (copy to non-Temp local dir? Verify calls Test-Extracted which blocks Temp!)
    # Use a temporary subfolder inside OutDir (which is on local non-Temp disk) to run Verify cleanly!
    [void][IO.Directory]::CreateDirectory($OutDir)
    $verifyDir = Join-Path $OutDir ('_verify_' + [guid]::NewGuid().ToString('N'))
    try {
        Copy-Item -LiteralPath $stagePack -Destination $verifyDir -Recurse -Force
        $psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $vScript = Join-Path $verifyDir 'scripts\NetFix.ps1'
        $p = Start-Process -FilePath $psExe -ArgumentList ('-NoLogo -NoProfile -ExecutionPolicy Bypass -File "' + $vScript + '" -Action Verify') -NoNewWindow -PassThru -Wait
        if ($p.ExitCode -ne 0) { throw "NetFix.ps1 -Action Verify failed with exit code $($p.ExitCode)" }
    } finally {
        if ([IO.Directory]::Exists($verifyDir)) { Remove-Item -LiteralPath $verifyDir -Recurse -Force }
    }

    # 10. Create ZIP, .sha256, and release.json
    $zipName = "NetFix-FriendPack-$Version.zip"
    $zipPath = Join-Path $OutDir $zipName
    if ([IO.File]::Exists($zipPath)) { [IO.File]::Delete($zipPath) }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::CreateFromDirectory($stageParent, $zipPath, [IO.Compression.CompressionLevel]::Optimal, $false)

    $zipSha = Get-Sha256Lower $zipPath
    $zipBytes = (Get-Item -LiteralPath $zipPath).Length

    $shaFile = Join-Path $OutDir ($zipName + '.sha256')
    Write-TextStrict $shaFile ("$zipSha  $zipName`r`n") $false

    $manifest = [ordered]@{
        format      = 'NetFix-Release-1'
        version     = $Version
        tag         = $tag
        asset       = $zipName
        sha256      = $zipSha
        sums_sha256 = (Get-Sha256Lower $sumsPath)
        bytes       = $zipBytes
        notes       = $Notes
    }
    $manifestPath = Join-Path $OutDir 'release.json'
    Write-TextStrict $manifestPath (($manifest | ConvertTo-Json -Depth 4) + "`r`n") $false

    Write-Host ''
    Write-Host "[OK] Релиз $tag собран успешно!" -ForegroundColor Green
    Write-Host "  ZIP      : $zipPath ($zipBytes bytes)"
    Write-Host "  SHA-256  : $zipSha"
    Write-Host "  Manifest : $manifestPath"
    Write-Host "  Repo     : $(if ($Repo) { $Repo } else { '(не задан — укажите -Repo owner/repo или UPDATE-REPO.txt)' })"
    Write-Host "  Файлов   : $($allFiles.Count + 1) (включая SHA256SUMS.txt)"
} finally {
    if ([IO.Directory]::Exists($stageParent)) { Remove-Item -LiteralPath $stageParent -Recurse -Force }
}
