#requires -Version 5.1

$testsDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $testsDir

if (-not (Get-Command New-NetFixTestSandbox -ErrorAction SilentlyContinue)) {
    . (Join-Path $testsDir 'TestHelpers.ps1')
}
. (Join-Path $repoRoot 'scripts\NetFix.Core.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Diagnostics.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Updater.ps1')

Describe 'R1 + R4: Кодировка, профили, списки, жизненный цикл службы, DoH, GUI и сборка релиза' {

    Context 'Кодировка, CRLF, AST, контракты .bat и правила безопасности R4' {

        It 'проверяет UTF-8 BOM, CRLF, чистый AST и отсутствие запрещённых конструкций во всех .ps1 и .bat' {
            foreach ($dirName in @('scripts', 'tools', 'tests')) {
                $dir = Join-Path $repoRoot $dirName
                [IO.Directory]::Exists($dir) | Should Be $true
                $psFiles = @(Get-ChildItem -LiteralPath $dir -Filter '*.ps1' -File | Sort-Object Name)
                ($psFiles.Count -gt 0) | Should Be $true
                foreach ($f in $psFiles) {
                    $needCyr = ($dirName -eq 'scripts' -or $f.Name -like '*.Tests.ps1')
                    $res = Test-FileEncodingAndAst -Path $f.FullName -Kind 'PS1' -RequireCyrillic:$needCyr -CheckSafetyRules
                    if (-not $res.Ok) {
                        throw ($res.Errors -join '; ')
                    }
                    $res.Ok | Should Be $true
                }
            }

            $batFiles = @(Get-ChildItem -LiteralPath $repoRoot -Filter '*.bat' -File | Sort-Object Name)
            ($batFiles.Count -ge 7) | Should Be $true
            foreach ($bat in $batFiles) {
                $res = Test-FileEncodingAndAst -Path $bat.FullName -Kind 'BAT' -CheckSafetyRules
                if (-not $res.Ok) {
                    throw ($res.Errors -join '; ')
                }
                $res.Ok | Should Be $true

                $reqHeader = ($bat.Name -ieq 'START.bat')
                $reqChcp = ($bat.Name -in @('START.bat', 'GUI.bat'))
                $cRes = Test-BatLauncherContract -Path $bat.FullName -RequireTitleVersion -RequireHeaderVersion:$reqHeader -RequireChcp65001:$reqChcp
                if (-not $cRes.Ok) {
                    throw ($cRes.Errors -join '; ')
                }
                $cRes.Ok | Should Be $true
            }
        }
    }

    Context 'Загрузка 27 профилей, 12 списков и генерация аргументов Get-ProfileArgs' {

        It 'загружает все 27 профилей из payload/profiles с порядком Hybrid, ALT2, General и все 12 списков из payload/lists' {
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $profiles = @(Get-AvailableProfiles -Context $ctx)
                $profiles.Count | Should Be 27
                $profiles[0] | Should Be 'Hybrid'
                $profiles[1] | Should Be 'ALT2'
                $profiles[2] | Should Be 'General'

                $expectedLists = @(
                    'list-general.txt', 'list-google.txt', 'list-exclude.txt',
                    'ipset-all.txt', 'ipset-exclude.txt',
                    'list-general-user.txt', 'list-custom-user.txt',
                    'list-exclude-user.txt', 'ipset-exclude-user.txt',
                    'managed-web.txt', 'managed-direct.txt', 'managed-direct-ip.txt'
                )
                foreach ($lst in $expectedLists) {
                    (Join-Path $sb.PackDir "payload\lists\$lst") | Should Exist
                }

                # Проверка Get-ProfileArgs с autohostlist=$false и autohostlist=$true
                $argsOff = Get-ProfileArgs -Name 'ALT2' -AutoHostlist $false -Context $ctx
                $argsOff | Should Match '^--chdir="[^"]+"'
                $argsOff | Should Not Match '"\.\./'
                $argsOff | Should Not Match '--hostlist-auto='

                $argsOn = Get-ProfileArgs -Name 'ALT2' -AutoHostlist $true -Context $ctx
                $argsOn | Should Match '--wf-tcp-in=80,443'
                $argsOn | Should Match '--wf-udp-in=443'
                $tlsMatches = [regex]::Matches($argsOn, '--hostlist-auto="lists/autohostlist\.txt"')
                $tlsMatches.Count | Should Be 2
            } finally {
                $sb.Dispose()
            }
        }
    }

    Context 'Изолированный жизненный цикл службы, списков, Discord UDP, DoH и аварийного восстановления' {

        It 'проходит полный цикл Install -> Status -> Switch-Profile -> AutoHostlist -> Списки -> Discord UDP -> DoH -> Restore в песочнице' {
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts -CopyLaunchers
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb

                # 0. До установки
                $st0 = Get-NetFixStatus -Context $ctx
                $st0.InstallStatus | Should Be 'NotInstalled'
                $st0.ServiceStatus | Should Be 'Absent'

                # 1. Установка в песочнице
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2' -AutoHostlist $true
                $st1 = Get-NetFixStatus -Context $ctx
                $st1.InstallStatus | Should Be 'Running'
                $st1.ServiceStatus | Should Be 'Running'
                $st1.ServiceMode | Should Be 'auto'
                $st1.Profile | Should Be 'ALT2'
                $st1.AutoHostlist | Should Be $true

                # 2. Переключение профиля
                Switch-Profile -Name 'General' -AutoAccept -Context $ctx
                $ctx.State.Profile | Should Be 'General'
                $ctx.State.PreviousProfile | Should Be 'ALT2'
                $activeArgs = [IO.File]::ReadAllText((Get-ActiveArgsPath -Context $ctx), [Text.UTF8Encoding]::new($false))
                $activeArgs | Should Match '--hostlist-auto="lists/autohostlist\.txt"'

                # 3. Переключение autohostlist OFF -> ON
                Set-AutoHostlist -Enabled $false -Context $ctx
                $ctx.State.AutoHostlist | Should Be $false
                ([IO.File]::ReadAllText((Get-ActiveArgsPath -Context $ctx), [Text.UTF8Encoding]::new($false))) | Should Not Match '--hostlist-auto='

                Set-AutoHostlist -Enabled $true -Context $ctx
                $ctx.State.AutoHostlist | Should Be $true
                ([IO.File]::ReadAllText((Get-ActiveArgsPath -Context $ctx), [Text.UTF8Encoding]::new($false))) | Should Match '--hostlist-auto='

                # 4. Управление пользовательскими списками и autohostlist
                $added = Add-DomainToUserList -ListFileName 'list-general-user.txt' -Domain 'custom-app.org' -Context $ctx
                $added | Should Be $true
                (@(Read-UserList -ListFileName 'list-general-user.txt' -Context $ctx) -contains 'custom-app.org') | Should Be $true
                $savedCount = Save-UserList -ListFileName 'list-custom-user.txt' -Lines @('media-cdn.org', 'api.example.org') -Context $ctx
                $savedCount | Should Be 2
                (@(Read-UserList -ListFileName 'list-custom-user.txt' -Context $ctx) -contains 'media-cdn.org') | Should Be $true
                # Регрессия: пустой Save-UserList сохраняет непустой маркер, Test-Engine проходит, Read-UserList возвращает @()
                $emptySaved = Save-UserList -ListFileName 'list-custom-user.txt' -Lines @() -Context $ctx
                $emptySaved | Should Be 0
                (Get-Item -LiteralPath (Join-Path $ctx.RunDir 'lists\list-custom-user.txt')).Length | Should BeGreaterThan 0
                Test-Engine -Context $ctx
                (@(Read-UserList -ListFileName 'list-custom-user.txt' -Context $ctx)).Count | Should Be 0
                { Save-UserList -ListFileName 'list-general.txt' -Lines @('blocked.org') -Context $ctx } | Should Throw

                [IO.File]::WriteAllText((Get-AutoHostlistPath -Context $ctx), "bad-site.org`r`nkeep-site.org`r`n", [Text.UTF8Encoding]::new($false))
                (@(Get-AutoHostlistDomains -Context $ctx)).Count | Should Be 2
                Remove-DomainFromAutoHostlist -Domain 'bad-site.org' -AddToExclude -Context $ctx
                (@(Get-AutoHostlistDomains -Context $ctx) -contains 'bad-site.org') | Should Be $false
                (@(Read-UserList -ListFileName 'list-exclude-user.txt' -Context $ctx) -contains 'bad-site.org') | Should Be $true
                Clear-AutoHostlist -Context $ctx
                (@(Get-AutoHostlistDomains -Context $ctx)).Count | Should Be 0

                # 5. Шаблоны голоса Discord UDP (13 шт.)
                $tpls = @(Get-DiscordUdpTemplates -Context $ctx)
                $tpls.Count | Should Be 13
                Set-DiscordUdpTemplate -TemplateKey 'bin\quic_initial_rutube_ru.bin' -NoConfirm -Context $ctx
                (Get-ActiveDiscordUdpTemplate -Context $ctx).Key | Should Be 'bin\quic_initial_rutube_ru.bin'
                Set-DiscordUdpTemplate -TemplateKey 'bin\quic_initial_steamcommunity_com.bin' -NoConfirm -Context $ctx
                (Get-ActiveDiscordUdpTemplate -Context $ctx).Key | Should Be 'bin\quic_initial_steamcommunity_com.bin'

                # 6. DoH политики браузеров (Google, Cloudflare, Quad9; automatic & secure; Chrome & Firefox; Undo)
                Set-NetFixBrowser -Browser 'Chrome' -Mode 'automatic' -Resolver 'https://dns.google/dns-query' -SkipConfirm -SkipProbe -Context $ctx
                ($ctx.PolicyStore.ReadValue('Chrome', 'DnsOverHttpsMode')).Value | Should Be 'automatic'
                ($ctx.PolicyStore.ReadValue('Chrome', 'DnsOverHttpsTemplates')).Value | Should Be 'https://dns.google/dns-query{?dns}'

                Set-NetFixBrowser -Browser 'Firefox' -Mode 'secure' -Resolver 'https://cloudflare-dns.com/dns-query' -SkipConfirm -SkipProbe -Context $ctx
                ($ctx.PolicyStore.ReadValue('Firefox', 'ProviderURL')).Value | Should Be 'https://cloudflare-dns.com/dns-query'
                ($ctx.PolicyStore.ReadValue('Firefox', 'Fallback')).Value | Should Be 0
                ($ctx.PolicyStore.ReadValue('Firefox', 'Enabled')).Value | Should Be 1

                $q9Chrome = @(Get-PolicySpec -Browser 'Chrome' -Resolver 'https://dns.quad9.net/dns-query' -Mode 'secure' -Context $ctx)
                ($q9Chrome | Where-Object { $_.Name -eq 'DnsOverHttpsTemplates' }).Value | Should Be 'https://dns.quad9.net/dns-query{?dns}'
                $q9Fx = @(Get-PolicySpec -Browser 'Firefox' -Resolver 'https://dns.quad9.net/dns-query' -Mode 'automatic' -Context $ctx)
                ($q9Fx | Where-Object { $_.Name -eq 'Fallback' }).Value | Should Be 1

                Undo-Policies -Only 'Chrome' -Context $ctx
                $ctx.PolicyStore.ReadValue('Chrome', 'DnsOverHttpsMode') | Should BeNullOrEmpty
                ($ctx.PolicyStore.ReadValue('Firefox', 'ProviderURL')).Value | Should Be 'https://cloudflare-dns.com/dns-query'

                # 7. Полное удаление и откат (Restore-NetFix)
                Restore-NetFix -Context $ctx
                $ctx.State.Phase | Should Be 'Restored'
                $ctx.PolicyStore.ReadValue('Firefox', 'ProviderURL') | Should BeNullOrEmpty
                $ctx.ServiceRunner.GetService($ctx.ServiceName) | Should BeNullOrEmpty
                (Get-NetFixStatus -Context $ctx).InstallStatus | Should Be 'NotInstalled'
            } finally {
                $sb.Dispose()
            }
        }

        It 'восстанавливается после незавершённых операций Switching (Repair-PendingProfile) и Updating с EngineRollback (Repair-PendingUpdate)' {
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
                $origRunId = $ctx.State.Id

                # Симуляция сбоя во время переключения профиля (Phase=Switching)
                Set-ActiveProfile -Name 'General' -AutoHostlist $true -Context $ctx
                $ctx.State.Pending = 'General'
                $ctx.State.Phase = 'Switching'
                Save-State -Context $ctx

                Repair-PendingProfile -Context $ctx
                $ctx.State.Phase | Should Be 'Active'
                $ctx.State.Profile | Should Be 'ALT2'
                $ctx.State.Pending | Should BeNullOrEmpty
                ([IO.File]::ReadAllText((Join-Path $ctx.RunDir 'active.conf'), [Text.UTF8Encoding]::new($false))) | Should Be (Get-ProfileText -Name 'ALT2' -Context $ctx)

                # Симуляция сбоя во время обновления движка (Phase=Updating + EngineRollback)
                $candId = [guid]::NewGuid().ToString('N')
                $candRunDir = Join-Path $sb.EngineRoot "runs\$candId"
                Copy-DirectoryExact -SourceDir (Join-Path $sb.PackDir 'payload') -DestDir $candRunDir
                Copy-UpdaterUserCustomizations -OldRunDir $ctx.RunDir -NewRunDir $candRunDir
                Set-UpdaterActiveProfile -RunDir $candRunDir -ProfileName 'General' -AutoHostlist $true -Context $ctx
                $ctx.ServiceRunner.StopService($ctx.ServiceName)
                $ctx.ServiceRunner.SetImagePath($ctx.ServiceName, (Get-RunOwnImage -Dir $candRunDir))
                $ctx.ServiceRunner.StartService($ctx.ServiceName)

                $ctx.State.Phase = 'Updating'
                $ctx.State.PendingRunId = $candId
                $ctx.State.Pending = 'General'
                $ctx.State | Add-Member -NotePropertyName EngineRollback -NotePropertyValue ([pscustomobject]@{
                    PreviousRunId   = $origRunId
                    PreviousProfile = 'ALT2'
                    Source          = 'crash-test'
                }) -Force
                Save-State -Context $ctx

                Repair-PendingUpdate -Context $ctx
                $ctx.State.Phase | Should Be 'Active'
                $ctx.State.Id | Should Be $origRunId
                $ctx.State.Profile | Should Be 'ALT2'
                $ctx.State.PendingRunId | Should BeNullOrEmpty
                $ctx.State.EngineRollback | Should BeNullOrEmpty
                ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Status | Should Be 'Running'
                ($ctx.ServiceRunner.GetService($ctx.ServiceName)).Mode | Should Be 'auto'
                (Test-Path -LiteralPath $candRunDir) | Should Be $false
            } finally {
                $sb.Dispose()
            }
        }

        It 'связывает Invoke-WebProbe -Address с Invoke-DirectWebProbe при совместной загрузке Core и Diagnostics' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /probe'     = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
                'GET /dns-query' = @{ Mode = 'Doh'; AnswerIp = '93.184.216.34' }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $rWeb = Invoke-WebProbe -Address ([uri]"$($srv.BaseUrl)/probe") -Context $ctx
                $rWeb.Ok | Should Be $true
                $rWeb.BytesRead | Should Be 32768

                $rDns = Invoke-WebProbe -Address ([uri]"$($srv.BaseUrl)/dns-query?dns=$($ctx.Question)") -Dns -Context $ctx
                $rDns.Ok | Should Be $true
                $rDns.ResolvedIp | Should Be '93.184.216.34'

                $rAlias = Invoke-DirectWebProbe -Address ([uri]"$($srv.BaseUrl)/probe") -Context $ctx -TimeoutMs 3000
                $rAlias.Ok | Should Be $true
                $rAlias.BytesRead | Should Be 32768
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }
    }

    Context 'Headless WPF GUI smoke-тест в STA-потоке' {

        It 'создаёт главное окно WPF на русском языке со всеми 6 вкладками, 27 профилями, 13 шаблонами Discord, баннером прокси и чисто закрывается' {
            $guiPath = Join-Path $repoRoot 'scripts\NetFix.Gui.ps1'
            $guiPath | Should Exist

            $res = Invoke-InStaThread -TimeoutMs 30000 -Parameters @{
                RepoRoot = $repoRoot
            } -ScriptBlock {
                param($RepoRoot)
                Add-Type -AssemblyName PresentationFramework
                Add-Type -AssemblyName PresentationCore
                Add-Type -AssemblyName WindowsBase

                . (Join-Path $RepoRoot 'tests\TestHelpers.ps1')
                . (Join-Path $RepoRoot 'scripts\NetFix.Core.ps1')
                . (Join-Path $RepoRoot 'scripts\NetFix.Diagnostics.ps1')
                . (Join-Path $RepoRoot 'scripts\NetFix.Updater.ps1')
                . (Join-Path $RepoRoot 'scripts\NetFix.Gui.ps1')

                $sb = New-NetFixTestSandbox -RepoRoot $RepoRoot -CopyPayload -CopyScripts
                try {
                    $proxyProv = New-MockProxyProvider -ProxyEnable $true -ProxyServer 'http://127.0.0.1:12334'
                    $ctx = New-TestNetFixContext -Sandbox $sb -ProxyProvider $proxyProv
                    Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2' | Out-Null

                    $win = New-NetFixGuiWindow -Context $ctx
                    if ($win -isnot [System.Windows.Window]) {
                        throw 'New-NetFixGuiWindow did not return a WPF Window'
                    }

                    $ctrl = $win.Tag
                    $tabs = @($ctrl.Controls['MainTabs'].Items | ForEach-Object { [string]$_.Header })
                    $profilesCount = [int]$ctrl.Controls['ProfilesListBox'].Items.Count
                    $discordCount = [int]$ctrl.Controls['DiscordTemplatesCombo'].Items.Count
                    $proxyText = [string]$ctrl.Controls['ProxyStatusBannerText'].Text
                    $statusText = [string]$ctrl.Controls['StatusBadgeText'].Text
                    $privText = [string]$ctrl.Controls['PrivilegeBadgeText'].Text
                    $hasSnapA = ($null -ne $ctrl.Controls['SnapshotASelector'])
                    $hasSnapB = ($null -ne $ctrl.Controls['SnapshotBSelector'])
                    $hasCmpGrid = ($null -ne $ctrl.Controls['ComparisonGrid'])
                    $hasLogBox = ($null -ne $ctrl.Controls['LogTextBox'])
                    $title = [string]$win.Title

                    if ($ctrl -and $ctrl.PSObject.Methods['Cleanup']) { $ctrl.Cleanup() }
                    $win.Close()

                    return [pscustomobject]@{
                        Title         = $title
                        TabHeaders    = $tabs
                        ProfilesCount = $profilesCount
                        DiscordCount  = $discordCount
                        ProxyText     = $proxyText
                        StatusText    = $statusText
                        PrivText      = $privText
                        HasSnapA      = $hasSnapA
                        HasSnapB      = $hasSnapB
                        HasCmpGrid    = $hasCmpGrid
                        HasLogBox     = $hasLogBox
                    }
                } finally {
                    $sb.Dispose()
                }
            }

            $res.Title | Should Match 'NetFix FriendPack'
            $res.Title | Should Match '[\u0400-\u04FF]'
            $res.TabHeaders.Count | Should Be 6
            foreach ($hdr in $res.TabHeaders) {
                $hdr | Should Match '[\u0400-\u04FF]'
            }
            $res.TabHeaders[0] | Should Be 'Обзор и служба'
            $res.TabHeaders[1] | Should Be 'Диагностика и сравнение'
            $res.TabHeaders[2] | Should Be 'Профили и списки'
            $res.TabHeaders[3] | Should Be 'DNS браузеров (DoH)'
            $res.TabHeaders[4] | Should Be 'Обновление и Zapret'
            $res.TabHeaders[5] | Should Be 'Журнал'

            $res.ProfilesCount | Should Be 27
            $res.DiscordCount | Should Be 13
            $res.ProxyText | Should Match '127\.0\.0\.1:12334'
            $res.ProxyText | Should Not Match 'ProxyEnable='
            $res.StatusText | Should Match 'Служба работает'
            $res.PrivText | Should Match '[\u0400-\u04FF]'
            $res.HasSnapA | Should Be $true
            $res.HasSnapB | Should Be $true
            $res.HasCmpGrid | Should Be $true
            $res.HasLogBox | Should Be $true
        }
    }

    Context 'Сборка релиза tools/build-release.ps1 во временный OutDir' {

        It 'создаёт воспроизводимый ZIP и сверяет его с SHA256SUMS.txt и release.json, не загрязняя dist/' {
            $tempOut = Join-Path ([IO.Path]::GetTempPath()) ('netfix-build-test-' + [guid]::NewGuid().ToString('N'))
            $buildScript = Join-Path $repoRoot 'tools\build-release.ps1'
            $psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
            $buildArchive = {
                param([string]$Destination)
                $proc = Start-Process -FilePath $psExe -ArgumentList ('-NoLogo -NoProfile -ExecutionPolicy Bypass -File "' + $buildScript + '" -OutDir "' + $Destination + '"') -NoNewWindow -PassThru -Wait
                try { $proc.ExitCode | Should Be 0 } finally { $proc.Dispose() }
            }
            try {
                & $buildArchive $tempOut

                $manifestPath = Join-Path $tempOut 'release.json'
                $manifestPath | Should Exist
                $manifest = [IO.File]::ReadAllText($manifestPath, [Text.UTF8Encoding]::new($false)) | ConvertFrom-Json
                $manifest.format | Should Be 'NetFix-Release-1'
                $manifest.asset | Should Not BeNullOrEmpty
                $readme = [IO.File]::ReadAllText((Join-Path $repoRoot 'README.md'))
                $readme.Contains("/releases/download/$($manifest.tag)/$($manifest.asset)") | Should Be $true
                $readme.Contains("/releases/download/$($manifest.tag)/NetFix-Setup.exe") | Should Be $true
                $manifest.sha256 | Should Match '^[0-9a-f]{64}$'
                $manifest.sums_sha256 | Should Match '^[0-9a-f]{64}$'
                $manifest.sums_sha256 | Should Be (Get-FileSha256 (Join-Path $repoRoot 'SHA256SUMS.txt'))

                $zipPath = Join-Path $tempOut $manifest.asset
                $shaPath = Join-Path $tempOut ($manifest.asset + '.sha256')
                $zipPath | Should Exist
                $shaPath | Should Exist
                ((Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()) | Should Be $manifest.sha256
                [IO.File]::ReadAllText($shaPath).Trim() | Should Be ($manifest.sha256 + '  ' + $manifest.asset)

                Add-Type -AssemblyName System.IO.Compression.FileSystem
                $arch = [IO.Compression.ZipFile]::OpenRead($zipPath)
                try {
                    $sumsEntry = $arch.Entries | Where-Object { $_.Name -ieq 'SHA256SUMS.txt' } | Select-Object -First 1
                    ($null -ne $sumsEntry) | Should Be $true
                    $sr = [IO.StreamReader]::new($sumsEntry.Open(), [Text.UTF8Encoding]::new($false))
                    try {
                        $sumsText = $sr.ReadToEnd()
                    } finally {
                        $sr.Dispose()
                    }
                    $sumsText | Should BeExactly ([IO.File]::ReadAllText((Join-Path $repoRoot 'SHA256SUMS.txt')))
                    $expected = @($sumsText -split '\r?\n' | Where-Object { $_ })
                    $arch.Entries.Count | Should Be ($expected.Count + 1)
                    $folder = [IO.Path]::GetFileNameWithoutExtension($manifest.asset)
                    for ($i = 0; $i -lt $expected.Count; $i++) {
                        $hash, $relative = $expected[$i] -split '  ', 2
                        $entry = $arch.Entries[$i]
                        $entry.FullName | Should BeExactly "$folder/$relative"
                        $stream = $entry.Open()
                        try {
                            (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash | Should Be $hash
                        } finally { $stream.Dispose() }
                    }
                    $sumsEntry.FullName | Should BeExactly "$folder/SHA256SUMS.txt"
                    $sumsText | Should Match '(?m)\sGUI\.bat\r?$'
                    $sumsText | Should Match '(?m)\sPILOT-RU\.md\r?$'
                    $sumsText | Should Not Match '(?m)\s(?:tools|tests)/'
                    $sumsText | Should Match '(?m)\sSTART\.bat\r?$'
                    $sumsText | Should Match '(?m)\sscripts/NetFix\.ps1\r?$'
                    $sumsText | Should Match '(?m)\sscripts/NetFix\.Core\.ps1\r?$'
                    $sumsText | Should Match '(?m)\sscripts/NetFix\.Diagnostics\.ps1\r?$'
                    $sumsText | Should Match '(?m)\sscripts/NetFix\.Updater\.ps1\r?$'
                    $sumsText | Should Match '(?m)\sscripts/NetFix\.Gui\.ps1\r?$'
                } finally {
                    $arch.Dispose()
                }

                # Изменение времени создания манифеста не должно менять байты ZIP.
                $secondOut = Join-Path $tempOut 'повторная сборка'
                & $buildArchive $secondOut
                (Get-FileSha256 (Join-Path $secondOut $manifest.asset)) | Should Be $manifest.sha256
            } finally {
                if ([IO.Directory]::Exists($tempOut)) {
                    Remove-Item -LiteralPath $tempOut -Recurse -Force -ErrorAction SilentlyContinue
                }
            }
        }
    }
}
