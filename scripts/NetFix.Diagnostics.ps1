#requires -Version 5.1

$script:DiagnosticsDefaultResolvers = @(
    'https://dns.google/dns-query',
    'https://cloudflare-dns.com/dns-query',
    'https://dns.quad9.net/dns-query'
)
$script:DiagnosticsDefaultUdpDns = @(
    '8.8.8.8:53',
    '1.1.1.1:53',
    '9.9.9.9:53'
)
$script:DiagnosticsDefaultHttpsTargets = @(
    'https://steamcommunity.com/',
    'https://discord.com/',
    'https://open.spotify.com/',
    'https://www.youtube.com/',
    'https://www.deviantart.com/',
    'https://www.reddit.com/',
    'https://x.com/',
    'https://example.com/'
)
$script:Question = 'AAABAAABAAAAAAAAA3d3dwd5b3V0dWJlA2NvbQAAAQAB'

function Get-DiagProp {
    param($Obj, [string]$Name, $Default = $null)
    if ($null -eq $Obj) { return $Default }
    if ($Obj -is [System.Collections.IDictionary]) {
        if ($Obj.Contains($Name)) { return $Obj[$Name] }
        return $Default
    }
    $prop = $Obj.PSObject.Properties[$Name]
    if ($null -ne $prop) { return $prop.Value }
    return $Default
}

function Write-DiagLog {
    param($Context, [string]$Text, [string]$Kind = 'INFO')
    $sayCmd = Get-Command Say -ErrorAction SilentlyContinue
    if ($sayCmd -and $sayCmd.Parameters.ContainsKey('Text')) {
        try {
            if ($sayCmd.Parameters.ContainsKey('Context') -and $null -ne $Context) {
                Say -Context $Context -Text $Text -Kind $Kind
            } else {
                Say $Text $Kind
            }
            return
        } catch { Write-Verbose 'Обычная запись диагностики недоступна. Пробуем журнал напрямую.' }
    }
    $logFile = Get-DiagProp $Context 'LogFile' ''
    if ($logFile) {
        try {
            $line = ((Get-Date -Format s) + " [$Kind] $Text" + [Environment]::NewLine)
            # AppendAllText ставит BOM только в начале и не обнуляет уже начатый журнал.
            [IO.File]::AppendAllText($logFile, $line, [Text.UTF8Encoding]::new($true))
        } catch { Write-Verbose 'Не удалось добавить запись в журнал диагностики.' }
    }
}

function Test-NetFixHostName {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$InputText)
    $s = if ($null -ne $InputText) { $InputText.Trim().TrimEnd('.').ToLowerInvariant() } else { '' }
    if ($s.Length -lt 4 -or $s.Length -gt 253 -or $s -notmatch '^(?:(?!-)[a-z0-9-]{1,63}(?<!-)\.)+[a-z]{2,63}$' -or $s -match '(?:^|\.)(?:localhost|local|internal|onion|test|invalid|example|home|lan|arpa)$') {
        throw 'Нужен публичный домен без пути, порта, IP или ссылок с токенами.'
    }
    return $s
}

function Get-WorkshopUri {
    param([string]$Id = '')
    $clean = if ($null -ne $Id) { $Id.Trim() } else { '' }
    if (-not $clean) { return [uri]'https://steamcommunity.com/workshop/' }
    if ($clean -cnotmatch '^[1-9][0-9]{0,18}$') {
        throw 'Нужен только публичный числовой id предмета, без ссылки, cookie и личных данных.'
    }
    return [uri]('https://steamcommunity.com/sharedfiles/filedetails/?id=' + $clean)
}

function New-DnsWireQuery {
    param(
        [string]$Domain = 'www.youtube.com',
        [int]$TransactionId = 0
    )
    $clean = $Domain.Trim().TrimEnd('.').ToLowerInvariant()
    if (-not $clean -or $clean.Length -gt 253) {
        throw "Некорректное доменное имя для DNS-запроса: $Domain"
    }
    $labels = $clean -split '\.'
    foreach ($lbl in $labels) {
        if ($lbl.Length -lt 1 -or $lbl.Length -gt 63 -or $lbl -notmatch '^[a-z0-9_-]+$') {
            throw "Некорректная метка домена для DNS-запроса: $lbl"
        }
    }
    $idVal = if ($TransactionId -lt 0) { Get-Random -Minimum 1 -Maximum 65535 } else { $TransactionId -band 0xFFFF }
    $ms = [IO.MemoryStream]::new()
    try {
        $ms.WriteByte([byte](($idVal -shr 8) -band 0xFF))
        $ms.WriteByte([byte]($idVal -band 0xFF))
        $ms.WriteByte(0x01); $ms.WriteByte(0x00) # Standard query, RD=1
        $ms.WriteByte(0x00); $ms.WriteByte(0x01) # QDCOUNT=1
        $ms.WriteByte(0x00); $ms.WriteByte(0x00) # ANCOUNT=0
        $ms.WriteByte(0x00); $ms.WriteByte(0x00) # NSCOUNT=0
        $ms.WriteByte(0x00); $ms.WriteByte(0x00) # ARCOUNT=0
        foreach ($lbl in $labels) {
            $lbBytes = [Text.Encoding]::ASCII.GetBytes($lbl)
            $ms.WriteByte([byte]$lbBytes.Length)
            $ms.Write($lbBytes, 0, $lbBytes.Length)
        }
        $ms.WriteByte(0x00) # root
        $ms.WriteByte(0x00); $ms.WriteByte(0x01) # QTYPE A
        $ms.WriteByte(0x00); $ms.WriteByte(0x01) # QCLASS IN
        return $ms.ToArray()
    } finally {
        $ms.Dispose()
    }
}

function Read-NetFixDnsName {
    param(
        [Parameter(Mandatory = $true)][byte[]]$B,
        [Parameter(Mandatory = $true)][int]$Start
    )
    $labels = [Collections.Generic.List[string]]::new()
    $pos = $Start; $after = -1; $hops = 0; $wire = 0
    while ($true) {
        if ($pos -ge $B.Length -or (++$hops) -gt 128) { throw 'bad DNS name' }
        $size = [int]$B[$pos]; $pos++
        if ($size -eq 0) { if ($after -lt 0) { $after = $pos }; break }
        if (($size -band 192) -eq 192) {
            if ($pos -ge $B.Length) { throw 'short DNS pointer' }
            $to = (($size -band 63) * 256) + [int]$B[$pos]
            if ($to -lt 12 -or $to -ge ($pos - 1)) { throw 'bad DNS pointer' }
            $pos++; if ($after -lt 0) { $after = $pos }; $pos = $to; continue
        }
        if ($size -gt 63 -or ($pos + $size) -gt $B.Length) { throw 'bad DNS label' }
        $label = [Text.Encoding]::ASCII.GetString($B, $pos, $size)
        if ($label -notmatch '^[A-Za-z0-9_-]+$') { throw 'unexpected hostname' }
        $wire += $size + 1
        if ($wire -gt 254) { throw 'long DNS name' }
        $labels.Add($label.ToLowerInvariant()); $pos += $size
    }
    return [pscustomobject]@{ Name = ($labels -join '.'); Next = $after }
}

function Test-NetFixPublicV4 {
    param(
        [Parameter(Mandatory = $true)][int]$x,
        [Parameter(Mandatory = $true)][int]$y,
        [Parameter(Mandatory = $true)][int]$z
    )
    return -not (
        $x -in @(0, 10, 127) -or
        $x -ge 224 -or
        ($x -eq 100 -and $y -ge 64 -and $y -le 127) -or
        ($x -eq 169 -and $y -eq 254) -or
        ($x -eq 172 -and $y -ge 16 -and $y -le 31) -or
        ($x -eq 192 -and ($y -eq 168 -or ($y -eq 0 -and $z -in @(0, 2)) -or ($y -eq 88 -and $z -eq 99))) -or
        ($x -eq 198 -and ($y -in @(18, 19) -or ($y -eq 51 -and $z -eq 100))) -or
        ($x -eq 203 -and $y -eq 0 -and $z -eq 113)
    )
}

function Get-DnsBodyInfo {
    param(
        [byte[]]$Bytes,
        [byte[]]$QueryBytes = $null
    )
    try {
        $q = if ($null -ne $QueryBytes -and $QueryBytes.Length -ge 17) {
            $QueryBytes
        } else {
            [Convert]::FromBase64String($script:Question)
        }
        if ($null -eq $Bytes -or $Bytes.Length -lt $q.Length -or $Bytes.Length -gt 65535) {
            return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Некорректная длина DNS-пакета' }
        }
        if ($Bytes[0] -ne $q[0] -or $Bytes[1] -ne $q[1] -or ($Bytes[2] -band 250) -ne 128 -or ($Bytes[3] -band 15) -ne 0 -or $Bytes[4] -ne 0 -or $Bytes[5] -ne 1) {
            return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Несовпадение заголовка или ошибка RCODE в DNS-ответе' }
        }
        for ($i = 12; $i -lt $q.Length; $i++) {
            if ($q[$i] -ne $Bytes[$i]) {
                return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Секция вопроса DNS не совпадает с запросом' }
            }
        }
        $name = (Read-NetFixDnsName $q 12).Name
        $counts = @(
            (256 * [int]$Bytes[6] + $Bytes[7]),
            (256 * [int]$Bytes[8] + $Bytes[9]),
            (256 * [int]$Bytes[10] + $Bytes[11])
        )
        $pos = $q.Length
        $aliases = @{}
        $addresses = @{}
        $addrList = @{}
        for ($set = 0; $set -lt 3; $set++) {
            for ($i = 0; $i -lt $counts[$set]; $i++) {
                $rr = Read-NetFixDnsName $Bytes $pos
                $pos = $rr.Next
                if ($pos + 10 -gt $Bytes.Length) {
                    return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Обрезанная DNS-запись' }
                }
                $type = 256 * [int]$Bytes[$pos] + $Bytes[$pos + 1]
                $class = 256 * [int]$Bytes[$pos + 2] + $Bytes[$pos + 3]
                $len = 256 * [int]$Bytes[$pos + 8] + $Bytes[$pos + 9]
                $pos += 10
                if ($pos + $len -gt $Bytes.Length) {
                    return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Некорректная длина RDATA в DNS-ответе' }
                }
                if ($set -eq 0 -and $class -eq 1) {
                    if ($type -eq 5) {
                        $a = Read-NetFixDnsName $Bytes $pos
                        if ($a.Next -ne ($pos + $len) -or ($aliases.ContainsKey($rr.Name) -and $aliases[$rr.Name] -ne $a.Name)) {
                            return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Некорректная CNAME-запись в DNS-ответе' }
                        }
                        $aliases[$rr.Name] = $a.Name
                    } elseif ($type -eq 1) {
                        if ($len -ne 4) {
                            return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Некорректная длина записи A' }
                        }
                        $ok = Test-NetFixPublicV4 $Bytes[$pos] $Bytes[$pos + 1] $Bytes[$pos + 2]
                        $ipStr = "$($Bytes[$pos]).$($Bytes[$pos + 1]).$($Bytes[$pos + 2]).$($Bytes[$pos + 3])"
                        if ($addresses.ContainsKey($rr.Name)) { $ok = $ok -and $addresses[$rr.Name] }
                        $addresses[$rr.Name] = $ok
                        if (-not $addrList.ContainsKey($rr.Name)) {
                            $addrList[$rr.Name] = [Collections.Generic.List[string]]::new()
                        }
                        $addrList[$rr.Name].Add($ipStr)
                    }
                }
                $pos += $len
            }
        }
        if ($pos -ne $Bytes.Length) {
            return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Лишние байты в DNS-пакете' }
        }
        for ($i = 0; $i -lt 12; $i++) {
            if ($addresses.ContainsKey($name)) {
                $ips = @(if ($addrList.ContainsKey($name)) { $addrList[$name].ToArray() })
                $firstIp = if ($ips.Count -gt 0) { $ips[0] } else { '' }
                if ($addresses[$name] -and -not $aliases.ContainsKey($name)) {
                    return [pscustomobject]@{ Ok = $true; ResolvedIp = $firstIp; ResolvedIps = $ips; Reason = '' }
                }
                return [pscustomobject]@{ Ok = $false; ResolvedIp = $firstIp; ResolvedIps = $ips; Reason = "Получен непубличный или подменённый IPv4 ($firstIp)" }
            }
            if (-not $aliases.ContainsKey($name)) {
                return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'В ответе DNS отсутствует запись A' }
            }
            $name = $aliases[$name]
        }
        return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = 'Слишком длинная цепочка CNAME' }
    } catch {
        return [pscustomobject]@{ Ok = $false; ResolvedIp = ''; ResolvedIps = @(); Reason = $_.Exception.Message }
    }
}

function Test-DnsBody {
    param(
        [byte[]]$Bytes,
        [byte[]]$QueryBytes = $null
    )
    $info = Get-DnsBodyInfo -Bytes $Bytes -QueryBytes $QueryBytes
    return [bool]$info.Ok
}

function Get-NetFixWebReason {
    param([Exception]$Err, [int]$Code = 0)
    if ($Code -in @(401, 403)) { return "HTTP $Code : сервер ответил, но отказал в доступе. Возможны права, авторизация или защита сайта." }
    if ($Code -eq 429) { return 'HTTP 429: сервер ограничил частоту запросов.' }
    if ($Code -ge 500) { return "HTTP $Code : ошибка сервера или его шлюза." }
    if ($Code -ge 400) { return "HTTP $Code : ошибка ответа сервера." }
    $e = $Err
    while ($e) {
        if ($e -is [Security.Authentication.AuthenticationException]) {
            return 'Ошибка TLS: сертификат или защищённое соединение не подтверждены.'
        }
        if ($e -is [Net.WebException] -and $e.Status -in @('TrustFailure', 'SecureChannelFailure')) {
            return 'Ошибка проверки TLS.'
        }
        if ($e -is [Net.Sockets.SocketException]) {
            return ('Сетевая ошибка: ' + $e.SocketErrorCode + '. Причина блокировки не определена.')
        }
        if ($e -is [OperationCanceledException] -or $e -is [TimeoutException]) {
            return 'Тайм-аут. Это не доказывает блокировку.'
        }
        $e = $e.InnerException
    }
    if ($null -ne $Err) { return "Сбой запроса ($($Err.GetBaseException().GetType().Name))." }
    return 'Неизвестная сетевая ошибка.'
}

function Get-NetFixWebErrorKind {
    param([Exception]$Err, [int]$Code = 0)
    if ($Code -ge 400) { return 'HttpError' }
    $e = $Err
    while ($e) {
        if ($e -is [Security.Authentication.AuthenticationException]) { return 'TlsError' }
        if ($e -is [Net.WebException] -and $e.Status -in @('TrustFailure', 'SecureChannelFailure')) { return 'TlsError' }
        if ($e -is [OperationCanceledException] -or $e -is [TimeoutException]) { return 'Timeout' }
        if ($e -is [Net.Sockets.SocketException]) { return 'NetworkError' }
        $e = $e.InnerException
    }
    return 'NetworkError'
}

function Read-NetFixProbeBody {
    param(
        [Parameter(Mandatory = $true)][IO.Stream]$Stream,
        [Parameter(Mandatory = $true)][int]$Code,
        [int]$MaxBytes = 32768,
        [int]$TimeoutMs = 7000,
        $CancellationToken = $null,
        $ContentLength = $null
    )
    $buf = New-Object byte[] 8192
    $total = 0
    $effectiveTimeout = [Math]::Max(200, $TimeoutMs)
    $bodySw = [Diagnostics.Stopwatch]::StartNew()
    $activeToken = if ($null -ne $CancellationToken) { $CancellationToken } else { [Threading.CancellationToken]::None }

    try {
        while ($total -lt $MaxBytes) {
            if ($activeToken.IsCancellationRequested) {
                $activeToken.ThrowIfCancellationRequested()
            }
            $remaining = $effectiveTimeout - [int]$bodySw.ElapsedMilliseconds
            if ($remaining -le 0) {
                return [pscustomobject]@{
                    Ok        = $false
                    Code      = $Code
                    BytesRead = $total
                    ErrorKind = 'Throttle'
                    Note      = "HTTP $Code, но чтение ответа зависло после $total Б (возможна дросселяция/ТСПУ)"
                }
            }
            $want = [Math]::Min($buf.Length, $MaxBytes - $total)
            $readTask = $Stream.ReadAsync($buf, 0, $want, [Threading.CancellationToken]::None)
            $completed = $false
            try {
                $completed = $readTask.Wait($remaining, $activeToken)
            } catch [OperationCanceledException] {
                try { $Stream.Dispose() } catch { Write-Verbose 'Не удалось закрыть поток ответа.' }
                throw
            }
            if (-not $completed) {
                try { $Stream.Dispose() } catch { Write-Verbose 'Не удалось закрыть поток ответа.' }
                try { $null = $readTask.Wait(200) } catch { Write-Verbose 'Чтение прервано после закрытия потока.' }
                return [pscustomobject]@{
                    Ok        = $false
                    Code      = $Code
                    BytesRead = $total
                    ErrorKind = 'Throttle'
                    Note      = "HTTP $Code, но чтение ответа зависло после $total Б (возможна дросселяция/ТСПУ)"
                }
            }
            $read = $readTask.GetAwaiter().GetResult()
            if ($read -le 0) { break }
            $total += $read
        }
        if ($null -ne $ContentLength -and $total -lt $MaxBytes -and $total -lt $ContentLength) {
            return [pscustomobject]@{
                Ok=$false; Code=$Code; BytesRead=$total; ErrorKind='Truncated'
                Note="Неполный ответ HTTP $($Code). Прочитано $total из $ContentLength Б."
            }
        }
        return [pscustomobject]@{
            Ok        = $true
            Code      = $Code
            BytesRead = $total
            ErrorKind = 'None'
            Note      = "HTTP $Code ($total Б)"
        }
    } catch {
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            throw
        }
        $e = $_.Exception
        while ($e) {
            if ($e -is [OperationCanceledException] -or $e -is [TimeoutException]) {
                return [pscustomobject]@{
                    Ok        = $false
                    Code      = $Code
                    BytesRead = $total
                    ErrorKind = 'Throttle'
                    Note      = "HTTP $Code, но чтение ответа зависло после $total Б (возможна дросселяция/ТСПУ)"
                }
            }
            if ($e -is [IO.IOException] -or $e -is [Net.Sockets.SocketException] -or $e -is [ObjectDisposedException]) {
                return [pscustomobject]@{
                    Ok        = $false
                    Code      = $Code
                    BytesRead = $total
                    ErrorKind = 'Reset'
                    Note      = "HTTP $Code, обрыв соединения после $total Б"
                }
            }
            $e = $e.InnerException
        }
        return [pscustomobject]@{
            Ok        = $false
            Code      = $Code
            BytesRead = $total
            ErrorKind = 'NetworkError'
            Note      = "HTTP $Code, ошибка чтения тела после $total Б: $($_.Exception.GetBaseException().Message)"
        }
    }
}

function Get-DiagPublicUri {
    param([uri]$Uri)
    if (-not $Uri.IsAbsoluteUri -or $Uri.UserInfo) { throw 'Нужен абсолютный адрес без логина и пароля.' }
    if ($Uri.Host -eq 'steamcommunity.com' -and $Uri.AbsolutePath -eq '/sharedfiles/filedetails/' -and $Uri.Query -match '^\?id=\d+$') {
        return $Uri.GetLeftPart([UriPartial]::Query)
    }
    # Ссылки на файлы могут содержать ключи в пути, запросе или фрагменте.
    $base = $Uri.GetLeftPart([UriPartial]::Authority)
    if ($Uri.AbsolutePath -in @('/','/dns-query','/workshop/')) { return $base + $Uri.AbsolutePath }
    return $base + '/…'
}

function Get-DiagUriKey {
    param([uri]$Uri)
    # Адреса одного узла могут выглядеть одинаково после скрытия пути.
    # Сопоставляем запросы без фрагмента. Ключ входит в локальную историю, в экспорт не включаем.
    $request = $Uri.GetLeftPart([UriPartial]::Query)
    if ($request -ceq (Get-DiagPublicUri $Uri)) { return '' }
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($request))) }
    finally { $sha.Dispose() }
}

function Assert-DiagUri {
    param([uri]$Uri, $Context)
    $allowLocal = [bool](Get-DiagProp (Get-DiagProp $Context 'EndpointConfig' $null) 'AllowTestLoopbackHttp' $false)
    if (-not $Uri.IsAbsoluteUri -or $Uri.UserInfo -or
        (-not ($allowLocal -and $Uri.IsLoopback -and $Uri.Scheme -eq 'http') -and ($Uri.Scheme -ne 'https' -or $Uri.Port -ne 443))) {
        throw 'Для проверки нужен HTTPS-адрес без логина и пароля на порту 443.'
    }
}

function Invoke-DirectWebProbe {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][Alias('Address')][uri]$Uri,
        $Context = $null,
        [switch]$Dns,
        [int]$MaxBytes = 32768,
        [int]$TimeoutMs = 7000,
        [string]$Accept = '',
        [byte[]]$DnsQueryBytes = $null,
        $CancellationToken = $null
    )

    if (Get-DiagProp $Context 'Offline' $false) { throw 'Выбран режим -Offline.' }
    $publicTarget = Get-DiagPublicUri $Uri
    Add-Type -AssemblyName System.Net.Http
    $epCfg = Get-DiagProp $Context 'EndpointConfig' $null
    $allowLoopbackHttp = [bool](Get-DiagProp $epCfg 'AllowTestLoopbackHttp' $false)
    $onRequest = Get-DiagProp $epCfg 'OnRequest' $null

    $sw = [Diagnostics.Stopwatch]::StartNew()
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.UseProxy = $false
    $handler.Proxy = $null
    $handler.AllowAutoRedirect = $false
    $handler.UseCookies = $false

    $client = [Net.Http.HttpClient]::new($handler)
    $effectiveTimeoutMs = [Math]::Max(300, $TimeoutMs)
    $client.Timeout = [TimeSpan]::FromMilliseconds([Math]::Max($effectiveTimeoutMs + 1500, $effectiveTimeoutMs * 2))
    $client.MaxResponseContentBufferSize = 131072
    $resp = $null
    $code = 0
    $saveTls = [Net.ServicePointManager]::SecurityProtocol

    try {
        $tls = [Net.SecurityProtocolType]::Tls12
        if ([Enum]::IsDefined([Net.SecurityProtocolType], 'Tls13')) { $tls = $tls -bor [Net.SecurityProtocolType]::Tls13 }
        [Net.ServicePointManager]::SecurityProtocol = $tls

        if ($Accept) {
            $client.DefaultRequestHeaders.Accept.ParseAdd($Accept)
        } elseif ($Dns) {
            $client.DefaultRequestHeaders.Accept.ParseAdd('application/dns-message')
        }

        $nextUri = $Uri
        for ($step = 0; $step -lt 4; $step++) {
            if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
                $CancellationToken.ThrowIfCancellationRequested()
            }
            if ($nextUri.Host -ine $Uri.Host -or $nextUri.UserInfo -or $nextUri.Port -ne $Uri.Port -or $nextUri.Scheme -ne $Uri.Scheme) {
                $sw.Stop()
                return [pscustomobject]@{
                    Ok         = $false
                    Status     = 'FAIL'
                    Code       = $code
                    BytesRead  = 0
                    LatencyMs  = [int]$sw.ElapsedMilliseconds
                    Note       = 'Переход за пределы исходного сайта отклонён.'
                    Target     = $publicTarget
                    ErrorKind  = 'RedirectRejected'
                    ResolvedIp = ''
                }
            }
            if ($allowLoopbackHttp -and $Uri.IsLoopback) {
                if ($nextUri.Scheme -notin @('http', 'https')) {
                    $sw.Stop()
                    return [pscustomobject]@{
                        Ok         = $false
                        Status     = 'FAIL'
                        Code       = $code
                        BytesRead  = 0
                        LatencyMs  = [int]$sw.ElapsedMilliseconds
                        Note       = 'Недопустимая схема адреса (разрешены только http/https).'
                        Target     = $publicTarget
                        ErrorKind  = 'RedirectRejected'
                        ResolvedIp = ''
                    }
                }
            } else {
                if ($nextUri.Scheme -ne 'https' -or $nextUri.Port -ne 443) {
                    $sw.Stop()
                    return [pscustomobject]@{
                        Ok         = $false
                        Status     = 'FAIL'
                        Code       = $code
                        BytesRead  = 0
                        LatencyMs  = [int]$sw.ElapsedMilliseconds
                        Note       = 'Переход за пределы исходного сайта отклонён.'
                        Target     = $publicTarget
                        ErrorKind  = 'RedirectRejected'
                        ResolvedIp = ''
                    }
                }
            }

            if ($null -ne $onRequest) {
                $null = & $onRequest $nextUri
            }

            $reqCts = [Threading.CancellationTokenSource]::new($effectiveTimeoutMs)
            $linkedReqCts = $null
            $reqToken = $reqCts.Token
            if ($null -ne $CancellationToken) {
                $linkedReqCts = [Threading.CancellationTokenSource]::CreateLinkedTokenSource($reqCts.Token, $CancellationToken)
                $reqToken = $linkedReqCts.Token
            }
            try {
                if ($Dns) {
                    $resp = $client.GetAsync($nextUri, $reqToken).GetAwaiter().GetResult()
                } else {
                    $resp = $client.GetAsync($nextUri, [Net.Http.HttpCompletionOption]::ResponseHeadersRead, $reqToken).GetAwaiter().GetResult()
                }
            } finally {
                if ($linkedReqCts) { $linkedReqCts.Dispose() }
                $reqCts.Dispose()
            }

            $code = [int]$resp.StatusCode
            if (-not $Dns -and $code -in @(301, 302, 303, 307, 308) -and $resp.Headers.Location) {
                $nextUri = [uri]::new($nextUri, $resp.Headers.Location)
                $resp.Dispose(); $resp = $null
                continue
            }

            if ($code -lt 200 -or $code -gt 299) {
                $sw.Stop()
                return [pscustomobject]@{
                    Ok         = $false
                    Status     = 'FAIL'
                    Code       = $code
                    BytesRead  = 0
                    LatencyMs  = [int]$sw.ElapsedMilliseconds
                    Note       = (Get-NetFixWebReason $null $code)
                    Target     = $publicTarget
                    ErrorKind  = 'HttpError'
                    ResolvedIp = ''
                }
            }

            if ($Dns) {
                $mediaType = if ($null -ne $resp.Content.Headers.ContentType) { $resp.Content.Headers.ContentType.MediaType } else { '' }
                if ($code -ne 200 -or $mediaType -ine 'application/dns-message') {
                    $sw.Stop()
                    return [pscustomobject]@{
                        Ok         = $false
                        Status     = 'FAIL'
                        Code       = $code
                        BytesRead  = 0
                        LatencyMs  = [int]$sw.ElapsedMilliseconds
                        Note       = 'Не получен ответ DNS (неверный Content-Type или HTTP-код).'
                        Target     = $publicTarget
                        ErrorKind  = 'DnsInvalid'
                        ResolvedIp = ''
                    }
                }
                $data = $resp.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
                $dnsInfo = Get-DnsBodyInfo -Bytes $data -QueryBytes $DnsQueryBytes
                $sw.Stop()
                if (-not $dnsInfo.Ok) {
                    return [pscustomobject]@{
                        Ok         = $false
                        Status     = 'FAIL'
                        Code       = $code
                        BytesRead  = [int]$data.Length
                        LatencyMs  = [int]$sw.ElapsedMilliseconds
                        Note       = "DNS не вернул подходящую запись A ($($dnsInfo.Reason))."
                        Target     = $publicTarget
                        ErrorKind  = 'DnsInvalid'
                        ResolvedIp = $dnsInfo.ResolvedIp
                    }
                }
                return [pscustomobject]@{
                    Ok         = $true
                    Status     = 'OK'
                    Code       = $code
                    BytesRead  = [int]$data.Length
                    LatencyMs  = [int]$sw.ElapsedMilliseconds
                    Note       = "HTTP $code (DNS: $($dnsInfo.ResolvedIp))"
                    Target     = $publicTarget
                    ErrorKind  = 'None'
                    ResolvedIp = $dnsInfo.ResolvedIp
                }
            }

            $bodyStream = $resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
            try {
                $bodyRes = Read-NetFixProbeBody -Stream $bodyStream -Code $code -MaxBytes $MaxBytes -TimeoutMs $effectiveTimeoutMs -CancellationToken $CancellationToken -ContentLength $resp.Content.Headers.ContentLength
                $sw.Stop()
                return [pscustomobject]@{
                    Ok         = [bool]$bodyRes.Ok
                    Status     = $(if ($bodyRes.Ok) { 'OK' } else { 'FAIL' })
                    Code       = [int]$bodyRes.Code
                    BytesRead  = [int]$bodyRes.BytesRead
                    LatencyMs  = [int]$sw.ElapsedMilliseconds
                    Note       = [string]$bodyRes.Note
                    Target     = $publicTarget
                    ErrorKind  = [string]$bodyRes.ErrorKind
                    ResolvedIp = ''
                }
            } finally {
                if ($bodyStream) { $bodyStream.Dispose() }
            }
        }

        $sw.Stop()
        return [pscustomobject]@{
            Ok         = $false
            Status     = 'FAIL'
            Code       = $code
            BytesRead  = 0
            LatencyMs  = [int]$sw.ElapsedMilliseconds
            Note       = 'Слишком много перенаправлений.'
            Target     = $publicTarget
            ErrorKind  = 'RedirectRejected'
            ResolvedIp = ''
        }
    } catch {
        $sw.Stop()
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            throw
        }
        $kind = Get-NetFixWebErrorKind $_.Exception $code
        $note = Get-NetFixWebReason $_.Exception $code
        return [pscustomobject]@{
            Ok         = $false
            Status     = 'FAIL'
            Code       = $code
            BytesRead  = 0
            LatencyMs  = [int]$sw.ElapsedMilliseconds
            Note       = $note
            Target     = $publicTarget
            ErrorKind  = $kind
            ResolvedIp = ''
        }
    } finally {
        if ($resp) { $resp.Dispose() }
        $client.Dispose()
        [Net.ServicePointManager]::SecurityProtocol = $saveTls
    }
}

function Resolve-NetFixIpv4Endpoint {
    param(
        [Parameter(Mandatory = $true)][string]$HostOrIp,
        [int]$Port,
        [int]$TimeoutMs = 2000
    )
    $cleanHost = $HostOrIp.Trim()
    $targetPort = $Port
    if ($cleanHost -match '^([^:\[\]]+):(\d{1,5})$') {
        $cleanHost = $Matches[1]
        $targetPort = [int]$Matches[2]
    }
    $parsed = $null
    if ([Net.IPAddress]::TryParse($cleanHost, [ref]$parsed)) {
        if ($parsed.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork) {
            throw "Поддерживаются только IPv4-адреса для прямого UDP-запроса ($cleanHost)."
        }
        return [Net.IPEndPoint]::new($parsed, $targetPort)
    }
    $task = [Net.Dns]::GetHostAddressesAsync($cleanHost)
    if (-not $task.Wait([Math]::Max(200, $TimeoutMs))) {
        throw [TimeoutException]::new("Тайм-аут разрешения имени $cleanHost ($TimeoutMs мс).")
    }
    $addrs = @($task.GetAwaiter().GetResult() | Where-Object { $_.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork })
    if (-not $addrs.Count) {
        throw "Не найден IPv4-адрес для $cleanHost."
    }
    return [Net.IPEndPoint]::new($addrs[0], $targetPort)
}

function Receive-DiagUdp {
    param($Client, $Endpoint, [byte[]]$Request, [int]$TimeoutMs, $CancellationToken)
    if ($null -ne $CancellationToken) { $CancellationToken.ThrowIfCancellationRequested() }
    $Client.Connect($Endpoint)
    [void]$Client.Send($Request, $Request.Length)
    $remote = [Net.IPEndPoint]::new([Net.IPAddress]::Any, 0)
    $timer = [Diagnostics.Stopwatch]::StartNew()
    while (-not $Client.Client.Poll(50000, [Net.Sockets.SelectMode]::SelectRead)) {
        if ($null -ne $CancellationToken) { $CancellationToken.ThrowIfCancellationRequested() }
        if ($timer.ElapsedMilliseconds -ge $TimeoutMs) { throw [Net.Sockets.SocketException]::new(10060) }
    }
    return ,$Client.Receive([ref]$remote)
}

function Test-DnsPlainUdp {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$ServerIp,
        [int]$Port = 53,
        [string]$Domain = 'www.youtube.com',
        [int]$TimeoutMs = 3000,
        $Context = $null,
        $CancellationToken = $null
    )
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if (Get-DiagProp $Context 'Offline' $false) { throw 'Выбран режим -Offline.' }
    $Domain = Test-NetFixHostName $Domain
    $udp = $null
    $targetLabel = if ($ServerIp -match ':\d+$') { $ServerIp } else { "${ServerIp}:${Port}" }
    try {
        $ep = Resolve-NetFixIpv4Endpoint -HostOrIp $ServerIp -Port $Port -TimeoutMs 2000
        $targetLabel = "$($ep.Address):$($ep.Port)"
        $qBytes = New-DnsWireQuery -Domain $Domain -TransactionId -1
        $udp = [Net.Sockets.UdpClient]::new([Net.Sockets.AddressFamily]::InterNetwork)
        $udp.Client.ReceiveTimeout = [Math]::Max(200, $TimeoutMs)
        $resp = Receive-DiagUdp $udp $ep $qBytes $TimeoutMs $CancellationToken
        $sw.Stop()

        $info = Get-DnsBodyInfo -Bytes $resp -QueryBytes $qBytes
        if (-not $info.Ok) {
            return [pscustomobject]@{
                Ok         = $false
                Status     = 'FAIL'
                Target     = $targetLabel
                Label      = "UDP/53 $targetLabel"
                Category   = 'DNS'
                Transport  = 'UDP53'
                HttpCode   = 0
                Code       = 0
                BytesRead  = [int]$resp.Length
                LatencyMs  = [int]$sw.ElapsedMilliseconds
                ResolvedIp = $info.ResolvedIp
                Note       = "Некорректный ответ UDP/53 ($($info.Reason))"
                ErrorKind  = 'DnsInvalid'
            }
        }
        return [pscustomobject]@{
            Ok         = $true
            Status     = 'OK'
            Target     = $targetLabel
            Label      = "UDP/53 $targetLabel"
            Category   = 'DNS'
            Transport  = 'UDP53'
            HttpCode   = 0
            Code       = 0
            BytesRead  = [int]$resp.Length
            LatencyMs  = [int]$sw.ElapsedMilliseconds
            ResolvedIp = $info.ResolvedIp
            Note       = "UDP/53 OK (DNS: $($info.ResolvedIp))"
            ErrorKind  = 'None'
        }
    } catch [Net.Sockets.SocketException] {
        $sw.Stop()
        $isTimeout = ($_.Exception.SocketErrorCode -eq [Net.Sockets.SocketError]::TimedOut)
        $note = if ($isTimeout) {
            "Тайм-аут UDP/53 ($TimeoutMs мс)"
        } else {
            "Сетевая ошибка UDP/53 ($($_.Exception.SocketErrorCode))"
        }
        return [pscustomobject]@{
            Ok         = $false
            Status     = 'FAIL'
            Target     = $targetLabel
            Label      = "UDP/53 $targetLabel"
            Category   = 'DNS'
            Transport  = 'UDP53'
            HttpCode   = 0
            Code       = 0
            BytesRead  = 0
            LatencyMs  = [int]$sw.ElapsedMilliseconds
            ResolvedIp = ''
            Note       = $note
            ErrorKind  = $(if ($isTimeout) { 'Timeout' } else { 'NetworkError' })
        }
    } catch {
        if ($null -ne $CancellationToken) { $CancellationToken.ThrowIfCancellationRequested() }
        $sw.Stop()
        return [pscustomobject]@{
            Ok         = $false
            Status     = 'FAIL'
            Target     = $targetLabel
            Label      = "UDP/53 $targetLabel"
            Category   = 'DNS'
            Transport  = 'UDP53'
            HttpCode   = 0
            Code       = 0
            BytesRead  = 0
            LatencyMs  = [int]$sw.ElapsedMilliseconds
            ResolvedIp = ''
            Note       = $_.Exception.GetBaseException().Message
            ErrorKind  = 'NetworkError'
        }
    } finally {
        if ($udp) { try { $udp.Close() } catch { Write-Verbose 'Не удалось закрыть сокет проверки UDP.' } }
    }
}

function ConvertTo-DnsBase64Url {
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)
    return ([Convert]::ToBase64String($Bytes).TrimEnd('=').Replace('+', '-').Replace('/', '_'))
}

function Test-ConfiguredBrowserDoh {
    [CmdletBinding()]
    param(
        $Context = $null,
        [hashtable]$ProbeCache = $null,
        [switch]$Detailed,
        $CancellationToken = $null
    )
    $stateObj = Get-DiagProp $Context 'State' $null
    if ($null -eq $stateObj) {
        $stateVar = Get-Variable -Name 'State' -Scope Script -ErrorAction SilentlyContinue
        if ($stateVar) { $stateObj = $stateVar.Value }
    }
    $policies = @(Get-DiagProp $stateObj 'Policies' @())
    if (-not $policies.Count) {
        if ($Detailed) { return @() }
        return 0
    }

    $cache = if ($null -ne $ProbeCache) { $ProbeCache } else { @{} }
    $dohFails = 0
    $details = [Collections.Generic.List[psobject]]::new()
    $qBytes = New-DnsWireQuery -Domain 'www.youtube.com' -TransactionId 0
    $qB64 = ConvertTo-DnsBase64Url $qBytes

    foreach ($entry in $policies) {
        if ($null -eq $entry) { continue }
        $res = [string](Get-DiagProp $entry 'Resolver' '')
        if (-not $res) { continue }
        $browser = [string](Get-DiagProp $entry 'Browser' 'Браузер')
        $mode = [string](Get-DiagProp $entry 'Mode' 'secure')
        if (-not $mode) { $mode = 'secure' }
        $modeRu = if ($mode -eq 'automatic') { 'мягкий' } else { 'строгий' }

        if (-not $cache.ContainsKey($res)) {
            $sep = if ($res.Contains('?')) { '&' } else { '?' }
            $probeUri = [uri]($res + $sep + 'dns=' + $qB64)
            $cache[$res] = Invoke-DirectWebProbe -Uri $probeUri -Context $Context -Dns -DnsQueryBytes $qBytes -TimeoutMs 5000 -CancellationToken $CancellationToken
        }
        $r = $cache[$res]
        if ($r.Ok) {
            Write-DiagLog $Context "Защищённый DNS ($browser, $modeRu, $res) — отвечает нормально." 'OK'
            $note = "Политика DoH $browser ($modeRu) активна и отвечает ($($r.Note))"
        } else {
            $dohFails++
            if ($mode -eq 'automatic') {
                $note = "ВНИМАНИЕ: сервер DoH $res НЕ отвечает ($($r.Note))! В мягком режиме $browser мог откатиться на обычный DNS провайдера."
            } else {
                $note = "ВНИМАНИЕ: сервер DoH $res НЕ отвечает ($($r.Note))! В строгом режиме $browser не сможет открывать сайты."
            }
            Write-DiagLog $Context $note 'WARN'
        }
        $details.Add([pscustomobject]@{
            Target     = Get-DiagPublicUri ([uri]$res)
            RequestKey = Get-DiagUriKey ([uri]$res)
            Browser    = $browser
            Label      = "Политика DoH ($browser, $modeRu)"
            Category   = 'DNS'
            Transport  = 'DoH'
            Ok         = [bool]$r.Ok
            Status     = $(if ($r.Ok) { 'OK' } else { 'FAIL' })
            HttpCode   = [int]$r.Code
            Code       = [int]$r.Code
            BytesRead  = [int]$r.BytesRead
            LatencyMs  = [int]$r.LatencyMs
            ResolvedIp = [string](Get-DiagProp $r 'ResolvedIp' '')
            Note       = $note
            ErrorKind  = [string]$r.ErrorKind
        })
    }

    if ($Detailed) { return @($details.ToArray()) }
    return $dohFails
}

function Test-DnsServerSet {
    [CmdletBinding()]
    param(
        $Context = $null,
        [string[]]$DohUrls = $script:DiagnosticsDefaultResolvers,
        [string[]]$UdpServers = $script:DiagnosticsDefaultUdpDns,
        [switch]$IncludeSystemDns,
        [switch]$SkipBrowserPolicies,
        [string]$CustomDomain = 'www.youtube.com',
        [int]$DohTimeoutMs = 5000,
        [int]$UdpTimeoutMs = 3000,
        $CancellationToken = $null
    )

    if (Get-DiagProp $Context 'Offline' $false) { throw 'Выбран режим -Offline.' }
    $CustomDomain = Test-NetFixHostName $CustomDomain
    $results = [Collections.Generic.List[psobject]]::new()
    $dohCache = @{}
    $qBytes = New-DnsWireQuery -Domain $CustomDomain -TransactionId 0
    $qB64 = ConvertTo-DnsBase64Url $qBytes

    foreach ($rawDoh in @($DohUrls)) {
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            $CancellationToken.ThrowIfCancellationRequested()
        }
        if ([string]::IsNullOrWhiteSpace($rawDoh)) { continue }
        $dohUrl = $rawDoh.Trim()
        $sep = if ($dohUrl.Contains('?')) { '&' } else { '?' }
        $probeUri = [uri]($dohUrl + $sep + 'dns=' + $qB64)
        $r = Invoke-DirectWebProbe -Uri $probeUri -Context $Context -Dns -DnsQueryBytes $qBytes -TimeoutMs $DohTimeoutMs -CancellationToken $CancellationToken
        if ($CustomDomain -ieq 'www.youtube.com') {
            $dohCache[$dohUrl] = $r
        }
        $hostLbl = try { ([uri]$dohUrl).Host } catch { $dohUrl }
        $results.Add([pscustomobject]@{
            Target     = Get-DiagPublicUri ([uri]$dohUrl)
            RequestKey = Get-DiagUriKey ([uri]$dohUrl)
            Domain     = $CustomDomain
            Label      = "DoH ($hostLbl)"
            Category   = 'DNS'
            Transport  = 'DoH'
            Ok         = [bool]$r.Ok
            Status     = [string]$r.Status
            HttpCode   = [int]$r.Code
            Code       = [int]$r.Code
            BytesRead  = [int]$r.BytesRead
            LatencyMs  = [int]$r.LatencyMs
            ResolvedIp = [string](Get-DiagProp $r 'ResolvedIp' '')
            Note       = [string]$r.Note
            ErrorKind  = [string]$r.ErrorKind
        })
    }

    foreach ($rawUdp in @($UdpServers)) {
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            $CancellationToken.ThrowIfCancellationRequested()
        }
        if ([string]::IsNullOrWhiteSpace($rawUdp)) { continue }
        $srvStr = $rawUdp.Trim()
        $r = Test-DnsPlainUdp -ServerIp $srvStr -Port 53 -Domain $CustomDomain -TimeoutMs $UdpTimeoutMs -Context $Context -CancellationToken $CancellationToken
        $r | Add-Member -NotePropertyName Domain -NotePropertyValue $CustomDomain -Force
        $results.Add($r)
    }

    if ($IncludeSystemDns) {
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            $CancellationToken.ThrowIfCancellationRequested()
        }
        $sw = [Diagnostics.Stopwatch]::StartNew()
        try {
            $t = [Net.Dns]::GetHostAddressesAsync($CustomDomain)
            if (-not $t.Wait(3000)) {
                throw [TimeoutException]::new('Системный DNS: тайм-аут 3000 мс')
            }
            $addrs = @($t.GetAwaiter().GetResult())
            $sw.Stop()
            $v4 = @($addrs | Where-Object { $_.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork })
            $firstIp = if ($v4.Count -gt 0) { $v4[0].ToString() } elseif ($addrs.Count -gt 0) { $addrs[0].ToString() } else { '' }
            $publicOk = $false
            if ($v4.Count -gt 0) {
                $b = $v4[0].GetAddressBytes()
                $publicOk = Test-NetFixPublicV4 $b[0] $b[1] $b[2]
            } elseif ($addrs.Count -gt 0) {
                $publicOk = $true
            }
            $results.Add([pscustomobject]@{
                Target     = $CustomDomain
                Label      = "Системный DNS ($CustomDomain)"
                Category   = 'DNS'
                Transport  = 'System'
                Ok         = [bool]($addrs.Count -gt 0 -and $publicOk)
                Status     = $(if ($addrs.Count -gt 0 -and $publicOk) { 'OK' } else { 'FAIL' })
                HttpCode   = 0
                Code       = 0
                BytesRead  = 0
                LatencyMs  = [int]$sw.ElapsedMilliseconds
                ResolvedIp = $firstIp
                Note       = $(if ($publicOk) { "Системный DNS: $firstIp ($($addrs.Count) адресов)" } elseif ($firstIp) { "Системный DNS вернул непубличный IP: $firstIp" } else { 'Системный DNS не вернул адресов' })
                ErrorKind  = $(if ($publicOk) { 'None' } else { 'DnsInvalid' })
            })
        } catch {
            $sw.Stop()
            $results.Add([pscustomobject]@{
                Target     = $CustomDomain
                Label      = "Системный DNS ($CustomDomain)"
                Category   = 'DNS'
                Transport  = 'System'
                Ok         = $false
                Status     = 'FAIL'
                HttpCode   = 0
                Code       = 0
                BytesRead  = 0
                LatencyMs  = [int]$sw.ElapsedMilliseconds
                ResolvedIp = ''
                Note       = "Ошибка системного DNS: $($_.Exception.GetBaseException().Message)"
                ErrorKind  = 'NetworkError'
            })
        }
    }

    if ($SkipBrowserPolicies) { return $results.ToArray() }
    $policyChecks = @(Test-ConfiguredBrowserDoh -Context $Context -ProbeCache $dohCache -Detailed -CancellationToken $CancellationToken)
    foreach ($pc in $policyChecks) {
        $results.Add($pc)
    }

    return @($results.ToArray())
}

function Test-SteamWorkshopDiagnostics {
    [CmdletBinding()]
    param(
        $Context = $null,
        [string]$ItemId = '',
        [string]$ProbeUriOverride = '',
        [switch]$SkipSystemDns,
        [int]$MaxBytes = 32768,
        [int]$TimeoutMs = 7000,
        $CancellationToken = $null
    )

    $targetUri = if ($ProbeUriOverride) { [uri]$ProbeUriOverride } else { Get-WorkshopUri $ItemId }
    if (Get-DiagProp $Context 'Offline' $false) { throw 'Выбран режим -Offline.' }
    Assert-DiagUri $targetUri $Context
    $dnsOk = $true
    $resolvedIp = ''

    if (-not $SkipSystemDns -and -not $targetUri.IsLoopback) {
        $dnsSw = [Diagnostics.Stopwatch]::StartNew()
        try {
            $task = [Net.Dns]::GetHostAddressesAsync($targetUri.Host)
            if (-not $task.Wait(3000)) {
                throw [TimeoutException]::new("DNS для $($targetUri.Host): тайм-аут 3000 мс")
            }
            $addrs = @($task.GetAwaiter().GetResult())
            $dnsSw.Stop()
            if (-not $addrs.Count) {
                throw "DNS не вернул записей A/AAAA для $($targetUri.Host)"
            }
            $v4 = @($addrs | Where-Object { $_.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork })
            $resolvedIp = if ($v4.Count -gt 0) { $v4[0].ToString() } else { $addrs[0].ToString() }
        } catch {
            $dnsSw.Stop()
            return [pscustomobject]@{
                Ok         = $false
                Status     = 'FAIL'
                Target     = Get-DiagPublicUri $targetUri
                RequestKey = Get-DiagUriKey $targetUri
                Label      = 'Steam Workshop'
                Category   = 'SteamWorkshop'
                Transport  = 'DNS'
                HttpCode   = 0
                Code       = 0
                BytesRead  = 0
                LatencyMs  = [int]$dnsSw.ElapsedMilliseconds
                DnsOk      = $false
                ResolvedIp = ''
                Note       = "Ошибка DNS для Steam Workshop: $($_.Exception.GetBaseException().Message)"
                ErrorKind  = 'NetworkError'
            }
        }
    }

    $probe = Invoke-DirectWebProbe -Uri $targetUri -Context $Context -MaxBytes $MaxBytes -TimeoutMs $TimeoutMs -CancellationToken $CancellationToken
    $note = if ($probe.Ok) {
        "Steam Workshop: $($probe.Note)"
    } else {
        "Steam Workshop: $($probe.Note)"
    }
    return [pscustomobject]@{
        Ok         = [bool]$probe.Ok
        Status     = [string]$probe.Status
        Target     = Get-DiagPublicUri $targetUri
        RequestKey = Get-DiagUriKey $targetUri
        Label      = 'Steam Workshop'
        Category   = 'SteamWorkshop'
        Transport  = $targetUri.Scheme.ToUpperInvariant()
        HttpCode   = [int]$probe.Code
        Code       = [int]$probe.Code
        BytesRead  = [int]$probe.BytesRead
        LatencyMs  = [int]$probe.LatencyMs
        DnsOk      = [bool]$dnsOk
        ResolvedIp = $resolvedIp
        Note       = $note
        ErrorKind  = [string]$probe.ErrorKind
    }
}

function Get-DiagState {
    param($Context)
    $stateObj = Get-DiagProp $Context 'State' $null
    if ($null -ne $stateObj) { return $stateObj }
    $instDir = Get-DiagProp $Context 'InstallDir' ''
    if (-not $instDir) { return $null }
    $path = Join-Path $instDir 'state.json'
    if (-not [IO.File]::Exists($path)) { return $null }
    try {
        if (Get-Command Assert-PlainPath -ErrorAction SilentlyContinue) { Assert-PlainPath $path }
        if ((Get-Item -LiteralPath $path -ErrorAction Stop).Length -gt 2MB) { throw 'Превышен размер файла состояния.' }
        return ([IO.File]::ReadAllText($path, [Text.UTF8Encoding]::new($false,$true)) | ConvertFrom-Json -ErrorAction Stop)
    } catch {
        Write-Verbose 'Не удалось прочитать состояние NetFix для диагностики.'
        return $null
    }
}

function Get-DiagRunDir {
    param($Context, $StateObj = (Get-DiagState $Context))
    $rd = Get-DiagProp $Context 'RunDir' ''
    if ($rd) { return [string]$rd }
    $id = [string](Get-DiagProp $StateObj 'Id' '')
    if ($id -cmatch '^[a-f0-9]{32}\z') {
        $base = Get-DiagProp $Context 'EngineRoot' ''
        if (-not $base) { $base = Get-DiagProp $Context 'InstallDir' '' }
        if ($base) { return (Join-Path (Join-Path $base 'runs') $id) }
    }
    $runVar = Get-Variable -Name 'RunDir' -Scope Script -ErrorAction SilentlyContinue
    if ($runVar -and $runVar.Value) { return [string]$runVar.Value }
    return ''
}

function Get-DiagDiscordStateInfo {
    param($Context)
    $activeTemplate = 'не определён'
    $hasDiscordVoice = $false

    $tplCmd = Get-Command Get-ActiveDiscordUdpTemplate -ErrorAction SilentlyContinue
    if ($tplCmd) {
        try {
            $tpl = if ($tplCmd.Parameters.ContainsKey('Context')) {
                Get-ActiveDiscordUdpTemplate -Context $Context
            } else {
                Get-ActiveDiscordUdpTemplate
            }
            if ($tpl -and (Get-DiagProp $tpl 'Label' '')) {
                $activeTemplate = [string]$tpl.Label
            }
        } catch { Write-Verbose 'Шаблон Discord не определён. Проверяем локальные файлы.' }
    }

    $stateObj = Get-DiagState $Context
    $runDir = Get-DiagRunDir $Context $stateObj
    if ($activeTemplate -eq 'не определён' -and $runDir) {
        $blobPath = Join-Path $runDir 'bin\ACTIVE_DISCORD_UDP.bin'
        if ([IO.File]::Exists($blobPath)) {
            $activeTemplate = 'обнаружен (ACTIVE_DISCORD_UDP.bin)'
        }
    }

    $profileName = [string](Get-DiagProp $stateObj 'Profile' '')
    if ($profileName -and $runDir) {
        $confPath = Join-Path $runDir 'active.conf'
        if (-not [IO.File]::Exists($confPath) -and $profileName -cmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,63}\z') {
            $confPath = Join-Path $runDir ("profiles\$profileName.conf")
        }
        if ([IO.File]::Exists($confPath)) {
            try {
                $confText = [IO.File]::ReadAllText($confPath, [Text.UTF8Encoding]::new($false))
                if ($confText -match '--name="Discord Voice"') {
                    $hasDiscordVoice = $true
                }
            } catch { Write-Verbose 'Файл профиля недоступен для диагностики Discord.' }
        }
    }

    return [pscustomobject]@{
        ActiveTemplate  = $activeTemplate
        HasDiscordVoice = $hasDiscordVoice
    }
}

function Test-DiscordUdpDiagnostics {
    [CmdletBinding()]
    param(
        $Context = $null,
        [string]$StunHost = 'stun.l.google.com',
        [int]$StunPort = 19302,
        [int]$TimeoutMs = 3000,
        $CancellationToken = $null
    )

    if (Get-DiagProp $Context 'Offline' $false) { throw 'Выбран режим -Offline.' }
    $discMeta = Get-DiagDiscordStateInfo $Context
    $targetLabel = "${StunHost}:${StunPort}"
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $udp = $null
    $resolvedIp = ''

    try {
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            $CancellationToken.ThrowIfCancellationRequested()
        }
        $ep = Resolve-NetFixIpv4Endpoint -HostOrIp $StunHost -Port $StunPort -TimeoutMs 2000
        $resolvedIp = $ep.Address.ToString()

        # RFC 5389 STUN Binding Request (20 bytes)
        $req = New-Object byte[] 20
        $req[0] = 0x00; $req[1] = 0x01 # Binding Request
        $req[2] = 0x00; $req[3] = 0x00 # Payload length = 0
        $req[4] = 0x21; $req[5] = 0x12; $req[6] = 0xA4; $req[7] = 0x42 # Magic Cookie 0x2112A442
        $txId = New-Object byte[] 12
        $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
        try { $rng.GetBytes($txId) } finally { $rng.Dispose() }
        [Array]::Copy($txId, 0, $req, 8, 12)

        $udp = [Net.Sockets.UdpClient]::new([Net.Sockets.AddressFamily]::InterNetwork)
        $udp.Client.ReceiveTimeout = [Math]::Max(200, $TimeoutMs)

        $sw.Restart()
        $resp = Receive-DiagUdp $udp $ep $req $TimeoutMs $CancellationToken
        $sw.Stop()

        if ($null -eq $resp -or $resp.Length -lt 20) {
            return [pscustomobject]@{
                Ok                     = $false
                Status                 = 'FAIL'
                Target                 = $targetLabel
                Label                  = 'Discord UDP (STUN)'
                Category               = 'DiscordUDP'
                Transport              = 'UDP'
                HttpCode               = 0
                Code                   = 0
                BytesRead              = $(if ($resp) { [int]$resp.Length } else { 0 })
                LatencyMs              = [int]$sw.ElapsedMilliseconds
                ResolvedIp             = $resolvedIp
                ActiveTemplate         = $discMeta.ActiveTemplate
                HasDiscordVoiceSection = [bool]$discMeta.HasDiscordVoice
                Note                   = 'Получен слишком короткий STUN-ответ (< 20 байт).'
                ErrorKind              = 'NetworkError'
            }
        }
        if (($resp.Length % 4) -ne 0 -or (20 + 256 * $resp[2] + $resp[3]) -ne $resp.Length -or
            $resp[0] -ne 0x01 -or $resp[1] -ne 0x01 -or $resp[4] -ne 0x21 -or $resp[5] -ne 0x12 -or $resp[6] -ne 0xA4 -or $resp[7] -ne 0x42) {
            return [pscustomobject]@{
                Ok                     = $false
                Status                 = 'FAIL'
                Target                 = $targetLabel
                Label                  = 'Discord UDP (STUN)'
                Category               = 'DiscordUDP'
                Transport              = 'UDP'
                HttpCode               = 0
                Code                   = 0
                BytesRead              = [int]$resp.Length
                LatencyMs              = [int]$sw.ElapsedMilliseconds
                ResolvedIp             = $resolvedIp
                ActiveTemplate         = $discMeta.ActiveTemplate
                HasDiscordVoiceSection = [bool]$discMeta.HasDiscordVoice
                Note                   = 'STUN-ответ не является Binding Success (0x0101) или неверный Magic Cookie.'
                ErrorKind              = 'NetworkError'
            }
        }
        $txMatch = $true
        for ($i = 0; $i -lt 12; $i++) {
            if ($resp[8 + $i] -ne $txId[$i]) { $txMatch = $false; break }
        }
        if (-not $txMatch) {
            return [pscustomobject]@{
                Ok                     = $false
                Status                 = 'FAIL'
                Target                 = $targetLabel
                Label                  = 'Discord UDP (STUN)'
                Category               = 'DiscordUDP'
                Transport              = 'UDP'
                HttpCode               = 0
                Code                   = 0
                BytesRead              = [int]$resp.Length
                LatencyMs              = [int]$sw.ElapsedMilliseconds
                ResolvedIp             = $resolvedIp
                ActiveTemplate         = $discMeta.ActiveTemplate
                HasDiscordVoiceSection = [bool]$discMeta.HasDiscordVoice
                Note                   = 'Получен STUN-ответ с несовпадающим Transaction ID.'
                ErrorKind              = 'NetworkError'
            }
        }

        $voiceText = if ($discMeta.HasDiscordVoice) { 'секция Discord Voice активна' } else { 'секция Discord Voice не найдена' }
        return [pscustomobject]@{
            Ok                     = $true
            Status                 = 'OK'
            Target                 = $targetLabel
            Label                  = 'Discord UDP (STUN)'
            Category               = 'DiscordUDP'
            Transport              = 'UDP'
            HttpCode               = 0
            Code                   = 0
            BytesRead              = [int]$resp.Length
            LatencyMs              = [int]$sw.ElapsedMilliseconds
            ResolvedIp             = $resolvedIp
            ActiveTemplate         = $discMeta.ActiveTemplate
            HasDiscordVoiceSection = [bool]$discMeta.HasDiscordVoice
                Note                   = "STUN ответил за $($sw.ElapsedMilliseconds) мс. Это проверка UDP, голос в Discord проверьте звонком. $voiceText"
            ErrorKind              = 'None'
        }
    } catch [Net.Sockets.SocketException] {
        $sw.Stop()
        $isTimeout = ($_.Exception.SocketErrorCode -eq [Net.Sockets.SocketError]::TimedOut)
        $note = if ($isTimeout) {
            "STUN не ответил за $TimeoutMs мс. Доступность голосового канала Discord неизвестна."
        } else {
            "Ошибка сокета UDP STUN ($($_.Exception.SocketErrorCode))"
        }
        return [pscustomobject]@{
            Ok                     = $false
            Status                 = 'FAIL'
            Target                 = $targetLabel
            Label                  = 'Discord UDP (STUN)'
            Category               = 'DiscordUDP'
            Transport              = 'UDP'
            HttpCode               = 0
            Code                   = 0
            BytesRead              = 0
            LatencyMs              = [int]$sw.ElapsedMilliseconds
            ResolvedIp             = $resolvedIp
            ActiveTemplate         = $discMeta.ActiveTemplate
            HasDiscordVoiceSection = [bool]$discMeta.HasDiscordVoice
            Note                   = $note
            ErrorKind              = $(if ($isTimeout) { 'Timeout' } else { 'NetworkError' })
        }
    } catch {
        $sw.Stop()
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            throw
        }
        return [pscustomobject]@{
            Ok                     = $false
            Status                 = 'FAIL'
            Target                 = $targetLabel
            Label                  = 'Discord UDP (STUN)'
            Category               = 'DiscordUDP'
            Transport              = 'UDP'
            HttpCode               = 0
            Code                   = 0
            BytesRead              = 0
            LatencyMs              = [int]$sw.ElapsedMilliseconds
            ResolvedIp             = $resolvedIp
            ActiveTemplate         = $discMeta.ActiveTemplate
            HasDiscordVoiceSection = [bool]$discMeta.HasDiscordVoice
            Note                   = "Ошибка UDP STUN: $($_.Exception.GetBaseException().Message)"
            ErrorKind              = 'NetworkError'
        }
    } finally {
        if ($udp) { try { $udp.Close() } catch { Write-Verbose 'Не удалось закрыть сокет проверки UDP.' } }
    }
}

function Get-NetFixProxyBanner {
    param($Context, $ProxyInfo = $null)
    $unknown = 'Не удалось прочитать системные настройки прокси. NetFix проверяет сайты напрямую.'
    $pp = Get-DiagProp $Context 'ProxyProvider' $null
    if ($null -ne $pp -or $PSBoundParameters.ContainsKey('ProxyInfo')) {
        try {
            $info = if ($PSBoundParameters.ContainsKey('ProxyInfo')) { $ProxyInfo } else { $pp.GetActiveProxy() }
            if ($null -eq $info -or (Get-DiagProp $info 'Unavailable' $false)) { return $unknown }
            $enabled = [bool](Get-DiagProp $info 'ProxyEnable' $false)
            $srv = Format-NetFixProxyAddress (Get-DiagProp $info 'ProxyServer' '')
            if ($enabled) {
                if ($srv) { return "В Windows включён прокси ($srv). NetFix проверяет сайты без него." }
                return 'В Windows включён прокси. NetFix проверяет сайты без него.'
            }
            foreach ($key in @('EnvHttpsProxy','EnvHttpProxy')) {
                $addr = Format-NetFixProxyAddress (Get-DiagProp $info $key '')
                if ($addr) { return "В настройках окружения указан прокси ($addr). NetFix проверяет сайты без него." }
            }
        } catch { return $unknown }
    }
    return 'NetFix проверяет сайты напрямую, без прокси.'
}

function Invoke-NetFixQuickCheck {
    param($Context, $CancellationToken = $null, [scriptblock]$OnProgress = $null)
    if ($CancellationToken) { $CancellationToken.ThrowIfCancellationRequested() }
    $status = Get-NetFixStatus $Context
    $message = [Collections.Generic.List[string]]::new()
    $message.Add($(switch ($status.InstallStatus) {
        'Running'          { "Служба работает ($($status.Profile))." }
        'Stopped'          { 'Служба остановлена. Если она нужна, нажмите «Запустить службу».' }
        'Changing'         { 'Служба меняет состояние. Дождитесь окончания операции.' }
        'Paused'           { 'Служба приостановлена. Проверьте её состояние в оснастке служб Windows.' }
        'NotInstalled'     { 'NetFix не установлен.' }
        'PendingOperation' { 'Сначала завершите пробу или выполните восстановление.' }
        default            { 'Не удалось подтвердить состояние службы. Проверьте журнал.' }
    }))
    $mode = if ($Context.IsSandbox) { 'TEST' } else { Get-NetFixConnectionMode }
    if ($mode -eq 'CONFLICT') {
        $message.Add('Обнаружено несколько туннелей. Проверьте активные подключения VPN.')
    } elseif ($mode -eq 'UNKNOWN') {
        $message.Add('Маршрут не определён. Проверьте активное подключение.')
    } elseif ($mode -in @('TUN','PROXY','TUN+PROXY')) {
        $message.Add('При подключении через VPN или прокси результат проверки может отличаться от того, что вы видите в браузере.')
    }
    $snapshot = $null
    if ($Context.Offline) {
        $message.Add('Автономный режим. Сетевые запросы пропущены.')
    } else {
        $options = @{
            CustomDomain='example.com'; IncludeSystemDns=$true; DohUrls=@(); UdpServers=@()
            SkipBrowserPolicies=$true; SkipSteamWorkshop=$true; SkipDiscordUdp=$true
            HttpsTargets=@('https://example.com/','https://discord.com/','https://www.youtube.com/','https://steamcommunity.com/')
            HttpTimeoutMs=3500; CancellationToken=$CancellationToken; OnProgress=$OnProgress
        }
        $snapshot = Invoke-BatchDiagnostics -Context $Context @options
        if ($CancellationToken) { $CancellationToken.ThrowIfCancellationRequested() }
        $dns = @($snapshot.Results | Where-Object { $_.Category -eq 'DNS' -and $_.Ok })
        $web = @($snapshot.Results | Where-Object { $_.Category -eq 'HTTPS' })
        $failed = @($web | Where-Object { -not $_.Ok })
        if (-not $dns.Count) { $message.Add('Системный DNS не подтвердил адрес example.com. Откройте полную диагностику DNS.') }
        if ($web.Count -and -not $failed.Count) {
            $message.Add("Ответили все сайты ($($web.Count)). Если проблема осталась, проверьте само приложение.")
        } elseif (-not $web.Count -or $failed.Count -eq $web.Count) {
            $message.Add('Нет успешных HTTPS-ответов. Проверьте подключение и доступ к контрольному сайту.')
        } else {
            $message.Add('Нет ответа от ' + (($failed | ForEach-Object { $_.Label }) -join ', ') + '. Подробности во вкладке диагностики.')
        }
    }
    return [pscustomobject]@{ Message=($message -join ' '); Snapshot=$snapshot; Mode=$mode }
}

function Invoke-BatchDiagnostics {
    [CmdletBinding()]
    param(
        $Context = $null,
        [string]$ProfileLabel = '',
        [string]$EngineVersion = '',
        [string[]]$HttpsTargets = $script:DiagnosticsDefaultHttpsTargets,
        [string[]]$DohUrls = $script:DiagnosticsDefaultResolvers,
        [string[]]$UdpServers = $script:DiagnosticsDefaultUdpDns,
        [string]$CustomDomain = 'www.youtube.com',
        [string]$WorkshopId = '',
        [string]$WorkshopUriOverride = '',
        [string]$StunHost = 'stun.l.google.com',
        [int]$StunPort = 19302,
        [int]$HttpTimeoutMs = 7000,
        [int]$DnsTimeoutMs = 3000,
        [int]$StunTimeoutMs = 3000,
        [switch]$IncludeSystemDns,
        [switch]$SkipBrowserPolicies,
        [switch]$SkipSteamWorkshop,
        [switch]$SkipDiscordUdp,
        [scriptblock]$OnProgress = $null,
        $CancellationToken = $null
    )

    if (Get-DiagProp $Context 'Offline' $false) { throw 'Выбран режим -Offline.' }
    $CustomDomain = Test-NetFixHostName $CustomDomain
    if (-not $SkipSteamWorkshop) {
        if ($WorkshopUriOverride) { Assert-DiagUri ([uri]$WorkshopUriOverride) $Context }
        else { [void](Get-WorkshopUri $WorkshopId) }
    }
    $targets = [Collections.Generic.List[uri]]::new()
    foreach ($raw in @($HttpsTargets)) {
        if ([string]::IsNullOrWhiteSpace($raw)) { continue }
        $target = $raw.Trim()
        if ($target -notmatch '^[a-zA-Z]+://') { $target = 'https://' + $target }
        Assert-DiagUri ([uri]$target) $Context
        $targets.Add([uri]$target)
    }
    foreach ($doh in $DohUrls) { if ($doh) { Assert-DiagUri ([uri]$doh) $Context } }
    $stateObj = Get-DiagProp $Context 'State' $null
    if (-not $ProfileLabel) {
        $ProfileLabel = [string](Get-DiagProp $stateObj 'Profile' '')
        if (-not $ProfileLabel) { $ProfileLabel = 'Без активного профиля' }
    }
    if (-not $EngineVersion) {
        $EngineVersion = [string](Get-DiagProp $stateObj 'AppVersion' '')
        if (-not $EngineVersion) {
            $EngineVersion = [string](Get-DiagProp $Context 'AppVersion' 'не определена')
        }
    }

    $proxyBanner = Get-NetFixProxyBanner $Context
    $results = [Collections.Generic.List[psobject]]::new()

    $totalSteps = @($DohUrls).Count + @($UdpServers).Count + $(if ($IncludeSystemDns) { 1 } else { 0 }) + @($HttpsTargets).Count + $(if (-not $SkipSteamWorkshop) { 1 } else { 0 }) + $(if (-not $SkipDiscordUdp) { 1 } else { 0 })
    if ($totalSteps -lt 1) { $totalSteps = 1 }
    $step = 0

    $emitProgress = {
        param([string]$msg, $item = $null)
        if ($null -ne $OnProgress) {
            $null = & $OnProgress ([pscustomobject]@{
                Step    = $step
                Total   = $totalSteps
                Message = $msg
                Item    = $item
            })
        }
    }

    & $emitProgress 'Проверка DNS / DoH и UDP/53...'
    $dnsResults = @(Test-DnsServerSet `
        -Context $Context `
        -DohUrls $DohUrls `
        -UdpServers $UdpServers `
        -SkipBrowserPolicies:$SkipBrowserPolicies -IncludeSystemDns:$IncludeSystemDns `
        -CustomDomain $CustomDomain `
        -DohTimeoutMs ([Math]::Max($DnsTimeoutMs, 5000)) `
        -UdpTimeoutMs $DnsTimeoutMs `
        -CancellationToken $CancellationToken)
    foreach ($dr in $dnsResults) {
        $step++
        $results.Add($dr)
        & $emitProgress "$($dr.Label): $($dr.Status)" $dr
    }

    foreach ($u in $targets) {
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            $CancellationToken.ThrowIfCancellationRequested()
        }
        $step++
        & $emitProgress "Проверка HTTPS (до 32 КиБ): $($u.Host)..."
        $r = Invoke-DirectWebProbe -Uri $u -Context $Context -MaxBytes 32768 -TimeoutMs $HttpTimeoutMs -CancellationToken $CancellationToken
        $item = [pscustomobject]@{
            Ok         = [bool]$r.Ok
            Status     = [string]$r.Status
            Target     = [string]$r.Target
            RequestKey = Get-DiagUriKey $u
            Label      = $u.Host
            Category   = 'HTTPS'
            Transport  = $u.Scheme.ToUpperInvariant()
            HttpCode   = [int]$r.Code
            Code       = [int]$r.Code
            BytesRead  = [int]$r.BytesRead
            LatencyMs  = [int]$r.LatencyMs
            ResolvedIp = ''
            Note       = [string]$r.Note
            ErrorKind  = [string]$r.ErrorKind
        }
        $results.Add($item)
        & $emitProgress "$($item.Label): $($item.Status)" $item
    }

    if (-not $SkipSteamWorkshop) {
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            $CancellationToken.ThrowIfCancellationRequested()
        }
        $step++
        & $emitProgress 'Проверка Steam Workshop...'
        $wsRes = Test-SteamWorkshopDiagnostics `
            -Context $Context `
            -ItemId $WorkshopId `
            -ProbeUriOverride $WorkshopUriOverride `
            -SkipSystemDns:([bool]$WorkshopUriOverride) `
            -MaxBytes 32768 `
            -TimeoutMs $HttpTimeoutMs `
            -CancellationToken $CancellationToken
        $results.Add($wsRes)
        & $emitProgress "Steam Workshop: $($wsRes.Status)" $wsRes
    }

    if (-not $SkipDiscordUdp) {
        if ($null -ne $CancellationToken -and $CancellationToken.IsCancellationRequested) {
            $CancellationToken.ThrowIfCancellationRequested()
        }
        $step++
        & $emitProgress 'Проверка Discord UDP (STUN)...'
        $udpRes = Test-DiscordUdpDiagnostics `
            -Context $Context `
            -StunHost $StunHost `
            -StunPort $StunPort `
            -TimeoutMs $StunTimeoutMs `
            -CancellationToken $CancellationToken
        $results.Add($udpRes)
        & $emitProgress "Discord UDP: $($udpRes.Status)" $udpRes
    }

    $resArr = @($results.ToArray())
    $passedCount = @($resArr | Where-Object { $_.Ok }).Count
    $totalCount = $resArr.Count
    $failedCount = $totalCount - $passedCount
    $okLat = @($resArr | Where-Object { $_.Ok -and $null -ne $_.LatencyMs -and $_.LatencyMs -ge 0 } | ForEach-Object { [int]$_.LatencyMs })
    $avgMs = if ($okLat.Count -gt 0) { [int][Math]::Round(($okLat | Measure-Object -Average).Average) } else { $null }

    $snapshot = [pscustomobject]@{
        RunId         = [guid]::NewGuid().ToString('N').Substring(0, 8)
        Timestamp     = [DateTime]::Now.ToString('yyyy-MM-dd HH:mm:ss')
        TimestampUtc  = [DateTime]::UtcNow.ToString('o')
        Profile       = $ProfileLabel
        EngineVersion = $EngineVersion
        ProxyStatus   = $proxyBanner
        Results       = $resArr
        Summary       = [pscustomobject]@{
            PassedCount  = $passedCount
            FailedCount  = $failedCount
            TotalCount   = $totalCount
            AvgLatencyMs = $avgMs
        }
    }

    Add-DiagSnapshot $Context $snapshot
    return $snapshot
}

function Add-DiagSnapshot {
    param($Context, $Snapshot)
    if ($null -ne $Context) {
        $histProp = $Context.PSObject.Properties['DiagnosticsHistory']
        if ($null -eq $histProp) {
            $histList = [Collections.Generic.List[psobject]]::new()
            $histList.Add($snapshot)
            $Context | Add-Member -NotePropertyName DiagnosticsHistory -NotePropertyValue $histList -Force
        } elseif ($histProp.Value -is [System.Collections.IList] -and -not $histProp.Value.IsFixedSize) {
            $null = $histProp.Value.Add($snapshot)
            while ($histProp.Value.Count -gt 20) { $histProp.Value.RemoveAt(0) }
        } else {
            $arr = @($histProp.Value) + @($snapshot)
            $Context.DiagnosticsHistory = @($arr | Select-Object -Last 20)
        }
    }
}

function Get-DiagCompareKey {
    param($Item)
    $cat = [string](Get-DiagProp $Item 'Category' '')
    $trn = [string](Get-DiagProp $Item 'Transport' '')
    $tgt = [string](Get-DiagProp $Item 'Target' '')
    if ($cat -eq 'SteamWorkshop') { $trn = 'Workshop' }
    $browser = [string](Get-DiagProp $Item 'Browser' '')
    $domain = [string](Get-DiagProp $Item 'Domain' '')
    $requestKey = [string](Get-DiagProp $Item 'RequestKey' '')
    return "$cat|$trn|$tgt|$browser|$domain|$requestKey"
}

function Get-DiagLatency {
    param($Item)
    $v = Get-DiagProp $Item 'LatencyMs' $null
    if ($null -ne $v -and $v -ge 0) { return [int]$v }
    return $null
}

function Format-DiagTime {
    param($Value, [switch]$Delta)
    if ($null -eq $Value -or (-not $Delta -and $Value -lt 0)) { return 'нет данных' }
    if ($Delta -and $Value -gt 0) { return "+$Value мс" }
    return "$Value мс"
}

function Compare-DiagnosticsRuns {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$SnapshotA,
        [Parameter(Mandatory = $true)]$SnapshotB
    )

    $listA = @(Get-DiagProp $SnapshotA 'Results' @())
    $listB = @(Get-DiagProp $SnapshotB 'Results' @())

    $mapA = @{}
    $mapB = @{}
    $orderedKeys = [Collections.Generic.List[string]]::new()
    foreach ($side in @('A','B')) {
        $map = if ($side -eq 'A') { $mapA } else { $mapB }
        $counts = @{}
        foreach ($result in $(if ($side -eq 'A') { $listA } else { $listB })) {
            $base = Get-DiagCompareKey $result
            $counts[$base] = 1 + [int]$counts[$base]
            $key = "$base|$($counts[$base])"
            if (-not $mapA.ContainsKey($key)) { $orderedKeys.Add($key) }
            $map[$key] = $result
        }
    }

    $items = [Collections.Generic.List[psobject]]::new()
    $improved = 0; $recovered = 0; $unchanged = 0; $degraded = 0; $failed = 0; $unpaired = 0

    foreach ($k in $orderedKeys) {
        $a = if ($mapA.ContainsKey($k)) { $mapA[$k] } else { $null }
        $b = if ($mapB.ContainsKey($k)) { $mapB[$k] } else { $null }

        $ref = if ($null -ne $b) { $b } else { $a }
        $target = [string](Get-DiagProp $ref 'Target' '')
        $label = [string](Get-DiagProp $ref 'Label' $target)
        $category = [string](Get-DiagProp $ref 'Category' '')
        $transport = [string](Get-DiagProp $ref 'Transport' '')

        $aOk = if ($null -ne $a) { [bool](Get-DiagProp $a 'Ok' $false) } else { $false }
        $bOk = if ($null -ne $b) { [bool](Get-DiagProp $b 'Ok' $false) } else { $false }
        $aStatus = if ($null -ne $a) { [string](Get-DiagProp $a 'Status' $(if ($aOk) { 'OK' } else { 'FAIL' })) } else { 'НЕТ' }
        $bStatus = if ($null -ne $b) { [string](Get-DiagProp $b 'Status' $(if ($bOk) { 'OK' } else { 'FAIL' })) } else { 'НЕТ' }
        # Ноль — реальный результат. Пропущенный замер не участвует в арифметике.
        $aMs = Get-DiagLatency $a
        $bMs = Get-DiagLatency $b
        $hasTiming = $null -ne $aMs -and $null -ne $bMs
        $deltaMs = if ($hasTiming) { $bMs - $aMs } else { $null }
        $aBytes = if ($null -ne $a) { [int](Get-DiagProp $a 'BytesRead' 0) } else { 0 }
        $bBytes = if ($null -ne $b) { [int](Get-DiagProp $b 'BytesRead' 0) } else { 0 }
        $aNote = if ($null -ne $a) { [string](Get-DiagProp $a 'Note' '') } else { '' }
        $bNote = if ($null -ne $b) { [string](Get-DiagProp $b 'Note' '') } else { '' }

        $verdict = 'Без изменений'
        if ($null -ne $a -and $null -ne $b) {
            if (-not $aOk -and $bOk) {
                $verdict = 'Восстановление'
                $recovered++
            } elseif ($aOk -and -not $bOk) {
                $verdict = 'Отказ'
                $failed++
            } elseif (-not $aOk -and -not $bOk) {
                $verdict = 'Без изменений'
                $unchanged++
            } else {
                if ($hasTiming -and $bMs -gt ($aMs * 1.35) -and ($bMs - $aMs) -gt 300) {
                    $verdict = 'Ухудшение'
                    $degraded++
                } elseif ($hasTiming -and $aMs -gt ($bMs * 1.35) -and ($aMs - $bMs) -gt 300) {
                    $verdict = 'Улучшение'
                    $improved++
                } else {
                    $verdict = 'Без изменений'
                    $unchanged++
                }
            }
        } else {
            $verdict = 'Нет пары'
            $unpaired++
        }

        $items.Add([pscustomobject]@{
            Target       = $target
            Label        = $label
            Category     = $category
            Transport    = $transport
            BeforeStatus = $aStatus
            AfterStatus  = $bStatus
            BeforeOk     = $aOk
            AfterOk      = $bOk
            BeforeMs     = $aMs
            AfterMs      = $bMs
            DeltaMs      = $deltaMs
            BeforeBytes  = $aBytes
            AfterBytes   = $bBytes
            BeforeNote   = $aNote
            AfterNote    = $bNote
            Verdict      = $verdict
        })
    }

    return [pscustomobject]@{
        SnapshotA = $SnapshotA
        SnapshotB = $SnapshotB
        Items     = @($items.ToArray())
        Summary   = [pscustomobject]@{
            Total          = $items.Count
            ImprovedCount  = $improved
            RecoveredCount = $recovered
            UnchangedCount = $unchanged
            DegradedCount  = $degraded
            FailedCount    = $failed
            UnpairedCount  = $unpaired
        }
    }
}

function ConvertTo-CsvField {
    param([string]$Value)
    if ($null -eq $Value) { return '""' }
    if ($Value -match '^\s*[=+@-]') { $Value = "'" + $Value }
    $escaped = $Value.Replace('"', '""')
    return '"' + $escaped + '"'
}

function Export-DiagnosticsComparison {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Comparison,
        [ValidateSet('txt', 'csv', 'json', 'summary')][string]$Format = 'txt',
        [string]$OutPath = ''
    )

    $items = @(Get-DiagProp $Comparison 'Items' @())
    $snapA = Get-DiagProp $Comparison 'SnapshotA' $null
    $snapB = Get-DiagProp $Comparison 'SnapshotB' $null
    $sum = Get-DiagProp $Comparison 'Summary' $null

    $text = ''
    if ($Format -eq 'summary') {
        # Только числа и постоянные подписи. Никаких полей из URI, журналов или настроек ПК.
        $sb = [Text.StringBuilder]::new()
        [void]$sb.AppendLine('NetFix · обезличенная сводка')
        foreach ($pair in @(@('До', $snapA), @('После', $snapB))) {
            $rows = @(Get-DiagProp $pair[1] 'Results' @())
            $passed = @($rows | Where-Object { $_.Ok }).Count
            [void]$sb.AppendLine("$($pair[0]) — успешно $passed из $($rows.Count)")
            foreach ($cat in @('DNS','HTTPS','DiscordUDP','SteamWorkshop','Target','Control')) {
                $part = @($rows | Where-Object { $_.Category -eq $cat })
                if (-not $part.Count) { continue }
                $ok = @($part | Where-Object { $_.Ok }).Count
                [void]$sb.AppendLine("  $cat — $ok из $($part.Count)")
            }
        }
        foreach ($label in @('Восстановление','Улучшение','Без изменений','Ухудшение','Отказ','Нет пары')) {
            $count = @($items | Where-Object { $_.Verdict -eq $label }).Count
            if ($count) { [void]$sb.AppendLine("$label — $count") }
        }
        $text = $sb.ToString()
    } elseif ($Format -eq 'json') {
        $public = $Comparison.PSObject.Copy()
        foreach ($field in @('SnapshotA','SnapshotB')) {
            if ($null -ne $public.$field) {
                $snap = $public.$field.PSObject.Copy()
                $snap.Results = @($snap.Results | Select-Object -Property * -ExcludeProperty RequestKey)
                foreach ($row in $snap.Results) {
                    if ($row.PSObject.Properties['LatencyMs']) { $row.LatencyMs = Get-DiagLatency $row }
                }
                $public.$field = $snap
            }
        }
        $text = $public | ConvertTo-Json -Depth 8
    } elseif ($Format -eq 'csv') {
        $sb = [Text.StringBuilder]::new()
        [void]$sb.AppendLine('Target,Category,Transport,BeforeStatus,AfterStatus,BeforeMs,AfterMs,DeltaMs,BeforeBytes,AfterBytes,Verdict')
        foreach ($it in $items) {
            $row = @(
                (ConvertTo-CsvField ([string]$it.Target)),
                (ConvertTo-CsvField ([string]$it.Category)),
                (ConvertTo-CsvField ([string]$it.Transport)),
                (ConvertTo-CsvField ([string]$it.BeforeStatus)),
                (ConvertTo-CsvField ([string]$it.AfterStatus)),
                [string]$it.BeforeMs,
                [string]$it.AfterMs,
                [string]$it.DeltaMs,
                [string]$it.BeforeBytes,
                [string]$it.AfterBytes,
                (ConvertTo-CsvField ([string]$it.Verdict))
            ) -join ','
            [void]$sb.AppendLine($row)
        }
        $text = $sb.ToString()
    } else {
        $sb = [Text.StringBuilder]::new()
        $profA = [string](Get-DiagProp $snapA 'Profile' 'A')
        $profB = [string](Get-DiagProp $snapB 'Profile' 'B')
        $tsA = [string](Get-DiagProp $snapA 'Timestamp' '')
        $tsB = [string](Get-DiagProp $snapB 'Timestamp' '')
        [void]$sb.AppendLine("Сравнение диагностики NetFix: [$profA ($tsA)] -> [$profB ($tsB)]")
        if ($sum) {
            [void]$sb.AppendLine("Итого: всего $($sum.Total) | восстановлено: $($sum.RecoveredCount) | улучшение: $($sum.ImprovedCount) | без изменений: $($sum.UnchangedCount) | ухудшение: $($sum.DegradedCount) | отказы: $($sum.FailedCount) | без пары: $($sum.UnpairedCount)")
        }
        [void]$sb.AppendLine(('=' * 90))
        foreach ($it in $items) {
            $deltaStr = Format-DiagTime $it.DeltaMs -Delta
            [void]$sb.AppendLine("$($it.Label) [$($it.Category)/$($it.Transport)] ($($it.Target))")
            [void]$sb.AppendLine("  До: $($it.BeforeStatus) ($(Format-DiagTime $it.BeforeMs), $($it.BeforeBytes) Б) -> После: $($it.AfterStatus) ($(Format-DiagTime $it.AfterMs), $($it.AfterBytes) Б) | Дельта: $deltaStr | Вердикт: $($it.Verdict)")
        }
        $text = $sb.ToString()
    }

    if ($OutPath) {
        $dir = [IO.Path]::GetDirectoryName($OutPath)
        if ($dir) { [void][IO.Directory]::CreateDirectory($dir) }
        [IO.File]::WriteAllText($OutPath, $text, [Text.UTF8Encoding]::new($false))
    }
    return $text
}

function Get-DiagProfileTrial {
    param($Context, [string]$ExpectedTrialId)
    $state = Read-State -Context $Context
    if (-not $state -or $state.Phase -ne 'Switching' -or -not $state.Pending -or
        -not $state.PSObject.Properties['TrialId'] -or $state.TrialId -cnotmatch '^[a-f0-9]{32}\z' -or
        ($ExpectedTrialId -and $state.TrialId -cne $ExpectedTrialId)) {
        throw 'Нет соответствующей пробы профиля. Обновите состояние.'
    }
    return $state
}

function Get-NetFixSampleMedian {
    param([Parameter(Mandatory = $true)][int[]]$Values)
    if (-not $Values -or $Values.Count -lt 1) { return -1 }
    $sorted = @($Values | Sort-Object)
    $mid = [int][Math]::Floor($sorted.Count / 2)
    return [int]$sorted[$mid]
}

function Invoke-TrialProbeSeries {
    param(
        $Context,
        [string]$ProfileLabel,
        [string]$EngineVersion,
        [uri]$TargetUri = $null,
        [uri]$ControlUri = $null,
        [int]$TimeoutMs = 7000,
        $CancellationToken = $null
    )
    $probes = [Collections.Generic.List[object]]::new()
    if ($null -ne $TargetUri) { $probes.Add(@('Target', $TargetUri)) }
    if ($null -ne $ControlUri) { $probes.Add(@('Control', $ControlUri)) }

    $results = [Collections.Generic.List[psobject]]::new()
    foreach ($pair in $probes) {
        $role = $pair[0]
        $u = [uri]$pair[1]
        $latencies = [Collections.Generic.List[int]]::new()
        $lastRes = $null
        $allOk = $true
        for ($i = 0; $i -lt 3; $i++) {
            $r = Invoke-DirectWebProbe -Uri $u -Context $Context -MaxBytes 32768 -TimeoutMs $TimeoutMs -CancellationToken $CancellationToken
            $lastRes = $r
            if (-not $r.Ok) {
                $allOk = $false
                break
            }
            $latencies.Add([int]$r.LatencyMs)
        }
        $medianMs = if ($allOk -and $latencies.Count -eq 3) { Get-NetFixSampleMedian $latencies.ToArray() } else { $null }
        $results.Add([pscustomobject]@{
            Ok         = $allOk
            Status     = $(if ($allOk) { 'OK' } else { 'FAIL' })
            Target     = Get-DiagPublicUri $u
            RequestKey = Get-DiagUriKey $u
            Label      = "$role ($($u.Host))"
            Category   = $role
            Transport  = $u.Scheme.ToUpperInvariant()
            HttpCode   = $(if ($lastRes) { [int]$lastRes.Code } else { 0 })
            Code       = $(if ($lastRes) { [int]$lastRes.Code } else { 0 })
            BytesRead  = $(if ($lastRes) { [int]$lastRes.BytesRead } else { 0 })
            LatencyMs  = $medianMs
            ResolvedIp = ''
            Note       = $(if ($allOk) { "Медиана 3 замеров: $medianMs мс ($($lastRes.BytesRead) Б)" } elseif ($lastRes) { [string]$lastRes.Note } else { 'Ошибка замера' })
            ErrorKind  = $(if ($lastRes) { [string]$lastRes.ErrorKind } else { 'NetworkError' })
        })
    }

    $arr = @($results.ToArray())
    $passed = @($arr | Where-Object { $_.Ok }).Count
    $okLat = @($arr | Where-Object { $_.Ok -and $null -ne $_.LatencyMs -and $_.LatencyMs -ge 0 } | ForEach-Object { [int]$_.LatencyMs })
    $avg = if ($okLat.Count -gt 0) { [int][Math]::Round(($okLat | Measure-Object -Average).Average) } else { $null }

    $snapshot = [pscustomobject]@{
        RunId         = [guid]::NewGuid().ToString('N').Substring(0, 8)
        Timestamp     = [DateTime]::Now.ToString('yyyy-MM-dd HH:mm:ss')
        TimestampUtc  = [DateTime]::UtcNow.ToString('o')
        Profile       = $ProfileLabel
        EngineVersion = $EngineVersion
        ProxyStatus   = (Get-NetFixProxyBanner $Context)
        Results       = $arr
        Summary       = [pscustomobject]@{
            PassedCount  = $passed
            FailedCount  = ($arr.Count - $passed)
            TotalCount   = $arr.Count
            AvgLatencyMs = $avg
        }
    }
    Add-DiagSnapshot $Context $snapshot
    return $snapshot
}

function Confirm-TrialProfileSwitch {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)]$Context, [string]$ExpectedTrialId = '')
    $state = Get-DiagProfileTrial $Context $ExpectedTrialId
    $prev = [string]$state.Profile
    $cand = [string]$state.Pending
    $own = Assert-Owned -Context $Context
    if (-not $own -or $own.Image -cne (Get-OwnImage $Context) -or $own.DependentCount) {
        throw 'Служба не соответствует пробному профилю.'
    }
    Verify-Own -ExpectedMode demand -Context $Context
    Assert-ActiveNetFixFiles $Context $cand $state.PendingAutoHostlist
    Assert-NetFixModeChange $Context $cand
    $trial = $state.PSObject.Copy()
    try {
        $mode = if ($state.PreviousMode -eq 'demand') { 'demand' } else { 'auto' }
        if ($mode -eq 'auto') { Set-SvcMode -Context $Context -Name $Context.ServiceName -Mode auto }
        Verify-Own -ExpectedMode $mode -Context $Context
        $state | Add-Member -NotePropertyName PreviousProfile -NotePropertyValue $prev -Force
        $state | Add-Member -NotePropertyName AutoHostlist -NotePropertyValue $state.PendingAutoHostlist -Force
        $state.Profile = $cand
        $state.Pending = ''
        $state.PendingAutoHostlist = $null
        $state.TrialId = ''
        $state.Phase = 'Active'
        Save-State -Context $Context
    } catch {
        $why = $_.Exception.Message
        $Context.State = $trial
        try { Repair-PendingProfile -Context $Context }
        catch { throw "Сбой подтверждения ($why). Не завершён откат: $($_.Exception.Message)" }
        throw "Подтверждение не удалось. Восстановлен прежний профиль. $why"
    }

    Write-DiagLog $Context "Профиль $cand подтверждён и сохранён (предыдущий: $prev)." 'OK'
    return [pscustomobject]@{
        Ok              = $true
        Profile         = $cand
        PreviousProfile = $prev
        Phase           = 'Active'
    }
}

function Rollback-TrialProfileSwitch {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Context,
        [string]$Reason = '',
        [string]$ExpectedTrialId = ''
    )
    $state = Get-DiagProfileTrial $Context $ExpectedTrialId
    $prev = [string]$state.Profile
    Repair-PendingProfile -Context $Context

    $msg = if ($Reason) { "Выполнен откат на профиль $prev. Причина: $Reason" } else { "Выполнен откат на профиль $prev." }
    Write-DiagLog $Context $msg 'WARN'
    return [pscustomobject]@{
        Ok      = $true
        Profile = $prev
        Phase   = 'Active'
        Reason  = $Reason
    }
}

function Invoke-TrialProfileSwitch {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]$Context,
        [Parameter(Mandatory = $true)][string]$TargetProfile,
        [uri]$TargetUri = $null,
        [uri]$ControlUri = $null,
        [switch]$FullBatch,
        [hashtable]$BatchOptions = @{},
        [scriptblock]$DecisionCallback = $null,
        [switch]$AutoAcceptIfBetter,
        [switch]$HoldForUserDecision,
        $CancellationToken = $null,
        [scriptblock]$OnProgress = $null
    )

    if ($null -ne $CancellationToken) { $CancellationToken.ThrowIfCancellationRequested() }
    $state = Read-State -Context $Context
    if (-not $state -or $state.Phase -ne 'Active') {
        throw 'Пробное переключение профиля возможно только при активной установке (Phase=Active).'
    }
    Assert-NetFixModeChange $Context $TargetProfile
    $own = Assert-Owned -Context $Context
    if (-not $own -or $own.DependentCount) { throw 'Служба не подтверждена или от неё зависят другие службы.' }
    Verify-Own -Context $Context
    $previousProfile = [string]$state.Profile
    $ahl = (Get-StateAutoHostlist $state) -and $TargetProfile -notin @('VPN-Safe','Discord-LAN')
    $engVer = [string](Get-DiagProp $state 'AppVersion' (Get-DiagProp $Context 'AppVersion' 'не определена'))

    if ($TargetProfile -eq $previousProfile) {
        return [pscustomobject]@{
            Outcome          = 'Unchanged'
            Accepted         = $true
            RolledBack       = $false
            Profile          = $TargetProfile
            PreviousProfile  = $previousProfile
            CandidateProfile = $TargetProfile
            Before           = $null
            After            = $null
            Comparison       = $null
            Reason           = 'Этот профиль уже выбран.'
        }
    }

    foreach ($uri in @($TargetUri,$ControlUri)) { if ($uri) { Assert-DiagUri $uri $Context } }
    Test-Profile -Context $Context -Name $TargetProfile -AutoHostlist $ahl

    if ($null -eq $ControlUri -and $null -ne $TargetUri -and -not $FullBatch) {
        $ControlUri = [uri]'https://example.com/'
    }

    $beforeSnapshot = $null
    if ($FullBatch) {
        $beforeSnapshot = Invoke-BatchDiagnostics -Context $Context -ProfileLabel $previousProfile @BatchOptions -CancellationToken $CancellationToken -OnProgress $OnProgress
    } elseif ($null -ne $TargetUri -or $null -ne $ControlUri) {
        $beforeSnapshot = Invoke-TrialProbeSeries -Context $Context -ProfileLabel $previousProfile -EngineVersion $engVer -TargetUri $TargetUri -ControlUri $ControlUri -CancellationToken $CancellationToken
    }

    if ($null -ne $CancellationToken) { $CancellationToken.ThrowIfCancellationRequested() }
    Assert-ActiveNetFixFiles $Context $previousProfile (Get-StateAutoHostlist $state)
    $saved = $state.PSObject.Copy()
    $trialId = [guid]::NewGuid().ToString('N')
    $state.Pending = $TargetProfile
    $state | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $ahl -Force
    $state | Add-Member -NotePropertyName PreviousMode -NotePropertyValue $own.Mode -Force
    $state | Add-Member -NotePropertyName TrialId -NotePropertyValue $trialId -Force
    $state.Phase = 'Switching'
    try { Save-State -Context $Context } catch { $Context.State = $saved; throw }

    $afterSnapshot = $null
    $comparison = $null
    $stopped = $false
    try {
        Set-SvcMode -Context $Context -Name $Context.ServiceName -Mode demand
        Stop-One -Context $Context -Name $Context.ServiceName
        $stopped = $true
        Set-ActiveProfile -Context $Context -Name $TargetProfile -AutoHostlist $ahl
        Set-OwnImage -Context $Context
        Start-OwnSafely -Context $Context -FinalMode demand

        if ($FullBatch) {
            $afterSnapshot = Invoke-BatchDiagnostics -Context $Context -ProfileLabel $TargetProfile @BatchOptions -CancellationToken $CancellationToken -OnProgress $OnProgress
        } elseif ($null -ne $TargetUri -or $null -ne $ControlUri) {
            $afterSnapshot = Invoke-TrialProbeSeries -Context $Context -ProfileLabel $TargetProfile -EngineVersion $engVer -TargetUri $TargetUri -ControlUri $ControlUri -CancellationToken $CancellationToken
        }

        if ($null -ne $CancellationToken) { $CancellationToken.ThrowIfCancellationRequested() }
        if ($null -ne $beforeSnapshot -and $null -ne $afterSnapshot) {
            $comparison = Compare-DiagnosticsRuns -SnapshotA $beforeSnapshot -SnapshotB $afterSnapshot
        }

        $autoRejectReason = ''
        if ($comparison) {
            $failedItems = @($comparison.Items | Where-Object { $_.Verdict -eq 'Отказ' })
            if ($failedItems.Count -gt 0) {
                $autoRejectReason = "Ранее отвечавший ресурс ($($failedItems[0].Target)) перестал отвечать."
            } else {
                $degradedItems = @($comparison.Items | Where-Object { $_.Verdict -eq 'Ухудшение' })
                if ($degradedItems.Count -gt 0) {
                    $autoRejectReason = "Медиана времени ответа для $($degradedItems[0].Target) ухудшилась более чем на 35% и 300 мс."
                }
            }
        }

        if ($autoRejectReason) {
            [void](Rollback-TrialProfileSwitch -Context $Context -Reason $autoRejectReason)
            return [pscustomobject]@{
                Outcome          = 'AutoRolledBack'
                Accepted         = $false
                RolledBack       = $true
                Profile          = $previousProfile
                PreviousProfile  = $previousProfile
                CandidateProfile = $TargetProfile
                Before           = $beforeSnapshot
                After            = $afterSnapshot
                Comparison       = $comparison
                Reason           = $autoRejectReason
            }
        }

        if ($HoldForUserDecision) {
            return [pscustomobject]@{
                Outcome          = 'PendingDecision'
                TrialId          = $trialId
                Accepted         = $false
                RolledBack       = $false
                Profile          = $TargetProfile
                PreviousProfile  = $previousProfile
                CandidateProfile = $TargetProfile
                Before           = $beforeSnapshot
                After            = $afterSnapshot
                Comparison       = $comparison
                Reason           = 'Профиль запущен в пробном режиме. Подтвердите сохранение или выполните откат.'
            }
        }

        $shouldCommit = $true
        $rejectReason = ''
        if ($null -ne $DecisionCallback) {
            $shouldCommit = [bool](& $DecisionCallback $comparison $beforeSnapshot $afterSnapshot)
            if (-not $shouldCommit) { $rejectReason = 'Профиль отклонён пользователем.' }
        } elseif ($AutoAcceptIfBetter) {
            $shouldCommit = $false
            $rejectReason = 'Нет сопоставимых результатов для автоматического подтверждения.'
            if ($comparison -and -not $comparison.Summary.UnpairedCount) {
                $shouldCommit = (($comparison.Summary.ImprovedCount + $comparison.Summary.RecoveredCount) -gt 0)
                if (-not $shouldCommit) { $rejectReason = 'Автопринятие: улучшение показателей не зафиксировано.' }
            }
        }

        if ($shouldCommit) {
            [void](Confirm-TrialProfileSwitch -Context $Context -ExpectedTrialId $trialId)
            return [pscustomobject]@{
                Outcome          = 'Committed'
                Accepted         = $true
                RolledBack       = $false
                Profile          = $TargetProfile
                PreviousProfile  = $previousProfile
                CandidateProfile = $TargetProfile
                Before           = $beforeSnapshot
                After            = $afterSnapshot
                Comparison       = $comparison
                Reason           = 'Профиль успешно применён.'
            }
        } else {
            [void](Rollback-TrialProfileSwitch -Context $Context -Reason $rejectReason)
            return [pscustomobject]@{
                Outcome          = 'RolledBack'
                Accepted         = $false
                RolledBack       = $true
                Profile          = $previousProfile
                PreviousProfile  = $previousProfile
                CandidateProfile = $TargetProfile
                Before           = $beforeSnapshot
                After            = $afterSnapshot
                Comparison       = $comparison
                Reason           = $rejectReason
            }
        }
    } catch {
        $errMsg = $_.Exception.Message
        if (-not $stopped -and (Restore-NetFixUnstoppedService $Context $own $saved)) {
            throw "Проба отменена до остановки службы. Прежний режим сохранён. $errMsg"
        }
        if ($Context.State -and $Context.State.Phase -eq 'Switching') {
            try { [void](Rollback-TrialProfileSwitch -Context $Context -ExpectedTrialId $trialId -Reason $errMsg) }
            catch { throw "Сбой пробы ($errMsg). Откат не завершён: $($_.Exception.Message). Запустите OPTIONS.bat." }
        }
        throw
    }
}
