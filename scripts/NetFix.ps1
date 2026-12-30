#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Install', 'Check', 'Options', 'Undo', 'Verify', 'Update', 'ApplyUpdate', 'Gui')][string]$Action = 'Check',
    [switch]$ElevatedWindow,
    [switch]$Interactive,
    [switch]$Offline,
    [switch]$GuiPrompt,
    [string]$SyncBase = '',
    [string]$InstallStamp = '',
    [string]$InstallProfile = '',
    [string]$ExpectedRunId = '',
    [switch]$OpenProfiles
)
$ErrorActionPreference = 'Stop'

try {
    $utf8Console = [Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $utf8Console
    [Console]::InputEncoding = $utf8Console
} catch { Write-Verbose 'Кодировка консоли недоступна.' }

$script:AppVersion='2.3.0'
$script:Base = Split-Path -Parent $PSScriptRoot
$script:Self = $PSCommandPath
$script:Root = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'NetFix FriendPack 2'
$script:DelegatedToElevated = $false
$script:Files=[ordered]@{
    'bin\ACTIVE_DISCORD_UDP.bin' = '2fe18b3bd20807d36704d0b072092ee49ae84edca907a4420ab9a0f0f28fddcf'
    'bin\ACTIVE_GAME_UDP.bin' = 'e065870cb0d13152e6132807bbf42218a9e7cd8d96f5602b61674cc540f3a56e'
    'bin\cygwin1.dll' = '103104a52e5293ce418944725df19e2bf81ad9269b9a120d71d39028e821499b'
    'bin\quic_initial_4pda_to.bin' = 'e065870cb0d13152e6132807bbf42218a9e7cd8d96f5602b61674cc540f3a56e'
    'bin\quic_initial_5ka_ru.bin' = '247dcd97f53bfae5482e4b2b66acdb01e48ee6c29c5ca526c9b241fa38c233b5'
    'bin\quic_initial_lemana_pro.bin' = 'c2ff932a40d69a61321c1fa091a6182e16a2fb85f36881b6864f864f07508848'
    'bin\quic_initial_rutube_ru.bin' = '74b1dfbdec125263c9407436658b0a848b8f0a934b8063d11571a6a2146a4a7b'
    'bin\quic_initial_steamcommunity_com.bin' = '2fe18b3bd20807d36704d0b072092ee49ae84edca907a4420ab9a0f0f28fddcf'
    'bin\quic_initial_steamstatic_com.bin' = '4f1468adcc30ac7ffd9e04627c7289968f8c4ae476626d05f282da8064fe64b4'
    'bin\quic_initial_steam_chat_com.bin' = '1da1407166f5d2ade80f1d3c86d828178e13f08050c40fda2b0a4d276318642a'
    'bin\quic_initial_tencent_com.bin' = 'd250051d6200946a7ba0629c59c5641432957fa3513081a6c3c5aaa91a62ac03'
    'bin\quic_initial_www_google_com.bin' = 'f4589c57749f956bb30538197a521d7005f8b0a8723b4707e72405e51ddac50a'
    'bin\quic_initial_www_google_com_2.bin' = '0a396c1cc4114927e543a708cb674cffcf8d88147df5f4871fd7d83d4a3fc1cd'
    'bin\quic_initial_www_google_com_3.bin' = '790ebc8b60f2cf0c84ba6ed3c8ab2573353e4771fb44cb43185b7ef9ba372ce8'
    'bin\stun.bin' = '9cd5469309780ca56c0bd97266524a48c7ee529d02c3179cfecb20b260a59641'
    'bin\stun2.bin' = 'b7c2497496039c541f7337ac8536813f0a1cf52363ab2faa5213b7816d458813'
    'bin\tls_clienthello_4pda_to.bin' = 'eefeaf09dde8d69b1f176212541f63c68b314a33a335eced99a8a29f17254da8'
    'bin\tls_clienthello_5ka_ru.bin' = '1e8871e272591c5a277d38a6166af597c1fecb1cf58e85162e8f1968ec08d018'
    'bin\tls_clienthello_awswaf_com.bin' = '6405e264eff9f33632e727f6d696ff39503d3652f0f0be00921f06f97720a5b0'
    'bin\tls_clienthello_max_ru.bin' = '4ee0870abe0a0128600b0095189987ba1d210dae8bf963bc725aff49cf922624'
    'bin\tls_clienthello_sochi_park.bin' = 'ad552922acfe029521da884ea29f4bb28bb6bdcee9b1a70b46adbfd266c11d4d'
    'bin\tls_clienthello_steamstatic_com.bin' = '3f8ba0b0de17a3feda593ef2cd82a1b44ca566f96acaa42f6fccd69f2484ecea'
    'bin\tls_clienthello_steam_chat_com.bin' = '388e9a09bb2758ebbce34a0e27d8efa41bbd59954c9c32d8fb74b4bce2d99c67'
    'bin\tls_clienthello_teamspeak_com.bin' = '1336b7529c050a9c5a4728368430686311c448d4b3ba61bfc8d1e10a15de438a'
    'bin\tls_clienthello_www_google_com.bin' = '936c2bee4cfb80aa3c426b2dcbcc834b3fbcd1adb17172959dc569c73a14275c'
    'bin\tls_clienthello_www_google_com_2.bin' = 'b307219d4729ca5b2a7de8b905fb896356b29d86163dd6eef06a4c0ea269cf55'
    'bin\tls_clienthello_www_google_com_3.bin' = '05e92aa4d8648b0a9ed29cbab02cb9ac495cb84c07b321715207c13c80489cbc'
    'bin\tls_clienthello_www_sferum_ru.bin' = 'e6dd8d724eecc6a7340bf64e2ebec81c60bc4e078c6f702b4b6ba9bf184180ad'
    'bin\WinDivert.dll' = '16abd6a029e65557c6a309bea7b13bf81fff4e193567582e1cddbf6719f323e0'
    'bin\WinDivert64.sys' = '8da085332782708d8767bcace5327a6ec7283c17cfb85e40b03cd2323a90ddc2'
    'bin\winws2.exe' = '9f25492575ff7c3f9e0d6211daac85704c309a0ca695423f0276d9ebde3156aa'
    'lists\ipset-all.txt' = '19123a22bf1108815c07bda3cda8df282b30bd63e4939949928969c0fd195873'
    'lists\ipset-exclude-user.txt' = '19123a22bf1108815c07bda3cda8df282b30bd63e4939949928969c0fd195873'
    'lists\ipset-exclude.txt' = '1d2c30e0c5f6683b050cf3ada6bac5e637a20c875081d9eff718a3c04a570a63'
    'lists\list-custom-user.txt' = '2658b801240c05512de542bdb7b9f14214ddfd556f8f428dcef385c09e8f3857'
    'lists\list-exclude-user.txt' = '9d9832f02f42e60be30f94a7a1b051342db0b1b0092c656a7bc10e730d63b234'
    'lists\list-exclude.txt' = 'a270bc778ec9747ec262b059a06154b89ddf9703dd3f2c4697e593c3be758a59'
    'lists\list-general-user.txt' = 'c441e09399a93a87bcab5028ac2638504bda7310c7439d2e5a957672f15e454a'
    'lists\list-general.txt' = '9f13cc5c46fead10e3be187e9157e0d6627e25699c7ef5f0cb244c932fb63183'
    'lists\list-google.txt' = '4104b8f5119f76a3642e3176987bbcf817d98daa4899a7ecf9ee2c254958e33b'
    'lists\managed-direct-ip.txt' = '6e0509e03da575c4b5881dfc5aff5c360deac3bb5f351e3011f7c2d328bc1a01'
    'lists\managed-direct.txt' = 'd9e38ccf45037ff829442fa2219e5dd9009f6b8873f600b7576d58af0af825aa'
    'lists\managed-web.txt' = '875509fba3fbf78c6cee1ab39a9645d6ac34747440c6074dd0106c8ab1012909'
    'lua\blobs.lua' = '7442f8f32d4d72ef6b24b754f02c9dbba2e40b0c609865350178a21ac984b18e'
    'lua\quic-upgrade.lua' = '3442b4a6a2cf17231750ea679a46f3f555a664f53b8fbf7d1b4cfb9b6d23c6b1'
    'lua\wssize-compensate.lua' = 'c35f447284eca0c3f17ac8520e004ef88230a74be3863e5dd6ece2d9a8e7b02a'
    'lua\wssize-retry.lua' = 'e4b9c19ce54f1ff5a6e8cd775147fc6e43d8bfeb6f1865210ee67a264a67608e'
    'lua\zapret-antidpi.lua' = 'e4e07321921e8f28d2e93844d51674eddff19901d04f8f659ae06d589edd7ce7'
    'lua\zapret-lib.lua' = '030c92f6b42d98348c4f7d2ffa1a27af6743baa0bb38fa45cc0a08d6b02ea150'
    'profiles\ALT.conf' = '8dacbab602e0e54354d71b934ccf452cb64bf3113c926174966283bd53faed77'
    'profiles\ALT10.conf' = 'f985422b4c717a4dbee8e38b77ed2cc5e681cae5740d45534d7888d35fbe0c34'
    'profiles\ALT11.conf' = 'fbe052702fd0745f1bc8744c18160a35cae39b8adb2dcbcea676cecec8a5f212'
    'profiles\ALT12.conf' = '64c3adc7bdc974d7d867415cabedfd9c006c0de4f930b8bc99e8b1081071e216'
    'profiles\ALT13.conf' = 'edaee1d9207b8d05a10bfffe8a1bd6b4291fc869517f577cc22c6a6929975404'
    'profiles\ALT14.conf' = '5f1d4163e88c04c6f81d98baf565b44779686e67e3d2840cf9d3cfdea92966b4'
    'profiles\ALT2.conf' = '680b335e405995bac06b38b6d6876cec683fa8c556a816822d8bcddefe5db127'
    'profiles\ALT3.conf' = 'df187989a26d2eda4d1b62a414700f32e599ee0724a9d916379644981794c882'
    'profiles\ALT4.conf' = '8fceefb746f04a734e7b07f73bfbdf7c3c3b7c48b35d2157d4aee79fe89c25f0'
    'profiles\ALT5.conf' = '949dd6c290596b2baa3e41825aa6073a89277e1fa547474c1e06749ea8982280'
    'profiles\ALT6.conf' = '083fd6b5e3c18e0a4eefcb735ae894791b508aecc692a0056c14d18e56226345'
    'profiles\ALT7.conf' = '026c39bfda6226637a5e2c22d4a95de182900be0ff99857f0ba1890abd5869b6'
    'profiles\ALT8.conf' = 'b7ee372e2d5666007929e29f405638bd046e7f3257ce75448969ffd6a89134df'
    'profiles\ALT9.conf' = 'cacc280e8a015c0e30f6f36b46ed379241ea9401fbab9d2a81c23dc9b5361994'
    'profiles\Discord-LAN.conf' = 'a4e313a25179b5e6519061f9d7d461e14f79ac47f1dd158c034319607a79d291'
    'profiles\EXP.conf' = 'c6e04ad3595f50d341cb412b3167f0711fa3c9f835d407f0c6f649b3a5f04766'
    'profiles\FAKE-TLS-AUTO-ALT.conf' = '32307531ed81cab866ad83de2cce5028a01228b0eca7d353bfe3ab20fb3f1456'
    'profiles\FAKE-TLS-AUTO-ALT2.conf' = '4ace024ef16ad29ee61d63c2be5d633cc36b73c0a0dffa575fa52b0211315826'
    'profiles\FAKE-TLS-AUTO-ALT3.conf' = 'c51d0d1f0fac0b4e157760cb8e4c53ddfac72e902997aeaba3569eed0c0ac34f'
    'profiles\FAKE-TLS-AUTO-ALT4.conf' = '7a317b2fd59820d820231a590b35477cd6039064d884c46f0364be0d5f5cc936'
    'profiles\FAKE-TLS-AUTO.conf' = '7257707e5eac2979239dcbfcde3e5cf1ae9c54a2574d905a145deb3386b2fcbe'
    'profiles\General.conf' = '00ea9bb72711f51cd07b973e3fe334dff4828baa00698febc3f0fc02befe53f1'
    'profiles\Hybrid.conf' = 'd9cfe3740437870e5fa00d684576ecaf1499b7d3228cc39503790290a7b3cab2'
    'profiles\SIMPLE-FAKE-ALT.conf' = 'ce4dd4139ecaaef14be0bd6f21a7418d9ce6281c9a17fecaabb704eb88de1e50'
    'profiles\SIMPLE-FAKE-ALT2.conf' = '72d6dcfb19cf043ae1070a51de0c5d163a25785b4138582f71f8c5aee7e395a3'
    'profiles\SIMPLE-FAKE.conf' = 'aad9a088f8ca9cc04d20f25f42ba80cc5dc7e0ef8523ad3d0f8b48ffb7fbb8dd'
    'profiles\VPN-Safe.conf' = '46cadfe0305de86995a9839efb0969c4ab69cff9eb8bb0d492fc78e0875d6ef7'
}

try {
    foreach ($moduleName in @('NetFix.Core.ps1','NetFix.Diagnostics.ps1','NetFix.Updater.ps1')) {
        $moduleFile = Join-Path $PSScriptRoot $moduleName
        if (-not [IO.File]::Exists($moduleFile)) { throw "Нет файла $moduleName. Извлеките весь архив." }
        . $moduleFile
    }
    $script:GuiModulePath = Join-Path $PSScriptRoot 'NetFix.Gui.ps1'
    if ($Action -eq 'Gui' -and [IO.File]::Exists($script:GuiModulePath)) { . $script:GuiModulePath }
    if ($OpenProfiles -and $Action -ne 'Gui') { throw 'Параметр OpenProfiles доступен только в графическом режиме.' }
    if ($InstallStamp -or $InstallProfile -or ($GuiPrompt -and $Action -eq 'Install')) {
        if ($Action -ne 'Install' -or -not $GuiPrompt -or $InstallStamp -cnotmatch '^(new|[a-f0-9]{64})\z' -or
            ($InstallProfile -and ($InstallProfile -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,63}\z' -or
            -not $script:Files.Contains("profiles\$InstallProfile.conf")))) {
            throw 'Неверные параметры установки из окна NetFix.'
        }
    }
    if ($ExpectedRunId -and ($Action -ne 'ApplyUpdate' -or $ExpectedRunId -cnotmatch '^[a-f0-9]{32}\z')) {
        throw 'Неверный идентификатор установки для обновления.'
    }
    if ($SyncBase) {
        if ($Action -ne 'ApplyUpdate') { throw 'Параметр SyncBase используется только при применении обновления.' }
        $SyncBase = Resolve-NetFixSyncBase $SyncBase
    }
    $script:NetFixContext = New-NetFixContext `
        -BaseDir $script:Base `
        -InstallDir $script:Root `
        -EngineRoot $script:Root `
        -AppVersion $script:AppVersion `
        -Files $script:Files
    $script:NetFixContext.SyncBase = $SyncBase
    [void](Set-NetFixContext $script:NetFixContext)
    $script:NetFixContext.Offline = [bool]$Offline
    if ($GuiPrompt -and $Action -in @('ApplyUpdate','Install')) { $script:NetFixContext.InteractivePrompter = New-NetFixDialogPrompter }
} catch {
    if ($MyInvocation.InvocationName -eq '.') { throw }
    Write-Host "[ОШИБКА] Не удалось загрузить NetFix. $($_.Exception.Message)" -ForegroundColor Red
    if ($Interactive -or $ElevatedWindow) { try { [void](Read-Host 'Enter для закрытия') } catch { Write-Verbose 'Ввод с консоли недоступен.' } }
    exit 2
}

function Invoke-NetFixConsoleUpdate {
    param($Context, [switch]$CheckOnly, [switch]$StageOnly)
    if ($Context.Offline) { throw 'Обновление в автономном режиме (-Offline) невозможно.' }
    $result = Invoke-NoVpnNetFixUpdate -Context $Context -CheckOnly:$CheckOnly -StageOnly:$StageOnly
    switch ($result.Mode) {
        'CheckOnly' { Say "$($result.Message) Для обновления через интернет запустите UPDATE.bat." INFO $Context }
        'Cancelled' { $Context.UpdateCancelled = $true }
        'NoRepo'    { throw $result.Message }
        default     { if (-not $result.Ok) { throw 'Проверка обновлений не удалась.' } }
    }
}

function Check-Web {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $failCount = 0
    if (Get-Command Invoke-BatchDiagnostics -ErrorAction SilentlyContinue) {
        $batch = Invoke-BatchDiagnostics -Context $ctx
        foreach ($item in @($batch.Results)) {
            $kind = if ($item.Ok) { 'OK' } else { 'WARN'; $failCount++ }
            Say "$($item.Category) | $($item.Target) — $($item.Note)" $kind $ctx
        }
    } else {
        $failCount += (Test-ConfiguredBrowserDoh -Context $ctx)
        foreach ($site in @('steamcommunity.com', 'discord.com', 'open.spotify.com', 'www.youtube.com', 'www.deviantart.com', 'www.reddit.com', 'x.com', 'example.com')) {
            $r = Invoke-WebProbe -Address ([uri]('https://' + $site + '/')) -Context $ctx
            if ($r.Ok) { Say "$site — $($r.Note) (ответ сайта)" OK $ctx }
            else { Say "$site — $($r.Note)" WARN $ctx; $failCount++ }
        }
    }
    Say 'Проверены только прямые ответы без прокси. Ошибка может означать защиту сайта от автоматических запросов. VPN способен изменить маршрут.' INFO $ctx
    Say 'Проверьте сайт или приложение, где возникла проблема. Если страница открывается, проверьте и нужное действие, например воспроизведение видео.' INFO $ctx
    return $failCount
}

function Show-SiteDiagnostics {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    Write-Host '1. Проверить Мастерскую Steam (главную страницу или конкретный предмет по ID)'
    Write-Host '2. Проверить DNS любого сайта (отдаёт ли провайдер IP-адрес, без открытия страницы)'
    switch (Read-Host 'Номер или Enter для выхода') {
        '1' {
            $id = Read-Host 'Цифровой ID общедоступного предмета или Enter для главной Мастерской'
            if (-not (Ask 'Проверить только steamcommunity.com без cookies, прокси и входа?' $ctx)) { return }
            if (Get-Command Test-SteamWorkshopDiagnostics -ErrorAction SilentlyContinue) {
                $res = Test-SteamWorkshopDiagnostics -ItemId $id -Context $ctx
                foreach ($r in @($res)) {
                    Say "Steam Workshop ($($r.Target)): $($r.Note)" $(if ($r.Ok) { 'OK' } else { 'WARN' }) $ctx
                }
            } else {
                $u = Get-WorkshopUri $id
                if (Test-OneHostDns -Name 'steamcommunity.com' -Context $ctx) {
                    $r = Invoke-WebProbe -Address $u -Context $ctx
                    Say ('Steam Workshop: ' + $r.Note) $(if ($r.Ok) { 'OK' } else { 'WARN' }) $ctx
                }
            }
            Say 'Даже HTTP 200 не доказывает загрузку содержимого. Откройте тот же общедоступный предмет в браузере без входа и в Steam. Если сломан только клиент, проверяйте клиент/сессию; если только закрытый лот, проверяьте доступность и права. Иллюстрации и API требуют отдельных запросов и здесь не проверялись.' INFO $ctx
        }
        '2' {
            $n = Test-NetFixHostName (Read-Host 'Введите только домен без пути')
            if (Ask ('Отправить один DNS-запрос для ' + $n + '?') $ctx) {
                [void](Test-OneHostDns -Name $n -Context $ctx)
            }
        }
        '' { return }
        default { throw 'Неверный пункт.' }
    }
}

function Show-Options {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') {
        throw 'Нет активной установки. Незавершённую операцию сначала отмените через UNDO.'
    }
    Assert-ScriptMatchesInstalledVersion -ActionLabel 'OPTIONS.bat' -Context $ctx
    $ahlOn = Get-StateAutoHostlist $ctx.State
    $ahlCnt = @(Get-AutoHostlistDomains -Context $ctx).Count
    $ahlLabel = if ($ahlOn) { 'ВКЛ' } else { 'ВЫКЛ' }
    $discTpl = Get-ActiveDiscordUdpTemplate -Context $ctx
    $discLabel = if ($discTpl) { $discTpl.Label } else { 'не распознан' }
    $updOn = ($ctx.State.PSObject.Properties.Name -contains 'AutoStage') -and [bool]$ctx.State.AutoStage
    $updLabel = if ($updOn) { 'ВКЛ' } else { 'ВЫКЛ' }
    $repoLabel = Get-UpdateRepo -Context $ctx
    if (-not $repoLabel) { $repoLabel = 'не задан (UPDATE-REPO.txt)' }
    $browsers = @($ctx.State.Policies | ForEach-Object {
        $bm = if (($_.PSObject.Properties.Name -contains 'Mode') -and $_.Mode -eq 'automatic') { 'мягкий' } else { 'строгий' }
        "$($_.Browser) ($bm)"
    })
    $browsersLabel = if ($browsers.Count) { $browsers -join ', ' } else { 'не настроен' }
    $prevLabel = if (($ctx.State.PSObject.Properties.Name -contains 'PreviousProfile') -and $ctx.State.PreviousProfile -and $ctx.State.PreviousProfile -ne $ctx.State.Profile) { " (предыдущий: $($ctx.State.PreviousProfile))" } else { '' }
    $profiles = @(Get-AvailableProfiles -Context $ctx -RunDir $ctx.RunDir)
    Write-Host ''
    Say "Текущее состояние (NetFix v$($ctx.AppVersion)):" INFO $ctx
    Write-Host "  Профиль обхода : $($ctx.State.Profile)$prevLabel"
    Write-Host "  Автопоиск ТСПУ : $ahlLabel (найдено сайтов: $ahlCnt)"
    Write-Host "  Голос Discord  : $discLabel"
    Write-Host "  DNS браузеров  : $browsersLabel"
    Write-Host "  Обновления     : $updLabel | GitHub: $repoLabel"
    Write-Host ''
    Write-Host '--- Обход блокировок ---'
    Write-Host '1. Сменить профиль обхода (если нужный сайт не открывается — пробный запуск с откатом)'
    Write-Host '8. Вернуть предыдущий профиль (быстрый откат на прошлый вариант)'
    Write-Host "9. Автопоиск заблокированных сайтов [сейчас: $ahlLabel] (сам добавляет домены при блокировке ТСПУ)"
    Write-Host '10. Списки сайтов: посмотреть/очистить автосписок, добавить сайт в обход или в исключения'
    Write-Host "12. Шаблон голоса Discord UDP [сейчас: $discLabel] (при «Нет маршрута» / «Подключение RTC»)"
    Write-Host ''
    Write-Host '--- Защищённый DNS в браузерах (если провайдер блокирует сайты по DNS) ---'
    Write-Host '2. Включить защищённый DNS (DoH) в Google Chrome (мягкий или строгий режим)'
    Write-Host '3. Включить защищённый DNS (DoH) в Mozilla Firefox (мягкий или строгий режим)'
    Write-Host '4. Отключить настройки DNS браузеров от NetFix (вернуть обычный DNS в Chrome/Firefox)'
    Write-Host ''
    Write-Host '--- Диагностика и обновления ---'
    Write-Host '5. Проверить Мастерскую Steam или DNS любого сайта'
    Write-Host '6. Проверить и установить обновление NetFix с GitHub (в 1 клик, без VPN, с проверкой SHA-256 и откатом)'
    Write-Host "7. Автопроверка обновлений раз в сутки [сейчас: $updLabel] (только уведомляет, сама не ставит)"
    Write-Host '11. Скачать оригинальную базу Zapret (Flowseal) в отдельную папку (текущую версию не трогает)'
    Write-Host ''
    Write-Host '13. Сохранить личные настройки и списки в новый ZIP'
    Write-Host '14. Восстановить настройки из своего ZIP с пробным запуском'
    $pick = Read-Host 'Введите номер пункта (или Enter для выхода)'
    if ($ctx.Offline -and $pick -in @('2','3','5','6','11')) { throw 'Этот пункт требует сети. Выбран режим -Offline.' }
    switch ($pick) {
        '13' {
            $path = (Read-Host 'Полный путь нового ZIP. Файл содержит личные данные, не пересылайте его').Trim().Trim('"')
            if (-not $path) { return }
            Export-NetFixBackup $path $ctx
            Say 'Личная копия настроек сохранена.' OK $ctx
        }
        '14' {
            $path = (Read-Host 'Полный путь к своей резервной копии ZIP').Trim().Trim('"')
            if (-not $path) { return }
            if (-not (Import-NetFixBackup $path $ctx)) { Say 'Импорт отменён.' INFO $ctx }
        }
        '1' {
            for ($i = 0; $i -lt $profiles.Count; $i++) {
                $mark = if ($profiles[$i] -eq $ctx.State.Profile) { ' [активен]' } else { '' }
                Write-Host ("{0}. {1}{2}" -f ($i + 1), $profiles[$i], $mark)
            }
            $sel = Read-Host 'Номер профиля (Enter = отмена)'; if (-not $sel) { return }
            $idx = 0; if (-not [int]::TryParse($sel, [ref]$idx) -or $idx -lt 1 -or $idx -gt $profiles.Count) { throw 'Неверный номер.' }
            $chosen = $profiles[$idx - 1]
            if (-not (Test-TcpTimestampsEnabled) -and (Get-ProfileText -Name $chosen -Context $ctx) -match 'tcp_ts=') {
                Say "В Windows не подтверждены RFC 1323 TCP Timestamps; профиль $chosen использует tcp_ts и может не работать. Рекомендуемые профили без tcp_ts: ALT2, General, ALT4, ALT6, ALT7, ALT8, ALT14, FAKE-TLS-AUTO* (без tcp_ts). Пробный запуск можно продолжить." WARN $ctx
            }
            if (Ask 'Сменить профиль своей службы?' $ctx) {
                if (-not $ctx.Offline) { $ctx.TrialGoal = Select-TrialGoal }
                Switch-Profile -Name $chosen -SkipTrial:$ctx.Offline -Context $ctx
            }
        }
        '2' { Set-NetFixBrowser -Browser 'Chrome' -Context $ctx }
        '3' { Set-NetFixBrowser -Browser 'Firefox' -Context $ctx }
        '4' { if (Ask 'Отменить DNS-политики, созданные NetFix?' $ctx) { Undo-Policies -Context $ctx; Say 'Готово. Перезапустите браузеры.' OK $ctx } }
        '5' { Show-SiteDiagnostics -Context $ctx }
        '6' { Invoke-NetFixConsoleUpdate -Context $ctx }
        '7' {
            $on = -not $updOn
            $ctx.State | Add-Member -NotePropertyName AutoStage -NotePropertyValue $on -Force
            Save-State -Context $ctx
            Say ('Автопроверка обновлений раз в сутки: ' + $(if ($on) { 'ВКЛ' } else { 'ВЫКЛ' })) INFO $ctx
        }
        '8' {
            if (($ctx.State.PSObject.Properties.Name -contains 'PreviousProfile') -and $ctx.State.PreviousProfile -and $ctx.State.PreviousProfile -ne $ctx.State.Profile) {
                Switch-Profile -Name $ctx.State.PreviousProfile -Revert -Context $ctx
            } else {
                Say 'Отдельного предыдущего профиля ещё нет.' INFO $ctx
            }
        }
        '9' {
            if ($ctx.State.Profile -in @('VPN-Safe','Discord-LAN')) { Say "В $($ctx.State.Profile) автообучение недоступно." INFO $ctx; return }
            $target = -not $ahlOn
            $prompt = if ($target) { 'Включить автопоиск заблокированных сайтов (autohostlist) и перезапустить службу?' } else { 'Выключить автопоиск заблокированных сайтов (autohostlist) и перезапустить службу?' }
            if (Ask $prompt $ctx) { Set-AutoHostlist -Enabled $target -Context $ctx }
        }
        '10' { Manage-AutoHostlist -Context $ctx }
        '11' { [void](Get-FlowsealUpstreamRelease -Context $ctx) }
        '12' { Set-DiscordUdpTemplate -Context $ctx }
        '' { return }
        default { throw 'Неверный пункт меню.' }
    }
}

function Invoke-NetFixEntry {
    $ctx = $script:NetFixContext
    Say "NetFix FriendPack v$($ctx.AppVersion) / база Zapret Flowseal 2.0.0. Статус службы и работа нужного сайта оцениваются отдельно." INFO $ctx
    if ($Action -eq 'Verify') {
        Test-Extracted -Context $ctx
        Test-Source -Context $ctx
        return 0
    }
    if ($Action -eq 'Gui') {
        if (-not (Get-Command Start-NetFixGui -ErrorAction SilentlyContinue)) {
            if (-not [IO.File]::Exists($script:GuiModulePath)) {
                throw "Модуль графического интерфейса не найден: $($script:GuiModulePath)"
            }
            . $script:GuiModulePath
        }
        [void](Start-NetFixGui -Context $ctx -OpenProfiles:$OpenProfiles)
        return 0
    }
    Test-System
    if ($Action -eq 'Check') {
        [void](Read-State -Context $ctx)
        if (-not $ctx.State -or $ctx.State.Phase -eq 'Restored') {
            Say 'Активная установка NetFix не найдена. Это не результат проверки сайтов.' WARN $ctx
        } elseif ($ctx.State.Phase -eq 'Active') {
            Assert-ScriptMatchesInstalledVersion -ActionLabel 'CHECK.bat' -Context $ctx
            Test-Engine -Context $ctx
            Verify-Own -Context $ctx
            $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
            $profKey = 'profiles\' + $ctx.State.Profile + '.conf'
            if ($manifest.Contains($profKey)) {
                Test-NetFixFileHash -Path (Join-Path $ctx.RunDir 'active.conf') -Expected $manifest[$profKey]
            }
            if ((Read-Svc -Name $ctx.ServiceName -Context $ctx).Image -ceq (Get-OwnImage -Context $ctx)) {
                $argsPath = Get-ActiveArgsPath -Context $ctx
                if (-not [IO.File]::Exists($argsPath) -or [IO.File]::ReadAllText($argsPath, [Text.UTF8Encoding]::new($false)) -cne (Get-ProfileArgs -Name $ctx.State.Profile -AutoHostlist (Get-StateAutoHostlist $ctx.State) -Context $ctx)) {
                    throw 'Файл active.args не совпадает с активным профилем.'
                }
            }
            $ahlState = if (Get-StateAutoHostlist $ctx.State) { 'ВКЛ' } else { 'ВЫКЛ' }
            $ahlCnt = @(Get-AutoHostlistDomains -Context $ctx).Count
            Say ('Служба работает; профиль: ' + $ctx.State.Profile + '; autohostlist: ' + $ahlState + ' (доменов: ' + $ahlCnt + ')') OK $ctx
            $wd = Get-WinDivertInfo -Context $ctx
            if ($wd) {
                $expectedWd = Join-Path $ctx.RunDir 'bin\WinDivert64.sys'
                if ($wd.FilePath -ieq $expectedWd) {
                    Say "Драйвер WinDivert: $($wd.Status) (актуальный путь: $($wd.FilePath))" OK $ctx
                } elseif (Test-OwnedWinDivertPath -FilePath $wd.FilePath -Context $ctx) {
                    Say "Драйвер WinDivert: $($wd.Status), путь $($wd.FilePath) (путь отличается от активного снимка)" WARN $ctx
                } else {
                    Say "Драйвер WinDivert: $($wd.Status), внешний путь $($wd.FilePath)" WARN $ctx
                }
            }
        } else {
            $plan = Get-NetFixRecoveryPlan $ctx.State
            throw "$($plan.Message) Откройте GUI.bat для выбора или OPTIONS.bat для восстановления."
        }
        if ($Offline) { Say 'Внешних запросов не было.' INFO $ctx; return 0 }
        if (Ask 'Провести отдельную диагностику Steam Workshop / домена?' $ctx) { Show-SiteDiagnostics -Context $ctx }
        if (Ask 'Запустить полную диагностику без прокси? Будут HTTPS-запросы к сервисам, DNS по UDP/53 открытым текстом, DoH и проверка UDP через STUN.' $ctx) {
            $n = Check-Web -Context $ctx
            if ($n -ne 0) { return 3 }
        }
        return 0
    }
    if ($Offline -and $Action -eq 'Update') { throw 'Для обновления нужна сеть. Выбран режим -Offline.' }
    if ($Action -in @('Install', 'ApplyUpdate')) {
        Test-Extracted -Context $ctx
        Assert-PlainPath $ctx.BaseDir
    }
    $needsElevation = -not (Test-NetFixIsElevated)
    if ($needsElevation -and $InstallStamp) { throw 'Установка требует подтверждения Windows. Изменения не начаты.' }
    if ($needsElevation -and $Action -in @('Update','Undo','Options')) {
        [void](Read-State -Context $ctx)
        if (-not $ctx.State -or $ctx.State.Phase -eq 'Restored') {
            if ($Action -eq 'Update') {
                Invoke-NetFixConsoleUpdate -Context $ctx -StageOnly
                if ($ctx.UpdateCancelled) { return 4 }
                return 0
            }
            if ($Action -eq 'Undo') { Restore-NetFix -Context $ctx; return 0 }
            throw 'Сначала установите NetFix через INSTALL.bat.'
        }
    }
    if ($needsElevation) {
        if ($ElevatedWindow) { throw 'Права администратора не предоставлены. Никаких изменений.' }
        $exe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $arguments = '-NoLogo -NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Action ' + $Action + ' -ElevatedWindow'
        if ($Offline) { $arguments += ' -Offline' }
        if ($GuiPrompt) { $arguments += ' -GuiPrompt' }
        if ($SyncBase) { $arguments += ' -SyncBase "' + $SyncBase + '"' }
        if ($ExpectedRunId) { $arguments += ' -ExpectedRunId ' + $ExpectedRunId }
        try {
            $child = Start-Process -FilePath $exe -ArgumentList $arguments -Verb RunAs -PassThru -Wait -WindowStyle Normal
            $script:DelegatedToElevated = $true
            return $child.ExitCode
        } catch {
            throw 'Отменён или недоступен запрос Windows на повышение прав; система не изменена.'
        }
    }
    $gate = Enter-NetFixConfiguration -Context $ctx
    try {
        if ($InstallStamp -and ((Get-NetFixInstallStamp -Context $ctx) -cne $InstallStamp -or
            ($ctx.State -and $ctx.State.Phase -notin @('Active','Restored')))) {
            throw 'Состояние изменилось во время запроса прав. Проверьте статус службы и повторите действие.'
        }
        if ($Action -in @('Options', 'Update') -and $ctx.State -and $ctx.State.Phase -in @('Prepared', 'Installing', 'TrialInstall', 'CommittingInstall', 'Restoring')) {
            Restore-NetFix -Context $ctx
            Say 'Незавершённая первая проба отменена.' WARN $ctx
            return 0
        }
        if ($Action -in @('Install', 'Options', 'Update') -and $ctx.State -and $ctx.State.Phase -eq 'Switching') {
            Repair-PendingProfile -Context $ctx
            return 0
        }
        if ($Action -in @('Install', 'Options', 'Update') -and $ctx.State -and $ctx.State.Phase -eq 'Updating') {
            Repair-PendingUpdate -Context $ctx
            return 0
        }
        switch ($Action) {
            'Install' { Install-NetFix -Context $ctx -TargetProfile $InstallProfile }
            'Options' { Show-Options -Context $ctx }
            'Undo' { Restore-NetFix -Context $ctx }
            'Update' { Invoke-NetFixConsoleUpdate -Context $ctx }
            'ApplyUpdate' {
                if ($ExpectedRunId -and (-not $ctx.State -or $ctx.State.Id -cne $ExpectedRunId)) {
                    throw 'Установка изменилась до применения обновления. Повторите проверку.'
                }
                Apply-NetFixUpdate -Context $ctx
            }
        }
        if (-not $InstallStamp -and -not $Offline -and -not $ctx.PendingUpdateExec -and $Action -in @('Install', 'Options') -and $ctx.State -and $ctx.State.Phase -eq 'Active' -and ($ctx.State.PSObject.Properties.Name -contains 'AutoStage') -and $ctx.State.AutoStage) {
            $today = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd')
            $stageDay = if ($ctx.State.PSObject.Properties.Name -contains 'StageDay') { [string]$ctx.State.StageDay } else { '' }
            if ($stageDay -ne $today) {
                try {
                    Invoke-NetFixConsoleUpdate -Context $ctx -CheckOnly
                    $ctx.State | Add-Member -NotePropertyName StageDay -NotePropertyValue $today -Force
                    Save-State -Context $ctx
                } catch {
                    Say ('Проверка обновлений не удалась. Рабочая версия не менялась. ' + $_.Exception.Message) WARN $ctx
                }
            }
        }
    } finally {
        Exit-NetFixConfiguration $gate
    }
    if ($ctx.PendingUpdateExec) {
        $resultCode = Invoke-PendingNetFixUpdate -Context $ctx
        if ($resultCode -eq 4) { Say 'Обновление отменено.' INFO $ctx; return 4 }
    }
    if ($ctx.UpdateCancelled) { return 4 }
    return 0
}

if ($MyInvocation.InvocationName -ne '.') {
    try {
        $rc = Invoke-NetFixEntry
        if ($ElevatedWindow -or ($Interactive -and -not $script:DelegatedToElevated)) { [void](Read-Host 'Enter для закрытия') }
        exit [int]$rc
    } catch {
        Say $_.Exception.Message FAIL $script:NetFixContext
        if ($GuiPrompt -and $Action -eq 'Install') {
            [void][Windows.MessageBox]::Show($_.Exception.Message, 'Установка NetFix', 'OK', 'Error')
            exit 5
        }
        if ($ElevatedWindow -or ($Interactive -and -not $script:DelegatedToElevated)) { [void](Read-Host 'Enter для закрытия') }
        exit 1
    }
}
