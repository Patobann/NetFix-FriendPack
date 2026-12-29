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
$OutDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutDir)

$utf8Bom = [Text.UTF8Encoding]::new($true)
$utf8NoBom = [Text.UTF8Encoding]::new($false)

function Write-TextStrict([string]$Path, [string]$Text, [bool]$WithBom) {
    $norm = ($Text -replace "`r`n", "`n" -replace "`r", "`n") -replace "`n", "`r`n"
    $enc = if ($WithBom) { $utf8Bom } else { $utf8NoBom }
    $tmp = $Path + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::WriteAllText($tmp, $norm, $enc)
        if ([IO.File]::Exists($Path)) { [IO.File]::Replace($tmp, $Path, [NullString]::Value) }
        else { [IO.File]::Move($tmp, $Path) }
    } finally {
        if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
    }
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
$Version = $Version.Trim() -creplace '^v', ''
if ($Version -cnotmatch '^(0|[1-9][0-9]{0,3})(\.(0|[1-9][0-9]{0,3})){2}\z') {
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
    if ($Repo -cnotmatch '^(?!\.{1,2}/)(?![^/]+/\.{1,2}\z)[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\z') {
        throw "Неверный формат -Repo. Ожидается owner/repo."
    }
}

# 3. Prepare clean staging copy of runtime pack files
$stageParent = Join-Path ([IO.Path]::GetTempPath()) ('netfix-build-' + [guid]::NewGuid().ToString('N'))
$folderName = "NetFix-FriendPack-$Version"
$stagePack = Join-Path $stageParent $folderName
[void][IO.Directory]::CreateDirectory($stagePack)

try {
    $runtimeRootFiles = @(
        'START.bat', 'GUI.bat', 'INSTALL.bat', 'CHECK.bat', 'OPTIONS.bat', 'UPDATE.bat', 'UNDO.bat',
        'README.txt', 'LICENSE.txt', 'PILOT-RU.md', 'UPDATE-REPO.txt'
    )
    foreach ($f in $runtimeRootFiles) {
        $src = Join-Path $packRoot $f
        if (-not [IO.File]::Exists($src)) { throw "Отсутствует обязательный файл: $f" }
        [IO.File]::Copy($src, (Join-Path $stagePack $f), $true)
    }
    $scriptsSrcDir = Join-Path $packRoot 'scripts'
    $stageScriptsDir = Join-Path $stagePack 'scripts'
    [void][IO.Directory]::CreateDirectory($stageScriptsDir)
    foreach ($name in @('NetFix.ps1','NetFix.Core.ps1','NetFix.Diagnostics.ps1','NetFix.Updater.ps1','NetFix.Gui.ps1')) {
        [IO.File]::Copy((Join-Path $scriptsSrcDir $name), (Join-Path $stageScriptsDir $name), $false)
    }

    $payloadSrc = Join-Path $packRoot 'payload'
    if (-not [IO.Directory]::Exists($payloadSrc)) { throw 'Отсутствует папка payload.' }
    $payloadPrefix = ([IO.Path]::GetFullPath($payloadSrc).TrimEnd('\') + '\')
    $payloadFiles = @(Get-ChildItem -LiteralPath $payloadSrc -Recurse -Force -ErrorAction Stop)
    if (([IO.File]::GetAttributes($payloadSrc) -band [IO.FileAttributes]::ReparsePoint) -or
        ($payloadFiles | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint })) {
        throw 'Не допускаются ссылки и точки повторной обработки в payload.'
    }
    foreach ($pf in $payloadFiles) {
        if ($pf.PSIsContainer) { continue }
        $rel = $pf.FullName.Substring($payloadPrefix.Length)
        if ($rel -notmatch '^(?:bin\\[^\\]+\.(?:bin|exe|sys|dll)|lists\\[^\\]+\.txt|lua\\[^\\]+\.lua|profiles\\[^\\]+\.conf)\z' -or
            $rel -eq 'lists\autohostlist.txt' -or $pf.Attributes -band [IO.FileAttributes]::Hidden) {
            throw "В payload неожиданный файл: $rel. Проверьте состав дистрибутива."
        }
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
    if (-not $verRx.IsMatch($sText)) { throw 'Не найдена версия в NetFix.ps1.' }
    $sText = $verRx.Replace($sText, [Text.RegularExpressions.MatchEvaluator]{ param($m) "`$script:AppVersion='$Version'" }, 1)

    $hashLines = [Collections.Generic.List[string]]::new()
    $stagePayloadRoot = Join-Path $stagePack 'payload'
    $stagePayloadPrefix = ([IO.Path]::GetFullPath($stagePayloadRoot).TrimEnd('\') + '\')
    # Сортировка не должна зависеть от языка Windows на ПК сборщика и в CI.
    [string[]]$orderedPayload = @(Get-ChildItem -LiteralPath $stagePayloadRoot -Recurse -File |
        ForEach-Object { $_.FullName.Substring($stagePayloadPrefix.Length) })
    [array]::Sort($orderedPayload, [StringComparer]::OrdinalIgnoreCase)
    foreach ($rel in $orderedPayload) {
        $h = Get-Sha256Lower (Join-Path $stagePayloadRoot $rel)
        if ($rel -match "[\x00-\x1f']") { throw "Недопустимое имя файла payload: $rel" }
        $hashLines.Add("    '$rel' = '$h'")
    }
    $newFilesBlock = "`$script:Files=[ordered]@{`r`n" + ($hashLines -join "`r`n") + "`r`n}"
    $filesPattern = '(?s)\$script:Files=\[ordered\]@\{.*?\r?\n\}'
    if ($sText -notmatch $filesPattern) { throw 'Не найден блок $script:Files в scripts\NetFix.ps1.' }
    $filesRx = [regex]::new($filesPattern)
    $sText = $filesRx.Replace($sText, [Text.RegularExpressions.MatchEvaluator]{ param($m) $newFilesBlock }, 1)
    Write-TextStrict $stageScript $sText $true

    $stageCore = Join-Path $stagePack 'scripts\NetFix.Core.ps1'
    $core = [IO.File]::ReadAllText($stageCore, $utf8Bom)
    $coreVerRx = [regex]::new('(?m)^\$script:NetFixDefaultAppVersion = ''[^'']+''')
    $coreFilesRx = [regex]::new('(?s)\$script:NetFixDefaultFiles = \[ordered\]@\{.*?\r?\n\}')
    if (-not $coreVerRx.IsMatch($core) -or -not $coreFilesRx.IsMatch($core)) { throw 'Не найдены версия или манифест в NetFix.Core.ps1.' }
    $core = $coreVerRx.Replace($core, [Text.RegularExpressions.MatchEvaluator]{ param($m) "`$script:NetFixDefaultAppVersion = '$Version'" }, 1)
    $coreBlock = $newFilesBlock.Replace('$script:Files=', '$script:NetFixDefaultFiles = ')
    $core = $coreFilesRx.Replace($core, [Text.RegularExpressions.MatchEvaluator]{ param($m) $coreBlock }, 1)
    Write-TextStrict $stageCore $core $true

    # Enforce strict encodings/line-endings and sync version labels on .bat files
    $titleVerRx = [regex]::new('(?m)^(title NetFix FriendPack )\d+(?:\.\d+){1,2}( - .+)$')
    $headerVerRx = [regex]::new('(?m)^(echo NetFix FriendPack )\d+(?:\.\d+){1,2}( / .+)$')
    foreach ($bat in @('START.bat','GUI.bat','INSTALL.bat','CHECK.bat','OPTIONS.bat','UPDATE.bat','UNDO.bat')) {
        $bp = Join-Path $stagePack $bat
        $bText = [IO.File]::ReadAllText($bp, $utf8NoBom)
        $bText = $titleVerRx.Replace($bText, [Text.RegularExpressions.MatchEvaluator]{ param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value })
        if ($bat -eq 'START.bat') {
            $bText = $headerVerRx.Replace($bText, [Text.RegularExpressions.MatchEvaluator]{ param($m) $m.Groups[1].Value + $Version + $m.Groups[2].Value })
        }
        Write-TextStrict $bp $bText $false
    }
    Write-TextStrict (Join-Path $stagePack 'README.txt') ([IO.File]::ReadAllText((Join-Path $stagePack 'README.txt'), $utf8Bom)) $true

    # 6. UTF-8 BOM & AST parse check on all staged scripts\*.ps1
    foreach ($sf in (Get-ChildItem -LiteralPath $stageScriptsDir -Filter '*.ps1' -File | Sort-Object Name)) {
        $sBytes = [IO.File]::ReadAllBytes($sf.FullName)
        if ($sBytes.Length -lt 3 -or $sBytes[0] -ne 0xEF -or $sBytes[1] -ne 0xBB -or $sBytes[2] -ne 0xBF) {
            throw "Скрипт $($sf.Name) должен быть сохранён в кодировке UTF-8 с BOM."
        }
        $tokens = $null; $parseErrors = $null
        [void][Management.Automation.Language.Parser]::ParseFile($sf.FullName, [ref]$tokens, [ref]$parseErrors)
        if ($parseErrors.Count -gt 0) {
            throw ("AST errors in $($sf.Name): " + (($parseErrors | ForEach-Object { $_.Message }) -join '; '))
        }
    }

    # 7. Generate SHA256SUMS.txt (UTF-8 no BOM, CRLF, forward slashes)
    $stagePrefix = ([IO.Path]::GetFullPath($stagePack).TrimEnd('\') + '\')
    [string[]]$allFiles = @(Get-ChildItem -LiteralPath $stagePack -Recurse -File |
        ForEach-Object { $_.FullName.Substring($stagePrefix.Length).Replace('\','/') })
    [array]::Sort($allFiles, [StringComparer]::OrdinalIgnoreCase)
    $sumLines = [Collections.Generic.List[string]]::new()
    foreach ($relFwd in $allFiles) {
        $sumLines.Add((Get-Sha256Lower (Join-Path $stagePack $relFwd)) + '  ' + $relFwd)
    }
    $sumsPath = Join-Path $stagePack 'SHA256SUMS.txt'
    Write-TextStrict $sumsPath (($sumLines -join "`r`n") + "`r`n") $false

    # 8. Verify outside Temp, as required by Test-Extracted.
    [void][IO.Directory]::CreateDirectory($OutDir)
    $outFull = [IO.Path]::GetFullPath($OutDir).TrimEnd('\') + '\'
    $tmpFull = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    $verifyBase = if ($outFull.StartsWith($tmpFull, [StringComparison]::OrdinalIgnoreCase) -or $outFull -match '(?i)\\Temp(?:\\|$)') {
        [Environment]::GetFolderPath('LocalApplicationData')
    } else {
        $OutDir
    }
    $verifyDir = Join-Path $verifyBase ('_netfix_verify_' + [guid]::NewGuid().ToString('N'))
    try {
        Copy-Item -LiteralPath $stagePack -Destination $verifyDir -Recurse -Force
        $psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $vScript = Join-Path $verifyDir 'scripts\NetFix.ps1'
        $startInfo = [Diagnostics.ProcessStartInfo]::new($psExe, ('-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $vScript + '" -Action Verify'))
        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $true
        $p = [Diagnostics.Process]::Start($startInfo)
        try {
            if (-not $p.WaitForExit(90000)) {
                if (-not $p.HasExited) { $p.Kill(); [void]$p.WaitForExit(5000) }
                throw 'Истекли 90 с ожидания самопроверки пакета.'
            }
            if ($p.ExitCode -ne 0) { throw "NetFix.ps1 -Action Verify failed with exit code $($p.ExitCode)" }
        } finally { $p.Dispose() }
    } finally {
        if ([IO.Directory]::Exists($verifyDir)) { Remove-Item -LiteralPath $verifyDir -Recurse -Force }
    }

    # 9. Create ZIP, .sha256, and release.json
    $zipName = "NetFix-FriendPack-$Version.zip"
    $zipPath = Join-Path $OutDir $zipName
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zipTmp = $zipPath + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
    try {
        # Упорядоченная запись и одна дата для всех элементов исключают зависимость от времени checkout.
        $fileTime = [DateTimeOffset]::new(2000,1,1,0,0,0,[TimeSpan]::Zero)
        $zip = [IO.Compression.ZipFile]::Open($zipTmp, [IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($rel in ($allFiles + @('SHA256SUMS.txt'))) {
                $entry = $zip.CreateEntry("$folderName/$rel", [IO.Compression.CompressionLevel]::Optimal)
                $entry.LastWriteTime = $fileTime
                $source = [IO.File]::OpenRead((Join-Path $stagePack $rel))
                try {
                    $target = $entry.Open()
                    try { $source.CopyTo($target) } finally { $target.Dispose() }
                } finally { $source.Dispose() }
            }
        } finally { $zip.Dispose() }
        if ([IO.File]::Exists($zipPath)) { [IO.File]::Replace($zipTmp, $zipPath, [NullString]::Value) }
        else { [IO.File]::Move($zipTmp, $zipPath) }
    } finally {
        if ([IO.File]::Exists($zipTmp)) { [IO.File]::Delete($zipTmp) }
    }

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

    # 10. Update source files only after successful staging, verification and packaging.
    if ($UpdateSourceFiles) {
        [IO.File]::Copy($stageScript, $scriptPath, $true)
        [IO.File]::Copy($stageCore, (Join-Path $packRoot 'scripts\NetFix.Core.ps1'), $true)
        [IO.File]::Copy($stageRepoFile, $repoFile, $true)
        [IO.File]::Copy($sumsPath, (Join-Path $packRoot 'SHA256SUMS.txt'), $true)
        foreach ($syncFile in @('START.bat','GUI.bat','INSTALL.bat','CHECK.bat','OPTIONS.bat','UPDATE.bat','UNDO.bat','README.txt')) {
            [IO.File]::Copy((Join-Path $stagePack $syncFile), (Join-Path $packRoot $syncFile), $true)
        }
    }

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
