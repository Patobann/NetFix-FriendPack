#requires -Version 5.1

$testsDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $testsDir

if (-not (Get-Command New-NetFixTestSandbox -ErrorAction SilentlyContinue)) {
    . (Join-Path $testsDir 'TestHelpers.ps1')
}
. (Join-Path $repoRoot 'scripts\NetFix.Core.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Diagnostics.ps1')

Describe 'R2: Прямая диагностика DPI, DNS, Steam Workshop, Discord UDP и сравнение снимков' {

    Context 'HTTPS >= 32 КБ (обнаружение 16 КБ дросселяции ТСПУ, RST, редиректов и HTTP-ошибок)' {

        It 'успешно читает 40 КБ ответ (останавливается на пределе 32768 Б с Ok=$true)' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /ok40k' = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $res = Invoke-DirectWebProbe -Uri ([uri]"$($srv.BaseUrl)/ok40k") -Context $ctx -MaxBytes 32768 -TimeoutMs 4000
                $res.Ok | Should Be $true
                $res.Status | Should Be 'OK'
                $res.Code | Should Be 200
                $res.BytesRead | Should Be 32768
                $res.ErrorKind | Should Be 'None'
                $srv.HitCount() | Should Be 1
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }

        It 'определяет зависание после 16384 Б (TSPU throttle) с ErrorKind=Throttle и пояснением' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /stall16k' = @{ Mode = 'StallAfter16KB'; PrefixBytes = 16384; TotalBytes = 40960; StallMs = 5000 }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $res = Invoke-DirectWebProbe -Uri ([uri]"$($srv.BaseUrl)/stall16k") -Context $ctx -MaxBytes 32768 -TimeoutMs 700
                $res.Ok | Should Be $false
                $res.Status | Should Be 'FAIL'
                $res.Code | Should Be 200
                $res.BytesRead | Should Be 16384
                $res.ErrorKind | Should Be 'Throttle'
                $res.Note | Should Match '16384'
                $res.Note | Should Match 'ТСПУ|дроссел'
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }

        It 'определяет обрыв TCP RST после 16384 Б с ErrorKind=Reset' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /rst16k' = @{ Mode = 'RstAfter16KB'; PrefixBytes = 16384; TotalBytes = 40960 }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $res = Invoke-DirectWebProbe -Uri ([uri]"$($srv.BaseUrl)/rst16k") -Context $ctx -MaxBytes 32768 -TimeoutMs 4000
                $res.Ok | Should Be $false
                $res.Status | Should Be 'FAIL'
                $res.BytesRead | Should Be 16384
                $res.ErrorKind | Should Be 'Reset'
                $res.Note | Should Match '16384'
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }

        It 'отклоняет междоменный 302-редирект (ErrorKind=RedirectRejected)' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /redir' = @{ StatusCode = 302; Headers = @{ Location = 'http://evil.netfix.invalid/drop' }; BodyText = '' }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $res = Invoke-DirectWebProbe -Uri ([uri]"$($srv.BaseUrl)/redir") -Context $ctx -MaxBytes 32768 -TimeoutMs 3000
                $res.Ok | Should Be $false
                $res.Status | Should Be 'FAIL'
                $res.ErrorKind | Should Be 'RedirectRejected'
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }

        It 'фиксирует HTTP 403 и HTTP 500 как HttpError' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /e403' = @{ StatusCode = 403; BodyText = 'Forbidden' }
                'GET /e500' = @{ StatusCode = 500; BodyText = 'Server Error' }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $r403 = Invoke-DirectWebProbe -Uri ([uri]"$($srv.BaseUrl)/e403") -Context $ctx -TimeoutMs 3000
                $r403.Ok | Should Be $false
                $r403.Code | Should Be 403
                $r403.ErrorKind | Should Be 'HttpError'

                $r500 = Invoke-DirectWebProbe -Uri ([uri]"$($srv.BaseUrl)/e500") -Context $ctx -TimeoutMs 3000
                $r500.Ok | Should Be $false
                $r500.Code | Should Be 500
                $r500.ErrorKind | Should Be 'HttpError'
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }
    }

    Context 'DNS-проверки: DoH и прямой UDP/53' {

        It 'проверяет DoH-ответ и извлекает публичный IPv4 из A-записи' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /dns-query' = @{ Mode = 'Doh'; AnswerIp = '93.184.216.34' }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $q = New-DnsWireQuery -Domain 'www.youtube.com' -TransactionId 0
                $qB64 = ConvertTo-DnsBase64Url $q
                $res = Invoke-DirectWebProbe -Uri ([uri]"$($srv.BaseUrl)/dns-query?dns=$qB64") -Context $ctx -Dns -DnsQueryBytes $q -TimeoutMs 3000
                $res.Ok | Should Be $true
                $res.Status | Should Be 'OK'
                $res.ResolvedIp | Should Be '93.184.216.34'
                $res.ErrorKind | Should Be 'None'
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }

        It 'проверяет прямой UDP/53 DNS для режимов Success, Bogon, Malformed и Timeout' {
            $dnsOk = Start-MockDnsUdpServer -Mode 'Success' -AnswerIp '93.184.216.34'
            $dnsBogon = Start-MockDnsUdpServer -Mode 'Bogon'
            $dnsBad = Start-MockDnsUdpServer -Mode 'Malformed'
            $dnsTo = Start-MockDnsUdpServer -Mode 'Timeout'
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb

                $rOk = Test-DnsPlainUdp -ServerIp $dnsOk.EndPoint -Domain 'www.youtube.com' -TimeoutMs 2000 -Context $ctx
                $rOk.Ok | Should Be $true
                $rOk.Transport | Should Be 'UDP53'
                $rOk.ResolvedIp | Should Be '93.184.216.34'

                $rBog = Test-DnsPlainUdp -ServerIp $dnsBogon.EndPoint -Domain 'www.youtube.com' -TimeoutMs 2000 -Context $ctx
                $rBog.Ok | Should Be $false
                $rBog.ErrorKind | Should Be 'DnsInvalid'

                $rBad = Test-DnsPlainUdp -ServerIp $dnsBad.EndPoint -Domain 'www.youtube.com' -TimeoutMs 2000 -Context $ctx
                $rBad.Ok | Should Be $false
                $rBad.ErrorKind | Should Be 'DnsInvalid'

                $rTo = Test-DnsPlainUdp -ServerIp $dnsTo.EndPoint -Domain 'www.youtube.com' -TimeoutMs 400 -Context $ctx
                $rTo.Ok | Should Be $false
                $rTo.ErrorKind | Should Be 'Timeout'
            } finally {
                $dnsOk.Stop()
                $dnsBogon.Stop()
                $dnsBad.Stop()
                $dnsTo.Stop()
                $sb.Dispose()
            }
        }
    }

    Context 'Steam Workshop и Discord UDP (STUN)' {

        It 'проверяет Steam Workshop (валидация ID и >= 32 КБ HTTPS-зонд)' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /workshop/' = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                (Get-WorkshopUri '').AbsoluteUri | Should Be 'https://steamcommunity.com/workshop/'
                (Get-WorkshopUri '123456789').AbsoluteUri | Should Be 'https://steamcommunity.com/sharedfiles/filedetails/?id=123456789'
                { Get-WorkshopUri 'https://steamcommunity.com/id/test' } | Should Throw

                $ws = Test-SteamWorkshopDiagnostics -Context $ctx -ProbeUriOverride "$($srv.BaseUrl)/workshop/" -SkipSystemDns -TimeoutMs 3000
                $ws.Ok | Should Be $true
                $ws.Category | Should Be 'SteamWorkshop'
                $ws.BytesRead | Should Be 32768
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }

        It 'проверяет Discord UDP STUN для Success, Timeout и BadTxId' {
            $stunOk = Start-MockStunServer -Mode 'Success'
            $stunTo = Start-MockStunServer -Mode 'Timeout'
            $stunBad = Start-MockStunServer -Mode 'BadTxId'
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'

                $rOk = Test-DiscordUdpDiagnostics -Context $ctx -StunHost '127.0.0.1' -StunPort $stunOk.Port -TimeoutMs 2000
                $rOk.Ok | Should Be $true
                $rOk.Category | Should Be 'DiscordUDP'
                ($rOk.LatencyMs -ge 0) | Should Be $true
                $rOk.ActiveTemplate | Should Not BeNullOrEmpty
                $rOk.HasDiscordVoiceSection | Should Be $true

                $rTo = Test-DiscordUdpDiagnostics -Context $ctx -StunHost '127.0.0.1' -StunPort $stunTo.Port -TimeoutMs 400
                $rTo.Ok | Should Be $false
                $rTo.ErrorKind | Should Be 'Timeout'

                $rBad = Test-DiscordUdpDiagnostics -Context $ctx -StunHost '127.0.0.1' -StunPort $stunBad.Port -TimeoutMs 2000
                $rBad.Ok | Should Be $false
                $rBad.ErrorKind | Should Be 'NetworkError'
                $rBad.Note | Should Match 'Transaction ID'
            } finally {
                $stunOk.Stop()
                $stunTo.Stop()
                $stunBad.Stop()
                $sb.Dispose()
            }
        }
    }

    Context 'Пакетная диагностика, история снимков, сравнение и экспорт' {

        It 'выполняет пакетную проверку, сохраняет DiagnosticsHistory, строит вердикты и экспортирует txt/csv/json' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /dns-query' = @{ Mode = 'Doh'; AnswerIp = '93.184.216.34' }
                'GET /target'    = @{ StatusCode = 500; BodyText = 'fail' }
                'GET /workshop/' = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
            }
            $dnsSrv = Start-MockDnsUdpServer -Mode 'Success'
            $stunSrv = Start-MockStunServer -Mode 'Success'
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
            try {
                $ctx = New-TestNetFixContext -Sandbox $sb
                $snap1 = Invoke-BatchDiagnostics `
                    -Context $ctx `
                    -ProfileLabel 'General' `
                    -DohUrls @("$($srv.BaseUrl)/dns-query") `
                    -UdpServers @($dnsSrv.EndPoint) `
                    -HttpsTargets @("$($srv.BaseUrl)/target") `
                    -WorkshopUriOverride "$($srv.BaseUrl)/workshop/" `
                    -StunHost '127.0.0.1' `
                    -StunPort $stunSrv.Port `
                    -HttpTimeoutMs 3000 `
                    -DnsTimeoutMs 2000 `
                    -StunTimeoutMs 2000

                $failed = @($snap1.Results | Where-Object { -not $_.Ok })
                if ($failed.Count -ne 1 -or $failed[0].Category -ne 'HTTPS' -or $failed[0].HttpCode -ne 500) {
                    $detail = foreach ($probe in $failed) {
                        "$($probe.Category)/$($probe.Transport) $($probe.ErrorKind) $($probe.LatencyMs) ms — $($probe.Note)"
                    }
                    throw ("Ожидался только HTTP 500 от /target. Ответы с ошибками: " + ($detail -join ' | '))
                }
                $snap1.Profile | Should Be 'General'
                $snap1.Summary.TotalCount | Should Be 5
                $snap1.Summary.PassedCount | Should Be 4
                $snap1.Summary.FailedCount | Should Be 1
                $ctx.DiagnosticsHistory.Count | Should Be 1

                # Второй запуск на новом сервере с восстановлением /target
                $srv2 = Start-MockTcpHttpServer -Routes @{
                    'GET /dns-query' = @{ Mode = 'Doh'; AnswerIp = '93.184.216.34' }
                    'GET /target'    = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
                    'GET /workshop/' = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
                }
                try {
                    # Используем тот же URL в синтетических снимках для проверки всех 5 вердиктов Compare-DiagnosticsRuns
                    $snapA = [pscustomobject]@{
                        Profile   = 'ProfileA'
                        Timestamp = '2026-12-25 10:00:00'
                        Results   = @(
                            [pscustomobject]@{ Target = 'https://recover.test/'; Label = 'recover'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $false; Status = 'FAIL'; LatencyMs = 50; BytesRead = 0; Note = 'RST' },
                            [pscustomobject]@{ Target = 'https://fail.test/'; Label = 'fail'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $true; Status = 'OK'; LatencyMs = 100; BytesRead = 32768; Note = 'OK' },
                            [pscustomobject]@{ Target = 'https://faster.test/'; Label = 'faster'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $true; Status = 'OK'; LatencyMs = 1000; BytesRead = 32768; Note = 'OK' },
                            [pscustomobject]@{ Target = 'https://slower.test/'; Label = 'slower'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $true; Status = 'OK'; LatencyMs = 100; BytesRead = 32768; Note = 'OK' },
                            [pscustomobject]@{ Target = 'https://same.test/'; Label = 'same'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $true; Status = 'OK'; LatencyMs = 120; BytesRead = 32768; Note = 'OK' }
                        )
                    }
                    $snapB = [pscustomobject]@{
                        Profile   = 'ProfileB'
                        Timestamp = '2026-12-25 10:01:00'
                        Results   = @(
                            [pscustomobject]@{ Target = 'https://recover.test/'; Label = 'recover'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $true; Status = 'OK'; LatencyMs = 80; BytesRead = 32768; Note = 'OK' },
                            [pscustomobject]@{ Target = 'https://fail.test/'; Label = 'fail'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $false; Status = 'FAIL'; LatencyMs = 50; BytesRead = 0; Note = '500' },
                            [pscustomobject]@{ Target = 'https://faster.test/'; Label = 'faster'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $true; Status = 'OK'; LatencyMs = 200; BytesRead = 32768; Note = 'OK' },
                            [pscustomobject]@{ Target = 'https://slower.test/'; Label = 'slower'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $true; Status = 'OK'; LatencyMs = 600; BytesRead = 32768; Note = 'OK' },
                            [pscustomobject]@{ Target = 'https://same.test/'; Label = 'same'; Category = 'HTTPS'; Transport = 'HTTPS'; Ok = $true; Status = 'OK'; LatencyMs = 130; BytesRead = 32768; Note = 'OK' }
                        )
                    }
                    $cmp = Compare-DiagnosticsRuns -SnapshotA $snapA -SnapshotB $snapB
                    $cmp.Summary.RecoveredCount | Should Be 1
                    $cmp.Summary.FailedCount | Should Be 1
                    $cmp.Summary.ImprovedCount | Should Be 1
                    $cmp.Summary.DegradedCount | Should Be 1
                    $cmp.Summary.UnchangedCount | Should Be 1

                    ($cmp.Items | Where-Object { $_.Target -eq 'https://recover.test/' }).Verdict | Should Be 'Восстановление'
                    ($cmp.Items | Where-Object { $_.Target -eq 'https://fail.test/' }).Verdict | Should Be 'Отказ'
                    ($cmp.Items | Where-Object { $_.Target -eq 'https://faster.test/' }).Verdict | Should Be 'Улучшение'
                    ($cmp.Items | Where-Object { $_.Target -eq 'https://slower.test/' }).Verdict | Should Be 'Ухудшение'
                    ($cmp.Items | Where-Object { $_.Target -eq 'https://same.test/' }).Verdict | Should Be 'Без изменений'

                    $txtPath = Join-Path $sb.WorkDir 'cmp.txt'
                    $csvPath = Join-Path $sb.WorkDir 'cmp.csv'
                    $jsonPath = Join-Path $sb.WorkDir 'cmp.json'
                    [void](Export-DiagnosticsComparison -Comparison $cmp -Format 'txt' -OutPath $txtPath)
                    [void](Export-DiagnosticsComparison -Comparison $cmp -Format 'csv' -OutPath $csvPath)
                    [void](Export-DiagnosticsComparison -Comparison $cmp -Format 'json' -OutPath $jsonPath)

                    $txtPath | Should Exist
                    $csvPath | Should Exist
                    $jsonPath | Should Exist
                    [IO.File]::ReadAllText($txtPath, [Text.UTF8Encoding]::new($false)) | Should Match 'Восстановление'
                    [IO.File]::ReadAllText($csvPath, [Text.UTF8Encoding]::new($false)) | Should Match 'Target,Category,Transport'
                    $parsedJson = [IO.File]::ReadAllText($jsonPath, [Text.UTF8Encoding]::new($false)) | ConvertFrom-Json
                    $parsedJson.Summary.Total | Should Be 5

                    $snap2 = Invoke-BatchDiagnostics `
                        -Context $ctx `
                        -ProfileLabel 'ALT2' `
                        -DohUrls @("$($srv2.BaseUrl)/dns-query") `
                        -UdpServers @($dnsSrv.EndPoint) `
                        -HttpsTargets @("$($srv2.BaseUrl)/target") `
                        -WorkshopUriOverride "$($srv2.BaseUrl)/workshop/" `
                        -StunHost '127.0.0.1' `
                        -StunPort $stunSrv.Port
                    foreach ($probe in $snap2.Results) {
                        if (-not $probe.Ok) { throw "Повторная проверка $($probe.Category)/$($probe.Transport) — $($probe.ErrorKind) за $($probe.LatencyMs) мс. $($probe.Note)" }
                    }
                    $snap2.Summary.PassedCount | Should Be 5
                    $ctx.DiagnosticsHistory.Count | Should Be 2
                } finally {
                    $srv2.Stop()
                }
            } finally {
                $srv.Stop()
                $dnsSrv.Stop()
                $stunSrv.Stop()
                $sb.Dispose()
            }
        }
    }

    Context 'Пробное переключение профиля (Invoke-TrialProfileSwitch)' {

        It 'автоматически откатывает профиль при отказе цели или деградации >35% + 300 мс и фиксирует при улучшении' {
            $srv = Start-MockTcpHttpServer -Routes @{
                'GET /target'  = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
                'GET /control' = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
            }
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
            try {
                $modeBox = [pscustomobject]@{ Mode = 'FailOnSwitching' }
                $ep = New-MockEndpointConfig -AllowTestLoopbackHttp $true -OnRequest {
                    param($u)
                    if ($modeBox.Mode -eq 'DegradeOnSwitching' -and $ctx.State -and $ctx.State.Phase -eq 'Switching') {
                        Start-Sleep -Milliseconds 450
                    } elseif ($modeBox.Mode -eq 'ImproveOnSwitching' -and $ctx.State -and $ctx.State.Phase -eq 'Active') {
                        Start-Sleep -Milliseconds 450
                    }
                }
                $ctx = New-TestNetFixContext -Sandbox $sb -EndpointConfig $ep
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'

                # Случай 1: отказ цели при Switching -> AutoRolledBack
                $epFail = New-MockEndpointConfig -AllowTestLoopbackHttp $true -OnRequest {
                    param($u)
                    if ($modeBox.Mode -eq 'FailControlOnSwitching' -and $ctx.State -and $ctx.State.Phase -eq 'Switching' -and $u.AbsolutePath -eq '/control') {
                        throw [Net.Sockets.SocketException]::new(10054)
                    }
                    if ($modeBox.Mode -eq 'DegradeOnSwitching' -and $ctx.State -and $ctx.State.Phase -eq 'Switching') {
                        Start-Sleep -Milliseconds 450
                    }
                    if ($modeBox.Mode -eq 'ImproveOnSwitching' -and $ctx.State -and $ctx.State.Phase -eq 'Active') {
                        Start-Sleep -Milliseconds 450
                    }
                }
                $ctx.EndpointConfig = $epFail

                # 1) Отказ контрольного ресурса -> автооткат
                $modeBox.Mode = 'FailControlOnSwitching'
                $r1 = Invoke-TrialProfileSwitch `
                    -Context $ctx `
                    -TargetProfile 'General' `
                    -TargetUri ([uri]"$($srv.BaseUrl)/target") `
                    -ControlUri ([uri]"$($srv.BaseUrl)/control")
                $r1.Outcome | Should Be 'AutoRolledBack'
                $r1.RolledBack | Should Be $true
                $r1.Accepted | Should Be $false
                $ctx.State.Profile | Should Be 'ALT2'
                $ctx.State.Phase | Should Be 'Active'

                # 2) Деградация задержки > 35% и > 300 мс -> автооткат
                $modeBox.Mode = 'DegradeOnSwitching'
                $r2 = Invoke-TrialProfileSwitch `
                    -Context $ctx `
                    -TargetProfile 'General' `
                    -TargetUri ([uri]"$($srv.BaseUrl)/target") `
                    -ControlUri ([uri]"$($srv.BaseUrl)/control")
                $r2.Outcome | Should Be 'AutoRolledBack'
                $r2.RolledBack | Should Be $true
                $ctx.State.Profile | Should Be 'ALT2'
                $ctx.State.Phase | Should Be 'Active'

                # 3) Улучшение задержки + AutoAcceptIfBetter -> фиксация профиля General
                $modeBox.Mode = 'ImproveOnSwitching'
                $r3 = Invoke-TrialProfileSwitch `
                    -Context $ctx `
                    -TargetProfile 'General' `
                    -TargetUri ([uri]"$($srv.BaseUrl)/target") `
                    -ControlUri ([uri]"$($srv.BaseUrl)/control") `
                    -AutoAcceptIfBetter
                $r3.Outcome | Should Be 'Committed'
                $r3.Accepted | Should Be $true
                $r3.RolledBack | Should Be $false
                $ctx.State.Profile | Should Be 'General'
                $ctx.State.Phase | Should Be 'Active'
                $svcAfter = $ctx.ServiceRunner.GetService($ctx.ServiceName)
                $svcAfter.Mode | Should Be 'auto'
            } finally {
                $srv.Stop()
                $sb.Dispose()
            }
        }
    }

    Context 'Интеграционный тест обхода системного прокси (R2 Proxy-Bypass, невырожденный canary)' {

        It 'контрольный HttpClient бьёт в ловушку прокси, а NetFix Diagnostics идёт напрямую мимо прокси (0 попаданий в ловушку)' {
            $trap = Start-MockTrapProxy
            $directHttp = Start-MockTcpHttpServer -Routes @{
                'GET /dns-query' = @{ Mode = 'Doh'; AnswerIp = '93.184.216.34' }
                'GET /ok40k'     = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
                'GET /workshop/' = @{ Mode = 'Large40KB'; TotalBytes = 40960 }
            }
            $directDns = Start-MockDnsUdpServer -Mode 'Success' -AnswerIp '93.184.216.34'
            $directStun = Start-MockStunServer -Mode 'Success'
            $sb = New-NetFixTestSandbox -RepoRoot $repoRoot

            $savedWebProxy = [Net.WebRequest]::DefaultWebProxy
            $savedHttpEnv = [Environment]::GetEnvironmentVariable('HTTP_PROXY', 'Process')
            $savedHttpsEnv = [Environment]::GetEnvironmentVariable('HTTPS_PROXY', 'Process')
            $savedAllEnv = [Environment]::GetEnvironmentVariable('ALL_PROXY', 'Process')

            try {
                Add-Type -AssemblyName System.Net.Http
                [Net.WebRequest]::DefaultWebProxy = [Net.WebProxy]::new($trap.ProxyUri, $false)
                [Environment]::SetEnvironmentVariable('HTTP_PROXY', $trap.ProxyUri, 'Process')
                [Environment]::SetEnvironmentVariable('HTTPS_PROXY', $trap.ProxyUri, 'Process')
                [Environment]::SetEnvironmentVariable('ALL_PROXY', $trap.ProxyUri, 'Process')

                # 1. Контрольная проверка: обычный HttpClient (UseProxy=$true) с не-loopback URI ОБЯЗАН попасть в trap-прокси
                $ctrlHandler = [Net.Http.HttpClientHandler]::new()
                $ctrlHandler.UseProxy = $true
                $ctrlHandler.Proxy = [Net.WebProxy]::new($trap.ProxyUri, $false)
                $ctrlClient = [Net.Http.HttpClient]::new($ctrlHandler)
                $ctrlClient.Timeout = [TimeSpan]::FromSeconds(3)
                try {
                    $ctrlResp = $ctrlClient.GetAsync('http://proxy-canary.netfix.invalid/check').GetAwaiter().GetResult()
                    $ctrlBody = $ctrlResp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
                    ([int]$ctrlResp.StatusCode) | Should Be 200
                    $ctrlBody | Should Be 'TRAP_PROXY_HIT'
                    $ctrlResp.Dispose()
                } finally {
                    $ctrlClient.Dispose()
                }
                $trap.HitCount() | Should BeGreaterThan 0

                # Сбрасываем счётчик ловушки перед проверкой NetFix
                $trap.ClearHits()
                $trap.HitCount() | Should Be 0

                # 2. Настраиваем NetFix Context с активным ProxyProvider (ProxyEnable=1)
                $proxyProv = New-MockProxyProvider -ProxyEnable $true -ProxyServer $trap.ProxyUri -EnvHttpProxy $trap.ProxyUri -EnvHttpsProxy $trap.ProxyUri
                $ctx = New-TestNetFixContext -Sandbox $sb -ProxyProvider $proxyProv

                # 2a. Не-loopback canary через Invoke-DirectWebProbe: должен НЕ обращаться к trap-прокси
                $canaryProbe = Invoke-DirectWebProbe -Uri ([uri]'http://proxy-canary.netfix.invalid/check') -Context $ctx -TimeoutMs 1500
                $canaryProbe.Ok | Should Be $false
                $trap.HitCount() | Should Be 0

                # 2b. Полная пакетная проверка (DoH, 40 КБ HTTPS, Steam Workshop, UDP/53 DNS, Discord UDP STUN) идёт напрямую
                $batch = Invoke-BatchDiagnostics `
                    -Context $ctx `
                    -ProfileLabel 'BypassTest' `
                    -DohUrls @("$($directHttp.BaseUrl)/dns-query") `
                    -UdpServers @($directDns.EndPoint) `
                    -HttpsTargets @("$($directHttp.BaseUrl)/ok40k") `
                    -WorkshopUriOverride "$($directHttp.BaseUrl)/workshop/" `
                    -StunHost '127.0.0.1' `
                    -StunPort $directStun.Port `
                    -HttpTimeoutMs 3000 `
                    -DnsTimeoutMs 2000 `
                    -StunTimeoutMs 2000

                $trap.HitCount() | Should Be 0
                $directHttp.HitCount() | Should BeGreaterThan 2
                $directDns.HitCount() | Should BeGreaterThan 0
                $directStun.HitCount() | Should BeGreaterThan 0
                $batch.Summary.FailedCount | Should Be 0
                $batch.Summary.PassedCount | Should Be 5
                $batch.ProxyStatus | Should Match ([regex]::Escape($trap.ProxyUri))
            } finally {
                [Net.WebRequest]::DefaultWebProxy = $savedWebProxy
                [Environment]::SetEnvironmentVariable('HTTP_PROXY', $savedHttpEnv, 'Process')
                [Environment]::SetEnvironmentVariable('HTTPS_PROXY', $savedHttpsEnv, 'Process')
                [Environment]::SetEnvironmentVariable('ALL_PROXY', $savedAllEnv, 'Process')
                $trap.Stop()
                $directHttp.Stop()
                $directDns.Stop()
                $directStun.Stop()
                $sb.Dispose()
            }
        }
    }
}

Describe 'Диагностика без потери результатов и конфиденциальных данных' {
    It 'различает два запроса одного хоста и повторы, скрывает параметры и пароль прокси в экспорте' {
        $srv = Start-MockTcpHttpServer -Routes @{
            'GET /private1' = @{ StatusCode = 500; BodyText = 'failed' }
            'GET /private2' = @{ StatusCode = 200; BodyText = 'ok' }
        }
        $sb = New-NetFixTestSandbox
        try {
            $proxy = New-MockProxyProvider -ProxyServer 'http://user:secret@localhost:1234'
            $ctx = New-TestNetFixContext -Sandbox $sb -ProxyProvider $proxy
            $one = "$($srv.BaseUrl)/private1?token=dummyvalue"
            $two = "$($srv.BaseUrl)/private2"
            $opts = @{ Context=$ctx; UdpServers=@(); DohUrls=@(); SkipSteamWorkshop=$true; SkipDiscordUdp=$true }
            $a = Invoke-BatchDiagnostics @opts -HttpsTargets @($one,$two,$two)
            $b = Invoke-BatchDiagnostics @opts -HttpsTargets @($two,$one)
            $a.Summary.PassedCount | Should Be 2
            $cmp = Compare-DiagnosticsRuns $a $b
            $cmp.Summary.Total | Should Be 3
            $cmp.Summary.UnpairedCount | Should Be 1
            $cmp.Summary.FailedCount | Should Be 0
            $cmp.Summary.RecoveredCount | Should Be 0
            foreach ($format in @('json','txt','csv')) {
                (Export-DiagnosticsComparison $cmp -Format $format) | Should Not Match 'secret|dummyvalue|private[12]|RequestKey'
            }
            $a.Results[0].RequestKey | Should Not BeNullOrEmpty
            { Invoke-BatchDiagnostics @opts -HttpsTargets @('https://user:password@example.org/') } | Should Throw
        } finally { $srv.Stop(); $sb.Dispose() }
    }

    It 'различает системный DNS и политики, сопоставляет смену транспорта Workshop один раз' {
        $items = @(
            [pscustomobject]@{ Category='SteamWorkshop'; Target='ws'; Transport='DNS'; Ok=$false },
            [pscustomobject]@{ Category='DNS'; Target='resolver'; Transport='DoH'; Browser='Chrome'; Ok=$true },
            [pscustomobject]@{ Category='DNS'; Target='resolver'; Transport='DoH'; Browser='Firefox'; Ok=$true },
            [pscustomobject]@{ Category='DNS'; Target='resolver'; Transport='DoH'; Domain='example.org'; Ok=$true }
        )
        $before = [pscustomobject]@{ Results = $items }
        $after = [pscustomobject]@{ Results = @(
            [pscustomobject]@{ Category='SteamWorkshop'; Target='ws'; Transport='HTTPS'; Ok=$true },
            $items[1], $items[2], $items[3]
        ) }
        $sum = (Compare-DiagnosticsRuns $before $after).Summary
        $sum.Total | Should Be 4
        $sum.RecoveredCount | Should Be 1
        $sum.UnpairedCount | Should Be 0
    }

    It 'отличает короткий корректный ответ от преждевременного EOF и поддерживает отмену' {
        $stream = [IO.MemoryStream]::new([byte[]](1,2,3))
        $cts = [Threading.CancellationTokenSource]::new()
        try {
            (Read-NetFixProbeBody $stream 200 -ContentLength 3).Ok | Should Be $true
            (Read-NetFixProbeBody $stream 200 -ContentLength 2).ErrorKind | Should Be 'Truncated'
            $stream.Position = 0
            (Read-NetFixProbeBody $stream 200 -ContentLength 6).ErrorKind | Should Be 'Truncated'
            $cts.Cancel()
            { Read-NetFixProbeBody $stream 200 -CancellationToken $cts.Token } | Should Throw
        } finally { $stream.Dispose(); $cts.Dispose() }
    }
}
