#requires -Version 5.1

function Get-UpdaterUtf8NoBom {
    return [Text.UTF8Encoding]::new($false)
}

function Get-UpdaterUtf8Bom {
    return [Text.UTF8Encoding]::new($true)
}

function Get-UpdaterDefaultEndpointConfig {
    return [pscustomobject]@{
        GitHubApiBase                      = 'https://api.github.com'
        GitHubCodeloadBase                 = 'https://codeload.github.com'
        GitHubWebBase                      = 'https://github.com'
        FlowsealRepo                       = 'Flowseal/zapret-discord-youtube'
        AllowTestLoopbackHttp              = $false
        StrictGitHubHosts                  = $true
        ForbidReleaseAssetsForNetFixUpdate = $true
        OnRequest                          = $null
    }
}

function Get-UpdaterEndpointConfig {
    param($Context = $null)

    $def = Get-UpdaterDefaultEndpointConfig
    if ($null -eq $Context -or -not $Context.PSObject.Properties['EndpointConfig'] -or $null -eq $Context.EndpointConfig) {
        return $def
    }

    $ep = $Context.EndpointConfig
    $pick = {
        param([string]$Name, $DefaultValue)
        if ($ep.PSObject.Properties[$Name] -and $null -ne $ep.$Name -and ([string]$ep.$Name -ne '')) {
            return $ep.$Name
        }
        return $DefaultValue
    }

    $allowLoopback = if ($ep.PSObject.Properties['AllowTestLoopbackHttp']) { [bool]$ep.AllowTestLoopbackHttp } else { $def.AllowTestLoopbackHttp }
    $strictHosts = if ($ep.PSObject.Properties['StrictGitHubHosts']) { [bool]$ep.StrictGitHubHosts } else { $def.StrictGitHubHosts }
    $forbidAssets = if ($ep.PSObject.Properties['ForbidReleaseAssetsForNetFixUpdate']) { [bool]$ep.ForbidReleaseAssetsForNetFixUpdate } else { $def.ForbidReleaseAssetsForNetFixUpdate }
    $onReq = if ($ep.PSObject.Properties['OnRequest'] -and $ep.OnRequest -is [scriptblock]) { $ep.OnRequest } else { $null }

    return [pscustomobject]@{
        GitHubApiBase                      = ([string](& $pick 'GitHubApiBase' $def.GitHubApiBase)).TrimEnd('/')
        GitHubCodeloadBase                 = ([string](& $pick 'GitHubCodeloadBase' $def.GitHubCodeloadBase)).TrimEnd('/')
        GitHubWebBase                      = ([string](& $pick 'GitHubWebBase' $def.GitHubWebBase)).TrimEnd('/')
        FlowsealRepo                       = [string](& $pick 'FlowsealRepo' $def.FlowsealRepo)
        AllowTestLoopbackHttp              = $allowLoopback
        StrictGitHubHosts                  = $strictHosts
        ForbidReleaseAssetsForNetFixUpdate = $forbidAssets
        OnRequest                          = $onReq
    }
}

function Resolve-UpdaterContext {
    param($Context = $null)

    if ($null -ne $Context) {
        return $Context
    }

    if (Get-Command Resolve-NetFixContext -ErrorAction SilentlyContinue) {
        return (Resolve-NetFixContext $null)
    }

    if (Get-Command New-NetFixContext -ErrorAction SilentlyContinue) {
        $base = if (Get-Variable -Name Base -Scope Script -ErrorAction SilentlyContinue) { [string]$script:Base } else { Split-Path -Parent $PSScriptRoot }
        $root = if (Get-Variable -Name Root -Scope Script -ErrorAction SilentlyContinue) { [string]$script:Root } else { Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'NetFix FriendPack 2' }
        $engRoot = if (Get-Variable -Name EngineRoot -Scope Script -ErrorAction SilentlyContinue) { [string]$script:EngineRoot } else { $root }
        $svcName = if (Get-Variable -Name Svc -Scope Script -ErrorAction SilentlyContinue) { [string]$script:Svc } else { 'NetFixFriendPack2' }
        $legacyName = if (Get-Variable -Name Legacy -Scope Script -ErrorAction SilentlyContinue) { [string]$script:Legacy } else { 'zapret' }
        $ctx = New-NetFixContext -BaseDir $base -InstallDir $root -EngineRoot $engRoot -ServiceName $svcName -LegacyServiceName $legacyName -IsSandbox:$false
        if (Get-Variable -Name State -Scope Script -ErrorAction SilentlyContinue) {
            if ($null -ne $script:State -and $ctx.PSObject.Properties['State']) { $ctx.State = $script:State }
        }
        if (Get-Variable -Name RunDir -Scope Script -ErrorAction SilentlyContinue) {
            if ($script:RunDir -and $ctx.PSObject.Properties['RunDir']) { $ctx.RunDir = $script:RunDir }
        }
        if (Get-Variable -Name AppVersion -Scope Script -ErrorAction SilentlyContinue) {
            if ($script:AppVersion -and $ctx.PSObject.Properties['AppVersion']) { $ctx.AppVersion = $script:AppVersion }
        }
        return $ctx
    }

    $baseDir = if (Get-Variable -Name Base -Scope Script -ErrorAction SilentlyContinue) { [string]$script:Base } else { Split-Path -Parent $PSScriptRoot }
    $installDir = if (Get-Variable -Name Root -Scope Script -ErrorAction SilentlyContinue) { [string]$script:Root } else { Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'NetFix FriendPack 2' }
    $engineRoot = if (Get-Variable -Name EngineRoot -Scope Script -ErrorAction SilentlyContinue) { [string]$script:EngineRoot } else { $installDir }
    $appVer = if (Get-Variable -Name AppVersion -Scope Script -ErrorAction SilentlyContinue) { [string]$script:AppVersion } else { '' }
    $stateObj = if (Get-Variable -Name State -Scope Script -ErrorAction SilentlyContinue) { $script:State } else { $null }
    $runDirVal = if (Get-Variable -Name RunDir -Scope Script -ErrorAction SilentlyContinue) { [string]$script:RunDir } else { '' }
    $filesVal = if (Get-Variable -Name Files -Scope Script -ErrorAction SilentlyContinue) { $script:Files } else { $null }

    return [pscustomobject]@{
        BaseDir           = $baseDir
        InstallDir        = $installDir
        EngineRoot        = $engineRoot
        ServiceName       = 'NetFixFriendPack2'
        LegacyServiceName = 'zapret'
        IsSandbox         = $false
        AppVersion        = $appVer
        State             = $stateObj
        RunDir            = $runDirVal
        Files             = $filesVal
        PendingUpdateExec = $null
        ServiceRunner     = $null
        PolicyStore       = $null
        ProxyProvider     = $null
        DryRunRunner      = $null
        EndpointConfig    = (Get-UpdaterDefaultEndpointConfig)
        SignatureVerifier = $null
        LogFile           = ''
    }
}

function Write-UpdaterSay {
    param(
        [string]$Text,
        [string]$Kind = 'INFO',
        $Context = $null
    )
    if (Get-Command Say -ErrorAction SilentlyContinue) {
        $cmd = Get-Command Say -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Parameters.ContainsKey('Context')) {
            Say -Text $Text -Kind $Kind -Context $Context
        } else {
            Say $Text $Kind
        }
        return
    }
    $color = switch ($Kind) { 'OK' { 'Green' } 'FAIL' { 'Red' } 'WARN' { 'Yellow' } default { 'Cyan' } }
    Write-Host "[$Kind] $Text" -ForegroundColor $color
}

function Invoke-UpdaterProgress {
    param(
        [scriptblock]$OnProgress = $null,
        [string]$Stage = '',
        [string]$Message = '',
        [int]$Percent = -1
    )
    if ($null -eq $OnProgress) { return }
    try {
        $null = & $OnProgress ([pscustomobject]@{
            Stage     = $Stage
            Message   = $Message
            Percent   = $Percent
            Timestamp = [DateTime]::UtcNow.ToString('o')
        })
    } catch { Write-Verbose "Не удалось показать ход обновления ($Stage)." }
}

function Test-UpdaterCancelled {
    param($CancellationToken = $null)
    if ($null -eq $CancellationToken) { return }
    if ($CancellationToken -is [Threading.CancellationToken]) {
        if ($CancellationToken.IsCancellationRequested) {
            throw ([OperationCanceledException]::new('Операция отменена пользователем.'))
        }
    } elseif ($CancellationToken.PSObject.Properties['IsCancellationRequested'] -and [bool]$CancellationToken.IsCancellationRequested) {
        throw ([OperationCanceledException]::new('Операция отменена пользователем.'))
    } elseif ($CancellationToken.PSObject.Properties['Token'] -and $CancellationToken.Token -is [Threading.CancellationToken]) {
        if ($CancellationToken.Token.IsCancellationRequested) {
            throw ([OperationCanceledException]::new('Операция отменена пользователем.'))
        }
    }
}

function Assert-UpdaterPlainPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (Get-Command Assert-PlainPath -ErrorAction SilentlyContinue) {
        Assert-PlainPath $Path
        return
    }
    $item = [IO.Path]::GetFullPath($Path)
    while ($item) {
        if (Test-Path -LiteralPath $item) {
            if (([IO.File]::GetAttributes($item) -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw "Ссылка или точка подключения вместо обычного файла или каталога: $item"
            }
        }
        $item = [IO.Path]::GetDirectoryName($item)
    }
}

function Get-UpdaterFileHash {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
}

function Assert-UpdaterFileHash {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Expected
    )
    if (-not [IO.File]::Exists($Path)) {
        throw "Нет файла $Path. Распакуйте весь архив. Проверьте уведомления защиты Windows."
    }
    $actual = Get-UpdaterFileHash -Path $Path
    if ($actual -ine $Expected) {
        throw "Контрольная сумма не совпала: $Path"
    }
}

function Write-UpdaterAtomic {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )
    if (Get-Command Write-Atomic -ErrorAction SilentlyContinue) {
        Write-Atomic $Path $Content
        return
    }
    $utf8 = Get-UpdaterUtf8NoBom
    $parent = [IO.Path]::GetDirectoryName($Path)
    if ($parent) { [void][IO.Directory]::CreateDirectory($parent) }
    $tmp = $Path + '.' + [guid]::NewGuid().ToString('N') + '.tmp'
    [IO.File]::WriteAllText($tmp, $Content, $utf8)
    if ([IO.File]::Exists($Path)) {
        [IO.File]::Replace($tmp, $Path, ($Path + '.prev'), $true)
    } else {
        [IO.File]::Move($tmp, $Path)
    }
}

function Set-UpdaterContextProperty {
    param(
        [Parameter(Mandatory = $true)]$Context,
        [Parameter(Mandatory = $true)][string]$Name,
        $Value
    )
    if ($Context.PSObject.Properties[$Name]) {
        $Context.$Name = $Value
    } else {
        $Context | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force
    }
}

function Get-UpdaterContextProperty {
    param(
        $Context,
        [string]$Name,
        $DefaultValue = $null
    )
    if ($null -eq $Context) { return $DefaultValue }
    if ($Context.PSObject.Properties[$Name]) { return $Context.$Name }
    return $DefaultValue
}

function Get-UpdaterStatePath {
    param($Context)
    $installDir = [string](Get-UpdaterContextProperty $Context 'InstallDir' '')
    if (-not $installDir) {
        $installDir = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'NetFix FriendPack 2'
    }
    return (Join-Path $installDir 'state.json')
}

function Read-UpdaterState {
    param($Context)
    if (Get-Command Read-State -ErrorAction SilentlyContinue) {
        $cmd = Get-Command Read-State -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Parameters.ContainsKey('Context')) {
            return (Read-State -Context $Context)
        }
    }
    $statePath = Get-UpdaterStatePath $Context
    if (-not [IO.File]::Exists($statePath)) {
        Set-UpdaterContextProperty $Context 'State' $null
        return $null
    }
    Assert-UpdaterPlainPath $statePath
    $utf8 = Get-UpdaterUtf8NoBom
    $s = [IO.File]::ReadAllText($statePath, $utf8) | ConvertFrom-Json -ErrorAction Stop
    Set-UpdaterContextProperty $Context 'State' $s
    if ($s.PSObject.Properties['Id'] -and [string]$s.Id -cmatch '^[a-f0-9]{32}$') {
        $engRoot = [string](Get-UpdaterContextProperty $Context 'EngineRoot' (Get-UpdaterContextProperty $Context 'InstallDir' ''))
        if ($engRoot) {
            Set-UpdaterContextProperty $Context 'RunDir' (Join-Path (Join-Path $engRoot 'runs') ([string]$s.Id))
        }
    }
    return $s
}

function Save-UpdaterState {
    param($Context)
    if (Get-Command Save-State -ErrorAction SilentlyContinue) {
        $cmd = Get-Command Save-State -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Parameters.ContainsKey('Context')) {
            Save-State -Context $Context
            return
        }
    }
    $stateObj = Get-UpdaterContextProperty $Context 'State' $null
    if ($null -eq $stateObj) { throw 'Нет состояния для сохранения.' }
    $statePath = Get-UpdaterStatePath $Context
    $json = $stateObj | ConvertTo-Json -Depth 10
    Write-UpdaterAtomic -Path $statePath -Content $json
    if ([IO.File]::ReadAllText($statePath, (Get-UpdaterUtf8NoBom)) -cne $json) {
        throw 'Не удалось подтвердить запись state.json.'
    }
}

function Get-UpdaterPackageVersion {
    param($Context)
    $appVerStr = [string](Get-UpdaterContextProperty $Context 'AppVersion' '')
    if (-not $appVerStr -and (Get-Variable -Name AppVersion -Scope Script -ErrorAction SilentlyContinue)) {
        $appVerStr = [string]$script:AppVersion
    }
    if (-not $appVerStr) {
        $baseDir = [string](Get-UpdaterContextProperty $Context 'BaseDir' '')
        if ($baseDir) {
            $nfPath = Join-Path $baseDir 'scripts\NetFix.ps1'
            if ([IO.File]::Exists($nfPath)) {
                $txt = [IO.File]::ReadAllText($nfPath, (Get-UpdaterUtf8NoBom))
                if ($txt -match '(?m)^\$script:AppVersion=''(\d{1,4}\.\d{1,4}\.\d{1,4})''') {
                    $appVerStr = $Matches[1]
                }
            }
        }
    }
    if ($appVerStr -cmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}\z') { return [version]$appVerStr }
    return [version]'0.0.0'
}

function Get-UpdaterCurrentVersion {
    param($Context)
    $state = Get-UpdaterContextProperty $Context 'State'
    if ($state -and $state.Phase -eq 'Active') {
        $installed = [string](Get-UpdaterContextProperty $state 'AppVersion' '')
        if ($installed -cmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}\z') { return [version]$installed }
        # В старых журналах версия отсутствует. Версия распакованной папки не доказывает обновление.
        return [version]'0.0.0'
    }
    return Get-UpdaterPackageVersion $Context
}

function Get-NetFixUpdateMessage {
    param($Context, $Info)
    $folder = Get-UpdaterPackageVersion $Context
    $current = Get-UpdaterCurrentVersion $Context
    $latest = $Info.Version
    $state = Get-UpdaterContextProperty $Context 'State'
    if (-not $state -or $state.Phase -eq 'Restored') {
        $hint = if ($Info.UpToDate) { 'Для установки откройте START.bat.' } else { "Можно скачать версию $latest." }
        return "Служба не установлена. Версия в этой папке — $folder. $hint"
    }
    if ($state.Phase -ne 'Active') { return 'Сначала завершите предыдущую операцию или выполните восстановление.' }
    if (Get-UpdaterContextProperty $Context 'ServiceRunner') {
        try { $service = Assert-Owned -Context $Context } catch { $service = $null }
        if (-not $service) {
            return "Не удалось подтвердить установку службы. Проверьте её состояние на вкладке «Обзор и служба». На GitHub доступна версия $latest."
        }
    }
    $message = if ($current -eq [version]'0.0.0') { 'Не удалось определить версию службы.' } else { "Установлена версия $current." }
    if ($latest -gt $current) { $message += " Доступна версия $latest." }
    else { $message += ' Новых версий на GitHub нет.' }
    $base = Get-UpdaterContextProperty $Context 'BaseDir'
    if ($folder -gt $current -and $folder -ge $latest -and $base -and [IO.Directory]::Exists((Join-Path $base 'payload'))) {
        $message += " Для установки $folder из этой папки нажмите «Установить / Обновить службу» в START.bat."
    }
    return $message
}

function Get-UpdaterRepo {
    param($Context = $null)

    if (Get-Command Get-UpdateRepo -ErrorAction SilentlyContinue) {
        $cmd = Get-Command Get-UpdateRepo -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Parameters.ContainsKey('Context')) {
            $r = Get-UpdateRepo -Context $Context
            if ($r) { return $r }
        }
    }

    $candidates = [Collections.Generic.List[string]]::new()
    $baseDir = [string](Get-UpdaterContextProperty $Context 'BaseDir' '')
    $installDir = [string](Get-UpdaterContextProperty $Context 'InstallDir' '')
    if ($baseDir) { $candidates.Add((Join-Path $baseDir 'UPDATE-REPO.txt')) }
    if ($installDir) { $candidates.Add((Join-Path $installDir 'UPDATE-REPO.txt')) }
    $fallbackBase = Split-Path -Parent $PSScriptRoot
    if ($fallbackBase -and $fallbackBase -ine $baseDir) {
        $candidates.Add((Join-Path $fallbackBase 'UPDATE-REPO.txt'))
    }

    $utf8 = Get-UpdaterUtf8NoBom
    foreach ($cand in $candidates) {
        if (-not [IO.File]::Exists($cand)) { continue }
        Assert-UpdaterPlainPath $cand
        $text = [IO.File]::ReadAllText($cand, $utf8)
        if ([string]::IsNullOrWhiteSpace($text)) { continue }
        foreach ($raw in ($text -split '\r?\n')) {
            $line = $raw.Trim()
            if (-not $line -or $line.StartsWith('#')) { continue }
            $line = $line -replace '^https?://github\.com/', ''
            $line = ($line.Trim('/') -replace '\.git$', '')
            if ($line -cnotmatch '^(?!\.{1,2}/)(?![^/]+/\.{1,2}\z)[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\z') {
                throw "Неверный формат репозитория GitHub в UPDATE-REPO.txt. Нужен формат owner/repo."
            }
            return $line
        }
    }
    return $null
}

function Test-UpdaterAuthenticodeSignature {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        $Context = $null
    )
    if (-not [IO.File]::Exists($FilePath)) {
        return [pscustomobject]@{ Valid = $false; Status = 'FileNotFound' }
    }
    $verifier = Get-UpdaterContextProperty $Context 'SignatureVerifier' $null
    if ($null -ne $verifier) {
        $res = $null
        if ($verifier -is [scriptblock]) {
            $res = & $verifier $FilePath
        } elseif ($verifier.PSObject.Methods['Verify']) {
            $res = $verifier.Verify($FilePath)
        } elseif ($verifier.PSObject.Methods['GetSignature']) {
            $res = $verifier.GetSignature($FilePath)
        }
        if ($res -is [bool]) {
            return [pscustomobject]@{ Valid = [bool]$res; Status = $(if ($res) { 'Valid' } else { 'Invalid' }) }
        }
        if ($null -ne $res) {
            if ($res.PSObject.Properties['Valid']) {
                $st = if ($res.PSObject.Properties['Status']) { [string]$res.Status } else { if ($res.Valid) { 'Valid' } else { 'Invalid' } }
                return [pscustomobject]@{ Valid = [bool]$res.Valid; Status = $st }
            }
            if ($res.PSObject.Properties['Status']) {
                $st = [string]$res.Status
                return [pscustomobject]@{ Valid = ($st -eq 'Valid'); Status = $st }
            }
        }
        return [pscustomobject]@{ Valid = $false; Status = 'Unknown' }
    }

    $sig = Get-AuthenticodeSignature -LiteralPath $FilePath
    return [pscustomobject]@{
        Valid  = ($sig.Status -eq 'Valid')
        Status = [string]$sig.Status
    }
}

function Test-GitHubReleaseUri {
    param(
        [Parameter(Mandatory = $true)][uri]$Uri,
        $EndpointConfig = $null,
        [switch]$ForNetFixUpdate,
        [string]$AttestationRepositoryId = ''
    )

    if ($AttestationRepositoryId) {
        if (-not $ForNetFixUpdate -or $AttestationRepositoryId -cnotmatch '^[1-9][0-9]{0,18}\z' -or
            -not $Uri.IsAbsoluteUri -or $Uri.Scheme -cne 'https' -or $Uri.Port -ne 443 -or $Uri.UserInfo -or $Uri.Fragment -or
            $Uri.Host -cne 'tmaproduction.blob.core.windows.net' -or
            $Uri.AbsolutePath -cnotmatch "^/attestations/$AttestationRepositoryId/[0-9]{4}/[0-9]{2}/[0-9]{2}/[0-9]+\.json\.sn\z") {
            throw 'Недопустимый адрес подписи GitHub.'
        }
        return
    }
    if ($null -eq $Uri -or -not [string]::IsNullOrEmpty($Uri.UserInfo)) {
        throw "Недопустимый адрес загрузки: $Uri"
    }

    $ep = if ($null -ne $EndpointConfig) { $EndpointConfig } else { Get-UpdaterDefaultEndpointConfig }
    $forbidAssets = if ($ep.PSObject.Properties['ForbidReleaseAssetsForNetFixUpdate']) { [bool]$ep.ForbidReleaseAssetsForNetFixUpdate } else { $true }
    $allowLoopback = if ($ep.PSObject.Properties['AllowTestLoopbackHttp']) { [bool]$ep.AllowTestLoopbackHttp } else { $false }
    $strictHosts = if ($ep.PSObject.Properties['StrictGitHubHosts']) { [bool]$ep.StrictGitHubHosts } else { $true }

    $hostLower = $Uri.Host.ToLowerInvariant()
    if ($ForNetFixUpdate -and $forbidAssets) {
        if ($hostLower -in @('release-assets.githubusercontent.com', 'objects.githubusercontent.com') -or $Uri.AbsolutePath -match '(?i)/releases/download/') {
            throw "В режиме обновления без VPN обращение к release-assets (/releases/download/) запрещено: $Uri"
        }
    }

    if ($allowLoopback -and -not $strictHosts -and $Uri.Scheme -ceq 'http' -and $hostLower -in @('127.0.0.1', 'localhost')) {
        if ($ForNetFixUpdate -and $forbidAssets) {
            $allowedBases = @()
            foreach ($bProp in @('GitHubApiBase', 'GitHubCodeloadBase', 'GitHubWebBase')) {
                if ($ep.PSObject.Properties[$bProp] -and $ep.$bProp) {
                    try {
                        $bUri = [uri]([string]$ep.$bProp)
                        $allowedBases += $bUri.Authority.ToLowerInvariant()
                    } catch { throw 'Некорректный адрес тестового сервера NetFix.' }
                }
            }
            if ($allowedBases.Count -gt 0 -and ($Uri.Authority.ToLowerInvariant() -notin $allowedBases)) {
                throw "Недопустимый тестовый узел для обновления NetFix без VPN: $Uri"
            }
        }
        return
    }

    if ($Uri.Scheme -cne 'https' -or $Uri.Port -ne 443) {
        throw "Недопустимая схема или порт загрузки: $Uri"
    }

    $allowedGitHubHosts = @('github.com', 'api.github.com', 'codeload.github.com', 'release-assets.githubusercontent.com', 'objects.githubusercontent.com')
    if ($ForNetFixUpdate -and $forbidAssets) {
        $allowedGitHubHosts = @('github.com', 'api.github.com', 'codeload.github.com')
    }
    if ($hostLower -cnotin $allowedGitHubHosts) {
        throw "Недопустимый узел загрузки: $Uri"
    }
}

function Format-UpdaterGitHubError {
    param(
        [Exception]$Err,
        [uri]$Uri,
        [int]$TimeoutSec
    )
    $hostLabel = if ($Uri -and $Uri.Host) { $Uri.Host } else { 'github.com' }
    $e = $Err
    while ($e) {
        if ($e -is [OperationCanceledException] -or $e -is [TimeoutException]) {
            return "Тайм-аут ($TimeoutSec с) или отмена при обращении к $hostLabel."
        }
        if ($e -is [Security.Authentication.AuthenticationException]) {
            return "Ошибка TLS при обращении к $hostLabel."
        }
        if ($e -is [Net.Sockets.SocketException]) {
            return "Сетевая ошибка ($($e.SocketErrorCode)) при обращении к $hostLabel."
        }
        $e = $e.InnerException
    }
    $msg = if ($Err) { $Err.GetBaseException().Message } else { 'неизвестная ошибка' }
    return "Ошибка при обращении к ${hostLabel}: $msg"
}

function Read-UpdaterChunk {
    param([IO.Stream]$Stream, [byte[]]$Buffer, [Threading.CancellationToken]$Token)
    # В .NET Framework сетевой поток может игнорировать токен, пока не поступит очередной байт.
    $task = $Stream.ReadAsync($Buffer, 0, $Buffer.Length, $Token)
    while (-not $task.IsCompleted) {
        if ($Token.IsCancellationRequested) {
            $Stream.Dispose()
            $Token.ThrowIfCancellationRequested()
        }
        [void]$task.Wait(100)
    }
    return $task.GetAwaiter().GetResult()
}

function Invoke-GitHubDownload {
    param(
        [Parameter(Mandatory = $true)][uri]$Url,
        [string]$DestPath = '',
        [int]$MaxRedirects = 5,
        [int64]$MaxBytes = 67108864,
        [int64]$ExactBytes = 0,
        [ValidateRange(1,3600)][int]$TimeoutSec = 25,
        [string]$Accept = '',
        [switch]$DirectOnly = $true,
        $Context = $null,
        $EndpointConfig = $null,
        [switch]$ForNetFixUpdate,
        [string]$AttestationRepositoryId = '',
        [scriptblock]$OnProgress = $null,
        $CancellationToken = $null
    )

    Add-Type -AssemblyName System.Net.Http
    if ($AttestationRepositoryId -and ($MaxRedirects -ne 0 -or $DestPath -or -not $DirectOnly)) { throw 'Недопустимый запрос подписи.' }
    $ep = if ($null -ne $EndpointConfig) { $EndpointConfig } else { Get-UpdaterEndpointConfig $Context }
    $appVer = [string](Get-UpdaterPackageVersion $Context)
    $utf8 = Get-UpdaterUtf8NoBom

    $saveTls = [Net.ServicePointManager]::SecurityProtocol
    try {
        $tls = [Net.SecurityProtocolType]::Tls12
        if ([Enum]::IsDefined([Net.SecurityProtocolType], 'Tls13')) { $tls = $tls -bor [Net.SecurityProtocolType]::Tls13 }
        [Net.ServicePointManager]::SecurityProtocol = $tls

        $proxyModes = @($false)
        if (-not $DirectOnly) {
            try {
                $sysProxy = [Net.WebRequest]::GetSystemWebProxy()
                if ($sysProxy -and -not $sysProxy.IsBypassed($Url)) {
                    $proxyUri = $sysProxy.GetProxy($Url)
                    if ($proxyUri -and $proxyUri.AbsoluteUri -ine $Url.AbsoluteUri) {
                        $proxyModes = @($true, $false)
                    }
                }
            } catch {
                $proxyModes = @($false)
            }
        }

        $lastErr = $null
        foreach ($useProxy in $proxyModes) {
            $handler = $null
            $client = $null
            $resp = $null
            $cancel = $null
            $linkedCancel = $null
            $part = $null
            $curUri = $Url
            try {
                Test-UpdaterCancelled $CancellationToken

                $handler = [Net.Http.HttpClientHandler]::new()
                $handler.AllowAutoRedirect = $false
                $handler.UseCookies = $false
                if ($DirectOnly -or -not $useProxy) {
                    $handler.UseProxy = $false
                    $handler.Proxy = $null
                } else {
                    $handler.UseProxy = $true
                }

                $client = [Net.Http.HttpClient]::new($handler)
                $client.Timeout = [TimeSpan]::FromSeconds($TimeoutSec)
                $client.DefaultRequestHeaders.UserAgent.ParseAdd("NetFix-FriendPack-Updater/$appVer")
                if ($ForNetFixUpdate -and $Url.Host -eq 'api.github.com') {
                    $client.DefaultRequestHeaders.Add('X-GitHub-Api-Version', '2022-11-28')
                }
                if ($Accept) {
                    $client.DefaultRequestHeaders.Accept.ParseAdd($Accept)
                }

                $u = $Url
                for ($hop = 0; $hop -le $MaxRedirects; $hop++) {
                    Test-UpdaterCancelled $CancellationToken
                    $curUri = $u
                    Test-GitHubReleaseUri -Uri $u -EndpointConfig $ep -ForNetFixUpdate:$ForNetFixUpdate -AttestationRepositoryId $AttestationRepositoryId

                    if (-not $AttestationRepositoryId -and $ep.PSObject.Properties['OnRequest'] -and $ep.OnRequest -is [scriptblock]) {
                        $reqNote = [pscustomobject]@{
                            Uri          = $u
                            Url          = $u.AbsoluteUri
                            AbsoluteUri  = $u.AbsoluteUri
                            Host         = $u.Host
                            AbsolutePath = $u.AbsolutePath
                            Method       = 'GET'
                            DirectOnly   = [bool]($DirectOnly -or -not $useProxy)
                        }
                        $reqNote | Add-Member -MemberType ScriptMethod -Name 'ToString' -Value { return $this.AbsoluteUri } -Force
                        $null = & $ep.OnRequest $reqNote
                    }

                    $reqToken = [Threading.CancellationToken]::None
                    if ($CancellationToken -is [Threading.CancellationToken]) {
                        $reqToken = $CancellationToken
                    } elseif ($null -ne $CancellationToken -and $CancellationToken.PSObject.Properties['Token'] -and $CancellationToken.Token -is [Threading.CancellationToken]) {
                        $reqToken = $CancellationToken.Token
                    }

                    $resp = $client.GetAsync($u, [Net.Http.HttpCompletionOption]::ResponseHeadersRead, $reqToken).GetAwaiter().GetResult()
                    $code = [int]$resp.StatusCode
                    if ($code -in @(301, 302, 303, 307, 308) -and $resp.Headers.Location) {
                        $next = [uri]::new($u, $resp.Headers.Location)
                        if ($hop -eq $MaxRedirects) {
                            $loc = $next.AbsoluteUri
                            return [pscustomobject]@{ StatusCode = $code; Location = $loc; Text = $null; Bytes = 0L }
                        }
                        $resp.Dispose()
                        $resp = $null
                        $u = $next
                        $curUri = $next
                        continue
                    }
                    break
                }

                $code = [int]$resp.StatusCode
                if ($useProxy -and $proxyModes.Count -gt 1 -and $code -in @(407, 502, 503, 504)) {
                    throw "Ошибка прокси HTTP $code"
                }
                if ($MaxRedirects -eq 0 -and $code -in @(301, 302, 303, 307, 308)) {
                    $loc = if ($resp.Headers.Location) { ([uri]::new($u, $resp.Headers.Location)).AbsoluteUri } else { '' }
                    return [pscustomobject]@{ StatusCode = $code; Location = $loc; Text = $null; Bytes = 0L }
                }
                if ($code -ne 200) {
                    return [pscustomobject]@{ StatusCode = $code; Location = ''; Text = $null; Bytes = 0L }
                }

                $cl = $resp.Content.Headers.ContentLength
                if ($null -ne $cl) {
                    if ($ExactBytes -gt 0 -and $cl -ne $ExactBytes) {
                        throw "Размер файла на сервере ($cl) не совпадает с ожидаемым ($ExactBytes)."
                    }
                    if ($cl -gt $MaxBytes) {
                        throw "Файл превышает допустимый размер ($MaxBytes Б)."
                    }
                }

                $cancel = [Threading.CancellationTokenSource]::new($TimeoutSec * 1000)
                $activeToken = $cancel.Token
                if ($CancellationToken -is [Threading.CancellationToken]) {
                    $linkedCancel = [Threading.CancellationTokenSource]::CreateLinkedTokenSource($cancel.Token, $CancellationToken)
                    $activeToken = $linkedCancel.Token
                } elseif ($null -ne $CancellationToken -and $CancellationToken.PSObject.Properties['Token'] -and $CancellationToken.Token -is [Threading.CancellationToken]) {
                    $linkedCancel = [Threading.CancellationTokenSource]::CreateLinkedTokenSource($cancel.Token, $CancellationToken.Token)
                    $activeToken = $linkedCancel.Token
                }

                $ins = $resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
                try {
                    if ($DestPath) {
                    Assert-UpdaterPlainPath $DestPath
                        $destDir = [IO.Path]::GetDirectoryName($DestPath)
                        if ($destDir) { [void][IO.Directory]::CreateDirectory($destDir) }
                        $part = $DestPath + '.' + [guid]::NewGuid().ToString('N') + '.part'
                        $outs = [IO.File]::Open($part, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
                        $n = 0L
                        try {
                            $buf = New-Object byte[] 32768
                            while (($take = Read-UpdaterChunk $ins $buf $activeToken) -gt 0) {
                                $n += $take
                                if ($ExactBytes -gt 0 -and $n -gt $ExactBytes) { throw 'Превышен ожидаемый размер файла.' }
                                if ($n -gt $MaxBytes) { throw 'Превышен максимально допустимый размер файла.' }
                                $outs.Write($buf, 0, $take)
                                if ($null -ne $OnProgress -and $null -ne $cl -and $cl -gt 0) {
                                    $pct = [int][Math]::Min(100, [Math]::Round(($n * 100.0) / $cl))
                                    Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Download' -Message "Загружено $n / $cl Б" -Percent $pct
                                }
                            }
                        } finally {
                            $outs.Dispose()
                        }
                        if ($ExactBytes -gt 0 -and $n -ne $ExactBytes) {
                            throw "Файл загружен не полностью ($n из $ExactBytes Б)."
                        }
                    Test-UpdaterCancelled $CancellationToken
                    if ($null -ne $cl -and $n -ne $cl) { throw "Файл загружен не полностью ($n из $cl Б)." }
                    if ([IO.File]::Exists($DestPath)) { [IO.File]::Replace($part, $DestPath, [NullString]::Value, $true) }
                    else { [IO.File]::Move($part, $DestPath) }
                        $part = $null
                        return [pscustomobject]@{ StatusCode = 200; Location = ''; Text = $null; Bytes = $n }
                    } else {
                        $ms = [IO.MemoryStream]::new()
                        try {
                            $buf = New-Object byte[] 8192
                            $n = 0L
                            while (($take = Read-UpdaterChunk $ins $buf $activeToken) -gt 0) {
                                $n += $take
                                if ($n -gt $MaxBytes) { throw 'Ответ сервера слишком большой.' }
                                $ms.Write($buf, 0, $take)
                            }
                        Test-UpdaterCancelled $CancellationToken
                        if ($null -ne $cl -and $n -ne $cl) { throw "Ответ получен не полностью ($n из $cl Б)." }
                            $txt = if ($AttestationRepositoryId) {
                                ConvertFrom-NetFixAttestationBlock -Data $ms.ToArray() -CancellationToken $activeToken
                            } else { $utf8.GetString($ms.ToArray()) }
                            return [pscustomobject]@{ StatusCode = 200; Location = ''; Text = $txt; Bytes = $n }
                        } finally {
                            $ms.Dispose()
                        }
                    }
                } finally {
                    $ins.Dispose()
                }
            } catch {
                Test-UpdaterCancelled $CancellationToken
                if ($AttestationRepositoryId) { throw 'Не удалось получить подпись с сервера GitHub.' }
                if ($cancel -and $cancel.IsCancellationRequested) { throw "Время чтения ответа GitHub истекло ($TimeoutSec с)." }
                if ($_.Exception.Message -match 'запрещено|Недопустимый|Превышен|не совпадает|не полностью|слишком большой') {
                    $lastErr = $_.Exception.Message
                } else {
                    $lastErr = Format-UpdaterGitHubError -Err $_.Exception -Uri $curUri -TimeoutSec $TimeoutSec
                }
                if (-not ($useProxy -and $proxyModes.Count -gt 1)) {
                    throw $lastErr
                }
            } finally {
                if ($resp) { $resp.Dispose() }
                if ($client) { $client.Dispose() }
                if ($linkedCancel) { $linkedCancel.Dispose() }
                if ($cancel) { $cancel.Dispose() }
                if ($part -and [IO.File]::Exists($part)) {
                    try { [IO.File]::Delete($part) }
                    catch { Write-UpdaterSay -Text "Не удалось удалить незавершённую загрузку: $part" -Kind WARN -Context $Context }
                }
            }
        }
        throw $lastErr
    } finally {
        [Net.ServicePointManager]::SecurityProtocol = $saveTls
    }
}

# Поддерживаем профиль подписанных выпусков NetFix (Sigstore v0.3, DSSE, Rekor v1).
# Открытые ключи берём из проверенного TUF trusted_root, а не из скачанного комплекта.
# Обновлять вместе с проверкой реальных выпусков через gh attestation verify.
function Get-NetFixSigningTrust {
    return @{
        FulcioRoot = 'MIIB9zCCAXygAwIBAgIUALZNAPFdxHPwjeDloDwyYChAO/4wCgYIKoZIzj0EAwMwKjEVMBMGA1UEChMMc2lnc3RvcmUuZGV2MREwDwYDVQQDEwhzaWdzdG9yZTAeFw0yMTEwMDcxMzU2NTlaFw0zMTEwMDUxMzU2NThaMCoxFTATBgNVBAoTDHNpZ3N0b3JlLmRldjERMA8GA1UEAxMIc2lnc3RvcmUwdjAQBgcqhkjOPQIBBgUrgQQAIgNiAAT7XeFT4rb3PQGwS4IajtLk3/OlnpgangaBclYpsYBr5i+4ynB07ceb3LP0OIOZdxexX69c5iVuyJRQ+Hz05yi+UF3uBWAlHpiS5sh0+H2GHE7SXrk1EC5m1Tr19L9gg92jYzBhMA4GA1UdDwEB/wQEAwIBBjAPBgNVHRMBAf8EBTADAQH/MB0GA1UdDgQWBBRYwB5fkUWlZql6zJChkyLQKsXF+jAfBgNVHSMEGDAWgBRYwB5fkUWlZql6zJChkyLQKsXF+jAKBggqhkjOPQQDAwNpADBmAjEAj1nHeXZp+13NWBNa+EDsDP8G1WWg1tCMWP/WHPqpaVo0jhsweNFZgSs0eE7wYI4qAjEA2WB9ot98sIkoF3vZYdd3/VtWB5b9TNMea7Ix/stJ5TfcLLeABLE4BNJOsQ4vnBHJ'
        FulcioIssuer = 'MIICGjCCAaGgAwIBAgIUALnViVfnU0brJasmRkHrn/UnfaQwCgYIKoZIzj0EAwMwKjEVMBMGA1UEChMMc2lnc3RvcmUuZGV2MREwDwYDVQQDEwhzaWdzdG9yZTAeFw0yMjA0MTMyMDA2MTVaFw0zMTEwMDUxMzU2NThaMDcxFTATBgNVBAoTDHNpZ3N0b3JlLmRldjEeMBwGA1UEAxMVc2lnc3RvcmUtaW50ZXJtZWRpYXRlMHYwEAYHKoZIzj0CAQYFK4EEACIDYgAE8RVS/ysH+NOvuDZyPIZtilgUF9NlarYpAd9HP1vBBH1U5CV77LSS7s0ZiH4nE7Hv7ptS6LvvR/STk798LVgMzLlJ4HeIfF3tHSaexLcYpSASr1kS0N/RgBJz/9jWCiXno3sweTAOBgNVHQ8BAf8EBAMCAQYwEwYDVR0lBAwwCgYIKwYBBQUHAwMwEgYDVR0TAQH/BAgwBgEB/wIBADAdBgNVHQ4EFgQU39Ppz1YkEZb5qNjpKFWixi4YZD8wHwYDVR0jBBgwFoAUWMAeX5FFpWapesyQoZMi0CrFxfowCgYIKoZIzj0EAwMDZwAwZAIwPCsQK4DYiZYDPIaDi5HFKnfxXx6ASSVmERfsynYBiX2X6SJRnZU84/9DZdnFvvxmAjBOt6QpBlc4J/0DxvkTCqpclvziL6BCCPnjdlIB3Pu3BxsPmygUY7Ii2zbdCdliiow='
        IssuerKeyHash = 'w1XuU9aeaKreBOXGzCAs+sEfvKpn6aK6emTO0q7IzNA='
        RekorPoint = 'BNhtmPtrWm3U1eQXBogSMdGvXwBcK5AW5i0hrZLOC96l+smGNM7nwZ4QvFK/4sueRoVj//QP22Ni4Qt9DPfkWLc='
        RekorId = 'wNI9atQGlz+VWfO6LRygH4QUfY/8W4RFwiT5i5WRgB0='
        CtPoint = 'BIj0pRYtAphU3xIwlKhfR7ghHGFzSgGmGpSCZgWfMsnsz406ocaygaTJ2qHFbSyQSNXjN7l50M0BgCXSeILPRcs='
        CtId = '3T0wasbHETJjGR4cmWc3AqJKXrjePK3/h4pygC8p7o4='
    }
}

# Читаем только короткие DER-элементы из сертификатов и подписей данного профиля.
function Read-NetFixDerElement {
    param([byte[]]$Data, [int]$Offset, [int]$Tag)
    if ($Offset -lt 0 -or $Offset + 2 -gt $Data.Length -or $Data[$Offset] -ne $Tag) { throw 'Некорректный элемент DER.' }
    $start = $Offset + 2
    $length = [int]$Data[($Offset+1)]
    if ($length -ge 128) {
        $size = $length -band 127
        if ($size -notin 1,2 -or $start + $size -gt $Data.Length -or !$Data[$start]) { throw 'Недопустимая длина DER.' }
        $length = [int]$Data[$start++]
        if ($size -eq 2) { $length = $length * 256 + $Data[$start++] }
        if ($length -lt 128) { throw 'Избыточное поле длины DER.' }
    }
    if ($start + $length -gt $Data.Length) { throw 'Оборванный элемент DER.' }
    return @{ Start = $start; Length = $length; End = $start + $length }
}

function Assert-NetFixLogSignature {
    param([byte[]]$Point, [byte[]]$Signature, [byte[]]$Data)
    # Windows CNG принимает координаты P-256 в ECCPUBLICBLOB и подпись в формате IEEE P1363.
    $seq = Read-NetFixDerElement $Signature 0 48
    if ($seq.End -ne $Signature.Length -or $Point.Length -ne 65 -or $Point[0] -ne 4) { throw 'Недопустимый формат подписи P-256.' }
    $fixed = [byte[]]::new(64)
    $pos = $seq.Start
    foreach ($end in 32,64) {
        $item = Read-NetFixDerElement $Signature $pos 2
        $pos = $item.End
        if ($item.Length -lt 1 -or $item.Length -gt 33 -or $Signature[$item.Start] -ge 128) { throw 'Некорректное значение в подписи.' }
        if ($Signature[$item.Start] -eq 0) {
            if ($item.Length -lt 2 -or $Signature[($item.Start+1)] -lt 128) { throw 'Неоднозначная запись подписи.' }
            $item.Start++
            $item.Length--
        }
        if ($item.Length -gt 32) { throw 'Недопустимая длина компонента подписи.' }
        [Array]::Copy($Signature,$item.Start,$fixed,($end-$item.Length),$item.Length)
    }
    if ($pos -ne $seq.End) { throw 'Лишние данные в подписи.' }
    $blob = [byte[]](@(69,67,83,49,32,0,0,0) + $Point[1..64])
    $key = [Security.Cryptography.CngKey]::Import($blob,[Security.Cryptography.CngKeyBlobFormat]::EccPublicBlob)
    try {
        $verifier = [Security.Cryptography.ECDsaCng]::new($key)
        try {
            $verifier.HashAlgorithm = [Security.Cryptography.CngAlgorithm]::Sha256
            if (-not $verifier.VerifyData($Data,$fixed)) { throw 'Цифровая подпись недействительна.' }
        } finally { $verifier.Dispose() }
    } finally { $key.Dispose() }
}

function Assert-NetFixCertificateLog {
    param($Leaf, $Trust)
    # RFC 6962 §3.2. Один встроенный SCT, без дополнительных полей.
    $sct = $Leaf.Extensions['1.3.6.1.4.1.11129.2.4.2'].RawData
    if (!$sct -or $sct.Length -lt 61 -or $sct.Length -gt 125 -or $sct[0] -ne 4 -or $sct[1] -ne ($sct.Length-2) -or
        $sct[2] -or $sct[3] -ne ($sct.Length-4) -or $sct[4] -or $sct[5] -ne ($sct.Length-6) -or $sct[6] -or
        [Convert]::ToBase64String($sct,7,32) -cne $Trust.CtId -or $sct[47] -or $sct[48] -or $sct[49] -ne 4 -or
        $sct[50] -ne 3 -or $sct[51] -or $sct[52] -ne ($sct.Length-53)) { throw 'Неизвестный формат отметки журнала сертификатов.' }

    # Восстанавливаем TBSCertificate без последнего расширения SCT для проверки подписи CT.
    $raw = $Leaf.RawData
    $cert = Read-NetFixDerElement $raw 0 48
    $tbs = Read-NetFixDerElement $raw $cert.Start 48
    $p = $tbs.Start
    foreach ($tag in 160,2,48,48,48,48,48) { $p = (Read-NetFixDerElement $raw $p $tag).End }
    $ext = Read-NetFixDerElement $raw $p 163
    $list = Read-NetFixDerElement $raw $ext.Start 48
    $p = $list.Start
    while ($p -lt $list.End) {
        $last = $p
        $p = (Read-NetFixDerElement $raw $p 48).End
    }
    $lastOid = (Read-NetFixDerElement $raw $last 48).Start
    if ($p -ne $list.End -or $p -ne $ext.End -or $p -ne $tbs.End -or
        [BitConverter]::ToString($raw,$lastOid,12) -cne '06-0A-2B-06-01-04-01-D6-79-02-04-02' -or
        [Convert]::ToBase64String($raw,($p-$sct.Length),$sct.Length) -cne [Convert]::ToBase64String($sct)) {
        throw 'Некорректное расположение отметки журнала сертификатов.'
    }
    foreach ($element in $tbs,$ext,$list) {
        $n = $last - $element.Start
        if ($n -lt 256 -or $raw[($element.Start-3)] -ne 130) { throw 'Неожиданная структура сертификата Fulcio.' }
        $raw[($element.Start-2)] = $n -shr 8
        $raw[($element.Start-1)] = $n -band 255
    }
    $len = $last - $cert.Start
    $precert = [byte[]](@(0,0) + $sct[39..46] + @(0,1) + [Convert]::FromBase64String($Trust.IssuerKeyHash) +
        @(0,($len -shr 8),($len -band 255)) + $raw[$cert.Start..($last-1)] + @(0,0))
    Assert-NetFixLogSignature -Point ([Convert]::FromBase64String($Trust.CtPoint)) -Signature $sct[53..($sct.Length-1)] -Data $precert
}

function Assert-NetFixRekorProof {
    param($Proof, [byte[]]$Body, [byte[]]$Point)
    # Rekor разбит на деревья. Индекс внутри дерева отличается от общего logIndex в SET.
    $index = [long]$Proof.logIndex
    $last = [long]$Proof.treeSize - 1
    if ($index -lt 0 -or $index -gt $last -or $Proof.hashes.Count -gt 63) { throw 'Неверный индекс в журнале Rekor.' }
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $hash = $sha.ComputeHash([byte[]](@(0) + $Body))
        foreach ($sibling in $Proof.hashes) {
            $other = [Convert]::FromBase64String($sibling)
            if ($other.Length -ne 32 -or $last -eq 0) { throw 'Некорректная ветвь журнала Rekor.' }
            if (($index -band 1) -or $index -eq $last) {
                $hash = $sha.ComputeHash([byte[]](@(1) + $other + $hash))
                while ($index -gt 0 -and -not ($index -band 1)) {
                    $index = $index -shr 1
                    $last = $last -shr 1
                }
            } else {
                $hash = $sha.ComputeHash([byte[]](@(1) + $hash + $other))
            }
            $index = $index -shr 1
            $last = $last -shr 1
        }
    } finally { $sha.Dispose() }
    if ($last -ne 0 -or [Convert]::ToBase64String($hash) -cne $Proof.rootHash) { throw 'Запись не подтверждена журналом Rekor.' }
    $lines = $Proof.checkpoint.envelope.Split([char]10)
    if ($lines.Count -ne 6 -or $lines[0] -cnotmatch '^rekor\.sigstore\.dev - [0-9]+\z' -or
        $lines[1] -cne [string]([long]$Proof.treeSize) -or $lines[2] -cne $Proof.rootHash -or $lines[3] -or $lines[5] -or
        $lines[4] -cnotmatch '^\u2014 rekor\.sigstore\.dev ([A-Za-z0-9+/=]+)\z') { throw 'Некорректная контрольная точка Rekor.' }
    $signed = [Text.Encoding]::UTF8.GetBytes(($lines[0..3] -join [char]10))
    $sig = [Convert]::FromBase64String($Matches[1])
    if ($sig.Length -lt 12 -or [BitConverter]::ToString($sig,0,4) -cne 'C0-D2-3D-6A') { throw 'Неизвестный ключ журнала.' }
    Assert-NetFixLogSignature -Point $Point -Signature $sig[4..($sig.Length-1)] -Data $signed
}

function Get-NetFixSigningTime {
    param($Entry, $Trust, $Envelope, [string]$Certificate)
    if ($Entry.logId.keyId -cne $Trust.RekorId -or $Entry.kindVersion.kind -cne 'dsse' -or
        $Entry.kindVersion.version -cne '0.0.1' -or $Entry.integratedTime -cnotmatch '^[1-9][0-9]{0,11}\z' -or
        $Entry.logIndex -cnotmatch '^(0|[1-9][0-9]{0,17})\z') { throw 'Неизвестный журнал или формат подписи.' }
    $body = [Convert]::FromBase64String($Entry.canonicalizedBody)
    $logId = [BitConverter]::ToString([Convert]::FromBase64String($Trust.RekorId)).Replace('-','').ToLowerInvariant()
    # Каноническое представление Signed Entry Timestamp, поля в лексикографическом порядке.
    $setText = '{"body":"' + [Convert]::ToBase64String($body) + '","integratedTime":' + [long]$Entry.integratedTime +
        ',"logID":"' + $logId + '","logIndex":' + [long]$Entry.logIndex + '}'
    $point = [Convert]::FromBase64String($Trust.RekorPoint)
    $sig = [Convert]::FromBase64String($Entry.inclusionPromise.signedEntryTimestamp)
    Assert-NetFixLogSignature -Point $point -Signature $sig -Data ([Text.Encoding]::UTF8.GetBytes($setText))
    Assert-NetFixRekorProof -Proof $Entry.inclusionProof -Body $body -Point $point
    $record = [Text.UTF8Encoding]::new($false,$true).GetString($body) | ConvertFrom-Json -ErrorAction Stop
    $spec = $record.spec
    $payload = [Convert]::FromBase64String($Envelope.payload)
    if ($record.kind -cne 'dsse' -or $record.apiVersion -cne '0.0.1' -or $spec.signatures.Count -ne 1 -or
        $spec.signatures[0].signature -cne $Envelope.signatures[0].sig -or $spec.payloadHash.algorithm -cne 'sha256' -or
        $spec.payloadHash.value -cne (Get-NetFixBytesHash $payload)) { throw 'Содержимое записи Rekor не соответствует подписи.' }
    $pem = [Text.Encoding]::ASCII.GetString([Convert]::FromBase64String($spec.signatures[0].verifier))
    if ($pem -cnotmatch '\A-----BEGIN CERTIFICATE-----\r?\n([A-Za-z0-9+/=\r\n]+)\r?\n-----END CERTIFICATE-----\s*\z' -or
        ($Matches[1] -replace '\s','') -cne $Certificate) { throw 'В журнале Rekor указан другой сертификат.' }
    $time = [DateTimeOffset]::FromUnixTimeSeconds([long]$Entry.integratedTime)
    if ($time.UtcDateTime -gt [DateTime]::UtcNow.AddMinutes(5) -or $time.Year -lt 2022) { throw 'Проверьте системное время. Дата подписи недопустима.' }
    return $time
}

function Assert-NetFixSigningCertificate {
    param($Leaf, $Trust, [DateTimeOffset]$Time, [string]$Repo, [string]$Tag, [string]$Commit)
    # Не добавляем корни в Windows. Единственная допустимая цепочка заканчивается
    # ровно на двух сертификатах Fulcio, поставляемых с текущей версией NetFix.
    if ($Leaf.Extensions['1.3.6.1.5.5.7.1.1'] -or $Leaf.HasPrivateKey -or
        $Leaf.PublicKey.Oid.Value -cne '1.2.840.10045.2.1' -or
        [BitConverter]::ToString($Leaf.PublicKey.EncodedParameters.RawData) -cne '06-08-2A-86-48-CE-3D-03-01-07') {
        throw 'Сертификат подписанта не соответствует профилю выпуска.'
    }
    $issuer = [Security.Cryptography.X509Certificates.X509Certificate2]::new([Convert]::FromBase64String($Trust.FulcioIssuer))
    $root = [Security.Cryptography.X509Certificates.X509Certificate2]::new([Convert]::FromBase64String($Trust.FulcioRoot))
    $chain = [Security.Cryptography.X509Certificates.X509Chain]::new()
    try {
        $policy = $chain.ChainPolicy
        [void]$policy.ExtraStore.Add($issuer)
        [void]$policy.ExtraStore.Add($root)
        [void]$policy.ApplicationPolicy.Add([Security.Cryptography.Oid]::new('1.3.6.1.5.5.7.3.3'))
        $policy.RevocationMode = 'NoCheck'
        $policy.VerificationTime = $Time.LocalDateTime
        $valid = $chain.Build($Leaf)
        $path = $chain.ChainElements
        $status = @($chain.ChainStatus)
        if ((-not $valid -and ($status.Count -ne 1 -or $status[0].Status -ne 'UntrustedRoot')) -or
            $path.Count -ne 3 -or [Convert]::ToBase64String($path[1].Certificate.RawData) -cne $Trust.FulcioIssuer -or
            [Convert]::ToBase64String($path[2].Certificate.RawData) -cne $Trust.FulcioRoot) {
            throw 'Цепочка сертификатов Fulcio не подтверждена на момент подписания.'
        }
    } finally { $chain.Dispose(); $issuer.Dispose(); $root.Dispose() }
    Assert-NetFixCertificateLog -Leaf $Leaf -Trust $Trust

    $source = "https://github.com/$Repo"
    $workflow = "$source/.github/workflows/release.yml@refs/tags/$Tag"
    $san = $Leaf.Extensions['2.5.29.17'].RawData
    $names = Read-NetFixDerElement $san 0 48
    $uri = Read-NetFixDerElement $san $names.Start 134
    if ($names.End -ne $san.Length -or $uri.End -ne $names.End -or
        [Text.Encoding]::ASCII.GetString($san,$uri.Start,$uri.Length) -cne $workflow) {
        throw 'Подпись создана другим процессом выпуска.'
    }
    # Расширения Fulcio из проверенного сертификата, не из метаданных репозитория.
    $expect = @{
        '8' = 'https://token.actions.githubusercontent.com'; '9' = $workflow; '10' = $Commit
        '11' = 'github-hosted'; '12' = $source; '13' = $Commit; '14' = "refs/tags/$Tag"
        '18' = $workflow; '19' = $Commit; '20' = 'push'
    }
    if ($Repo -ieq 'Patobann/NetFix-FriendPack') { $expect['15'] = '1510563876'; $expect['17'] = '121635628' }
    foreach ($id in $expect.Keys) {
        $value = $Leaf.Extensions["1.3.6.1.4.1.57264.1.$id"].RawData
        $text = Read-NetFixDerElement $value 0 12
        if ($text.End -ne $value.Length -or [Text.UTF8Encoding]::new($false,$true).GetString($value,$text.Start,$text.Length) -cne $expect[$id]) {
            throw "Источник подписи не соответствует выпуску $Repo $Tag (поле $id)."
        }
    }
}

function Assert-NetFixReleaseSignature {
    param($Bundle, [string]$Repo, [string]$Tag, [string]$Commit, [string]$SumsSHA)
    $trust = Get-NetFixSigningTrust
    $proof = $Bundle.verificationMaterial
    $envData = $Bundle.dsseEnvelope
    if ($Commit -cnotmatch '^[a-f0-9]{40}\z' -or $SumsSHA -cnotmatch '^[a-f0-9]{64}\z' -or
        $Tag -cnotmatch '^v[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}\z' -or
        $Bundle.mediaType -cne 'application/vnd.dev.sigstore.bundle.v0.3+json' -or
        $envData.payloadType -cne 'application/vnd.in-toto+json' -or $envData.signatures.Count -ne 1 -or $proof.tlogEntries.Count -ne 1) {
        throw 'Неизвестный формат подписи выпуска.'
    }
    $cert64 = $proof.certificate.rawBytes
    $time = Get-NetFixSigningTime -Entry $proof.tlogEntries[0] -Trust $trust -Envelope $envData -Certificate $cert64
    $der = [Convert]::FromBase64String($cert64)
    if ($der.Length -gt 8192 -or [Security.Cryptography.X509Certificates.X509Certificate2]::GetCertContentType($der) -ne 'Cert') {
        throw 'Недопустимый формат сертификата выпуска.'
    }
    $leaf = [Security.Cryptography.X509Certificates.X509Certificate2]::new($der)
    try {
        if ([Convert]::ToBase64String($leaf.RawData) -cne $cert64) { throw 'Неоднозначный формат сертификата.' }
        Assert-NetFixSigningCertificate -Leaf $leaf -Trust $trust -Time $time -Repo $Repo -Tag $Tag -Commit $Commit
        $payload = [Convert]::FromBase64String($envData.payload)
        $signature = [Convert]::FromBase64String($envData.signatures[0].sig)
        # DSSE Pre-Authentication Encoding. Подписываются исходные байты, не повторно сериализованный JSON.
        $prefix = [Text.Encoding]::ASCII.GetBytes("DSSEv1 28 application/vnd.in-toto+json $($payload.Length) ")
        Assert-NetFixLogSignature -Point $leaf.PublicKey.EncodedKeyValue.RawData -Signature $signature -Data ($prefix + $payload)
    } finally { $leaf.Dispose() }

    $statement = [Text.UTF8Encoding]::new($false,$true).GetString($payload) | ConvertFrom-Json -ErrorAction Stop
    $manifest = @($statement.subject | Where-Object { $_.name -ceq 'SHA256SUMS.txt' })
    if ($statement._type -cne 'https://in-toto.io/Statement/v1' -or
        $statement.predicateType -cne 'https://slsa.dev/provenance/v1' -or
        $manifest.Count -ne 1 -or $manifest[0].digest.sha256 -cne $SumsSHA) {
        throw 'Подпись не относится к контрольным суммам этого пакета.'
    }
}

function ConvertFrom-NetFixAttestationBlock {
    param([byte[]]$Data, $CancellationToken = $null)
    # Отдельный файл GitHub *.json.sn содержит один блок Snappy без framing.
    # https://github.com/google/snappy/blob/main/format_description.txt
    $invalid = 'Неверный формат или размер сжатой подписи GitHub.'
    if (-not $Data -or $Data.Length -gt 256KB) { throw $invalid }
    $size = 0
    $pos = 0
    do {
        if ($pos -ge 3 -or $pos -ge $Data.Length) { throw $invalid }
        $b = [int]$Data[$pos]
        $size = $size -bor (($b -band 127) -shl (7 * $pos))
        $pos++
    } while ($b -band 128)
    if ($size -le 0 -or $size -gt 256KB) { throw $invalid }

    $buffer = [byte[]]::new($size)
    $written = 0
    $steps = 0
    while ($pos -lt $Data.Length) {
        if (($steps++ -band 255) -eq 0) { Test-UpdaterCancelled $CancellationToken }
        $tag = [int]$Data[$pos++]
        $kind = $tag -band 3
        $count = ($tag -shr 2) + 1
        if ($kind -eq 0) {
            if ($count -gt 60) {
                $width = $count - 60
                if ($pos + $width -gt $Data.Length) { throw $invalid }
                $count = 1L
                for ($i = 0; $i -lt $width; $i++) {
                    $count += [long]$Data[$pos++] -shl (8 * $i)
                }
            }
            if ($count -gt $size - $written -or $count -gt $Data.Length - $pos) { throw $invalid }
            [Buffer]::BlockCopy($Data, $pos, $buffer, $written, $count)
            $pos += $count
            $written += $count
            continue
        }

        $width = 1 -shl ($kind - 1)
        if ($pos + $width -gt $Data.Length) { throw $invalid }
        if ($kind -eq 1) {
            $count = 4 + (($tag -shr 2) -band 7)
            $offset = (($tag -band 224) -shl 3) + $Data[$pos]
        } elseif ($kind -eq 2) {
            $offset = [BitConverter]::ToUInt16($Data, $pos)
        } else {
            $offset = [BitConverter]::ToUInt32($Data, $pos)
        }
        $pos += $width
        if ($offset -eq 0 -or $offset -gt $written -or $count -gt $size - $written) { throw $invalid }
        # Когда длина больше смещения, часть копии становится источником следующего участка.
        while ($count -gt 0) {
            $part = [Math]::Min([int]$offset, [int]$count)
            [Buffer]::BlockCopy($buffer, ($written - $offset), $buffer, $written, $part)
            $written += $part
            $count -= $part
        }
    }
    if ($written -ne $size) { throw $invalid }
    return [Text.UTF8Encoding]::new($false,$true).GetString($buffer)
}

function Assert-NetFixUpdateOrigin {
    param($Context, $Info, $CancellationToken = $null)
    $repo = $Info.Repo
    $tag = $Info.Tag
    $sha = $Info.SumsSHA
    $ep = Get-UpdaterEndpointConfig $Context
    $base = "$($ep.GitHubApiBase)/repos/$repo"
    $request = @{
        Context = $Context; DirectOnly = $true; MaxRedirects = 0; ForNetFixUpdate = $true
        MaxBytes = 262144; TimeoutSec = 12; CancellationToken = $CancellationToken
    }
    $source = Invoke-GitHubDownload @request -Url "$base/commits/$tag" -Accept 'application/vnd.github.sha'
    if ($source.StatusCode -ne 200 -or $source.Text.Trim() -cnotmatch '^[a-f0-9]{40}\z') {
        throw "Не удалось подтвердить коммит $tag (HTTP $($source.StatusCode))."
    }
    $commit = $source.Text.Trim()
    $response = Invoke-GitHubDownload @request -Url "$base/attestations/sha256:$($sha)?per_page=5" -Accept 'application/vnd.github+json'
    if ($response.StatusCode -ne 200) { throw "GitHub не вернул подпись выпуска (HTTP $($response.StatusCode))." }
    try { $data = $response.Text | ConvertFrom-Json -ErrorAction Stop }
    catch { throw 'Список подписей GitHub повреждён.' }
    $failure = 'В GitHub нет подписи контрольных сумм.'
    foreach ($record in @($data.attestations | Select-Object -First 5)) {
        Test-UpdaterCancelled $CancellationToken
        try {
            $bundle = Get-UpdaterContextProperty $record 'bundle'
            if (-not $bundle) {
                # Новый API отдаёт временную ссылку. Не передаём её параметры в журналы.
                $id = [string]$record.repository_id
                if ($id -cnotmatch '^[1-9][0-9]{0,18}\z') { throw 'Не указан идентификатор репозитория.' }
                try {
                    $download = Invoke-GitHubDownload @request -Url $record.bundle_url -AttestationRepositoryId $id
                    if ($download.StatusCode -ne 200) { throw 'Ошибка загрузки.' }
                    $bundle = $download.Text | ConvertFrom-Json -ErrorAction Stop
                } catch {
                    Test-UpdaterCancelled $CancellationToken
                    throw 'Не удалось прочитать подпись с сервера GitHub. Повторите проверку позже.'
                }
            }
            Assert-NetFixReleaseSignature -Bundle $bundle -Repo $repo -Tag $tag -Commit $commit -SumsSHA $sha
            return
        } catch {
            Test-UpdaterCancelled $CancellationToken
            $failure = $_.Exception.Message
        }
    }
    throw "Не удалось подтвердить подпись NetFix $tag. $failure"
}

function Get-GitHubTagSums {
    param(
        [Parameter(Mandatory = $true)][string]$Repo,
        [Parameter(Mandatory = $true)][string]$Tag,
        [int]$TimeoutSec = 12,
        [switch]$DirectOnly = $true,
        $Context = $null,
        $CancellationToken = $null
    )

    $ep = Get-UpdaterEndpointConfig $Context
    $url = [uri]("$($ep.GitHubApiBase)/repos/$Repo/contents/SHA256SUMS.txt?ref=$Tag")
    $resp = Invoke-GitHubDownload -Url $url -MaxRedirects 3 -MaxBytes 262144 -TimeoutSec $TimeoutSec -Accept 'application/vnd.github+json' -DirectOnly:$DirectOnly -Context $Context -EndpointConfig $ep -ForNetFixUpdate -CancellationToken $CancellationToken
    if ($resp.StatusCode -ne 200) {
        throw "Не удалось получить SHA256SUMS.txt для тега $Tag через GitHub API (HTTP $($resp.StatusCode))."
    }
    $obj = $resp.Text | ConvertFrom-Json -ErrorAction Stop
    if ([string]$obj.encoding -cne 'base64' -or [string]::IsNullOrWhiteSpace([string]$obj.content)) {
        throw "Некорректный ответ GitHub API для SHA256SUMS.txt ($Tag)."
    }
    $rawBytes = [Convert]::FromBase64String(([string]$obj.content -replace '\s', ''))
    if ($rawBytes.Length -eq 0 -or $rawBytes.Length -gt 262144) {
        throw "Недопустимый размер SHA256SUMS.txt для тега $Tag ($($rawBytes.Length) Б)."
    }
    $shaObj = [Security.Cryptography.SHA256]::Create()
    try {
        $hash = ([BitConverter]::ToString($shaObj.ComputeHash($rawBytes)) -replace '-', '').ToLowerInvariant()
    } finally {
        $shaObj.Dispose()
    }
    return [pscustomobject]@{
        Bytes = $rawBytes
        SHA   = $hash
        Text  = (Get-UpdaterUtf8NoBom).GetString($rawBytes)
    }
}

function Expand-VerifiedZip {
    param(
        [Parameter(Mandatory = $true)][string]$ZipPath,
        [Parameter(Mandatory = $true)][string]$DestDir
    )

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    Assert-UpdaterPlainPath $ZipPath
    if (-not [IO.File]::Exists($ZipPath)) {
        throw "Архив не найден: $ZipPath"
    }
    Assert-UpdaterPlainPath $DestDir
    $existed = [IO.Directory]::Exists($DestDir)
    if ($existed -and [IO.Directory]::GetFileSystemEntries($DestDir).Length) { throw 'Для распаковки нужна пустая папка.' }
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    [void][IO.Directory]::CreateDirectory($DestDir)
    $destFull = [IO.Path]::GetFullPath($DestDir).TrimEnd('\')
    $destPrefix = $destFull + '\'
    # При ошибке чужие файлы могут появиться даже в изначально пустой папке.
    $createdFiles = [Collections.Generic.List[string]]::new()
    $createdDirs = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    if (-not $existed) { [void]$createdDirs.Add($destFull) }
    $archive = $null
    $completed = $false
    try {
        $archive = [IO.Compression.ZipFile]::OpenRead($ZipPath)
        if ($archive.Entries.Count -eq 0 -or $archive.Entries.Count -gt 500) {
            throw "Недопустимое число файлов в архиве ($($archive.Entries.Count))."
        }
        $totalUncompressed = 0L
        $actualTotal = 0L
        $buf = New-Object byte[] 32768
        foreach ($entry in $archive.Entries) {
            $rawName = $entry.FullName
            $rel = $rawName.Replace('/', '\')
            if ($rel.EndsWith('\')) { $rel = $rel.Substring(0, $rel.Length - 1) }
            Assert-NetFixRelativePath $rel
            if (-not $seen.Add($rel)) { throw "Дублирующийся путь в архиве: $rawName" }
            $target = [IO.Path]::GetFullPath((Join-Path $destFull $rel))
            if (-not $target.StartsWith($destPrefix, [StringComparison]::OrdinalIgnoreCase) -and $target -ine $destFull) {
                throw "Попытка распаковки за пределы каталога: $rawName"
            }
            Assert-UpdaterPlainPath $target
            $directoryEntry = $rawName.EndsWith('/') -or $rawName.EndsWith('\')
            if ($directoryEntry -and $entry.Length) { throw "У каталога есть содержимое: $rawName" }
            $parent = if ($directoryEntry) { $target } else { [IO.Path]::GetDirectoryName($target) }
            $dir = $parent
            while ($dir.StartsWith($destPrefix, [StringComparison]::OrdinalIgnoreCase) -and -not [IO.Directory]::Exists($dir)) {
                [void]$createdDirs.Add($dir)
                $dir = [IO.Path]::GetDirectoryName($dir)
            }
            [void][IO.Directory]::CreateDirectory($parent)
            if ($directoryEntry) { continue }
            $totalUncompressed += [int64]$entry.Length
            if ($totalUncompressed -gt 134217728) {
                throw 'Распакованный архив превышает допустимый размер (128 МБ).'
            }
            $inS = $entry.Open()
            try {
                $outS = [IO.File]::Open($target, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
                try {
                    $createdFiles.Add($target)
                    $entryWritten = 0L
                    while (($r = $inS.Read($buf, 0, $buf.Length)) -gt 0) {
                        $entryWritten += $r
                        $actualTotal += $r
                        if ($entryWritten -gt $entry.Length -or $actualTotal -gt 134217728) {
                            throw 'Распакованный архив превышает допустимый размер (128 МБ).'
                        }
                        $outS.Write($buf, 0, $r)
                    }
                    if ($entryWritten -ne $entry.Length) { throw "Неполный файл в архиве: $rawName" }
                } finally {
                    $outS.Dispose()
                }
            } finally {
                $inS.Dispose()
            }
        }
        $completed = $true
    } finally {
        if ($archive) { $archive.Dispose() }
        if (-not $completed) {
            $leftovers = $false
            foreach ($file in $createdFiles) {
                try { Assert-UpdaterPlainPath $file; [IO.File]::Delete($file) }
                catch { $leftovers = $true }
            }
            foreach ($dir in ($createdDirs | Sort-Object Length -Descending)) {
                if (-not [IO.Directory]::Exists($dir)) { continue }
                try { Assert-UpdaterPlainPath $dir; [IO.Directory]::Delete($dir, $false) }
                catch { $leftovers = $true }
            }
            if ($leftovers) { Write-Warning "В каталоге распаковки остались файлы. Проверьте $destFull." }
        }
    }
}

function Get-NetFixUpdateInfo {
    param(
        $Context = $null,
        [string]$Repo = '',
        [version]$CurrentVersion = $null,
        [switch]$DirectOnly = $true,
        $CancellationToken = $null
    )

    $ctx = Resolve-UpdaterContext $Context
    $ep = Get-UpdaterEndpointConfig $ctx

    if (-not $Repo) {
        $Repo = Get-UpdaterRepo $ctx
    }
    if (-not $Repo) {
        throw 'Репозиторий GitHub для обновлений не указан (UPDATE-REPO.txt).'
    }
    $Repo = ($Repo.Trim() -replace '^https?://github\.com/', '').Trim('/') -replace '\.git$', ''
    if ($Repo -cnotmatch '^(?!\.{1,2}/)(?![^/]+/\.{1,2}\z)[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\z') {
        throw "Неверный формат репозитория GitHub. Ожидается owner/repo."
    }

    if ($null -eq $CurrentVersion) {
        $CurrentVersion = Get-UpdaterCurrentVersion $ctx
    }

    $latestApiUrl = [uri]("$($ep.GitHubApiBase)/repos/$Repo/releases/latest")
    $resp = Invoke-GitHubDownload -Url $latestApiUrl -MaxRedirects 3 -MaxBytes 262144 -TimeoutSec 15 -Accept 'application/vnd.github+json' -DirectOnly:$DirectOnly -Context $ctx -EndpointConfig $ep -ForNetFixUpdate -CancellationToken $CancellationToken
    if ($resp.StatusCode -eq 404) {
        throw "Репозиторий или релиз GitHub '$Repo' не найден (HTTP 404). Проверьте UPDATE-REPO.txt."
    }
    if ($resp.StatusCode -ne 200) {
        throw "GitHub API вернул HTTP $($resp.StatusCode) для $Repo."
    }

    $meta = $resp.Text | ConvertFrom-Json -ErrorAction Stop
    if ($meta.PSObject.Properties['draft'] -and $meta.draft -eq $true) {
        throw 'Последний релиз на GitHub является черновиком (draft) и пропущен.'
    }
    if ($meta.PSObject.Properties['prerelease'] -and $meta.prerelease -eq $true) {
        throw 'Последний релиз на GitHub является предрелизом (prerelease) и пропущен.'
    }

    $tag = [string]$meta.tag_name
    if ($tag -cnotmatch '^v?([0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4})\z') {
        throw "Нестандартный тег релиза '$tag'. Ожидается формат v2.2.0 или 2.2.0."
    }
    $ver = [version]$Matches[1]

    $notes = ''
    if ($meta.PSObject.Properties['name'] -and $meta.name) {
        $notes = [string]$meta.name
    } elseif ($meta.PSObject.Properties['body'] -and $meta.body) {
        $first = @([string]$meta.body -split '\r?\n' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) | Select-Object -First 1
        if ($first) { $notes = $first }
    }
    if ($notes.Length -gt 200) { $notes = $notes.Substring(0, 200) }

    $archiveUrl = "$($ep.GitHubCodeloadBase)/$Repo/zip/refs/tags/$tag"
    $assetName = "NetFix-FriendPack-$ver.zip"

    if ($null -ne $CurrentVersion -and $ver -le $CurrentVersion) {
        return [pscustomobject]@{
            Repo           = $Repo
            Tag            = $tag
            Version        = $ver
            CurrentVersion = $CurrentVersion
            UpToDate       = $true
            Asset          = $assetName
            ArchiveUrl     = $archiveUrl
            Url            = $archiveUrl
            SumsSHA        = ''
            SumsText       = ''
            SumsBytes      = [byte[]]@()
            Notes          = $notes
            DirectOnly     = [bool]$DirectOnly
        }
    }

    $sums = Get-GitHubTagSums -Repo $Repo -Tag $tag -TimeoutSec 12 -DirectOnly:$DirectOnly -Context $ctx -CancellationToken $CancellationToken
    return [pscustomobject]@{
        Repo           = $Repo
        Tag            = $tag
        Version        = $ver
        CurrentVersion = $CurrentVersion
        UpToDate       = $false
        Asset          = $assetName
        ArchiveUrl     = $archiveUrl
        Url            = $archiveUrl
        SumsSHA        = $sums.SHA
        SumsText       = $sums.Text
        SumsBytes      = $sums.Bytes
        Notes          = $notes
        DirectOnly     = [bool]$DirectOnly
    }
}

function Test-UpdaterExtractedNetFixPack {
    param(
        [Parameter(Mandatory = $true)][string]$StageDir,
        [Parameter(Mandatory = $true)][version]$ExpectedVersion,
        [Parameter(Mandatory = $true)]$ApiSums,
        $Context = $null
    )

    $utf8 = Get-UpdaterUtf8NoBom

    Assert-NetFixPlainTree $StageDir
    $srcRoot = $null
    if ([IO.File]::Exists((Join-Path $StageDir 'scripts\NetFix.ps1')) -and [IO.File]::Exists((Join-Path $StageDir 'SHA256SUMS.txt'))) {
        $srcRoot = $StageDir
    } else {
        $topDirs = @(Get-ChildItem -LiteralPath $StageDir -Directory)
        $topFiles = @(Get-ChildItem -LiteralPath $StageDir -File)
        if ($topDirs.Count -eq 1 -and $topFiles.Count -eq 0) {
            $srcRoot = $topDirs[0].FullName
        }
    }

    if (-not $srcRoot) {
        throw 'Неожиданная структура архива тега GitHub.'
    }

    $srcSums = Join-Path $srcRoot 'SHA256SUMS.txt'
    $srcScript = Join-Path $srcRoot 'scripts\NetFix.ps1'
    if (-not [IO.File]::Exists($srcSums) -or -not [IO.File]::Exists($srcScript)) {
        throw 'В архиве тега GitHub отсутствуют SHA256SUMS.txt или scripts\NetFix.ps1.'
    }

    Assert-UpdaterPlainPath $srcSums
    Assert-UpdaterPlainPath $srcScript
    Assert-UpdaterFileHash -Path $srcSums -Expected $ApiSums.SHA

    $cleanDir = Join-Path $StageDir '_pack'
    if (Test-Path -LiteralPath $cleanDir) { throw 'Архив содержит зарезервированный каталог _pack.' }
    [void][IO.Directory]::CreateDirectory($cleanDir)
    $srcPrefix = ([IO.Path]::GetFullPath($srcRoot).TrimEnd('\') + '\')
    $cleanPrefix = ([IO.Path]::GetFullPath($cleanDir).TrimEnd('\') + '\')

    $listed = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $shellFiles = Get-NetFixShellFiles
    foreach ($raw in [IO.File]::ReadAllLines($srcSums, $utf8)) {
        $line = $raw
        if (-not $line) { continue }
        if ($line -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') {
            throw "Некорректная строка в SHA256SUMS.txt: $line"
        }
        $expHash = $Matches[1].ToLowerInvariant()
        $rel = $Matches[2].Replace('/', '\')
        Assert-NetFixRelativePath $rel
        if (-not $listed.Add($rel)) { throw "Повтор в SHA256SUMS.txt: $rel" }
        if ($rel -notin $shellFiles -and $rel -notmatch '^payload\\(?:bin|lua|profiles|lists)\\') {
            throw "Файл вне состава пакета: $rel"
        }
        $srcFile = [IO.Path]::GetFullPath((Join-Path $srcRoot $rel))
        if (-not $srcFile.StartsWith($srcPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Путь выходит за пределы архива: $rel"
        }
        if (-not [IO.File]::Exists($srcFile)) {
            throw "В архиве отсутствует файл из SHA256SUMS.txt: $rel"
        }
        Assert-UpdaterPlainPath $srcFile
        Assert-UpdaterFileHash -Path $srcFile -Expected $expHash

        $dstFile = [IO.Path]::GetFullPath((Join-Path $cleanDir $rel))
        if (-not $dstFile.StartsWith($cleanPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Недопустимый путь назначения: $rel"
        }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dstFile))
        [IO.File]::Copy($srcFile, $dstFile, $false)
        Assert-UpdaterFileHash -Path $dstFile -Expected $expHash
    }

    foreach ($required in ($shellFiles + @('payload\bin\winws2.exe','payload\bin\WinDivert64.sys'))) {
        # До 2.1.4 поставлялись и монолитные выпуски без отдельных модулей.
        if ($ExpectedVersion -lt [version]'2.1.4' -and $required -in @('PILOT-RU.md','GUI.bat',
            'scripts\NetFix.Core.ps1','scripts\NetFix.Gui.ps1','scripts\NetFix.Diagnostics.ps1','scripts\NetFix.Updater.ps1')) { continue }
        if (-not $listed.Contains($required)) { throw "В SHA256SUMS.txt отсутствует $required." }
    }

    # Check for unexpected/unverified files in extracted source root
    $isGitSourceTree = ([IO.Directory]::Exists((Join-Path $srcRoot '.github')) -and [IO.Directory]::Exists((Join-Path $srcRoot 'tools')))
    foreach ($f in (Get-ChildItem -LiteralPath $srcRoot -Recurse -File)) {
        $rel = $f.FullName.Substring($srcPrefix.Length)
        if ($rel -ieq 'SHA256SUMS.txt') { continue }
        if ($f.FullName.StartsWith($cleanPrefix, [StringComparison]::OrdinalIgnoreCase)) { continue }
        if ($listed.Contains($rel)) { continue }
        # Архив тега содержит исходники и CI. В _pack попадают только проверенные файлы поставки.
        if ($isGitSourceTree -and $rel -match '^(?:\.gitattributes|\.gitignore|README\.md|\.github\\workflows\\[^\\]+\.ya?ml|(?:tools|tests)\\[^\\]+\.ps1)$') {
            continue
        }
        throw "В архиве обнаружен лишний непроверенный файл: $rel"
    }

    [IO.File]::Copy($srcSums, (Join-Path $cleanDir 'SHA256SUMS.txt'), $false)
    Assert-UpdaterFileHash -Path (Join-Path $cleanDir 'SHA256SUMS.txt') -Expected $ApiSums.SHA

    # Verify version inside scripts\NetFix.ps1
    $cleanScript = Join-Path $cleanDir 'scripts\NetFix.ps1'
    $scriptText = [IO.File]::ReadAllText($cleanScript, $utf8)
    if ($scriptText -notmatch '\$script:AppVersion\s*=\s*''(\d{1,4}\.\d{1,4}\.\d{1,4})''') {
        throw 'Не удалось определить версию внутри нового scripts\NetFix.ps1.'
    }
    $scriptVer = [version]$Matches[1]
    if ($scriptVer -ne $ExpectedVersion) {
        throw "Версия внутри нового NetFix.ps1 ($scriptVer) не совпадает с версией релиза ($ExpectedVersion)."
    }

    # Verify driver signature
    $drv = Join-Path $cleanDir 'payload\bin\WinDivert64.sys'
    if (-not [IO.File]::Exists($drv)) {
        throw 'В архиве отсутствует payload\bin\WinDivert64.sys.'
    }
    $sig = Test-UpdaterAuthenticodeSignature -FilePath $drv -Context $Context
    if (-not $sig.Valid) {
        throw "Подпись драйвера WinDivert64.sys в обновлении недействительна ($($sig.Status))."
    }

    # Verify AST of all .ps1 files in scripts\
    $scriptsDir = Join-Path $cleanDir 'scripts'
    foreach ($psFile in (Get-ChildItem -LiteralPath $scriptsDir -Filter '*.ps1' -File)) {
        Test-Ps1ScriptModule -Path $psFile.FullName -Required
    }

    $isSandbox = [bool](Get-UpdaterContextProperty $Context 'IsSandbox' $false)
    if (-not $isSandbox) {
        $psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $verifyArgs = '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $cleanScript + '" -Action Verify'
        $startInfo = [Diagnostics.ProcessStartInfo]::new($psExe, $verifyArgs)
        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $true
        $p = [Diagnostics.Process]::Start($startInfo)
        try {
            if (-not $p.WaitForExit(90000)) {
                if (-not $p.HasExited) { $p.Kill(); [void]$p.WaitForExit(5000) }
                throw 'Самопроверка скачанного пакета не завершилась за 90 с.'
            }
            if ($p.ExitCode -ne 0) { throw "Самопроверка нового NetFix.ps1 (-Action Verify) завершилась с кодом $($p.ExitCode)." }
        } finally { $p.Dispose() }
    }

    return $cleanDir
}

function Get-UpdaterAvailableProfiles {
    param(
        [Parameter(Mandatory = $true)][string]$ProfilesDir
    )
    if (-not [IO.Directory]::Exists($ProfilesDir)) { return @() }
    $names = @(Get-ChildItem -LiteralPath $ProfilesDir -Filter '*.conf' -File | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_.Name) })
    $priority = @('Hybrid', 'ALT2', 'General')
    $ordered = [Collections.Generic.List[string]]::new()
    foreach ($p in $priority) {
        if ($p -in $names) { $ordered.Add($p) }
    }
    foreach ($n in ($names | Where-Object { $_ -notin $priority } | Sort-Object)) {
        $ordered.Add($n)
    }
    return $ordered.ToArray()
}

function Get-UpdaterDefaultProfile {
    param(
        $Context = $null,
        [string[]]$AvailableProfiles = @()
    )
    if (Get-Command Get-DefaultProfile -ErrorAction SilentlyContinue) {
        $cmd = Get-Command Get-DefaultProfile -ErrorAction SilentlyContinue
        $def = if ($cmd -and $cmd.Parameters.ContainsKey('Context')) { Get-DefaultProfile -Context $Context } else { Get-DefaultProfile }
        if (-not $AvailableProfiles -or $AvailableProfiles.Count -eq 0 -or $def -in $AvailableProfiles) {
            return $def
        }
    }
    $netsh = Join-Path ([Environment]::SystemDirectory) 'netsh.exe'
    $tsOn = $false
    try {
        $txt = (& $netsh interface tcp show global 2>$null) -join ' '
        $tsOn = ($LASTEXITCODE -eq 0 -and $txt -match '1323[^:]*:\s*(enabled|вкл)')
    } catch {
        $tsOn = $false
    }
    if ($tsOn -and ('Hybrid' -in $AvailableProfiles -or $AvailableProfiles.Count -eq 0)) { return 'Hybrid' }
    if ('ALT2' -in $AvailableProfiles -or $AvailableProfiles.Count -eq 0) { return 'ALT2' }
    if ('General' -in $AvailableProfiles) { return 'General' }
    if ($AvailableProfiles.Count -gt 0) { return $AvailableProfiles[0] }
    return 'ALT2'
}

# При подготовке кандидата не переключаем каталог работающей службы в общем контексте.
function Test-UpdaterRunProfile {
    param([string]$RunDir, [string]$ProfileName, [bool]$AutoHostlist = $false, $Context = $null)
    $probe = (Resolve-NetFixContext $Context).PSObject.Copy()
    $probe.RunDir = $RunDir
    Test-Profile -Name $ProfileName -AutoHostlist $AutoHostlist -Context $probe
}

function Set-UpdaterActiveProfile {
    param([string]$RunDir, [string]$ProfileName, [bool]$AutoHostlist = $false, $Context = $null)
    $probe = (Resolve-NetFixContext $Context).PSObject.Copy()
    $probe.RunDir = $RunDir
    Set-ActiveProfile -Name $ProfileName -AutoHostlist $AutoHostlist -Context $probe
}

function Copy-UpdaterUserCustomizations {
    param(
        [string]$OldRunDir,
        [Parameter(Mandatory = $true)][string]$NewRunDir
    )
    Copy-NetFixUserFiles -OldRunDir $OldRunDir -NewRunDir $NewRunDir
}

function Test-UpdaterIsElevated {
    if (Get-Command Test-NetFixIsElevated -ErrorAction SilentlyContinue) {
        return [bool](Test-NetFixIsElevated)
    }
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    try {
        return [Security.Principal.WindowsPrincipal]::new($id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } finally {
        $id.Dispose()
    }
}

function Get-UpdaterWritableStagingRoot {
    param($Context = $null)

    $isSandbox = [bool](Get-UpdaterContextProperty $Context 'IsSandbox' $false)
    $installDir = [string](Get-UpdaterContextProperty $Context 'InstallDir' '')
    if ($isSandbox) {
        if ($installDir) { return $installDir }
        return ([IO.Path]::GetTempPath().TrimEnd('\'))
    }

    $elevated = Test-UpdaterIsElevated
    if ($elevated) {
        if (-not $installDir) { throw 'Не задан защищённый каталог установки.' }
        Assert-UpdaterPlainPath $installDir
        [void][IO.Directory]::CreateDirectory($installDir)
        return (Test-NetFixProtectedDir -Path $installDir -Context $Context)
    }
    $progFiles = [Environment]::GetFolderPath('ProgramFiles')
    $isProgFiles = ($installDir -and $progFiles -and $installDir.StartsWith($progFiles, [StringComparison]::OrdinalIgnoreCase))

    if ($installDir -and ($elevated -or -not $isProgFiles)) {
        try {
            $probeDir = $installDir
            while ($probeDir -and -not [IO.Directory]::Exists($probeDir)) {
                $probeDir = [IO.Path]::GetDirectoryName($probeDir)
            }
            if ($probeDir) {
                $probeFile = Join-Path $probeDir ('.netfix-write-probe-' + [guid]::NewGuid().ToString('N') + '.tmp')
                try { [IO.File]::WriteAllText($probeFile, '', (Get-UpdaterUtf8NoBom)) }
                finally { if ([IO.File]::Exists($probeFile)) { [IO.File]::Delete($probeFile) } }
                return $installDir
            }
        } catch { Write-Verbose 'Нет доступа к каталогу установки. Проверяем локальную папку пользователя.' }
    }

    $localApp = [string]$env:LOCALAPPDATA
    if (-not $localApp) {
        $localApp = [IO.Path]::GetTempPath()
    }
    return (Join-Path $localApp 'NetFix FriendPack 2')
}

function Clear-UpdaterCandidateStagingFiles {
    param($Candidate, $Context)
    if ($null -eq $Candidate -or -not $Candidate.PSObject.Properties['FilesToClean'] -or -not $Candidate.FilesToClean) {
        return
    }
    $root = [IO.Path]::GetFullPath((Get-UpdaterWritableStagingRoot $Context)).TrimEnd('\')
    foreach ($cleanPath in @($Candidate.FilesToClean)) {
        if ([string]::IsNullOrWhiteSpace([string]$cleanPath)) { continue }
        $leaf = [IO.Path]::GetFileName(([string]$cleanPath).TrimEnd('\', '/'))
        if ($leaf -cnotmatch '^staging-zapret-[a-f0-9]{32}$' -or
            [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($cleanPath)) -ine $root) { continue }
        if ([IO.Directory]::Exists($cleanPath)) {
            try {
                Assert-NetFixPlainTree $cleanPath
                Remove-Item -LiteralPath $cleanPath -Recurse -Force -ErrorAction Stop
            } catch { Write-UpdaterSay -Text "Не удалось очистить $cleanPath." -Kind WARN -Context $Context }
        }
    }
}

function Write-UpdaterEngineManifest {
    param([Parameter(Mandatory = $true)][string]$RunDir)

    $prefix = ([IO.Path]::GetFullPath($RunDir).TrimEnd('\') + '\')
    $manifest = [ordered]@{}
    $files = @(Get-ChildItem -LiteralPath $RunDir -Recurse -File | Sort-Object { $_.FullName.Substring($prefix.Length) })
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($prefix.Length)
        if ($rel -ieq 'engine-manifest.json' -or
            $rel -ieq 'active.conf' -or
            $rel -ieq 'active.args' -or
            $rel -ieq 'netfix.log' -or
            $rel -ieq 'before.json' -or
            $rel -ieq 'lists\autohostlist.txt' -or
            $rel -ieq 'lists\autohostlist-debug.log' -or
            $rel -like '*.prev' -or $rel -like 'probe-*.args') {
            continue
        }
        $manifest[$rel] = Get-UpdaterFileHash $f.FullName
    }
    $manifestPath = Join-Path $RunDir 'engine-manifest.json'
    $json = ($manifest | ConvertTo-Json -Depth 4) + "`r`n"
    Write-UpdaterAtomic -Path $manifestPath -Content $json
    return $manifest
}

function Apply-StagedNetFixUpdate {
    param(
        $Context = $null,
        [Parameter(Mandatory = $true)][string]$PackRoot,
        [string]$SyncBase = ''
    )

    $ctx = Resolve-UpdaterContext $Context
    if (-not (Get-UpdaterContextProperty $ctx 'IsSandbox' $false)) { throw 'Прямое применение доступно только в песочнице.' }
    if (-not [IO.Directory]::Exists($PackRoot)) {
        throw "Каталог обновления не найден: $PackRoot"
    }
    $newScript = Join-Path $PackRoot 'scripts\NetFix.ps1'
    $newPayload = Join-Path $PackRoot 'payload'
    if (-not [IO.File]::Exists($newScript) -or -not [IO.Directory]::Exists($newPayload)) {
        throw "В каталоге обновления отсутствуют scripts\NetFix.ps1 или payload\: $PackRoot"
    }
    $drv = Join-Path $newPayload 'bin\WinDivert64.sys'
    $sig = Test-UpdaterAuthenticodeSignature -FilePath $drv -Context $ctx
    if (-not $sig.Valid) {
        throw "Подпись драйвера WinDivert64.sys недействительна ($($sig.Status))."
    }

    $scriptText = [IO.File]::ReadAllText($newScript, (Get-UpdaterUtf8NoBom))
    if ($scriptText -notmatch '\$script:AppVersion\s*=\s*''(\d{1,4}\.\d{1,4}\.\d{1,4})''') {
        throw 'Не удалось определить версию внутри нового scripts\NetFix.ps1.'
    }
    $newVer = $Matches[1]

    $st = Get-UpdaterContextProperty $ctx 'State' $null
    if ($null -eq $st) { $st = Read-UpdaterState $ctx }
    if ($null -eq $st -or $st.Phase -ne 'Active') {
        throw 'Применение обновления службы возможно только при активной установке NetFix.'
    }

    # Проверяем тот же код смены снимка, что и у дочернего ApplyUpdate. Не исполняем загруженный PS1 в тестах.
    $files = [ordered]@{}
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $PackRoot 'SHA256SUMS.txt'))) {
        if ($line -match '^([a-f0-9]{64})\s+\*?payload/(.+)$') { $files[$Matches[2].Replace('/', '\')] = $Matches[1] }
    }
    if (-not $files.Count) { throw 'В обновлении нет файлов payload.' }
    $base = $ctx.BaseDir
    $ver = $ctx.AppVersion
    $currentFiles = $ctx.Files
    $sync = $ctx.SyncBase
    try {
        $ctx.BaseDir = $PackRoot
        $ctx.Files = $files
        $ctx.AppVersion = $newVer
        $ctx.SyncBase = $SyncBase
        Apply-NetFixUpdate -Context $ctx
    } catch {
        $ctx.AppVersion = $ver
        $ctx.Files = $currentFiles
        throw
    } finally {
        $ctx.BaseDir = $base
        $ctx.SyncBase = $sync
    }
    return [pscustomobject]@{
        Ok = $true; AppVersion = $newVer; RunId = $ctx.State.Id; RunDir = $ctx.RunDir; Profile = $ctx.State.Profile
    }
}

function Clear-NetFixUpdateStaging {
    param($Context, [string]$StageDir, [string]$ZipPath)
    try {
        $root = Join-Path (Get-UpdaterWritableStagingRoot $Context) 'updates'
        $root = [IO.Path]::GetFullPath($root).TrimEnd('\')
        Assert-PlainPath $root
    } catch {
        Write-UpdaterSay -Text "Не удалось подтвердить папку обновлений. $($_.Exception.Message)" -Kind WARN -Context $Context
        return
    }
    foreach ($path in @($StageDir,$ZipPath)) {
        if (-not $path) { continue }
        try {
            $full = [IO.Path]::GetFullPath($path)
            if ([IO.Path]::GetDirectoryName($full) -ine $root) { throw 'Путь вне каталога обновлений.' }
            $name = [IO.Path]::GetFileName($full)
            if ($path -eq $StageDir) {
                if ($name -cnotmatch '^staging-[a-f0-9]{32}\z') { throw 'Неизвестный каталог.' }
                if ([IO.Directory]::Exists($full)) {
                    Assert-NetFixPlainTree $full
                    Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction Stop
                }
            } else {
                if ($name -cnotmatch '^NetFix-FriendPack-[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}-[a-f0-9]{32}\.zip\z') { throw 'Неизвестный архив.' }
                Assert-PlainPath $full
                if ([IO.File]::Exists($full)) { [IO.File]::Delete($full) }
            }
        } catch { Write-UpdaterSay -Text "Оставлен файл или каталог $path. $($_.Exception.Message)" -Kind WARN -Context $Context }
    }
}

function Invoke-PendingNetFixUpdate {
    param($Context, [switch]$GuiPrompt, $CancellationToken = $null, [scriptblock]$OnProgress)
    $ctx = Resolve-UpdaterContext $Context
    $exec = $ctx.PendingUpdateExec
    if (-not $exec) { throw 'Нет пакета для применения.' }
    $ctx.PendingUpdateExec = $null
    $process = $null
    try {
        Test-UpdaterCancelled $CancellationToken
        [void](Read-State -Context $ctx)
        if (-not $ctx.State -or $ctx.State.Phase -ne 'Active' -or $ctx.State.Id -cne $exec.ExpectedRunId) {
            throw 'За время загрузки установка изменилась. Проверьте состояние и повторите обновление.'
        }
        $psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $scriptPath = Join-Path $exec.StageDir '_pack\scripts\NetFix.ps1'
        Assert-PlainPath $scriptPath
        if ($scriptPath -ine $exec.Script) { throw 'Неверный путь к подготовленному пакету.' }
        Test-NetFixFileHash $scriptPath $exec.ScriptHash
        $childArgs = '-NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "' + $scriptPath + '" -Action ApplyUpdate'
        if ($GuiPrompt) { $childArgs += ' -GuiPrompt' }
        if ($exec.SyncBase) { $childArgs += ' -SyncBase "' + (Resolve-NetFixSyncBase $exec.SyncBase) + '"' }
        if ([IO.File]::ReadAllText($scriptPath) -match '(?im)^\s*\[string\]\$ExpectedRunId\s*=') {
            $childArgs += ' -ExpectedRunId ' + $exec.ExpectedRunId
        }
        Test-UpdaterCancelled $CancellationToken
        Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Apply' -Message 'Подтвердите пробный запуск или откат в диалоге обновления.' -Percent 95
        $process = Start-Process -FilePath $psExe -ArgumentList $childArgs -NoNewWindow -PassThru -Wait
        if ($process.ExitCode -eq 4) { return 4 }
        if ($process.ExitCode -ne 0) { throw "Применение обновления завершилось с кодом $($process.ExitCode)." }
        [void](Read-State -Context $ctx)
        if (-not $ctx.State -or $ctx.State.Phase -ne 'Active' -or [version]$ctx.State.AppVersion -ne $exec.Version -or
            $ctx.State.Id -ceq $exec.ExpectedRunId) { throw 'Не удалось подтвердить обновление в state.json. Проверьте состояние установки.' }
        return 0
    } finally {
        if ($process) { $process.Dispose() }
        Clear-NetFixUpdateStaging -Context $ctx -StageDir $exec.StageDir -ZipPath $exec.ZipPath
    }
}

function Get-NetFixUpdatePreview {
    param($Info, [string]$Repo, [version]$CurrentVersion, [bool]$Install)
    $notes = [string](Get-UpdaterContextProperty $Info 'Notes' '')
    # Примечания релиза — внешний текст. Оставляем его отдельным от вопроса программы.
    $notes = ($notes -replace '[\p{Cc}\p{Cf}\s]+',' ').Trim()
    if ($notes.Length -gt 550) { $notes = $notes.Substring(0,550) + '…' }
    if (-not $notes) { $notes = 'Описание изменений отсутствует.' }
    $action = if ($Install) {
        'Скачать и проверить обновление? Перед перезапуском службы потребуется подтверждение профиля.'
    } else { 'Скачать и проверить архив без установки службы?' }
    $from = if ($CurrentVersion -eq [version]'0.0.0') { 'версия неизвестна' } else { [string]$CurrentVersion }
    return "NetFix $from → $($Info.Version) • GitHub $Repo`n`nПримечания автора`n«$notes»`n`n$action"
}

function Invoke-NoVpnNetFixUpdate {
    param(
        $Context = $null,
        [string]$Repo = '',
        [switch]$CheckOnly,
        [switch]$Force,
        [switch]$ApplyInSandbox,
        [switch]$NoConfirm,
        [switch]$StageOnly,
        [scriptblock]$OnProgress = $null,
        $CancellationToken = $null
    )

    $ctx = Resolve-UpdaterContext $Context
    if ($ApplyInSandbox -and -not (Get-UpdaterContextProperty $ctx 'IsSandbox' $false)) { throw 'Тестовый режим доступен только в песочнице.' }
    Test-UpdaterCancelled $CancellationToken
    if (-not $Repo) {
        $Repo = Get-UpdaterRepo $ctx
    }
    if (-not $Repo) {
        if (-not $CheckOnly) {
            Write-UpdaterSay -Text 'Репозиторий GitHub для обновлений не указан (UPDATE-REPO.txt).' -Kind 'WARN' -Context $ctx
        }
        return [pscustomobject]@{
            Ok       = $false
            UpToDate = $false
            Mode     = 'NoRepo'
            Message  = 'Репозиторий GitHub для обновлений не указан (UPDATE-REPO.txt).'
        }
    }

    $st = Get-UpdaterContextProperty $ctx 'State'
    if ($null -eq $st -and $ctx.PSObject.Properties['InstallDir'] -and $ctx.InstallDir) {
        $st = Read-UpdaterState $ctx
    }
    $currentVer = Get-UpdaterCurrentVersion $ctx
    Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Check' -Message "Проверка обновлений в $Repo..." -Percent 10
    $info = Get-NetFixUpdateInfo -Context $ctx -Repo $Repo -CurrentVersion $currentVer -DirectOnly:$true -CancellationToken $CancellationToken

    $message = Get-NetFixUpdateMessage -Context $ctx -Info $info
    if ($info.UpToDate -and -not $Force) {
        Write-UpdaterSay -Text $message -Kind 'OK' -Context $ctx
        return [pscustomobject]@{
            Ok             = $true
            UpToDate       = $true
            Mode           = 'UpToDate'
            Message        = $message
            Repo           = $Repo
            Tag            = $info.Tag
            Version        = $info.Version
            CurrentVersion = $currentVer
            Notes          = $info.Notes
        }
    }

    if ($Force -and -not $info.SumsSHA) {
        $sums = Get-GitHubTagSums -Repo $Repo -Tag $info.Tag -TimeoutSec 12 -DirectOnly:$true -Context $ctx -CancellationToken $CancellationToken
        $info.SumsSHA = $sums.SHA
        $info.SumsText = $sums.Text
        $info.SumsBytes = $sums.Bytes
        $info.UpToDate = $false
    }

    if ($CheckOnly) {
        return [pscustomobject]@{
            Ok             = $true
            UpToDate       = $false
            Mode           = 'CheckOnly'
            Message        = $message
            Repo           = $Repo
            Tag            = $info.Tag
            Version        = $info.Version
            CurrentVersion = $currentVer
            ArchiveUrl     = $info.ArchiveUrl
            SumsSHA        = $info.SumsSHA
            Notes          = $info.Notes
        }
    }

    $isSandbox = [bool](Get-UpdaterContextProperty $ctx 'IsSandbox' $false)
    $hasActive = ($null -ne $st -and $st.Phase -eq 'Active')
    $prompter = Get-UpdaterContextProperty $ctx 'InteractivePrompter' $null

    if (-not $NoConfirm -and (-not $isSandbox -or $null -ne $prompter) -and (Get-Command Ask -ErrorAction SilentlyContinue)) {
        Test-UpdaterCancelled $CancellationToken
        $prompt = Get-NetFixUpdatePreview $info $Repo $currentVer ($hasActive -and -not $StageOnly)
        $askCmd = Get-Command Ask -ErrorAction SilentlyContinue
        $confirmed = if ($askCmd -and $askCmd.Parameters.ContainsKey('Context')) { Ask $prompt $ctx } else { Ask $prompt }
        if (-not $confirmed) {
            Write-UpdaterSay -Text 'Обновление отменено.' -Kind 'INFO' -Context $ctx
            return [pscustomobject]@{ Ok = $false; Mode = 'Cancelled'; UpToDate = $false; Version = $info.Version; Message = 'Загрузка отменена.' }
        }
    }

    Test-UpdaterCancelled $CancellationToken
    $installDir = [string](Get-UpdaterContextProperty $ctx 'InstallDir' '')
    Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Signature' -Message 'Проверка подписи выпуска…' -Percent 20
    try { Assert-NetFixUpdateOrigin -Context $ctx -Info $info -CancellationToken $CancellationToken }
    catch {
        Test-UpdaterCancelled $CancellationToken
        throw "Обновление остановлено до загрузки архива. $($_.Exception.Message)"
    }
    Test-UpdaterCancelled $CancellationToken
    $stagingRoot = Get-UpdaterWritableStagingRoot $ctx
    $updRoot = Join-Path $stagingRoot 'updates'
    Assert-UpdaterPlainPath $updRoot
    [void][IO.Directory]::CreateDirectory($updRoot)
    if (-not $isSandbox -and $installDir -and $stagingRoot -ieq $installDir -and (Get-Command Test-NetFixProtectedDir -ErrorAction SilentlyContinue)) {
        [void](Test-NetFixProtectedDir $updRoot)
    }

    $ep = Get-UpdaterEndpointConfig $ctx
    $zipPath = Join-Path $updRoot ("NetFix-FriendPack-$($info.Version)-$([guid]::NewGuid().ToString('N')).zip")
    $stageDir = Join-Path $updRoot ('staging-' + [guid]::NewGuid().ToString('N'))
    $expanded = $false

    try {
        Test-UpdaterCancelled $CancellationToken
        Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Download' -Message "Скачивание $($info.Tag) с codeload.github.com..." -Percent 25

        $dl = Invoke-GitHubDownload -Url ([uri]$info.ArchiveUrl) -DestPath $zipPath -MaxRedirects 5 -MaxBytes 67108864 -TimeoutSec 40 -DirectOnly:$true -Context $ctx -EndpointConfig $ep -ForNetFixUpdate -OnProgress $OnProgress -CancellationToken $CancellationToken
        if ($dl.StatusCode -ne 200) {
            throw "Не удалось скачать архив тега $($info.Tag) (HTTP $($dl.StatusCode))."
        }

        Test-UpdaterCancelled $CancellationToken
        Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Verify' -Message 'Распаковка и проверка SHA256SUMS.txt и подписи драйвера...' -Percent 60

        Expand-VerifiedZip -ZipPath $zipPath -DestDir $stageDir
        $expanded = $true
        $packRoot = Test-UpdaterExtractedNetFixPack -StageDir $stageDir -ExpectedVersion $info.Version -ApiSums ([pscustomobject]@{
            SHA   = $info.SumsSHA
            Text  = $info.SumsText
            Bytes = $info.SumsBytes
        }) -Context $ctx

        Test-UpdaterCancelled $CancellationToken
        if (-not $hasActive -or $StageOnly) {
            $readyDir = Join-Path $updRoot ("NetFix-FriendPack-$($info.Version)")
            if (Test-Path -LiteralPath $readyDir) { $readyDir += '-' + [guid]::NewGuid().ToString('N').Substring(0,8) }
            [IO.Directory]::Move($packRoot, $readyDir)
            Clear-NetFixUpdateStaging -Context $ctx -StageDir $stageDir -ZipPath $zipPath
            Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Done' -Message "Обновление распаковано и проверено: $readyDir" -Percent 100
            Write-UpdaterSay -Text "Новая версия $($info.Version) проверена и распакована в $readyDir." -Kind 'OK' -Context $ctx
            return [pscustomobject]@{
                Ok         = $true
                UpToDate   = $false
                Mode       = 'StagedNoInstall'
                Repo       = $Repo
                Tag        = $info.Tag
                Version    = $info.Version
                ReadyDir   = $readyDir
                PackRoot   = $readyDir
                ArchiveUrl = $info.ArchiveUrl
                SumsSHA    = $info.SumsSHA
            }
        }

        # Выпуск на GitHub может быть старее открытой папки, хотя службе нужно обновление.
        # Не поручаем более старому установщику перезаписывать эту папку.
        $baseSync = if ($info.Version -ge (Get-UpdaterPackageVersion $ctx)) {
            [string](Get-UpdaterContextProperty $ctx 'BaseDir' '')
        } else { '' }
        if ($isSandbox) {
            Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Apply' -Message 'Применение обновления в изолированном контуре...' -Percent 85
            $applied = Apply-StagedNetFixUpdate -Context $ctx -PackRoot $packRoot -SyncBase $baseSync
            Clear-NetFixUpdateStaging -Context $ctx -StageDir $stageDir -ZipPath $zipPath
            Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Done' -Message "Обновление до $($info.Version) завершено." -Percent 100
            return [pscustomobject]@{
                Ok         = $true
                UpToDate   = $false
                Mode       = 'AppliedInSandbox'
                Repo       = $Repo
                Tag        = $info.Tag
                Version    = $info.Version
                RunId      = $applied.RunId
                RunDir     = $applied.RunDir
                Profile    = $applied.Profile
                ArchiveUrl = $info.ArchiveUrl
                SumsSHA    = $info.SumsSHA
            }
        }

        $execObj = [pscustomobject]@{
            Script   = (Join-Path $packRoot 'scripts\NetFix.ps1')
            PackRoot = $packRoot
            StageDir = $stageDir
            ZipPath  = $zipPath
            SyncBase = $baseSync
            ScriptHash = Get-FileSha256 (Join-Path $packRoot 'scripts\NetFix.ps1')
            ExpectedRunId = $st.Id
            Version = $info.Version
        }
        Set-UpdaterContextProperty $ctx 'PendingUpdateExec' $execObj
        Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'PendingApply' -Message 'Пакет проверен и готов к применению.' -Percent 90
        return [pscustomobject]@{
            Ok                = $true
            UpToDate          = $false
            Mode              = 'PendingApply'
            Repo              = $Repo
            Tag               = $info.Tag
            Version           = $info.Version
            PackRoot          = $packRoot
            StageDir          = $stageDir
            ZipPath           = $zipPath
            PendingUpdateExec = $execObj
            ArchiveUrl        = $info.ArchiveUrl
            SumsSHA           = $info.SumsSHA
        }
    } catch {
        if (-not $expanded) { $stageDir = $null }  # Откат распаковки уже выполнен по списку созданных файлов.
        Clear-NetFixUpdateStaging -Context $ctx -StageDir $stageDir -ZipPath $zipPath
        throw
    }
}

function Invoke-NetFixUpdate {
    param(
        $Context = $null,
        [string]$Repo = '',
        [switch]$CheckOnly,
        [switch]$Force,
        [switch]$ApplyInSandbox,
        [switch]$NoConfirm,
        [switch]$StageOnly,
        [scriptblock]$OnProgress = $null,
        $CancellationToken = $null
    )
    return (Invoke-NoVpnNetFixUpdate -Context $Context -Repo $Repo -CheckOnly:$CheckOnly -Force:$Force -ApplyInSandbox:$ApplyInSandbox -NoConfirm:$NoConfirm -StageOnly:$StageOnly -OnProgress $OnProgress -CancellationToken $CancellationToken)
}

function Find-ZapretInspectionRoot {
    param([Parameter(Mandatory = $true)][string]$Dir)

    $cur = $Dir
    for ($depth = 0; $depth -lt 2; $depth++) {
        if ([IO.File]::Exists((Join-Path $cur 'scripts\NetFix.ps1')) -or
            [IO.File]::Exists((Join-Path $cur 'bin\winws2.exe')) -or
            [IO.File]::Exists((Join-Path $cur 'winws2.exe')) -or
            [IO.File]::Exists((Join-Path $cur 'bin\winws.exe')) -or
            [IO.File]::Exists((Join-Path $cur 'winws.exe'))) {
            return $cur
        }
        $subDirs = @(Get-ChildItem -LiteralPath $cur -Directory)
        $subFiles = @(Get-ChildItem -LiteralPath $cur -File)
        if ($subDirs.Count -eq 1 -and $subFiles.Count -eq 0) {
            $cur = $subDirs[0].FullName
        } else {
            break
        }
    }
    return $cur
}

function Remove-UpdaterInspectionDir {
    param([string]$Path, [string]$Root, $Context)
    if (-not $Path -or -not [IO.Directory]::Exists($Path)) { return }
    try {
        $full = [IO.Path]::GetFullPath($Path)
        if ([IO.Path]::GetDirectoryName($full) -ine [IO.Path]::GetFullPath($Root).TrimEnd('\') -or
            [IO.Path]::GetFileName($full) -cnotmatch '^flowseal-(inspect|asset)-[a-f0-9]{32}\z') {
            throw 'Неизвестный каталог проверки.'
        }
        Assert-NetFixPlainTree $full
        Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction Stop
    } catch { Write-UpdaterSay -Text "Оставлен каталог $Path. $($_.Exception.Message)" -Kind WARN -Context $Context }
}

function Get-FlowsealUpstreamRelease {
    param(
        $Context = $null,
        [switch]$PreferCodeload = $true,
        [switch]$AllowReleaseAssetFallback,
        [string]$DestDir = '',
        [scriptblock]$OnProgress = $null,
        $CancellationToken = $null
    )

    $ctx = Resolve-UpdaterContext $Context
    $ep = Get-UpdaterEndpointConfig $ctx
    $flowsealRepo = if ($ep.FlowsealRepo) { [string]$ep.FlowsealRepo } else { 'Flowseal/zapret-discord-youtube' }

    Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Check' -Message "Проверка последнего релиза $flowsealRepo..." -Percent 10
    $apiUrl = [uri]("$($ep.GitHubApiBase)/repos/$flowsealRepo/releases/latest")
    $apiResp = Invoke-GitHubDownload -Url $apiUrl -MaxRedirects 3 -MaxBytes 1048576 -TimeoutSec 15 -Accept 'application/vnd.github+json' -DirectOnly:$true -Context $ctx -EndpointConfig $ep -OnProgress $OnProgress -CancellationToken $CancellationToken
    if ($apiResp.StatusCode -ne 200) {
        throw "GitHub API вернул HTTP $($apiResp.StatusCode) для $flowsealRepo."
    }

    $meta = $apiResp.Text | ConvertFrom-Json -ErrorAction Stop
    if ($meta.PSObject.Properties['draft'] -and $meta.draft -eq $true) {
        throw "Последний релиз $flowsealRepo является черновиком (draft)."
    }
    if ($meta.PSObject.Properties['prerelease'] -and $meta.prerelease -eq $true) {
        throw "Последний релиз $flowsealRepo является предрелизом (prerelease)."
    }

    $tag = [string]$meta.tag_name
    if ($tag -cnotmatch '^v?([0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4})\z') {
        throw "Нестандартный тег релиза Flowseal: '$tag'."
    }
    $ver = [version]$Matches[1]

    if (-not $DestDir) {
        $stagingRoot = Get-UpdaterWritableStagingRoot $ctx
        $DestDir = Join-Path $stagingRoot 'update-candidates'
    }
    Assert-UpdaterPlainPath $DestDir
    [void][IO.Directory]::CreateDirectory($DestDir)

    $codeloadDiagnosticErr = ''
    if ($PreferCodeload) {
        $codeloadUrl = "$($ep.GitHubCodeloadBase)/$flowsealRepo/zip/refs/tags/$tag"
        $tmpZip = Join-Path $DestDir ("flowseal-codeload-$tag-" + [guid]::NewGuid().ToString('N') + '.zip')
        $tmpExtract = Join-Path $DestDir ('flowseal-inspect-' + [guid]::NewGuid().ToString('N'))
        $expanded = $false
        try {
            Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Download' -Message "Загрузка архива тега $tag через codeload.github.com..." -Percent 35
            $dl = Invoke-GitHubDownload -Url ([uri]$codeloadUrl) -DestPath $tmpZip -MaxRedirects 5 -MaxBytes 33554432 -TimeoutSec 40 -DirectOnly:$true -Context $ctx -EndpointConfig $ep -OnProgress $OnProgress -CancellationToken $CancellationToken
            if ($dl.StatusCode -ne 200) {
                throw "Не удалось скачать архив тега $tag с codeload.github.com (HTTP $($dl.StatusCode))."
            }
            Expand-VerifiedZip -ZipPath $tmpZip -DestDir $tmpExtract
            $expanded = $true
            $root = Find-ZapretInspectionRoot -Dir $tmpExtract
            $winws2Path = Join-Path $root 'bin\winws2.exe'
            $winws1Path = Join-Path $root 'winws.exe'
            $binWinws1Path = Join-Path $root 'bin\winws.exe'
            $drvPath = Join-Path $root 'bin\WinDivert64.sys'

            if ([IO.File]::Exists($winws2Path) -and [IO.File]::Exists($drvPath)) {
                $sig = Test-UpdaterAuthenticodeSignature -FilePath $drvPath -Context $ctx
                if (-not $sig.Valid) {
                    throw "Подпись драйвера WinDivert64.sys в архиве Flowseal недействительна ($($sig.Status))."
                }
                $destZip = Join-Path $DestDir ("zapret-discord-youtube-$ver.zip")
                $candDir = Join-Path $DestDir ("flowseal-$ver")
                if (Test-Path -LiteralPath $destZip) { $destZip = Join-Path $DestDir ("flowseal-$ver-" + [guid]::NewGuid().ToString('N').Substring(0,8) + '.zip') }
                [IO.File]::Move($tmpZip, $destZip)
                $tmpZip = $null
                if (Test-Path -LiteralPath $candDir) { $candDir += '-' + [guid]::NewGuid().ToString('N').Substring(0,8) }
                [IO.Directory]::Move($root, $candDir)
                Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Done' -Message "Загружен и проверен релиз Flowseal $tag (codeload)." -Percent 100
                return [pscustomobject]@{
                    Ok           = $true
                    Source       = 'codeload'
                    Repo         = $flowsealRepo
                    Tag          = $tag
                    Version      = $ver
                    HasWinws2    = $true
                    ZipPath      = $destZip
                    CandidateDir = $candDir
                    SHA          = (Get-UpdaterFileHash $destZip)
                    ArchiveUrl   = $codeloadUrl
                }
            }

            if ([IO.File]::Exists($winws1Path) -or [IO.File]::Exists($binWinws1Path)) {
                $codeloadDiagnosticErr = "Архив тега $tag с codeload.github.com содержит zapret v1 (winws.exe) вместо требуемого zapret2 (bin\winws2.exe) и не может использоваться как движок NetFix FriendPack 2."
            } else {
                $codeloadDiagnosticErr = "Архив тега $tag с codeload.github.com не содержит скомпилированный bin\winws2.exe (исходный снимок репозитория Flowseal без бинарных файлов zapret2)."
            }
        } finally {
            if ($expanded) { Remove-UpdaterInspectionDir -Path $tmpExtract -Root $DestDir -Context $ctx }
            if ($tmpZip -and [IO.File]::Exists($tmpZip)) {
                try { [IO.File]::Delete($tmpZip) }
                catch { Write-UpdaterSay -Text "Временный архив остался в $tmpZip." -Kind WARN -Context $ctx }
            }
        }

        if (-not $AllowReleaseAssetFallback) {
            throw "$codeloadDiagnosticErr При наличии VPN или прямого доступа к release-assets можно использовать параметр -AllowReleaseAssetFallback (или выбрать локальный архив/папку zapret2)."
        }
    }

    # Release asset download branch (-PreferCodeload:$false or -AllowReleaseAssetFallback)
    $assets = @()
    if ($meta.PSObject.Properties['assets'] -and $meta.assets) {
        $assets = @($meta.assets | Where-Object { $_ -and [string]$_.name -imatch '\.zip$' })
    }
    $expectedAssetNames = @("zapret-discord-youtube-$tag.zip", "zapret-discord-youtube-$ver.zip")
    $matched = @($assets | Where-Object { [string]$_.name -in $expectedAssetNames })
    if ($matched.Count -eq 0 -and $assets.Count -eq 1) {
        $matched = @($assets[0])
    }
    if ($matched.Count -ne 1) {
        throw "В релизе $flowsealRepo ($tag) не найден единственный подходящий ZIP-файл релиза."
    }
    $asset = $matched[0]
    $assetSize = if ($asset.PSObject.Properties['size']) { [int64]$asset.size } else { 0L }
    if ($assetSize -le 0 -or $assetSize -gt 33554432) {
        throw "Недопустимый размер архива релиза Flowseal ($assetSize Б, предел 32 МБ)."
    }
    if (-not $asset.PSObject.Properties['digest'] -or [string]$asset.digest -cnotmatch '^sha256:([0-9a-fA-F]{64})$') {
        throw "У архива релиза Flowseal $($asset.name) отсутствует подтверждённый SHA-256 digest."
    }
    $expectedSha = $Matches[1].ToLowerInvariant()
    $assetUrl = [string]$asset.browser_download_url
    if (-not $assetUrl) {
        throw "У архива релиза Flowseal $($asset.name) отсутствует ссылка загрузки."
    }

    $leaf = [string]$asset.name
    if ($leaf -notmatch '^[A-Za-z0-9._ -]+\.zip$') { throw 'Недопустимое имя файла архива Flowseal.' }
    Assert-NetFixRelativePath $leaf
    $destZip = Join-Path $DestDir $leaf
    $part = Join-Path $DestDir ([guid]::NewGuid().ToString('N') + '.part')
    $tmpInspect = Join-Path $DestDir ('flowseal-asset-' + [guid]::NewGuid().ToString('N'))
    $expanded = $false
    try {
        Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Download' -Message "Загрузка архива релиза $($asset.name)..." -Percent 50
        $dl = Invoke-GitHubDownload -Url ([uri]$assetUrl) -DestPath $part -MaxRedirects 4 -MaxBytes 33554432 -ExactBytes $assetSize -TimeoutSec 40 -DirectOnly:$true -Context $ctx -EndpointConfig $ep -OnProgress $OnProgress -CancellationToken $CancellationToken
        if ($dl.StatusCode -ne 200) {
            throw "Не удалось скачать архив релиза Flowseal (HTTP $($dl.StatusCode))."
        }
        Assert-UpdaterFileHash -Path $part -Expected $expectedSha

        Expand-VerifiedZip -ZipPath $part -DestDir $tmpInspect
        $expanded = $true
        $root = Find-ZapretInspectionRoot -Dir $tmpInspect
        $winws2Path = Join-Path $root 'bin\winws2.exe'
        $drvPath = Join-Path $root 'bin\WinDivert64.sys'
        if (-not [IO.File]::Exists($winws2Path)) {
            if ([IO.File]::Exists((Join-Path $root 'winws.exe')) -or [IO.File]::Exists((Join-Path $root 'bin\winws.exe'))) {
                throw "Архив релиза Flowseal $tag содержит zapret v1 (winws.exe), а NetFix FriendPack 2 требует zapret2 (bin\winws2.exe)."
            }
            throw "В архиве релиза Flowseal $tag отсутствует bin\winws2.exe."
        }
        $sig = Test-UpdaterAuthenticodeSignature -FilePath $drvPath -Context $ctx
        if (-not $sig.Valid) {
            throw "Подпись драйвера WinDivert64.sys в релизе Flowseal недействительна ($($sig.Status))."
        }

        if (Test-Path -LiteralPath $destZip) { $destZip = Join-Path $DestDir ("flowseal-$ver-" + [guid]::NewGuid().ToString('N').Substring(0,8) + '.zip') }
        [IO.File]::Move($part, $destZip)
        $part = $null
        $candDir = Join-Path $DestDir ("flowseal-$ver")
        if (Test-Path -LiteralPath $candDir) { $candDir += '-' + [guid]::NewGuid().ToString('N').Substring(0,8) }
        [IO.Directory]::Move($root, $candDir)
        Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Done' -Message "Релиз Flowseal $tag проверен и сохранён." -Percent 100

        return [pscustomobject]@{
            Ok           = $true
            Source       = 'release-asset'
            Repo         = $flowsealRepo
            Tag          = $tag
            Version      = $ver
            HasWinws2    = $true
            ZipPath      = $destZip
            CandidateDir = $candDir
            SHA          = $expectedSha
            ArchiveUrl   = $assetUrl
        }
    } finally {
        if ($part -and [IO.File]::Exists($part)) {
            try { [IO.File]::Delete($part) }
            catch { Write-UpdaterSay -Text "Оставлена незавершённая загрузка: $part" -Kind WARN -Context $ctx }
        }
        if ($expanded) { Remove-UpdaterInspectionDir -Path $tmpInspect -Root $DestDir -Context $ctx }
    }
}

function Get-UpstreamCandidate {
    param(
        $Context = $null,
        [switch]$PreferCodeload = $true,
        [switch]$AllowReleaseAssetFallback,
        [string]$DestDir = '',
        [scriptblock]$OnProgress = $null,
        $CancellationToken = $null
    )
    return (Get-FlowsealUpstreamRelease -Context $Context -PreferCodeload:$PreferCodeload -AllowReleaseAssetFallback:$AllowReleaseAssetFallback -DestDir $DestDir -OnProgress $OnProgress -CancellationToken $CancellationToken)
}

function Import-ZapretCandidate {
    param(
        $Context = $null,
        [string]$SourcePath = '',
        [ValidateSet('Auto', 'Folder', 'Zip', 'NetFixRelease', 'FlowsealRelease')][string]$SourceKind = 'Auto',
        [switch]$PreferCodeload = $true,
        [switch]$AllowReleaseAssetFallback,
        [string]$Repo = '',
        [scriptblock]$OnProgress = $null,
        $CancellationToken = $null
    )

    $ctx = Resolve-UpdaterContext $Context
    $stagingRoot = Get-UpdaterWritableStagingRoot $ctx

    $filesToClean = [Collections.Generic.List[string]]::new()
    $resolvedKind = $SourceKind
    $sourceLabel = $SourcePath
    $inspectDir = ''
    $engineVersion = ''

    try {
        if ($SourceKind -eq 'NetFixRelease') {
            $upd = Invoke-NoVpnNetFixUpdate -Context $ctx -Repo $Repo -Force -NoConfirm -StageOnly -OnProgress $OnProgress -CancellationToken $CancellationToken
            $inspectDir = $upd.ReadyDir
            $sourceLabel = "NetFix $($upd.Tag)"
            $engineVersion = [string]$upd.Version
        } elseif ($SourceKind -eq 'FlowsealRelease') {
            $fs = Get-FlowsealUpstreamRelease -Context $ctx -PreferCodeload:$PreferCodeload -AllowReleaseAssetFallback:$AllowReleaseAssetFallback -OnProgress $OnProgress -CancellationToken $CancellationToken
            $inspectDir = $fs.CandidateDir
            $sourceLabel = "Flowseal $($fs.Tag)"
            $engineVersion = [string]$fs.Version
        } else {
            if ($SourceKind -eq 'Auto') {
                if ([string]::IsNullOrWhiteSpace($SourcePath)) {
                    throw 'Укажите путь к папке или ZIP-архиву zapret либо выберите загрузку релиза.'
                }
                if ([IO.Directory]::Exists($SourcePath)) {
                    $resolvedKind = 'Folder'
                } elseif ([IO.File]::Exists($SourcePath) -and $SourcePath -imatch '\.zip$') {
                    $resolvedKind = 'Zip'
                } else {
                    throw "Источник не найден или имеет неподдерживаемый формат (требуется папка или .zip): $SourcePath"
                }
            }

            if ($resolvedKind -eq 'Zip') {
                if (-not [IO.File]::Exists($SourcePath)) {
                    throw "ZIP-архив не найден: $SourcePath"
                }
                $extractDir = Join-Path $stagingRoot ('staging-zapret-' + [guid]::NewGuid().ToString('N'))
                Expand-VerifiedZip -ZipPath $SourcePath -DestDir $extractDir
                $filesToClean.Add($extractDir)
                $inspectDir = $extractDir
                $sourceLabel = [IO.Path]::GetFileName($SourcePath)
            } else {
                if (-not [IO.Directory]::Exists($SourcePath)) {
                    throw "Папка не найдена: $SourcePath"
                }
                Assert-UpdaterPlainPath $SourcePath
                $inspectDir = $SourcePath
                $sourceLabel = $SourcePath
            }
        }

        $root = Find-ZapretInspectionRoot -Dir $inspectDir
        $layout = ''
        $binDir = ''
        $luaDir = ''
        $profilesDir = ''
        $listsDir = ''

        if ([IO.File]::Exists((Join-Path $root 'scripts\NetFix.ps1')) -and [IO.Directory]::Exists((Join-Path $root 'payload'))) {
            $layout = 'NetFixPack'
            $sumsPath = Join-Path $root 'SHA256SUMS.txt'
            if (-not [IO.File]::Exists($sumsPath)) { throw 'Нет SHA256SUMS.txt в пакете NetFix.' }
            Assert-UpdaterPlainPath $sumsPath
            $listed = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
            if ([IO.File]::Exists($sumsPath)) {
                foreach ($raw in [IO.File]::ReadAllLines($sumsPath, (Get-UpdaterUtf8NoBom))) {
                    $line = $raw.Trim()
                    if (-not $line) { continue }
                    if ($line -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') {
                        throw "Некорректная строка в SHA256SUMS.txt: $line"
                    }
                    $expHash = $Matches[1].ToLowerInvariant()
                    $rel = $Matches[2].Replace('/', '\')
                    Assert-NetFixRelativePath $rel
                    if (-not $listed.Add($rel)) { throw "Повтор в SHA256SUMS.txt: $rel" }
                    $itemPath = Join-Path $root $rel
                    Assert-UpdaterPlainPath $itemPath
                    Assert-UpdaterFileHash -Path $itemPath -Expected $expHash
                }
                Assert-NetFixPlainTree (Join-Path $root 'payload')
                foreach ($item in (Get-ChildItem -LiteralPath (Join-Path $root 'payload') -Recurse -File -Force)) {
                    $rel = $item.FullName.Substring($root.TrimEnd('\').Length + 1)
                    if (-not $listed.Contains($rel)) { throw "В пакете не проверен файл: $rel" }
                }
            }
            $nfText = [IO.File]::ReadAllText((Join-Path $root 'scripts\NetFix.ps1'), (Get-UpdaterUtf8NoBom))
            if (-not $engineVersion -and $nfText -match '\$script:AppVersion\s*=\s*''(\d{1,4}\.\d{1,4}\.\d{1,4})''') {
                $engineVersion = $Matches[1]
            }
            $binDir = Join-Path $root 'payload\bin'
            if ([IO.Directory]::Exists((Join-Path $root 'payload\lua'))) { $luaDir = Join-Path $root 'payload\lua' }
            if ([IO.Directory]::Exists((Join-Path $root 'payload\profiles'))) { $profilesDir = Join-Path $root 'payload\profiles' }
            if ([IO.Directory]::Exists((Join-Path $root 'payload\lists'))) { $listsDir = Join-Path $root 'payload\lists' }
        } elseif ([IO.File]::Exists((Join-Path $root 'bin\winws2.exe'))) {
            $layout = 'ZapretRoot'
            $binDir = Join-Path $root 'bin'
            if ([IO.Directory]::Exists((Join-Path $root 'lua'))) { $luaDir = Join-Path $root 'lua' }
            if ([IO.Directory]::Exists((Join-Path $root 'profiles'))) { $profilesDir = Join-Path $root 'profiles' }
            if ([IO.Directory]::Exists((Join-Path $root 'lists'))) { $listsDir = Join-Path $root 'lists' }
        } elseif ([IO.File]::Exists((Join-Path $root 'winws2.exe'))) {
            $layout = 'DirectBin'
            $binDir = $root
        } elseif ([IO.File]::Exists((Join-Path $root 'winws.exe')) -or [IO.File]::Exists((Join-Path $root 'bin\winws.exe'))) {
            throw 'Обнаружен zapret v1 (winws.exe). Для NetFix FriendPack 2 требуется движок zapret2 (winws2.exe).'
        } else {
            throw 'В выбранном источнике не найден winws2.exe (ожидается пакет NetFix, папка zapret2 с bin\winws2.exe или папка bin\).'
        }

        foreach ($dir in @($binDir,$luaDir,$profilesDir,$listsDir)) {
            if ($dir) { Assert-NetFixPlainTree $dir }
        }
        foreach ($reqFile in @('winws2.exe', 'WinDivert64.sys', 'WinDivert.dll', 'cygwin1.dll')) {
            $p = Join-Path $binDir $reqFile
            if (-not [IO.File]::Exists($p)) {
                throw "В кандидате отсутствует обязательный файл движка: $reqFile ($binDir)."
            }
        }

        $drvPath = Join-Path $binDir 'WinDivert64.sys'
        $sig = Test-UpdaterAuthenticodeSignature -FilePath $drvPath -Context $ctx
        if (-not $sig.Valid) {
            throw "Подпись драйвера WinDivert64.sys в кандидате недействительна ($($sig.Status)). Подключение отменено."
        }

        if (-not $engineVersion) {
            try {
                $fvi = [Diagnostics.FileVersionInfo]::GetVersionInfo((Join-Path $binDir 'winws2.exe'))
                if ($fvi -and $fvi.FileVersion) { $engineVersion = [string]$fvi.FileVersion }
            } catch { Write-Verbose 'Не удалось прочитать номер версии движка.' }
        }

        return [pscustomobject]@{
            SourceKind    = $resolvedKind
            SourceLabel   = $sourceLabel
            StageRoot     = $root
            Layout        = $layout
            BinDir        = $binDir
            LuaDir        = $luaDir
            ProfilesDir   = $profilesDir
            ListsDir      = $listsDir
            EngineVersion = $engineVersion
            FilesToClean  = $filesToClean.ToArray()
        }
    } catch {
        if ($filesToClean.Count) {
            Clear-UpdaterCandidateStagingFiles -Candidate ([pscustomobject]@{ FilesToClean = $filesToClean.ToArray() }) -Context $ctx
        }
        throw
    }
}

function Invoke-UpdaterBatchDiagnostics {
    param(
        $Context,
        [hashtable]$BatchOptions = @{},
        [string]$ProfileLabel = '',
        [string]$EngineVersion = ''
    )
    if (-not (Get-Command Invoke-BatchDiagnostics -ErrorAction SilentlyContinue)) {
        return $null
    }
    $cmd = Get-Command Invoke-BatchDiagnostics -ErrorAction SilentlyContinue
    $params = @{}
    if ($null -ne $BatchOptions) {
        foreach ($k in $BatchOptions.Keys) {
            if ($cmd.Parameters.ContainsKey($k)) {
                $params[$k] = $BatchOptions[$k]
            }
        }
    }
    if ($cmd.Parameters.ContainsKey('Context')) {
        $params['Context'] = $Context
    }
    if ($ProfileLabel -and $cmd.Parameters.ContainsKey('ProfileLabel') -and -not $params.ContainsKey('ProfileLabel')) {
        $params['ProfileLabel'] = $ProfileLabel
    }
    if ($EngineVersion -and $cmd.Parameters.ContainsKey('EngineVersion') -and -not $params.ContainsKey('EngineVersion')) {
        $params['EngineVersion'] = $EngineVersion
    }
    return (Invoke-BatchDiagnostics @params)
}

function Invoke-UpdaterCompareDiagnostics {
    param($BeforeBatch, $AfterBatch)
    if ($null -eq $BeforeBatch -or $null -eq $AfterBatch) { return $null }
    if (-not (Get-Command Compare-DiagnosticsRuns -ErrorAction SilentlyContinue)) { return $null }
    return (Compare-DiagnosticsRuns $BeforeBatch $AfterBatch)
}

function Copy-UpdaterDirOverlay {
    param(
        [Parameter(Mandatory = $true)][string]$SourceDir,
        [Parameter(Mandatory = $true)][string]$DestDir,
        [string]$Filter = '*',
        [string[]]$ExcludeNames = @()
    )
    if (-not [IO.Directory]::Exists($SourceDir)) { return }
    Assert-NetFixPlainTree $SourceDir
    Assert-UpdaterPlainPath $DestDir
    $srcPrefix = ([IO.Path]::GetFullPath($SourceDir).TrimEnd('\') + '\')
    [void][IO.Directory]::CreateDirectory($DestDir)
    foreach ($f in (Get-ChildItem -LiteralPath $SourceDir -Filter $Filter -Recurse -File)) {
        if ($f.Name -like '*.prev' -or $f.Name -like '*.tmp') { continue }
        if ($ExcludeNames -and ($f.Name -in $ExcludeNames)) { continue }
        $rel = $f.FullName.Substring($srcPrefix.Length)
        $dst = Join-Path $DestDir $rel
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
        Assert-UpdaterPlainPath $dst
        [IO.File]::Copy($f.FullName, $dst, $true)
    }
}

function Switch-ZapretEngineWithTest {
    param(
        [Parameter(Mandatory = $true)]$Context,
        [Parameter(Mandatory = $true)]$Candidate,
        [string]$TargetProfile = '',
        [hashtable]$BatchOptions = @{},
        [switch]$SkipDiagnostics,
        [scriptblock]$OnProgress = $null,
        $CancellationToken = $null
    )

    $ctx = Resolve-UpdaterContext $Context
    $removeOnFailure = $null
    try {
        Test-UpdaterCancelled $CancellationToken
        $BatchOptions = $BatchOptions.Clone()
        if ($CancellationToken) { $BatchOptions['CancellationToken'] = $CancellationToken }
        $st = Get-UpdaterContextProperty $ctx 'State' $null
        if ($null -eq $st) { $st = Read-UpdaterState $ctx }

        $drvCand = Join-Path $Candidate.BinDir 'WinDivert64.sys'
        $sigCand = Test-UpdaterAuthenticodeSignature -FilePath $drvCand -Context $ctx
        if (-not $sigCand.Valid) {
            throw "Подпись драйвера WinDivert64.sys в кандидате недействительна ($($sigCand.Status))."
        }

        # Mode 1: No active service installed -> stage pre-install & dry-run check
        if ($null -eq $st -or $st.Phase -eq 'Restored') {
            $stagingRoot = Get-UpdaterWritableStagingRoot $ctx
            $stagedDir = Join-Path $stagingRoot 'staged-zapret'
            if (Test-Path -LiteralPath $stagedDir) { $stagedDir += '-' + [guid]::NewGuid().ToString('N').Substring(0,8) }
            $removeOnFailure = $stagedDir
            [void][IO.Directory]::CreateDirectory($stagedDir)

            $basePayload = Join-Path ([string](Get-UpdaterContextProperty $ctx 'BaseDir' '')) 'payload'
            if ($basePayload -and [IO.Directory]::Exists($basePayload)) {
                Copy-UpdaterDirOverlay -SourceDir $basePayload -DestDir $stagedDir
            }
            Copy-UpdaterDirOverlay -SourceDir $Candidate.BinDir -DestDir (Join-Path $stagedDir 'bin') -ExcludeNames @('ACTIVE_DISCORD_UDP.bin')
            if (-not [IO.File]::Exists((Join-Path $stagedDir 'bin\ACTIVE_DISCORD_UDP.bin')) -and [IO.File]::Exists((Join-Path $Candidate.BinDir 'ACTIVE_DISCORD_UDP.bin'))) {
                [IO.File]::Copy((Join-Path $Candidate.BinDir 'ACTIVE_DISCORD_UDP.bin'), (Join-Path $stagedDir 'bin\ACTIVE_DISCORD_UDP.bin'), $true)
            }
            if ($Candidate.LuaDir) { Copy-UpdaterDirOverlay -SourceDir $Candidate.LuaDir -DestDir (Join-Path $stagedDir 'lua') }
            if ($Candidate.ProfilesDir) { Copy-UpdaterDirOverlay -SourceDir $Candidate.ProfilesDir -DestDir (Join-Path $stagedDir 'profiles') -Filter '*.conf' }
            if ($Candidate.ListsDir) { Copy-UpdaterDirOverlay -SourceDir $Candidate.ListsDir -DestDir (Join-Path $stagedDir 'lists') }

            $avail = Get-UpdaterAvailableProfiles -ProfilesDir (Join-Path $stagedDir 'profiles')
            $resolvedProfile = if ($TargetProfile -and $TargetProfile -in $avail) {
                $TargetProfile
            } elseif ($TargetProfile -and $avail.Count -gt 0 -and $TargetProfile -notin $avail) {
                throw "Указанный профиль '$TargetProfile' отсутствует в кандидате."
            } else {
                Get-UpdaterDefaultProfile -Context $ctx -AvailableProfiles $avail
            }

            $sigStaged = Test-UpdaterAuthenticodeSignature -FilePath (Join-Path $stagedDir 'bin\WinDivert64.sys') -Context $ctx
            if (-not $sigStaged.Valid) { throw 'Подпись скопированного драйвера недействительна.' }
            Test-UpdaterCancelled $CancellationToken
            [void](Write-UpdaterEngineManifest -RunDir $stagedDir)
            Test-UpdaterRunProfile -RunDir $stagedDir -ProfileName $resolvedProfile -AutoHostlist:$false -Context $ctx
            $removeOnFailure = $null

            return [pscustomobject]@{
                Mode           = 'StagedPreInstall'
                ReadyToInstall = $true
                StagedDir      = $stagedDir
                TargetProfile  = $resolvedProfile
                Status         = 'ReadyToInstall'
            }
        }

        if ($st.Phase -ne 'Active') {
            throw "Переключение движка возможно только из состояния Active (текущее состояние: $($st.Phase))."
        }

        $svcName = [string](Get-UpdaterContextProperty $ctx 'ServiceName' 'NetFixFriendPack2')
        Verify-Own -Context $ctx
        $curSvc = Assert-Owned -Context $ctx
        if ($curSvc.DependentCount) { throw 'Есть зависимые службы. Переключение движка отменено.' }
        $saved = $st.PSObject.Copy()
        Assert-ActiveNetFixFiles $ctx $st.Profile (Get-StateAutoHostlist $st)

        $engRoot = [string](Get-UpdaterContextProperty $ctx 'EngineRoot' (Get-UpdaterContextProperty $ctx 'InstallDir' ''))
        $oldId = [string]$st.Id
        $oldRunDir = Join-Path (Join-Path $engRoot 'runs') $oldId
        $oldProfile = [string]$st.Profile
        $oldAhl = ($st.PSObject.Properties['AutoHostlist'] -and [bool]$st.AutoHostlist)

        $beforeBatch = $null
        if (-not $SkipDiagnostics) {
            Test-UpdaterCancelled $CancellationToken
            Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'BeforeDiagnostics' -Message 'Сбор замеров До на текущем движке...' -Percent 15
            $beforeVer = [string](Get-UpdaterCurrentVersion $ctx)
            $beforeBatch = Invoke-UpdaterBatchDiagnostics -Context $ctx -BatchOptions $BatchOptions -ProfileLabel $oldProfile -EngineVersion $beforeVer
        }

        $newId = [guid]::NewGuid().ToString('N')
        $newRunDir = Join-Path (Join-Path $engRoot 'runs') $newId
        $basePayload = Join-Path ([string](Get-UpdaterContextProperty $ctx 'BaseDir' '')) 'payload'

        Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'Stage' -Message 'Подготовка нового каталога запуска zapret...' -Percent 35
        Test-UpdaterCancelled $CancellationToken
        if (Test-Path -LiteralPath $newRunDir) { throw "Каталог запуска $newRunDir уже существует." }
        Assert-UpdaterPlainPath $newRunDir
        try {
            [void][IO.Directory]::CreateDirectory($newRunDir)

            # Copy base payload (or current run dir) for profiles, lists, lua, .bin blobs
            if ($basePayload -and [IO.Directory]::Exists($basePayload)) {
                Copy-UpdaterDirOverlay -SourceDir $basePayload -DestDir $newRunDir
            } elseif ([IO.Directory]::Exists($oldRunDir)) {
                foreach ($sub in @('bin', 'lists', 'lua', 'profiles')) {
                    $sd = Join-Path $oldRunDir $sub
                    if ([IO.Directory]::Exists($sd)) {
                        Copy-UpdaterDirOverlay -SourceDir $sd -DestDir (Join-Path $newRunDir $sub)
                    }
                }
            }

            # Overlay new bin/ while preserving ACTIVE_DISCORD_UDP.bin and extra .bin blobs
            Copy-UpdaterDirOverlay -SourceDir $Candidate.BinDir -DestDir (Join-Path $newRunDir 'bin') -ExcludeNames @('ACTIVE_DISCORD_UDP.bin')
            if (-not [IO.File]::Exists((Join-Path $newRunDir 'bin\ACTIVE_DISCORD_UDP.bin')) -and [IO.File]::Exists((Join-Path $Candidate.BinDir 'ACTIVE_DISCORD_UDP.bin'))) {
                [IO.File]::Copy((Join-Path $Candidate.BinDir 'ACTIVE_DISCORD_UDP.bin'), (Join-Path $newRunDir 'bin\ACTIVE_DISCORD_UDP.bin'), $true)
            }

            if ($Candidate.LuaDir) {
                Copy-UpdaterDirOverlay -SourceDir $Candidate.LuaDir -DestDir (Join-Path $newRunDir 'lua')
            }
            if ($Candidate.ProfilesDir) {
                Copy-UpdaterDirOverlay -SourceDir $Candidate.ProfilesDir -DestDir (Join-Path $newRunDir 'profiles') -Filter '*.conf'
            }

            Copy-UpdaterUserCustomizations -OldRunDir $oldRunDir -NewRunDir $newRunDir

            $stagedDrv = Join-Path $newRunDir 'bin\WinDivert64.sys'
            $sigStaged = Test-UpdaterAuthenticodeSignature -FilePath $stagedDrv -Context $ctx
            if (-not $sigStaged.Valid) {
                throw "Подпись драйвера WinDivert64.sys после переноса недействительна ($($sigStaged.Status))."
            }

            $avail = Get-UpdaterAvailableProfiles -ProfilesDir (Join-Path $newRunDir 'profiles')
            if ($oldProfile -in @('VPN-Safe','Discord-LAN') -and $oldProfile -notin $avail) { throw "В кандидате нет профиля $oldProfile." }
            $resolvedProfile = if ($TargetProfile) {
                if ($TargetProfile -notin $avail) { throw "Профиль '$TargetProfile' не найден в новом движке." }
                $TargetProfile
            } elseif ($oldProfile -in $avail) {
                $oldProfile
            } else {
                Get-UpdaterDefaultProfile -Context $ctx -AvailableProfiles $avail
            }
            if (Get-Command Assert-NetFixModeChange -ErrorAction SilentlyContinue) { Assert-NetFixModeChange $ctx $resolvedProfile }

            [void](Write-UpdaterEngineManifest -RunDir $newRunDir)
            $targetAhl = $oldAhl -and $resolvedProfile -notin @('VPN-Safe','Discord-LAN')
            Test-UpdaterRunProfile -RunDir $newRunDir -ProfileName $resolvedProfile -AutoHostlist $targetAhl -Context $ctx
            Set-UpdaterActiveProfile -RunDir $newRunDir -ProfileName $resolvedProfile -AutoHostlist $targetAhl -Context $ctx
            Test-UpdaterCancelled $CancellationToken
        } catch {
            if ([IO.Directory]::Exists($newRunDir)) {
                try { Assert-NetFixPlainTree $newRunDir; Remove-Item -LiteralPath $newRunDir -Recurse -Force -ErrorAction Stop } catch { Write-UpdaterSay -Text "Сохранён неполный снимок: $newRunDir" -Kind WARN -Context $ctx }
            }
            Set-UpdaterContextProperty $ctx 'RunDir' $oldRunDir
            throw ("Не удалось подготовить новый движок zapret: " + $_.Exception.Message)
        }

        # Transition state to Updating with rollback metadata
        $rollbackInfo = [pscustomobject]@{
            PreviousRunId   = $oldId
            PreviousProfile = $oldProfile
            Source          = [string]$Candidate.SourceLabel
        }
        $st | Add-Member -NotePropertyName PreviousMode -NotePropertyValue $curSvc.Mode -Force
        $st | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $targetAhl -Force
        $st.Phase = 'Updating'
        $st.Id = $oldId
        if ($st.PSObject.Properties['PendingRunId']) { $st.PendingRunId = $newId } else { $st | Add-Member -NotePropertyName PendingRunId -NotePropertyValue $newId -Force }
        $st.Pending = $resolvedProfile
        if ($st.PSObject.Properties['EngineRollback']) { $st.EngineRollback = $rollbackInfo } else { $st | Add-Member -NotePropertyName EngineRollback -NotePropertyValue $rollbackInfo -Force }
        try { Save-UpdaterState $ctx } catch {
            $ctx.State = $saved
            $removeOnFailure = $newRunDir
            throw
        }
        $stopped = $false
        try {
            Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'SwitchService' -Message 'Пробный запуск службы на новом движке zapret...' -Percent 55
            Test-UpdaterCancelled $CancellationToken
            Set-SvcMode -Context $ctx -Name $svcName -Mode 'demand'
            Stop-One -Context $ctx -Name $svcName
            $stopped = $true
            Assert-NetFixMigratedLists $oldRunDir $newRunDir
            [void](Use-Run -Id $newId -Context $ctx)
            $ctx.LogFile = Join-Path $newRunDir 'netfix.log'
            Set-OwnImage -Context $ctx
            Reset-OwnedWinDivert -Context $ctx
            Start-OwnSafely -FinalMode 'demand' -Context $ctx
            $afterBatch = $null
            $comparison = $null
            if (-not $SkipDiagnostics) {
                Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'AfterDiagnostics' -Message 'Сбор замеров после запуска движка...' -Percent 80
                Test-UpdaterCancelled $CancellationToken
                $candVer = if ($Candidate.PSObject.Properties['EngineVersion'] -and $Candidate.EngineVersion) { [string]$Candidate.EngineVersion } else { 'custom' }
                $afterBatch = Invoke-UpdaterBatchDiagnostics -Context $ctx -BatchOptions $BatchOptions -ProfileLabel $resolvedProfile -EngineVersion $candVer
                $comparison = Invoke-UpdaterCompareDiagnostics -BeforeBatch $beforeBatch -AfterBatch $afterBatch
            }
            Invoke-UpdaterProgress -OnProgress $OnProgress -Stage 'PendingConfirmation' -Message 'Новый движок запущен в пробном режиме. Ожидает подтверждения.' -Percent 100
            Test-UpdaterCancelled $CancellationToken
        } catch {
            $why = $_.Exception.Message
            if (-not $stopped -and (Restore-NetFixUnstoppedService $ctx $curSvc $saved)) {
                $removeOnFailure = $newRunDir
                throw "Проба отменена до остановки службы. Прежний режим сохранён. $why"
            }
            try { [void](Restore-PreviousZapretEngine -Context $ctx) }
            catch { throw "Проба не удалась ($why). Откат не завершён: $($_.Exception.Message). Запустите OPTIONS.bat." }
            throw "Проба отменена. Прежний движок восстановлен. Причина: $why"
        }

        return [pscustomobject]@{
            Mode          = 'ActiveTrial'
            Status        = 'PendingConfirmation'
            OldRunId      = $oldId
            NewRunId      = $newId
            TargetProfile = $resolvedProfile
            BeforeBatch   = $beforeBatch
            AfterBatch    = $afterBatch
            Comparison    = $comparison
        }
    } finally {
        if ($removeOnFailure -and [IO.Directory]::Exists($removeOnFailure)) {
            try {
                Assert-NetFixPlainTree $removeOnFailure
                Remove-Item -LiteralPath $removeOnFailure -Recurse -Force -ErrorAction Stop
            } catch { Write-UpdaterSay -Text "Не удалось очистить $removeOnFailure." -Kind WARN -Context $ctx }
        }
        Clear-UpdaterCandidateStagingFiles -Candidate $Candidate -Context $ctx
    }
}

function Get-UpdaterEngineTrial {
    param($Context, [string]$ExpectedRunId)
    $st = $Context.State
    if (-not $st -or $st.Phase -ne 'Updating' -or -not $st.PSObject.Properties['EngineRollback'] -or
        -not $st.EngineRollback -or $st.EngineRollback.PreviousRunId -cne $st.Id -or
        $st.EngineRollback.PreviousProfile -cne $st.Profile -or $st.Id -cnotmatch '^[a-f0-9]{32}\z' -or
        $st.PendingRunId -cnotmatch '^[a-f0-9]{32}\z' -or $st.PendingRunId -eq $st.Id -or
        ($ExpectedRunId -and $st.PendingRunId -cne $ExpectedRunId)) {
        throw 'Нет соответствующей пробы движка. Обновите состояние.'
    }
    return $st
}

function Confirm-ZapretEngine {
    param([Parameter(Mandatory = $true)]$Context, [string]$ExpectedRunId = '')
    $ctx = Resolve-UpdaterContext $Context
    $st = Get-UpdaterEngineTrial $ctx $ExpectedRunId
    $newId = $st.PendingRunId
    $newProfile = $st.Pending
    $newRunDir = Use-Run -Id $newId -Context $ctx
    $ctx.LogFile = Join-Path $newRunDir 'netfix.log'
    $own = Assert-Owned -Context $ctx
    if (-not $own -or $own.Image -cne (Get-OwnImage $ctx) -or $own.DependentCount) {
        throw 'Служба не соответствует пробному снимку.'
    }
    Verify-Own -ExpectedMode demand -Context $ctx
    $targetAhl = if ($st.PSObject.Properties['PendingAutoHostlist'] -and $null -ne $st.PendingAutoHostlist) { [bool]$st.PendingAutoHostlist } else { Get-StateAutoHostlist $st }
    Assert-ActiveNetFixFiles $ctx $newProfile $targetAhl
    Assert-NetFixModeChange $ctx $newProfile
    $mode = if ($st.PSObject.Properties['PreviousMode'] -and $st.PreviousMode -eq 'demand') { 'demand' } else { 'auto' }
    $trial = $st.PSObject.Copy()
    try {
        if ($mode -eq 'auto') { Set-SvcMode -Name $ctx.ServiceName -Mode auto -Context $ctx }
        Verify-Own -ExpectedMode $mode -Context $ctx
        $st.Id = $newId
        $st.Profile = $newProfile
        $st | Add-Member -NotePropertyName AutoHostlist -NotePropertyValue $targetAhl -Force
        $st | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
        $st.PendingRunId = ''
        $st.Pending = ''
        $st.EngineRollback = $null
        $st.Phase = 'Active'
        Save-UpdaterState $ctx
    } catch {
        $why = $_.Exception.Message
        $ctx.State = $trial
        try { Repair-PendingUpdate -Context $ctx }
        catch { throw "Сбой подтверждения ($why). Не завершён откат: $($_.Exception.Message)" }
        throw "Подтверждение не удалось. Восстановлен прежний движок. $why"
    }
    Remove-InactiveRuns -Silent -Context $ctx
    Write-UpdaterSay -Text "Новый движок подтверждён (профиль $newProfile, режим $mode)." -Kind 'OK' -Context $ctx
    return [pscustomobject]@{ Ok=$true; Status='Confirmed'; RunId=$newId; RunDir=$newRunDir; Profile=$newProfile }
}

function Restore-PreviousZapretEngine {
    param([Parameter(Mandatory = $true)]$Context, [string]$ExpectedRunId = '')
    $ctx = Resolve-UpdaterContext $Context
    [void](Get-UpdaterEngineTrial $ctx $ExpectedRunId)
    Repair-PendingUpdate -Context $ctx
    return [pscustomobject]@{ Ok=$true; Status='Restored'; RunId=$ctx.State.Id; RunDir=$ctx.RunDir; Profile=$ctx.State.Profile }
}
