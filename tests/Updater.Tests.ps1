#requires -Version 5.1

$testsDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $testsDir

if (-not (Get-Command New-NetFixTestSandbox -ErrorAction SilentlyContinue)) {
    . (Join-Path $testsDir 'TestHelpers.ps1')
}
. (Join-Path $repoRoot 'scripts\NetFix.Core.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Diagnostics.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Updater.ps1')

function New-MockNetFixPackArchive {
    param(
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [Parameter(Mandatory = $true)][string]$WorkDir,
        [string]$TagVersion = '2.3.0',
        [string]$ScriptVersion = '2.3.0',
        [string]$RepoSlug = 'Patobann/NetFix-FriendPack',
        [scriptblock]$MutateBeforeSums = $null,
        [scriptblock]$MutateAfterSums = $null
    )
    $utf8NoBom = [Text.UTF8Encoding]::new($false)
    $utf8Bom = [Text.UTF8Encoding]::new($true)

    $stageParent = Join-Path $WorkDir ('mock-pack-' + [guid]::NewGuid().ToString('N'))
    $packDir = Join-Path $stageParent ("NetFix-FriendPack-$TagVersion")
    [void][IO.Directory]::CreateDirectory($packDir)

    Copy-DirectoryExact -SourceDir (Join-Path $RepoRoot 'payload') -DestDir (Join-Path $packDir 'payload')
    Copy-DirectoryExact -SourceDir (Join-Path $RepoRoot 'scripts') -DestDir (Join-Path $packDir 'scripts')

    foreach ($rf in @('START.bat', 'GUI.bat', 'PILOT-RU.md', 'INSTALL.bat', 'CHECK.bat', 'OPTIONS.bat', 'UPDATE.bat', 'UNDO.bat', 'README.txt', 'LICENSE.txt')) {
        $src = Join-Path $RepoRoot $rf
        if ([IO.File]::Exists($src)) {
            [IO.File]::Copy($src, (Join-Path $packDir $rf), $true)
        }
    }
    [IO.File]::WriteAllText((Join-Path $packDir 'UPDATE-REPO.txt'), ($RepoSlug + "`r`n"), $utf8NoBom)

    $nfPath = Join-Path $packDir 'scripts\NetFix.ps1'
    $nfText = [IO.File]::ReadAllText($nfPath, $utf8Bom)
    $nfText = [regex]::new('(?m)^\$script:AppVersion=''[^'']+''').Replace($nfText, "`$script:AppVersion='$ScriptVersion'", 1)
    [IO.File]::WriteAllText($nfPath, $nfText, $utf8Bom)

    if ($null -ne $MutateBeforeSums) {
        & $MutateBeforeSums $packDir
    }

    $prefix = ([IO.Path]::GetFullPath($packDir).TrimEnd('\') + '\')
    $files = @(Get-ChildItem -LiteralPath $packDir -Recurse -File | Where-Object { $_.Name -ine 'SHA256SUMS.txt' } | Sort-Object { $_.FullName.Substring($prefix.Length).Replace('\', '/') })
    $sumLines = [Collections.Generic.List[string]]::new()
    foreach ($f in $files) {
        $relFwd = $f.FullName.Substring($prefix.Length).Replace('\', '/')
        $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        $sumLines.Add("$h  $relFwd")
    }
    $sumsText = ($sumLines -join "`r`n") + "`r`n"
    [IO.File]::WriteAllText((Join-Path $packDir 'SHA256SUMS.txt'), $sumsText, $utf8NoBom)

    if ($null -ne $MutateAfterSums) {
        & $MutateAfterSums $packDir
    }

    $zipPath = Join-Path $WorkDir ("NetFix-FriendPack-$TagVersion-" + [guid]::NewGuid().ToString('N') + '.zip')
    [void](New-TestZipFromDirectory -SourceDir $stageParent -ZipPath $zipPath)
    return [pscustomobject]@{
        PackDir  = $packDir
        ZipPath  = $zipPath
        SumsText = $sumsText
    }
}

function New-MockZapretEngineDir {
    param(
        [Parameter(Mandatory = $true)][string]$RepoRoot,
        [Parameter(Mandatory = $true)][string]$DestDir,
        [ValidateSet('ZapretRoot', 'DirectBin', 'V1Only', 'SourceOnly')][string]$Layout = 'ZapretRoot'
    )
    [void][IO.Directory]::CreateDirectory($DestDir)
    $srcBin = Join-Path $RepoRoot 'payload\bin'
    if ($Layout -eq 'ZapretRoot') {
        $bin = Join-Path $DestDir 'bin'
        [void][IO.Directory]::CreateDirectory($bin)
        foreach ($f in @('winws2.exe', 'WinDivert64.sys', 'WinDivert.dll', 'cygwin1.dll')) {
            [IO.File]::Copy((Join-Path $srcBin $f), (Join-Path $bin $f), $true)
        }
        Copy-DirectoryExact -SourceDir (Join-Path $RepoRoot 'payload\lua') -DestDir (Join-Path $DestDir 'lua')
        Copy-DirectoryExact -SourceDir (Join-Path $RepoRoot 'payload\profiles') -DestDir (Join-Path $DestDir 'profiles')
    } elseif ($Layout -eq 'DirectBin') {
        foreach ($f in @('winws2.exe', 'WinDivert64.sys', 'WinDivert.dll', 'cygwin1.dll')) {
            [IO.File]::Copy((Join-Path $srcBin $f), (Join-Path $DestDir $f), $true)
        }
    } elseif ($Layout -eq 'V1Only') {
        $bin = Join-Path $DestDir 'bin'
        [void][IO.Directory]::CreateDirectory($bin)
        [IO.File]::WriteAllBytes((Join-Path $bin 'winws.exe'), [byte[]]@(0x4D, 0x5A, 0x90, 0x00))
        [IO.File]::Copy((Join-Path $srcBin 'WinDivert64.sys'), (Join-Path $bin 'WinDivert64.sys'), $true)
    } elseif ($Layout -eq 'SourceOnly') {
        [IO.File]::WriteAllText((Join-Path $DestDir 'README.md'), "Flowseal source snapshot`r`n", [Text.UTF8Encoding]::new($false))
    }
    return $DestDir
}

Describe 'R3: Обновление без VPN (codeload + api) и подкидывание нового zapret' {

    BeforeEach {
        # Только для вымышленного тега локального сервера. Настоящие подписи проверяет Release.Tests.ps1.
        Mock Assert-NetFixReleaseSignature {} -ParameterFilter {
            $Commit -ceq ('b' * 40) -and $Tag -ceq 'v2.3.0' -and $Repo -ceq 'Patobann/NetFix-FriendPack' -and $Bundle.fixtureHash -ceq $SumsSHA
        }
    }

    Context 'Однокликовое обновление NetFix без VPN (Invoke-NoVpnNetFixUpdate)' {

        It 'загружает релиз через codeload.github.com, сверяет SHA256SUMS.txt через api.github.com, не обращается к release-assets и сохраняет настройки' {
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
            $suite = $null
            try {
                [IO.File]::WriteAllText((Join-Path $sb.PackDir 'UPDATE-REPO.txt'), "Patobann/NetFix-FriendPack`r`n", [Text.UTF8Encoding]::new($false))
                $pack = New-MockNetFixPackArchive -RepoRoot $repoRoot -WorkDir $sb.WorkDir -TagVersion '2.3.0' -ScriptVersion '2.3.0'
                $suite = Start-MockGitHubServerSuite -Tag 'v2.3.0' -ZipPath $pack.ZipPath -SumsText $pack.SumsText

                $ctx = New-TestNetFixContext -Sandbox $sb -EndpointConfig $suite.EndpointConfig
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
                $oldRunId = $ctx.State.Id

                # Пользовательские настройки перед обновлением
                [void](Add-DomainToUserList -ListFileName 'list-general-user.txt' -Domain 'custom-site.org' -Context $ctx)
                [void](Add-DomainToUserList -ListFileName 'list-exclude-user.txt' -Domain 'bank-local.ru' -Context $ctx)
                [IO.File]::WriteAllText((Get-AutoHostlistPath -Context $ctx), "auto-detected.org`r`n", [Text.UTF8Encoding]::new($false))
                Set-DiscordUdpTemplate -TemplateKey 'bin\quic_initial_rutube_ru.bin' -NoConfirm -Context $ctx
                Set-NetFixBrowser -Browser 'Chrome' -Mode 'automatic' -Resolver 'https://dns.google/dns-query' -SkipConfirm -SkipProbe -Context $ctx

                $res = Invoke-NoVpnNetFixUpdate -Context $ctx -NoConfirm -ApplyInSandbox
                $res.Ok | Should Be $true
                Assert-MockCalled Assert-NetFixReleaseSignature -Times 1 -Exactly -Scope It
                $res.Mode | Should Be 'AppliedInSandbox'
                $res.Version | Should Be ([version]'2.3.0')
                $res.RunId | Should Not Be $oldRunId

                $suite.Api.HitCount() | Should BeGreaterThan 1
                $suite.Codeload.HitCount() | Should Be 1
                $suite.ReleaseAssetsTrap.HitCount() | Should Be 0

                $ctx.State.AppVersion | Should Be '2.3.0'
                $ctx.State.Phase | Should Be 'Active'
                $ctx.State.Profile | Should Be 'ALT2'
                (@(Read-UserList -ListFileName 'list-general-user.txt' -Context $ctx) -contains 'custom-site.org') | Should Be $true
                (@(Read-UserList -ListFileName 'list-exclude-user.txt' -Context $ctx) -contains 'bank-local.ru') | Should Be $true
                (@(Get-AutoHostlistDomains -Context $ctx) -contains 'auto-detected.org') | Should Be $true
                (Get-ActiveDiscordUdpTemplate -Context $ctx).Key | Should Be 'bin\quic_initial_rutube_ru.bin'
                @($ctx.State.Policies | Where-Object { $_.Browser -eq 'Chrome' }).Count | Should Be 1

                $svc = $ctx.ServiceRunner.GetService($ctx.ServiceName)
                $svc.Status | Should Be 'Running'
                $svc.Mode | Should Be 'auto'
            } finally {
                if ($suite) { $suite.Stop() }
                $sb.Dispose()
            }
        }

        It 'отклоняет подменённый файл, лишний файл, отсутствующий файл, несоответствие версии и недействительную подпись без изменения активной службы' {
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
            try {
                [IO.File]::WriteAllText((Join-Path $sb.PackDir 'UPDATE-REPO.txt'), "Patobann/NetFix-FriendPack`r`n", [Text.UTF8Encoding]::new($false))
                $ctx = New-TestNetFixContext -Sandbox $sb
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
                $origId = $ctx.State.Id
                $origVer = $ctx.State.AppVersion
                $origImage = ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Image

                # 1. Подмена содержимого файла после расчёта SHA256SUMS.txt
                $tampered = New-MockNetFixPackArchive -RepoRoot $repoRoot -WorkDir $sb.WorkDir -TagVersion '2.3.0' -ScriptVersion '2.3.0' -MutateAfterSums {
                    param($dir)
                    [IO.File]::AppendAllText((Join-Path $dir 'README.txt'), "`r`nTAMPERED", [Text.UTF8Encoding]::new($true))
                }
                $s1 = Start-MockGitHubServerSuite -Tag 'v2.3.0' -ZipPath $tampered.ZipPath -SumsText $tampered.SumsText
                try {
                    $ctx.EndpointConfig = $s1.EndpointConfig
                    { Invoke-NoVpnNetFixUpdate -Context $ctx -NoConfirm -ApplyInSandbox } | Should Throw
                    $s1.Codeload.HitCount() | Should Be 1
                } finally { $s1.Stop() }

                # 2. Лишний непроверенный файл в архиве
                $extra = New-MockNetFixPackArchive -RepoRoot $repoRoot -WorkDir $sb.WorkDir -TagVersion '2.3.0' -ScriptVersion '2.3.0' -MutateAfterSums {
                    param($dir)
                    [IO.File]::WriteAllText((Join-Path $dir 'scripts\evil.ps1'), "Write-Host 'bad'", [Text.UTF8Encoding]::new($true))
                }
                $s2 = Start-MockGitHubServerSuite -Tag 'v2.3.0' -ZipPath $extra.ZipPath -SumsText $extra.SumsText
                try {
                    $ctx.EndpointConfig = $s2.EndpointConfig
                    { Invoke-NoVpnNetFixUpdate -Context $ctx -NoConfirm -ApplyInSandbox } | Should Throw
                    $s2.Codeload.HitCount() | Should Be 1
                } finally { $s2.Stop() }

                # 3. Файл, заявленный в SHA256SUMS.txt, удалён из архива
                $missing = New-MockNetFixPackArchive -RepoRoot $repoRoot -WorkDir $sb.WorkDir -TagVersion '2.3.0' -ScriptVersion '2.3.0' -MutateAfterSums {
                    param($dir)
                    [IO.File]::Delete((Join-Path $dir 'README.txt'))
                }
                $s3 = Start-MockGitHubServerSuite -Tag 'v2.3.0' -ZipPath $missing.ZipPath -SumsText $missing.SumsText
                try {
                    $ctx.EndpointConfig = $s3.EndpointConfig
                    { Invoke-NoVpnNetFixUpdate -Context $ctx -NoConfirm -ApplyInSandbox } | Should Throw
                    $s3.Codeload.HitCount() | Should Be 1
                } finally { $s3.Stop() }

                # 4. Несовпадение версии в scripts/NetFix.ps1 (2.1.9 вместо 2.3.0)
                $badVer = New-MockNetFixPackArchive -RepoRoot $repoRoot -WorkDir $sb.WorkDir -TagVersion '2.3.0' -ScriptVersion '2.1.9'
                $s4 = Start-MockGitHubServerSuite -Tag 'v2.3.0' -ZipPath $badVer.ZipPath -SumsText $badVer.SumsText
                try {
                    $ctx.EndpointConfig = $s4.EndpointConfig
                    { Invoke-NoVpnNetFixUpdate -Context $ctx -NoConfirm -ApplyInSandbox } | Should Throw
                    $s4.Codeload.HitCount() | Should Be 1
                } finally { $s4.Stop() }

                # 5. Недействительная подпись драйвера WinDivert64.sys
                $goodPack = New-MockNetFixPackArchive -RepoRoot $repoRoot -WorkDir $sb.WorkDir -TagVersion '2.3.0' -ScriptVersion '2.3.0'
                $s5 = Start-MockGitHubServerSuite -Tag 'v2.3.0' -ZipPath $goodPack.ZipPath -SumsText $goodPack.SumsText
                try {
                    $ctx.EndpointConfig = $s5.EndpointConfig
                    $ctx.SignatureVerifier = { param($p) [pscustomobject]@{ Valid = $false; Status = 'HashMismatch' } }
                    { Invoke-NoVpnNetFixUpdate -Context $ctx -NoConfirm -ApplyInSandbox } | Should Throw
                    $s5.Codeload.HitCount() | Should Be 1
                } finally {
                    $s5.Stop()
                }

                # Активная установка осталась нетронутой
                $ctx.State.Id | Should Be $origId
                $ctx.State.AppVersion | Should Be $origVer
                $ctx.State.Phase | Should Be 'Active'
                ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Image | Should Be $origImage
                ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Status | Should Be 'Running'
            } finally {
                $sb.Dispose()
            }
        }
    }

    Context 'Загрузка upstream Flowseal (Get-FlowsealUpstreamRelease)' {

        It 'отклоняет исходный архив без winws2.exe (или с winws.exe v1) с понятной русской диагностикой и принимает валидный zapret2' {
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                # 1. Codeload с winws.exe (v1) -> отказ, 0 обращений к release-assets
                $v1Dir = New-MockZapretEngineDir -RepoRoot $repoRoot -DestDir (Join-Path $sb.WorkDir 'fs-v1') -Layout 'V1Only'
                $v1Zip = New-TestZipFromDirectory -SourceDir $v1Dir -ZipPath (Join-Path $sb.WorkDir 'fs-v1.zip')
                $sV1 = Start-MockGitHubServerSuite -FlowsealTag '1.9.5' -FlowsealZipPath $v1Zip
                try {
                    $ctx = New-TestNetFixContext -Sandbox $sb -EndpointConfig $sV1.EndpointConfig
                    $threw = $false
                    try {
                        [void](Get-FlowsealUpstreamRelease -Context $ctx)
                    } catch {
                        $threw = $true
                        $_.Exception.Message | Should Match 'winws\.exe|winws2\.exe'
                    }
                    $threw | Should Be $true
                    $sV1.ReleaseAssetsTrap.HitCount() | Should Be 0
                } finally { $sV1.Stop() }

                # 2. Codeload с winws2.exe + подписанным WinDivert64.sys -> успех
                $v2Dir = New-MockZapretEngineDir -RepoRoot $repoRoot -DestDir (Join-Path $sb.WorkDir 'fs-v2') -Layout 'ZapretRoot'
                $v2Zip = New-TestZipFromDirectory -SourceDir $v2Dir -ZipPath (Join-Path $sb.WorkDir 'fs-v2.zip')
                $sV2 = Start-MockGitHubServerSuite -FlowsealTag '1.9.6' -FlowsealZipPath $v2Zip
                try {
                    $ctx = New-TestNetFixContext -Sandbox $sb -EndpointConfig $sV2.EndpointConfig
                    $fsRes = Get-FlowsealUpstreamRelease -Context $ctx
                    $fsRes.Ok | Should Be $true
                    $fsRes.Source | Should Be 'codeload'
                    $fsRes.HasWinws2 | Should Be $true
                    $fsRes.CandidateDir | Should Exist
                    $sV2.ReleaseAssetsTrap.HitCount() | Should Be 0
                } finally { $sV2.Stop() }

                # 3. Fallback на release asset с проверкой SHA-256 digest (и отказ при подмене digest)
                $srcDir = New-MockZapretEngineDir -RepoRoot $repoRoot -DestDir (Join-Path $sb.WorkDir 'fs-src') -Layout 'SourceOnly'
                $srcZip = New-TestZipFromDirectory -SourceDir $srcDir -ZipPath (Join-Path $sb.WorkDir 'fs-src.zip')
                $assetHash = (Get-FileHash -LiteralPath $v2Zip -Algorithm SHA256).Hash.ToLowerInvariant()
                $sFb = Start-MockGitHubServerSuite -FlowsealTag '1.9.7' -FlowsealZipPath $srcZip -FlowsealAssetDigest "sha256:$assetHash"
                try {
                    $assetBytes = [IO.File]::ReadAllBytes($v2Zip)
                    $sFb.ReleaseAssetsTrap.Stop()
                    $sFb.ReleaseAssetsTrap = Start-MockTcpHttpServer -Routes @{
                        '/Flowseal/zapret-discord-youtube/releases/download/1.9.7/zapret-discord-youtube-1.9.7.zip' = @{
                            StatusCode  = 200
                            ContentType = 'application/zip'
                            BodyBytes   = $assetBytes
                        }
                    }
                    # Перепривяжем browser_download_url в Api к новому порту ReleaseAssetsTrap
                    $sFb.Api.Stop()
                    $fbPayload = ([ordered]@{
                        tag_name   = '1.9.7'
                        name       = 'zapret-discord-youtube 1.9.7'
                        draft      = $false
                        prerelease = $false
                        assets     = @(
                            @{
                                name                 = 'zapret-discord-youtube-1.9.7.zip'
                                browser_download_url = "$($sFb.ReleaseAssetsTrap.BaseUrl)/Flowseal/zapret-discord-youtube/releases/download/1.9.7/zapret-discord-youtube-1.9.7.zip"
                                size                 = $assetBytes.Length
                                digest               = "sha256:$assetHash"
                            }
                        )
                    } | ConvertTo-Json -Depth 6)
                    $sFb.Api = Start-MockTcpHttpServer -Routes @{
                        'GET /repos/Flowseal/zapret-discord-youtube/releases/latest' = @{ StatusCode = 200; ContentType = 'application/json'; BodyText = $fbPayload }
                    }
                    $epFb = New-MockEndpointConfig `
                        -GitHubApiBase $sFb.Api.BaseUrl `
                        -GitHubCodeloadBase $sFb.Codeload.BaseUrl `
                        -GitHubWebBase $sFb.Web.BaseUrl `
                        -FlowsealRepo 'Flowseal/zapret-discord-youtube' `
                        -AllowTestLoopbackHttp $true `
                        -StrictGitHubHosts $false
                    $ctxFb = New-TestNetFixContext -Sandbox $sb -EndpointConfig $epFb
                    $fbRes = Get-FlowsealUpstreamRelease -Context $ctxFb -AllowReleaseAssetFallback
                    $fbRes.Ok | Should Be $true
                    $fbRes.Source | Should Be 'release-asset'
                    $fbRes.SHA | Should Be $assetHash

                    # Подмена digest в ответе API должна отклоняться
                    $badDigestPayload = $fbPayload.Replace($assetHash, ('0' * 64))
                    $sFb.Api.Stop()
                    $sFb.Api = Start-MockTcpHttpServer -Routes @{
                        'GET /repos/Flowseal/zapret-discord-youtube/releases/latest' = @{ StatusCode = 200; ContentType = 'application/json'; BodyText = $badDigestPayload }
                    }
                    $epFb.GitHubApiBase = $sFb.Api.BaseUrl
                    { Get-FlowsealUpstreamRelease -Context $ctxFb -AllowReleaseAssetFallback } | Should Throw
                } finally { $sFb.Stop() }
            } finally {
                $sb.Dispose()
            }
        }
    }

    Context 'Подкидывание нового zapret (Import-ZapretCandidate, Switch-ZapretEngineWithTest, Confirm/Restore/Repair)' {

        It 'поддерживает все форматы входа (релиз, .zip, папка ZapretRoot и прямая папка bin\) и отклоняет winws.exe-only' {
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
            try {
                [IO.File]::WriteAllText((Join-Path $sb.PackDir 'UPDATE-REPO.txt'), "Patobann/NetFix-FriendPack`r`n", [Text.UTF8Encoding]::new($false))
                $pack = New-MockNetFixPackArchive -RepoRoot $repoRoot -WorkDir $sb.WorkDir -TagVersion '2.3.0' -ScriptVersion '2.3.0'
                $suite = Start-MockGitHubServerSuite -Tag 'v2.3.0' -ZipPath $pack.ZipPath -SumsText $pack.SumsText
                try {
                    $ctx = New-TestNetFixContext -Sandbox $sb -EndpointConfig $suite.EndpointConfig

                    # (a) Загруженный релиз NetFix
                    $cRel = Import-ZapretCandidate -Context $ctx -SourceKind 'NetFixRelease'
                    Assert-MockCalled Assert-NetFixReleaseSignature -Times 1 -Exactly -Scope It
                    $cRel.Layout | Should Be 'NetFixPack'
                    $cRel.EngineVersion | Should Be '2.3.0'

                    # (b) Локальный ZIP с bin\winws2.exe
                    $zapRoot = New-MockZapretEngineDir -RepoRoot $repoRoot -DestDir (Join-Path $sb.WorkDir 'zap-root') -Layout 'ZapretRoot'
                    $zapZip = New-TestZipFromDirectory -SourceDir $zapRoot -ZipPath (Join-Path $sb.WorkDir 'zap-root.zip') -IncludeBaseDirectory
                    $cZip = Import-ZapretCandidate -Context $ctx -SourcePath $zapZip -SourceKind 'Auto'
                    $cZip.Layout | Should Be 'ZapretRoot'
                    $cZip.SourceKind | Should Be 'Zip'

                    # (c1) Локальная папка ZapretRoot (bin\winws2.exe)
                    $cFolder = Import-ZapretCandidate -Context $ctx -SourcePath $zapRoot -SourceKind 'Folder'
                    $cFolder.Layout | Should Be 'ZapretRoot'

                    # (c2) Прямая папка bin\ (winws2.exe в корне выбранной папки)
                    $directBin = New-MockZapretEngineDir -RepoRoot $repoRoot -DestDir (Join-Path $sb.WorkDir 'direct-bin') -Layout 'DirectBin'
                    $cBin = Import-ZapretCandidate -Context $ctx -SourcePath $directBin -SourceKind 'Folder'
                    $cBin.Layout | Should Be 'DirectBin'

                    # Отказ на winws.exe (v1)
                    $v1Dir = New-MockZapretEngineDir -RepoRoot $repoRoot -DestDir (Join-Path $sb.WorkDir 'v1-dir') -Layout 'V1Only'
                    { Import-ZapretCandidate -Context $ctx -SourcePath $v1Dir -SourceKind 'Folder' } | Should Throw

                    # Если служба не установлена -> StagedPreInstall
                    $pre = Switch-ZapretEngineWithTest -Context $ctx -Candidate $cFolder -SkipDiagnostics
                    $pre.Mode | Should Be 'StagedPreInstall'
                    $pre.ReadyToInstall | Should Be $true
                    (Join-Path $pre.StagedDir 'engine-manifest.json') | Should Exist
                } finally {
                    $suite.Stop()
                }
            } finally {
                $sb.Dispose()
            }
        }

        It 'переключает движок с тестами До/После, поддерживает Confirm, Restore, автооткат при сбое запуска и Repair-PendingUpdate' {
            $httpSrv = Start-MockTcpHttpServer -Routes @{
                'GET /dns-query' = @{ Mode = 'Doh'; AnswerIp = '93.184.216.34' }
                'GET /ok40k'     = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
                'GET /workshop/' = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
            }
            $dnsSrv = Start-MockDnsUdpServer -Mode 'Success'
            $stunSrv = Start-MockStunServer -Mode 'Success'
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
                $origRunId = $ctx.State.Id

                $candDir = New-MockZapretEngineDir -RepoRoot $repoRoot -DestDir (Join-Path $sb.WorkDir 'cand-folder') -Layout 'ZapretRoot'
                $cand = Import-ZapretCandidate -Context $ctx -SourcePath $candDir -SourceKind 'Folder'

                $batchOpts = @{
                    DohUrls             = @("$($httpSrv.BaseUrl)/dns-query")
                    UdpServers          = @($dnsSrv.EndPoint)
                    HttpsTargets        = @("$($httpSrv.BaseUrl)/ok40k")
                    WorkshopUriOverride = "$($httpSrv.BaseUrl)/workshop/"
                    StunHost            = '127.0.0.1'
                    StunPort            = $stunSrv.Port
                }

                # 1. Пробный запуск нового движка + диагностика До/После + ручной откат
                $sw1 = Switch-ZapretEngineWithTest -Context $ctx -Candidate $cand -BatchOptions $batchOpts
                $sw1.Mode | Should Be 'ActiveTrial'
                $sw1.Status | Should Be 'PendingConfirmation'
                $sw1.OldRunId | Should Be $origRunId
                $sw1.NewRunId | Should Not Be $origRunId
                $sw1.BeforeBatch.Summary.PassedCount | Should Be 5
                $sw1.AfterBatch.Summary.PassedCount | Should Be 5
                $sw1.Comparison.Summary.Total | Should Be 5

                $newRunDir1 = Join-Path $sb.EngineRoot ("runs\$($sw1.NewRunId)")
                (Join-Path $newRunDir1 'engine-manifest.json') | Should Exist
                $ctx.State.Phase | Should Be 'Updating'
                $ctx.State.PendingRunId | Should Be $sw1.NewRunId
                $ctx.State.EngineRollback.PreviousRunId | Should Be $origRunId

                $rst = Restore-PreviousZapretEngine -Context $ctx
                $rst.Ok | Should Be $true
                $rst.Status | Should Be 'Restored'
                $rst.RunId | Should Be $origRunId
                $ctx.State.Id | Should Be $origRunId
                $ctx.State.Phase | Should Be 'Active'
                $ctx.State.PendingRunId | Should BeNullOrEmpty
                $ctx.State.EngineRollback | Should BeNullOrEmpty
                (Test-Path -LiteralPath $newRunDir1) | Should Be $false

                # 2. Повторное переключение и подтверждение (Confirm-ZapretEngine)
                $sw2 = Switch-ZapretEngineWithTest -Context $ctx -Candidate $cand -SkipDiagnostics
                $conf = Confirm-ZapretEngine -Context $ctx
                $conf.Ok | Should Be $true
                $conf.Status | Should Be 'Confirmed'
                $conf.RunId | Should Be $sw2.NewRunId
                $ctx.State.Id | Should Be $sw2.NewRunId
                $ctx.State.Phase | Should Be 'Active'
                ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Mode | Should Be 'auto'
                (Test-Path -LiteralPath (Join-Path $sb.EngineRoot "runs\$origRunId")) | Should Be $false

                # 2a. Регрессия: изменяемый autohostlist.txt не блокируется engine-manifest.json после Confirm-ZapretEngine
                $manifestObj = [IO.File]::ReadAllText((Join-Path $ctx.RunDir 'engine-manifest.json'), [Text.UTF8Encoding]::new($false)) | ConvertFrom-Json
                ($manifestObj.PSObject.Properties.Name -contains 'lists\autohostlist.txt') | Should Be $false
                [void](Add-DomainToUserList -ListFileName 'autohostlist.txt' -Domain 'dynamic-blocked.org' -Context $ctx)
                Test-Engine -Context $ctx
                Clear-AutoHostlist -Context $ctx
                Test-Engine -Context $ctx
                Switch-Profile -Name 'General' -AutoAccept -Context $ctx
                $ctx.State.Profile | Should Be 'General'
                Switch-Profile -Name 'ALT2' -AutoAccept -Context $ctx
                $ctx.State.Profile | Should Be 'ALT2'

                # 3. Автооткат при сбое старта нового движка (FailStartCount = 1)
                $activeBeforeFail = $ctx.State.Id
                $ctx.ServiceRunner.Faults.FailStartCount = 1
                { Switch-ZapretEngineWithTest -Context $ctx -Candidate $cand -SkipDiagnostics } | Should Throw
                $ctx.State.Id | Should Be $activeBeforeFail
                $ctx.State.Phase | Should Be 'Active'
                ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Status | Should Be 'Running'

                # 4. Восстановление после сбоя (crash recovery) через Repair-PendingUpdate
                $sw3 = Switch-ZapretEngineWithTest -Context $ctx -Candidate $cand -SkipDiagnostics
                $sw3.Status | Should Be 'PendingConfirmation'
                $ctx.State.Phase | Should Be 'Updating'
                Repair-PendingUpdate -Context $ctx
                $ctx.State.Phase | Should Be 'Active'
                $ctx.State.Id | Should Be $activeBeforeFail
                $ctx.State.PendingRunId | Should BeNullOrEmpty
                $ctx.State.EngineRollback | Should BeNullOrEmpty
                ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Status | Should Be 'Running'
                ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Mode | Should Be 'auto'

                # 5. Регрессия: очистка временной папки staging-zapret-* после Switch-ZapretEngineWithTest из .zip
                $zipCandPath = New-TestZipFromDirectory -SourceDir $candDir -ZipPath (Join-Path $sb.WorkDir 'cand-cleanup.zip') -IncludeBaseDirectory
                $zipCand = Import-ZapretCandidate -Context $ctx -SourcePath $zipCandPath -SourceKind 'Zip'
                $zipCand.FilesToClean.Count | Should BeGreaterThan 0
                $zipCand.FilesToClean[0] | Should Exist
                $sw4 = Switch-ZapretEngineWithTest -Context $ctx -Candidate $zipCand -SkipDiagnostics
                foreach ($cleanP in @($zipCand.FilesToClean)) {
                    (Test-Path -LiteralPath $cleanP) | Should Be $false
                }
                @(Get-ChildItem -LiteralPath $sb.InstallDir -Directory -Filter 'staging-zapret-*' -ErrorAction SilentlyContinue).Count | Should Be 0
                [void](Confirm-ZapretEngine -Context $ctx)
                $ctx.State.Id | Should Be $sw4.NewRunId
                $ctx.State.Phase | Should Be 'Active'
            } finally {
                $httpSrv.Stop()
                $dnsSrv.Stop()
                $stunSrv.Stop()
                $sb.Dispose()
            }
        }
    }
}

Describe 'Архивы и состав пакета NetFix' {
    It 'отвергает сегменты пути и ссылки с учётными данными до обращения к сети, не копирует их в ошибку' {
        $sb = New-NetFixTestSandbox
        try {
            $ctx = New-TestNetFixContext $sb
            $calls = @{ Count = 0 }
            function Invoke-GitHubDownload { $calls.Count++; throw 'Неожиданный сетевой запрос' }
            Parse-UpdateRepoText "# source`nhttps://github.com/owner/example.git" | Should Be 'owner/example'
            foreach ($value in @('../repo','owner/..','./repo','owner/.','https://user:example-key@github.com/owner/repo')) {
                foreach ($check in @({ Parse-UpdateRepoText $value }, { Get-NetFixUpdateInfo -Context $ctx -Repo $value })) {
                    $message = ''
                    try { & $check } catch { $message = $_.Exception.Message }
                    $message | Should Match 'Неверный формат'
                    $message | Should Not Match 'example-key'
                }
            }
            $calls.Count | Should Be 0
        } finally { $sb.Dispose() }
    }

    It 'после прерванной распаковки удаляет только файлы, созданные при чтении ZIP' {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $sb = New-NetFixTestSandbox
        try {
            $zip = Join-Path $sb.WorkDir 'partial.zip'
            $archive = [IO.Compression.ZipFile]::Open($zip, 'Create')
            try {
                [void]$archive.CreateEntry('folder/sub/file.txt')
                [void]$archive.CreateEntry('stop.txt')
            } finally { $archive.Dispose() }
            $dest = Join-Path $sb.WorkDir 'unpack'
            [void][IO.Directory]::CreateDirectory($dest)
            $foreign = Join-Path $dest 'folder\other.txt'
            $validate = (Get-Command Assert-NetFixRelativePath).ScriptBlock
            function Assert-NetFixRelativePath {
                param([string]$Path)
                & $validate $Path
                if ($Path -eq 'stop.txt') {
                    [IO.File]::WriteAllText($foreign, 'keep')
                    throw 'Намеренный сбой распаковки'
                }
            }
            { Expand-VerifiedZip -ZipPath $zip -DestDir $dest 3>$null } | Should Throw
            [IO.File]::ReadAllText($foreign) | Should Be 'keep'
            (Join-Path $dest 'folder\sub') | Should Not Exist
        } finally { $sb.Dispose() }
    }

    It 'отбрасывает выход за корень, служебные имена Windows, потоки данных и дубли' {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $sb = New-NetFixTestSandbox
        try {
            foreach ($bad in @('../outside','x/../outside','x./bad','CON.txt','out:stream','OK.TXT','a//b','x /file')) {
                $zip = Join-Path $sb.WorkDir ([guid]::NewGuid().ToString('N') + '.zip')
                $archive = [IO.Compression.ZipFile]::Open($zip, 'Create')
                try {
                    [void]$archive.CreateEntry('ok.txt')
                    [void]$archive.CreateEntry($bad)
                } finally { $archive.Dispose() }
                $dest = Join-Path $sb.WorkDir 'unpack'
                { Expand-VerifiedZip -ZipPath $zip -DestDir $dest } | Should Throw
                (Join-Path $sb.WorkDir 'outside') | Should Not Exist
                $dest | Should Not Exist
            }
        } finally { $sb.Dispose() }
    }

    It 'принимает дерево исходников тега, не переносит файлы разработки и запрещает заранее созданный _pack' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts -CopyLaunchers
        try {
            $ctx = New-TestNetFixContext $sb
            foreach ($dir in @('tests','tools','.github')) {
                Copy-DirectoryExact -SourceDir (Join-Path $repoRoot $dir) -DestDir (Join-Path $sb.PackDir $dir)
            }
            foreach ($file in @('README.md','.gitignore','.gitattributes')) {
                [IO.File]::Copy((Join-Path $repoRoot $file), (Join-Path $sb.PackDir $file))
            }
            $params = @{
                StageDir=$sb.PackDir; ExpectedVersion=[version]$ctx.AppVersion; Context=$ctx
                ApiSums=[pscustomobject]@{ SHA=Get-FileSha256 (Join-Path $sb.PackDir 'SHA256SUMS.txt') }
            }
            $clean = Test-UpdaterExtractedNetFixPack @params
            (Join-Path $clean 'tests') | Should Not Exist
            (Join-Path $clean 'scripts\NetFix.Core.ps1') | Should Exist
            (Join-Path $clean 'PILOT-RU.md') | Should Exist
            { Test-UpdaterExtractedNetFixPack @params } | Should Throw
        } finally { $sb.Dispose() }
    }
}
