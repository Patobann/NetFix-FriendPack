#requires -Version 5.1
Set-StrictMode -Version Latest

$script:Utf8 = [Text.UTF8Encoding]::new($false)
$script:Utf8Bom = [Text.UTF8Encoding]::new($true)
$script:NetFixDefaultAppVersion = '2.3.0'
$script:NetFixDefaultResolvers = @(
    'https://dns.google/dns-query',
    'https://cloudflare-dns.com/dns-query',
    'https://dns.quad9.net/dns-query'
)
$script:NetFixDefaultQuestion = 'AAABAAABAAAAAAAAA3d3dwd5b3V0dWJlA2NvbQAAAQAB'
$script:NetFixDefaultFiles = [ordered]@{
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
$script:CurrentNetFixContext = $null

function Test-NetFixIsElevated {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    try {
        return [bool]([Security.Principal.WindowsPrincipal]::new($identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))
    } finally {
        $identity.Dispose()
    }
}

function New-ProductionServiceRunner {
    $scExe = Join-Path ([Environment]::SystemDirectory) 'sc.exe'
    $obj = [pscustomobject]@{
        ScPath = $scExe
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'GetService' -Value {
        param([string]$Name)
        $path = 'HKLM:\SYSTEM\CurrentControlSet\Services\' + $Name
        $ctl = Get-Service -Name $Name -ErrorAction SilentlyContinue
        try {
            if (-not (Test-Path -LiteralPath $path -ErrorAction Stop)) {
                if ($ctl) { throw "Сведения о службе $Name неполные." }
                return $null
            }
            if (-not $ctl) { throw "Не удалось получить состояние $Name. Проверьте доступ к диспетчеру служб Windows. Если служба удаляется, дождитесь завершения удаления." }
            $v = Get-ItemProperty -LiteralPath $path -ErrorAction Stop
            $mode = switch ([int]$v.Start) {
                2 { if (($v.PSObject.Properties.Name -contains 'DelayedAutoStart') -and $v.DelayedAutoStart -eq 1) { 'delayed-auto' } else { 'auto' } }
                3 { 'demand' }
                4 { 'disabled' }
                default { throw "Неизвестный режим $Name." }
            }
            $procId = 0
            try {
                $wmiName = $Name -replace "'", "''"
                $wmi = Get-CimInstance -ClassName Win32_Service -Filter "Name='$wmiName'" -OperationTimeoutSec 5 -ErrorAction Stop
                if ($wmi -and $wmi.ProcessId) { $procId = [int]$wmi.ProcessId }
            } catch { Write-Verbose 'Не удалось получить идентификатор процесса службы.' }
            return [pscustomobject]@{
                Mode           = $mode
                Image          = [string]$v.ImagePath
                Status         = [string]$ctl.Status
                DependentCount = @($ctl.DependentServices).Count
                ProcessId      = $procId
            }
        } finally {
            if ($ctl) { $ctl.Dispose() }
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'CreateService' -Value {
        param([string]$Name, [string]$DisplayName, [string]$BinaryPath, [string]$StartupMode)
        $service = New-Service -Name $Name -DisplayName $DisplayName -BinaryPathName $BinaryPath -StartupType $StartupMode -ErrorAction Stop
        if ($service) { $service.Dispose() }
        $out = & $this.ScPath qc $Name 2>&1
        if ($LASTEXITCODE -ne 0) { throw "sc.exe qc $Name вернул $LASTEXITCODE. $($out -join ' ')" }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'DeleteService' -Value {
        param([string]$Name)
        $out = & $this.ScPath delete $Name 2>&1
        if ($LASTEXITCODE -ne 0) { throw "sc.exe delete $Name вернул $LASTEXITCODE. $($out -join ' ')" }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'StartService' -Value {
        param([string]$Name)
        $ctl = Get-Service -Name $Name -ErrorAction Stop
        try { $ctl.Start() } finally { $ctl.Dispose() }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'StopService' -Value {
        param([string]$Name)
        $ctl = Get-Service -Name $Name -ErrorAction Stop
        try {
            if ($ctl.DependentServices.Count) { throw "Есть зависимые службы: $Name." }
            $ctl.Stop()
        } finally { $ctl.Dispose() }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'SetStartMode' -Value {
        param([string]$Name, [string]$Mode)
        $out = & $this.ScPath config $Name start= $Mode 2>&1
        if ($LASTEXITCODE -ne 0) { throw "sc.exe config $Name start= $Mode вернул $LASTEXITCODE. $($out -join ' ')" }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'SetImagePath' -Value {
        param([string]$Name, [string]$BinaryPath)
        $wmiName = $Name -replace "'", "''"
        $svcObj = Get-CimInstance -ClassName Win32_Service -Filter "Name='$wmiName'" -ErrorAction Stop
        if (-not $svcObj) { throw "Собственная служба $Name не найдена в WMI." }
        $res = Invoke-CimMethod -InputObject $svcObj -MethodName Change -Arguments @{ PathName = $BinaryPath } -ErrorAction Stop
        if (-not $res -or [int]$res.ReturnValue -ne 0) {
            $rc = if ($res) { $res.ReturnValue } else { 'null' }
            throw "Не удалось обновить команду запуска службы $Name (Win32_Service.Change код $rc)."
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'GetWinDivertInfo' -Value {
        $regPath = 'HKLM:\SYSTEM\CurrentControlSet\Services\WinDivert'
        $hasReg = Test-Path -LiteralPath $regPath
        $ctl = Get-Service -Name 'WinDivert' -ErrorAction SilentlyContinue
        try {
            if (-not $hasReg -and -not $ctl) { return $null }
            $status = if ($ctl) { [string]$ctl.Status } else { 'Unknown' }
            $img = ''; $delFlag = $false
            if ($hasReg) {
                $prop = Get-ItemProperty -LiteralPath $regPath -ErrorAction SilentlyContinue
                if ($prop) {
                    if ($prop.PSObject.Properties.Name -contains 'ImagePath') { $img = [string]$prop.ImagePath }
                    if ($prop.PSObject.Properties.Name -contains 'DeleteFlag') { $delFlag = ([int]$prop.DeleteFlag -eq 1) }
                }
            }
            $fp = $img.Trim().Trim('"')
            if ($fp.StartsWith('\??\', [StringComparison]::Ordinal)) { $fp = $fp.Substring(4) }
            return [pscustomobject]@{
                Status     = $status
                ImagePath  = $img
                FilePath   = $fp
                DeleteFlag = $delFlag
            }
        } finally {
            if ($ctl) { $ctl.Dispose() }
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'ResetOwnedWinDivert' -Value {
        param([string]$EngineRoot, $State)
        $active = @(Get-Process -Name 'winws', 'winws2', 'goodbyedpi' -ErrorAction SilentlyContinue)
        if ($active.Count) { return }
        $wd = $this.GetWinDivertInfo()
        if (-not $wd -or -not (Test-OwnedWinDivertPath -FilePath $wd.FilePath -EngineRoot $EngineRoot -State $State)) { return }
        if ($wd.Status -eq 'Running') {
            $null = & $this.ScPath stop WinDivert 2>&1
            $clock = [Diagnostics.Stopwatch]::StartNew()
            do {
                Start-Sleep -Milliseconds 250
                $wd = $this.GetWinDivertInfo()
            } while ($wd -and $wd.Status -ne 'Stopped' -and $clock.Elapsed.TotalSeconds -lt 5)
        }
        $wd = $this.GetWinDivertInfo()
        if ($wd -and $wd.Status -eq 'Stopped' -and -not $wd.DeleteFlag -and
            (Test-OwnedWinDivertPath -FilePath $wd.FilePath -EngineRoot $EngineRoot -State $State)) {
            $null = & $this.ScPath delete WinDivert 2>&1
            $clock = [Diagnostics.Stopwatch]::StartNew()
            do {
                Start-Sleep -Milliseconds 250
                $wd = $this.GetWinDivertInfo()
            } while ($wd -and $clock.Elapsed.TotalSeconds -lt 3)
        }
        $wd = $this.GetWinDivertInfo()
        if (-not $wd) {
            Say 'Драйвер WinDivert выгружен для запуска из актуальной папки.' OK
        } else {
            Say "Драйвер WinDivert пока остался загружен ($($wd.Status), $($wd.FilePath)); путь обновится после перезагрузки." WARN
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'GetConflictingProcesses' -Value {
        param([int[]]$ExceptPids)
        if (-not $ExceptPids) { $ExceptPids = @() }
        return @(Get-Process -Name 'winws', 'winws2', 'goodbyedpi' -ErrorAction SilentlyContinue | Where-Object { $_.Id -notin $ExceptPids })
    }

    return $obj
}

function New-ProductionPolicyStore {
    $obj = [pscustomobject]@{}

    $obj | Add-Member -MemberType ScriptMethod -Name 'IsDomainJoined' -Value {
        return [bool](Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).PartOfDomain
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'HasAnyForeignPolicy' -Value {
        param([string]$Browser)
        $name = if ($Browser -eq 'Chrome') { 'Google\Chrome' } else { 'Mozilla\Firefox' }
        foreach ($h in 'HKLM:', 'HKCU:') {
            if (Test-Path -LiteralPath "$h\SOFTWARE\Policies\$name") { return $true }
        }
        if ($Browser -eq 'Firefox') {
            $folder = 'Mozilla Firefox\firefox.exe'
            $installed = @(@($env:ProgramFiles, [Environment]::GetEnvironmentVariable('ProgramFiles(x86)'), $env:LOCALAPPDATA) | Where-Object { $_ } | ForEach-Object { Join-Path $_ $folder } | Where-Object { [IO.File]::Exists($_) })
            foreach ($file in $installed) {
                if ([IO.File]::Exists((Join-Path ([IO.Path]::GetDirectoryName($file)) 'distribution\policies.json'))) {
                    return $true
                }
            }
        }
        return $false
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'GetInstalledBrowserVersions' -Value {
        param([string]$Browser)
        $folder = if ($Browser -eq 'Chrome') { 'Google\Chrome\Application\chrome.exe' } else { 'Mozilla Firefox\firefox.exe' }
        $installed = @(@($env:ProgramFiles, [Environment]::GetEnvironmentVariable('ProgramFiles(x86)'), $env:LOCALAPPDATA) | Where-Object { $_ } | ForEach-Object { Join-Path $_ $folder } | Where-Object { [IO.File]::Exists($_) })
        $versions = [Collections.Generic.List[int]]::new()
        foreach ($file in $installed) {
            $versions.Add([int][Diagnostics.FileVersionInfo]::GetVersionInfo($file).FileMajorPart)
        }
        return [int[]]$versions.ToArray()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'ReadValue' -Value {
        param([string]$Browser, [string]$Name)
        $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey((Get-PolicyPath $Browser))
        if (-not $k) { return $null }
        try {
            if ($k.GetValueNames() -contains $Name) {
                return [pscustomobject]@{
                    Kind  = $k.GetValueKind($Name).ToString()
                    Value = $k.GetValue($Name)
                }
            }
            return $null
        } finally {
            $k.Dispose()
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'WriteValue' -Value {
        param([string]$Browser, [string]$Name, [string]$Kind, $Value)
        $k = [Microsoft.Win32.Registry]::LocalMachine.CreateSubKey((Get-PolicyPath $Browser))
        try {
            if ($k.GetValueNames() -contains $Name) { throw 'Конфликт настроек; существующее значение не менялось.' }
            $k.SetValue($Name, $Value, [Microsoft.Win32.RegistryValueKind]$Kind)
        } finally {
            $k.Dispose()
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'DeleteValue' -Value {
        param([string]$Browser, [string]$Name)
        $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey((Get-PolicyPath $Browser), $true)
        if (-not $k) { return }
        try {
            if ($k.GetValueNames() -contains $Name) {
                $k.DeleteValue($Name)
            }
        } finally {
            $k.Dispose()
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'DeleteKeyIfEmpty' -Value {
        param([string]$Browser)
        $paths = @(Get-PolicyPath $Browser)
        if ($Browser -eq 'Firefox') { $paths += 'SOFTWARE\Policies\Mozilla\Firefox' }
        foreach ($path in $paths) {
            $k = [Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($path)
            if (-not $k) { continue }
            $empty = $false
            try { $empty = ($k.ValueCount -eq 0 -and $k.SubKeyCount -eq 0) } finally { $k.Dispose() }
            if ($empty) { [Microsoft.Win32.Registry]::LocalMachine.DeleteSubKey($path, $false) }
        }
    }

    return $obj
}

function Format-NetFixProxyAddress {
    param([string]$Address)
    if (-not $Address) { return '' }
    # В ProxyServer и переменных окружения встречаются user:password@host и URL с ключами.
    if ($Address -match '^(?:[a-z][a-z0-9+.-]*://)?(?:[a-z0-9_.-]+|\[[0-9a-f:]+\])(?::\d{1,5})?/?\z') { return $Address }
    return '[адрес скрыт]'
}

function New-ProductionProxyProvider {
    $obj = [pscustomobject]@{}
    $obj | Add-Member -MemberType ScriptMethod -Name 'GetActiveProxy' -Value {
        $pe = $false
        $ps = ''
        $po = ''
        $unavailable = $false
        try {
            $regPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
            if (Test-Path -LiteralPath $regPath -ErrorAction Stop) {
                $props = Get-ItemProperty -LiteralPath $regPath -ErrorAction Stop
                if ($props) {
                    if ($props.PSObject.Properties.Name -contains 'ProxyEnable') { $pe = ([int]$props.ProxyEnable -ne 0) }
                    if ($props.PSObject.Properties.Name -contains 'ProxyServer' -and $null -ne $props.ProxyServer) { $ps = [string]$props.ProxyServer }
                    if ($props.PSObject.Properties.Name -contains 'ProxyOverride' -and $null -ne $props.ProxyOverride) { $po = [string]$props.ProxyOverride }
                }
            }
        } catch { $unavailable = $true }
        $envHttp = [string]([Environment]::GetEnvironmentVariable('HTTP_PROXY'))
        $envHttps = [string]([Environment]::GetEnvironmentVariable('HTTPS_PROXY'))
        $ps = Format-NetFixProxyAddress $ps
        $envHttp = Format-NetFixProxyAddress $envHttp
        $envHttps = Format-NetFixProxyAddress $envHttps
        $disp = if ($unavailable) {
            'Системные настройки прокси недоступны'
        } elseif ($pe -and $ps) {
            "ProxyEnable=1 ($ps)"
        } elseif ($envHttp -or $envHttps) {
            $eVal = if ($envHttps) { $envHttps } else { $envHttp }
            "ENV proxy ($eVal)"
        } else {
            'ProxyEnable=0 (прямое подключение)'
        }
        return [pscustomobject]@{
            Unavailable   = $unavailable
            ProxyEnable   = $pe
            ProxyServer   = $ps
            ProxyOverride = if ($po) { '[список скрыт]' } else { '' }
            EnvHttpProxy  = $envHttp
            EnvHttpsProxy = $envHttps
            DisplayText   = $disp
        }
    }
    return $obj
}

function New-ProductionDryRunRunner {
    $obj = [pscustomobject]@{}
    $obj | Add-Member -MemberType ScriptMethod -Name 'TestArgs' -Value {
        param([string]$Winws2Exe, [string]$ArgsFilePath, [string]$WorkingDir)
        $proc = $null
        try {
            $si = [Diagnostics.ProcessStartInfo]::new()
            $si.FileName = $Winws2Exe
            $si.Arguments = '@"' + $ArgsFilePath + '"'
            $si.WorkingDirectory = $WorkingDir
            $si.UseShellExecute = $false
            $si.RedirectStandardOutput = $true
            $si.RedirectStandardError = $true
            $si.CreateNoWindow = $true
            $proc = [Diagnostics.Process]::Start($si)
            $outTask = $proc.StandardOutput.ReadToEndAsync()
            $errTask = $proc.StandardError.ReadToEndAsync()
            if (-not $proc.WaitForExit(20000)) {
                if (-not $proc.HasExited) { $proc.Kill(); [void]$proc.WaitForExit(2000) }
                return [pscustomobject]@{ ExitCode = -1; StdOut = ''; StdErr = 'TIMEOUT (20s)' }
            }
            if (-not [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($outTask, $errTask), 2000)) {
                return [pscustomobject]@{ ExitCode = -1; StdOut = ''; StdErr = 'Не удалось дочитать вывод проверки профиля за 2 с.' }
            }
            $stdout = $outTask.GetAwaiter().GetResult()
            $stderr = $errTask.GetAwaiter().GetResult()
            return [pscustomobject]@{
                ExitCode = [int]$proc.ExitCode
                StdOut   = [string]$stdout
                StdErr   = [string]$stderr
            }
        } finally {
            if ($proc) { $proc.Dispose() }
        }
    }
    return $obj
}

function New-ProductionEndpointConfig {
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

function New-ProductionSignatureVerifier {
    $obj = [pscustomobject]@{}
    $obj | Add-Member -MemberType ScriptMethod -Name 'Verify' -Value {
        param([string]$FilePath)
        $sig = Get-AuthenticodeSignature -LiteralPath $FilePath -ErrorAction Stop
        return [pscustomobject]@{
            Status = [string]$sig.Status
            Valid  = ($sig.Status -eq 'Valid')
            Signer = if ($sig.SignerCertificate) { [string]$sig.SignerCertificate.Subject } else { '' }
        }
    }
    return $obj
}

function New-NetFixContext {
    [CmdletBinding()]
    param(
        [string]$BaseDir = '',
        [string]$InstallDir = '',
        [string]$EngineRoot = '',
        [string]$ServiceName = 'NetFixFriendPack2',
        [string]$LegacyServiceName = 'zapret',
        [switch]$IsSandbox,
        [psobject]$ServiceRunner = $null,
        [psobject]$PolicyStore = $null,
        [psobject]$ProxyProvider = $null,
        [psobject]$DryRunRunner = $null,
        [psobject]$HttpClientFactory = $null,
        [psobject]$EndpointConfig = $null,
        [psobject]$SignatureVerifier = $null,
        [scriptblock]$LogSink = $null,
        [scriptblock]$InteractivePrompter = $null,
        [string]$AppVersion = '',
        [System.Collections.IDictionary]$Files = $null,
        [string[]]$Resolvers = $null
    )

    if (-not $BaseDir) {
        $BaseDir = Split-Path -Parent $PSScriptRoot
    }
    if (-not $InstallDir) {
        $InstallDir = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'NetFix FriendPack 2'
    }
    if (-not $EngineRoot) {
        $EngineRoot = $InstallDir
    }
    if (-not $AppVersion) {
        $AppVersion = $script:NetFixDefaultAppVersion
    }
    if (-not $Files) {
        $Files = $script:NetFixDefaultFiles
    }
    if (-not $Resolvers -or $Resolvers.Count -eq 0) {
        $Resolvers = @($script:NetFixDefaultResolvers)
    }

    if (-not $ServiceRunner) { $ServiceRunner = New-ProductionServiceRunner }
    if (-not $PolicyStore) { $PolicyStore = New-ProductionPolicyStore }
    if (-not $ProxyProvider) { $ProxyProvider = New-ProductionProxyProvider }
    if (-not $DryRunRunner) { $DryRunRunner = New-ProductionDryRunRunner }
    if (-not $EndpointConfig) { $EndpointConfig = New-ProductionEndpointConfig }
    if (-not $SignatureVerifier) { $SignatureVerifier = New-ProductionSignatureVerifier }

    $ctx = [pscustomobject]@{
        BaseDir             = $BaseDir
        InstallDir          = $InstallDir
        EngineRoot          = $EngineRoot
        DefaultEngineRoot   = $EngineRoot
        StatePath           = (Join-Path $InstallDir 'state.json')
        ServiceName         = $ServiceName
        LegacyServiceName   = $LegacyServiceName
        IsSandbox           = [bool]$IsSandbox
        ServiceRunner       = $ServiceRunner
        PolicyStore         = $PolicyStore
        ProxyProvider       = $ProxyProvider
        DryRunRunner        = $DryRunRunner
        HttpClientFactory   = $HttpClientFactory
        EndpointConfig      = $EndpointConfig
        SignatureVerifier   = $SignatureVerifier
        LogSink             = $LogSink
        InteractivePrompter = $InteractivePrompter
        AppVersion          = $AppVersion
        Files               = $Files
        Profiles            = @()
        Resolvers           = @($Resolvers)
        Question            = $script:NetFixDefaultQuestion
        State               = $null
        Offline             = $false
        UpdateCancelled     = $false
        RunDir              = $null
        LogFile             = $null
        LogWarningPath      = ''
        PendingUpdateExec   = $null
        TrialGoal           = $null
        SyncBase            = ''
        DiagnosticsHistory  = [Collections.Generic.List[object]]::new()
    }
    $ctx.Profiles = @(Get-AvailableProfiles -Context $ctx)
    return $ctx
}

function Set-NetFixContext {
    param([Parameter(Mandatory = $true)][psobject]$Context)
    $script:CurrentNetFixContext = $Context
    return $Context
}

function Get-NetFixContext {
    if ($null -eq $script:CurrentNetFixContext) {
        $script:CurrentNetFixContext = New-NetFixContext
    }
    return $script:CurrentNetFixContext
}

function Get-DefaultNetFixContext {
    return (Get-NetFixContext)
}

function Resolve-NetFixContext {
    param([psobject]$Context = $null)
    if ($null -ne $Context) { return $Context }
    return (Get-NetFixContext)
}

function Write-NetFixLog {
    param(
        [string]$Line,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ($ctx.LogSink) {
        try { [void](& $ctx.LogSink $Line) }
        catch { if (-not $ctx.IsSandbox) { Write-Host $Line } }
    }
    if (-not $ctx.LogFile) { return }
    try {
        # StreamWriter добавляет BOM только в пустой файл. Не обнуляем журнал при гонке первого запуска.
        [IO.File]::AppendAllText($ctx.LogFile, ($Line + [Environment]::NewLine), $script:Utf8Bom)
        if ($ctx.PSObject.Properties['LogWarningPath']) { $ctx.LogWarningPath = '' }
    } catch {
        if ($ctx.PSObject.Properties['LogWarningPath']) {
            if ($ctx.LogWarningPath -eq $ctx.LogFile) { return }
            $ctx.LogWarningPath = $ctx.LogFile
        }
        $notice = '[WARN] Не удалось записать журнал. Сообщения остаются в окне до его закрытия.'
        if ($ctx.LogSink) {
            try { [void](& $ctx.LogSink $notice); return }
            catch { if ($ctx.IsSandbox) { return } }
        }
        if (-not $ctx.IsSandbox) { Write-Host $notice -ForegroundColor Yellow }
    }
}

function Say {
    param(
        [string]$Text,
        [string]$Kind = 'INFO',
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.LogSink) {
        $color = switch ($Kind) { 'OK' { 'Green' } 'FAIL' { 'Red' } 'WARN' { 'Yellow' } default { 'Cyan' } }
        Write-Host "[$Kind] $Text" -ForegroundColor $color
    }
    Write-NetFixLog -Line ((Get-Date -Format s) + ' [' + $Kind + '] ' + $Text) -Context $ctx
}

function New-NetFixDialogPrompter {
    Add-Type -AssemblyName PresentationFramework
    return {
        param($kind,$message)
        if ($kind -ne 'Ask') { return $false }
        $reply = [Windows.MessageBox]::Show($message,'NetFix FriendPack',
            [Windows.MessageBoxButton]::YesNo,[Windows.MessageBoxImage]::Question,[Windows.MessageBoxResult]::No)
        return ($reply -eq [Windows.MessageBoxResult]::Yes)
    }
}

function Ask {
    param(
        [string]$Text,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ($ctx.InteractivePrompter) {
        $ans = & $ctx.InteractivePrompter 'Ask' $Text
        if ($ans -is [bool]) { return $ans }
        return ($null -ne $ans -and ([string]$ans).Trim() -match '^(y|yes|д|да|true|1)$')
    }
    $reply = Read-Host ($Text + ' [Y/Д = да, Enter = нет]')
    return ($null -ne $reply -and $reply.Trim() -match '^(y|yes|д|да)$')
}

function Assert-PlainPath {
    param([string]$Path)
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

function Get-FileSha256 {
    param([string]$Path)
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash.ToLowerInvariant()
}

function File-Hash {
    param([string]$Path)
    return (Get-FileSha256 -Path $Path)
}

function Test-NetFixFileHash {
    param([string]$Path, [string]$Expected)
    if (-not [IO.File]::Exists($Path)) {
        throw "Нет файла $Path. Распакуйте весь архив. Проверьте уведомления защиты Windows."
    }
    if ((Get-FileSha256 $Path) -ine $Expected) {
        throw "Контрольная сумма не совпала: $Path"
    }
}

function Check-File {
    param([string]$Path, [string]$Expected)
    Test-NetFixFileHash -Path $Path -Expected $Expected
}

function Assert-NetFixRelativePath {
    param([string]$Path)
    if (-not $Path -or $Path -match '[\x00-\x1f<>:"/|?*]') { throw "Недопустимый путь: $Path" }
    foreach ($part in $Path.Split('\')) {
        if (-not $part -or $part -match '[ .]$|^(?:con|prn|aux|nul|com[1-9¹²³]|lpt[1-9¹²³])(?:\s*\.|$)') {
            throw "Недопустимое имя файла в пути: $Path"
        }
    }
}

function Get-NetFixShellFiles {
    return @(
        'START.bat', 'GUI.bat', 'INSTALL.bat', 'CHECK.bat', 'OPTIONS.bat', 'UPDATE.bat', 'UNDO.bat',
        'README.txt', 'LICENSE.txt', 'UPDATE-REPO.txt', 'PILOT-RU.md',
        'scripts\NetFix.ps1', 'scripts\NetFix.Core.ps1', 'scripts\NetFix.Diagnostics.ps1',
        'scripts\NetFix.Updater.ps1', 'scripts\NetFix.Gui.ps1'
    )
}

function Enter-NetFixConfiguration {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $name = if ($ctx.IsSandbox) { 'Local\NetFixFriendPack2_TestConfiguration' } else { 'Global\NetFixFriendPack2_Configuration' }
    $gate = [Threading.Mutex]::new($false, $name)
    $held = $false
    try {
        try { $held = $gate.WaitOne(0) } catch [Threading.AbandonedMutexException] { $held = $true }
        if (-not $held) { throw 'Сейчас уже выполняется операция NetFix. Дождитесь окончания.' }
        Assert-PlainPath $ctx.InstallDir
        if ([IO.Directory]::Exists($ctx.InstallDir)) { [void](Test-NetFixProtectedDir -Path $ctx.InstallDir -Context $ctx) }
        [void](Read-State -Context $ctx)
        return $gate
    } catch {
        if ($held) { $gate.ReleaseMutex() }
        $gate.Dispose()
        throw
    }
}

function Exit-NetFixConfiguration {
    param([Threading.Mutex]$Gate)
    if ($Gate) {
        try { $Gate.ReleaseMutex() } finally { $Gate.Dispose() }
    }
}

function Write-NetFixBytes {
    param([string]$Path, [byte[]]$Bytes, [switch]$KeepPrevious)
    Assert-PlainPath $Path
    if ($KeepPrevious) { Assert-PlainPath ($Path + '.prev') }
    $dir = [IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($Path))
    [void][IO.Directory]::CreateDirectory($dir)
    $tmp = Join-Path $dir ([guid]::NewGuid().ToString('N') + '.tmp')
    try {
        $fs = [IO.File]::Open($tmp, 'CreateNew', 'Write', 'None')
        try { $fs.Write($Bytes, 0, $Bytes.Length); $fs.Flush($true) } finally { $fs.Dispose() }
        if ([IO.File]::Exists($Path)) {
            if ($KeepPrevious) { [IO.File]::Replace($tmp, $Path, ($Path + '.prev'), $true) }
            else { [IO.File]::Replace($tmp, $Path, [NullString]::Value, $true) }
        } else {
            [IO.File]::Move($tmp, $Path)
        }
    } finally {
        if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
    }
}

function Write-Atomic {
    param([string]$Path, [string]$Content)
    Write-NetFixBytes -Path $Path -Bytes $script:Utf8.GetBytes($Content) -KeepPrevious
}

function Test-NetFixProtectedDir {
    param(
        [string]$Path,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $p = [IO.Path]::GetFullPath($Path)
    if ($p -notmatch '^[a-zA-Z]:\\' -or $p.TrimEnd('\') -eq [IO.Path]::GetPathRoot($p).TrimEnd('\') -or -not [IO.Directory]::Exists($p)) {
        throw 'Выберите уже существующий защищённый каталог, не корень диска.'
    }
    Assert-PlainPath $p
    if ($ctx.IsSandbox) {
        return $p
    }
    $drive = [IO.DriveInfo]::new([IO.Path]::GetPathRoot($p))
    if ($drive.DriveType -ne 'Fixed' -or $drive.DriveFormat -ne 'NTFS') {
        throw 'Для службы нужен локальный несъёмный диск NTFS.'
    }
    $trusted = @('S-1-5-18', 'S-1-5-32-544', 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
    $rights = [Security.AccessControl.FileSystemRights]
    $take = [int]($rights::ChangePermissions -bor $rights::TakeOwnership -bor $rights::Delete -bor $rights::DeleteSubdirectoriesAndFiles)
    $write = [int]($rights::WriteData -bor $rights::AppendData -bor $rights::WriteAttributes -bor $rights::WriteExtendedAttributes)
    $dir = $p; $first = $true
    while ($dir) {
        $acl = Get-Acl -LiteralPath $dir
        if ($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -notin $trusted) {
            throw "Владелец каталога не системный: $dir. Такое расположение небезопасно для службы."
        }
        $mask = $take; if ($first) { $mask = $mask -bor $write }
        foreach ($ace in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
            if ($ace.AccessControlType -ne 'Allow' -or $ace.IdentityReference.Value -in $trusted) { continue }
            if (($ace.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0) {
                if (-not $first) { continue }
                if ($ace.IdentityReference.Value -eq 'S-1-3-0') { continue }
            }
            if (([int]$ace.FileSystemRights -band $mask) -ne 0) {
                throw "Обычные пользователи могут менять содержимое или путь службы: $dir. Выберите защищённый каталог."
            }
        }
        $first = $false; $dir = [IO.Path]::GetDirectoryName($dir)
    }
    return $p
}

function Get-NetFixLegacyDirectPair {
    param($Context, [string]$RunDir)
    if (-not $RunDir -or -not $Context -or -not $Context.State -or
        -not $Context.State.PSObject.Properties['AppVersion'] -or $Context.State.AppVersion -cne '2.1.6' -or
        [IO.Path]::GetFileName($RunDir) -cne $Context.State.Id) { return }
    # Исключительно для активного снимка известного пилота 2.1.6. Новые копии проверяются штатно.
    $pair = [ordered]@{}
    foreach ($rel in @('lists\managed-direct.txt','lists\managed-direct-ip.txt')) {
        $path = Join-Path $RunDir $rel
        Assert-PlainPath $path
        if (-not [IO.File]::Exists($path) -or (Get-Item -LiteralPath $path).Length -gt 64KB) { return }
        $pair[$rel] = Get-FileSha256 $path
    }
    $id = Get-NetFixBytesHash ([Text.Encoding]::ASCII.GetBytes($pair.Values -join '|'))
    if ($id -ceq '40626ccc800b87a3af385972058017ce68cda21b3c0e1087768d8ecfae7e5c33') { return $pair }
}

function Merge-NetFixLegacyExclusionList {
    param([string]$Source, [string]$PublicRoot, $Hashes, $Lists)
    # Переносим только дополнительные записи. Личные адреса остаются локальными.
    $utf8 = [Text.UTF8Encoding]::new($false,$true)
    foreach ($rel in $Hashes.Keys) {
        $old = Join-Path $Source $rel
        $public = Join-Path $PublicRoot $rel
        $name = if ($rel -like '*-ip.txt') { 'ipset-exclude-user.txt' } else { 'list-exclude-user.txt' }
        Assert-PlainPath $old
        Assert-PlainPath $public
        $original = [IO.File]::ReadAllBytes($old)
        if ((Get-NetFixBytesHash $original) -cne $Hashes[$rel]) { throw 'Списки исключений изменились. Повторите проверку.' }
        Test-NetFixFileHash $public $script:NetFixDefaultFiles[$rel]
        $text = $utf8.GetString($Lists[$name])
        $known = @{}
        foreach ($line in @([IO.File]::ReadAllLines($public,$utf8)) + @($text -split '\r?\n')) {
            $value = ($line.TrimStart([char]0xFEFF) -replace '#.*$','').Trim()
            if ($value) { $known[$value] = $true }
        }
        foreach ($line in ($utf8.GetString($original).TrimStart([char]0xFEFF) -split '\r?\n')) {
            $value = ($line -replace '#.*$','').Trim()
            if (-not $value -or $known.ContainsKey($value)) { continue }
            Assert-NetFixListLine $name $value
            if ($text -and -not $text.EndsWith("`n")) { $text += "`r`n" }
            $text += "$value`r`n"
            $known[$value] = $true
        }
        $Lists[$name] = $utf8.GetBytes($text)
        Assert-NetFixBackupList $name $Lists[$name]
    }
}

function Get-RunFileManifest {
    param(
        [psobject]$Context = $null,
        [string]$RunDir = ''
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $RunDir) { $RunDir = [string]$ctx.RunDir }
    if ($RunDir) {
        $manifestPath = Join-Path $RunDir 'engine-manifest.json'
        if ([IO.File]::Exists($manifestPath)) {
            Assert-PlainPath $manifestPath
            $raw = [IO.File]::ReadAllText($manifestPath, $script:Utf8) | ConvertFrom-Json -ErrorAction Stop
            $srcObj = $raw
            if ($raw -and ($raw.PSObject.Properties.Name -contains 'Files') -and $raw.Files -is [psobject]) {
                $srcObj = $raw.Files
            }
            $map = [ordered]@{}
            if ($null -eq $srcObj) { throw "Пустой манифест: $manifestPath" }
            foreach ($prop in $srcObj.PSObject.Properties) {
                if ($prop.Name -in @('Format', 'Source', 'Version', 'Created')) { continue }
                $key = $prop.Name.Replace('/', '\')
                Assert-NetFixRelativePath $key
                if ($prop.Value -isnot [string] -or $map.Contains($key) -or $key -notmatch '^(bin|lists|lua|profiles)\\' -or
                    [string]$prop.Value -notmatch '^[a-f0-9]{64}$') {
                    throw "Ошибочная запись в манифесте движка: $key"
                }
                $map[$key] = ([string]$prop.Value).ToLowerInvariant()
            }
            foreach ($key in @('bin\winws2.exe', 'bin\cygwin1.dll', 'bin\WinDivert.dll', 'bin\WinDivert64.sys',
                'bin\ACTIVE_DISCORD_UDP.bin','lists\list-custom-user.txt','lists\list-general-user.txt',
                'lists\list-exclude-user.txt','lists\ipset-exclude-user.txt')) {
                if (-not $map.Contains($key)) { throw "В манифесте движка отсутствует $key." }
            }
            return $map
        }
    }
    # Для прежнего снимка без своего манифеста учитываем известный состав пилотов.
    # Хеши с диска в качестве эталона не принимаем.
    $version = ''
    if ($RunDir -and $ctx.State -and $ctx.State.PSObject.Properties['AppVersion'] -and
        [IO.Path]::GetFileName($RunDir) -ceq $ctx.State.Id) { $version = $ctx.State.AppVersion }
    $copy = [ordered]@{}
    foreach ($k in $ctx.Files.Keys) {
        if ($version -eq '2.1.3' -and $k -in @('profiles\VPN-Safe.conf','lists\managed-direct.txt',
            'lists\managed-web.txt','lists\managed-direct-ip.txt')) { continue }
        if ($k -eq 'profiles\Discord-LAN.conf') {
            if ($version -in @('2.1.3','2.1.4')) { continue }
            $copy[$k] = Get-NetFixDiscordProfileHash $ctx $RunDir
            continue
        }
        $copy[$k] = ([string]$ctx.Files[$k]).ToLowerInvariant()
    }
    if ($version -eq '2.1.6') {
        $legacy = Get-NetFixLegacyDirectPair $ctx $RunDir
        if ($legacy) { foreach ($key in $legacy.Keys) { $copy[$key] = $legacy[$key] } }
    }
    return $copy
}

function Get-AvailableProfiles {
    param(
        [psobject]$Context = $null,
        [string]$RunDir = ''
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $RunDir) { $RunDir = [string]$ctx.RunDir }
    $names = [Collections.Generic.List[string]]::new()
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)

    $profDir = ''
    if ($RunDir -and [IO.Directory]::Exists((Join-Path $RunDir 'profiles'))) {
        $profDir = Join-Path $RunDir 'profiles'
    } elseif ($RunDir -and [IO.File]::Exists((Join-Path $RunDir 'engine-manifest.json'))) {
        $man = Get-RunFileManifest -Context $ctx -RunDir $RunDir
        foreach ($k in $man.Keys) {
            if ($k -like 'profiles\*.conf') {
                $n = [IO.Path]::GetFileNameWithoutExtension($k)
                if ($seen.Add($n)) { $names.Add($n) }
            }
        }
    } elseif ($ctx.BaseDir -and [IO.Directory]::Exists((Join-Path $ctx.BaseDir 'payload\profiles'))) {
        $profDir = Join-Path $ctx.BaseDir 'payload\profiles'
    }

    if ($profDir) {
        foreach ($f in (Get-ChildItem -LiteralPath $profDir -Filter '*.conf' -File -ErrorAction SilentlyContinue)) {
            $n = [IO.Path]::GetFileNameWithoutExtension($f.Name)
            if ($seen.Add($n)) { $names.Add($n) }
        }
    } elseif ($names.Count -eq 0 -and $ctx.Files) {
        foreach ($k in $ctx.Files.Keys) {
            if ($k -like 'profiles\*.conf') {
                $n = [IO.Path]::GetFileNameWithoutExtension($k)
                if ($seen.Add($n)) { $names.Add($n) }
            }
        }
    }

    $priority = @('Hybrid', 'ALT2', 'General')
    $ordered = [Collections.Generic.List[string]]::new()
    foreach ($p in $priority) {
        $match = @($names | Where-Object { $_ -ieq $p })
        if ($match.Count -gt 0) { $ordered.Add($match[0]) }
    }
    $rest = @($names | Where-Object { $n = $_; -not ($priority | Where-Object { $_ -ieq $n }) } | Sort-Object)
    foreach ($r in $rest) { $ordered.Add($r) }
    return $ordered.ToArray()
}

function Use-Run {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ($Id -cnotmatch '^[a-f0-9]{32}$') { throw 'Неверный идентификатор снимка.' }
    $ctx.RunDir = Join-Path (Join-Path $ctx.EngineRoot 'runs') $Id
    Assert-PlainPath $ctx.RunDir
    $ctx.Profiles = @(Get-AvailableProfiles -Context $ctx -RunDir $ctx.RunDir)
    return $ctx.RunDir
}

function Read-State {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $ctx.State = $null
    $ctx.RunDir = $null
    $ctx.LogFile = $null
    $ctx.EngineRoot = $ctx.DefaultEngineRoot
    $ctx.Profiles = @(Get-AvailableProfiles -Context $ctx)
    Assert-PlainPath $ctx.StatePath
    if (-not [IO.File]::Exists($ctx.StatePath)) { return $null }
    try { $s = [IO.File]::ReadAllText($ctx.StatePath, $script:Utf8) | ConvertFrom-Json -ErrorAction Stop }
    catch { throw 'Не удалось прочитать state.json. Сохраните его и state.json.prev. Изменения не начаты.' }
    foreach ($key in @('Format','Phase','Id','Profile','Previous','Policies','Pending','LegacyTouched')) {
        if (-not $s -or -not $s.PSObject.Properties[$key]) { throw "В state.json нет поля $key. Сохраните state.json и state.json.prev." }
    }
    $validPhases = @('Prepared', 'Installing', 'TrialInstall', 'CommittingInstall', 'Active', 'Switching', 'Updating', 'Restoring', 'Restored')
    if ($s.Format -isnot [string] -or $s.Format -ne 'NetFix-2.1' -or
        $s.Phase -isnot [string] -or $s.Phase -notin $validPhases -or
        $s.Pending -isnot [string] -or $s.Policies -isnot [array] -or
        ($s.PSObject.Properties['PendingAutoHostlist'] -and $null -ne $s.PendingAutoHostlist -and $s.PendingAutoHostlist -isnot [bool]) -or
        ($s.PSObject.Properties['PreviousMode'] -and $s.PreviousMode -notin @('auto','demand')) -or
        $s.Id -isnot [string] -or $s.Id -cnotmatch '^[a-f0-9]{32}\z' -or
        $s.LegacyTouched -isnot [bool] -or $s.Profile -isnot [string] -or
        ($s.PSObject.Properties['AutoHostlist'] -and $s.AutoHostlist -isnot [bool]) -or
        ($s.PSObject.Properties['WebLists'] -and $s.WebLists -isnot [bool]) -or
        ($s.PSObject.Properties['AppVersion'] -and ($s.AppVersion -isnot [string] -or $s.AppVersion -notmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}\z'))) {
        throw 'Неизвестный формат state.json. Сохраните папку и state.json.prev. Действия остановлены.'
    }
    foreach ($key in @('PendingRunId', 'CompatBackupId')) {
        if ($s.PSObject.Properties[$key] -and $s.$key -and
            ($s.$key -isnot [string] -or $s.$key -cnotmatch '^[a-f0-9]{32}\z' -or $s.$key -eq $s.Id)) {
            throw "Неверный идентификатор $key в state.json."
        }
    }
    if ($s.PSObject.Properties['PendingRunId'] -and $s.PendingRunId -and
        ($s.Phase -notin @('Updating','Restoring') -or
        ($s.PSObject.Properties['CompatBackupId'] -and $s.PendingRunId -eq $s.CompatBackupId))) {
        throw 'Ожидающий снимок не соответствует этапу операции или совпадает с резервным.'
    }
    if ($s.Phase -eq 'Updating' -and (-not $s.PSObject.Properties['PendingRunId'] -or -not $s.PendingRunId)) {
        throw 'В журнале обновления отсутствует PendingRunId.'
    }
    if ($s.PSObject.Properties['EngineRollback'] -and $s.EngineRollback -and
        ($s.Phase -notin @('Updating','Restoring','Restored') -or $s.EngineRollback.PreviousRunId -cne $s.Id -or $s.EngineRollback.PreviousProfile -cne $s.Profile)) {
        throw 'Снимок отката движка не соответствует состоянию установки.'
    }
    if ($s.Phase -eq 'Restored') { $ctx.State = $s; return $s }
    if ($s.Previous -and ($s.Previous.Mode -notin @('auto', 'delayed-auto', 'demand', 'disabled') -or
        $s.Previous.Image -isnot [string] -or $s.Previous.Exe -isnot [string] -or
        $s.Previous.Image -notmatch '^\s*(?:"([a-z]:\\[^"]+\\winws2\.exe)"|([a-z]:\\[^"\s]+\\winws2\.exe))(?:\s|$)' -or
        ($Matches[1] + $Matches[2]) -ine $s.Previous.Exe -or
        ($s.Previous.PSObject.Properties['ExeHash'] -and $s.Previous.ExeHash -notmatch '^[a-f0-9]{64}\z') -or
        $s.Previous.WasRunning -isnot [bool])) {
        throw 'Данные прежней службы не прошли проверку.'
    }
    if (($s.PSObject.Properties.Name -contains 'EngineParent') -and $s.EngineParent) {
        $ep = Test-NetFixProtectedDir -Path $s.EngineParent -Context $ctx
        $ctx.EngineRoot = Join-Path $ep 'NetFix FriendPack 2'
    }
    if ([IO.Directory]::Exists($ctx.EngineRoot)) { [void](Test-NetFixProtectedDir -Path $ctx.EngineRoot -Context $ctx) }
    $runsDir = Join-Path $ctx.EngineRoot 'runs'
    if ([IO.Directory]::Exists($runsDir)) { [void](Test-NetFixProtectedDir -Path $runsDir -Context $ctx) }
    $runDir = Use-Run -Id $s.Id -Context $ctx
    if ($s.Profile -notin $ctx.Profiles -or ($s.Phase -eq 'Switching' -and $s.Pending -notin $ctx.Profiles)) {
        throw 'Неизвестный формат state.json. Сохраните папку и state.json.prev. Действия остановлены.'
    }
    # У обычного пользователя нет права дописывать журнал службы в Program Files.
    # Сообщения проверки остаются в консоли или на вкладке «Журнал».
    if ([IO.Directory]::Exists($runDir) -and ($ctx.IsSandbox -or (Test-NetFixIsElevated))) {
        $logPath = Join-Path $runDir 'netfix.log'
        Assert-PlainPath $logPath
        $ctx.LogFile = $logPath
    }
    $ctx.State = $s
    return $s
}

function Save-State {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $json = $ctx.State | ConvertTo-Json -Depth 10
    Write-Atomic -Path $ctx.StatePath -Content $json
    if ([IO.File]::ReadAllText($ctx.StatePath, $script:Utf8) -cne $json) {
        throw 'Не удалось сохранить состояние. Не продолжайте установку.'
    }
}

function Read-Svc {
    param(
        [string]$Name,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    return $ctx.ServiceRunner.GetService($Name)
}

function Wait-Svc {
    param(
        [string]$Name,
        [string]$Status,
        [int]$Seconds = 20,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $clock = [Diagnostics.Stopwatch]::StartNew()
    do {
        $svc = $ctx.ServiceRunner.GetService($Name)
        if ($Status -eq 'Absent') {
            if (-not $svc) { return }
        } elseif ($svc -and [string]$svc.Status -eq $Status) {
            return
        }
        Start-Sleep -Milliseconds $(if ($ctx.IsSandbox) { 20 } else { 400 })
    } while ($clock.Elapsed.TotalSeconds -lt $Seconds)
    throw "$Name не перешла в состояние $Status. Если служба помечена на удаление, закройте оснастку служб или перезагрузите ПК и повторите UNDO."
}

function Set-SvcMode {
    param(
        [string]$Name,
        [ValidateSet('auto', 'delayed-auto', 'demand', 'disabled')][string]$Mode,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ($Name -eq $ctx.ServiceName) {
        $own = Assert-Owned -Context $ctx
        if (-not $own -or $own.DependentCount) { throw 'Служба не подтверждена или от неё зависят другие службы.' }
    }
    $ctx.ServiceRunner.SetStartMode($Name, $Mode)
    $cur = Read-Svc -Name $Name -Context $ctx
    if (-not $cur -or $cur.Mode -ne $Mode) { throw "Ошибка проверки режима запуска $Name." }
}

function Stop-One {
    param(
        [string]$Name,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $v = if ($Name -eq $ctx.ServiceName) { Assert-Owned -Context $ctx } else { Read-Svc -Name $Name -Context $ctx }
    if (-not $v -or $v.Status -eq 'Stopped') { return }
    if ($v.DependentCount -gt 0) { throw "$Name имеет зависимые службы, остановка отменена." }
    if ($v.Status -ne 'StopPending') { $ctx.ServiceRunner.StopService($Name) }
    Wait-Svc -Name $Name -Status 'Stopped' -Context $ctx
}

function Restore-NetFixUnstoppedService {
    param($Context, $Before, $SavedState)
    # Вызывать только при сбое до остановки, пока команда и рабочий процесс прежние.
    $current = Assert-Owned -Context $Context
    if ($current -and $current.Status -eq 'Stopped' -and $current.Image -ceq $Before.Image) { return $false }
    if (-not $current -or $current.Status -ne 'Running' -or $current.Image -cne $Before.Image -or
        $Before.ProcessId -le 0 -or $current.ProcessId -ne $Before.ProcessId) {
        throw 'Не удалось подтвердить прежний процесс службы. Повторная остановка отменена. Для восстановления сохранён журнал операции.'
    }
    if ($current.Mode -ne $Before.Mode) {
        if ($Before.Mode -ne 'auto' -or $current.Mode -ne 'demand') { throw 'Режим службы изменён извне. Журнал операции сохранён.' }
        Set-SvcMode -Name $Context.ServiceName -Mode auto -Context $Context
    }
    Verify-Own -Context $Context -ExpectedMode $Before.Mode
    $pending = $Context.State
    $Context.State = $SavedState
    try { Save-State -Context $Context } catch { $Context.State = $pending; throw }
    return $true
}

function Start-One {
    param(
        [string]$Name,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $cur = if ($Name -eq $ctx.ServiceName) { Assert-Owned -Context $ctx } else { Read-Svc -Name $Name -Context $ctx }
    if (-not $cur) { throw "Служба $Name отсутствует." }
    if ($cur.Status -notin @('Running','StartPending')) { $ctx.ServiceRunner.StartService($Name) }
    Wait-Svc -Name $Name -Status 'Running' -Context $ctx
    if (-not $ctx.IsSandbox) { Start-Sleep -Seconds 3 }
    $after = Read-Svc -Name $Name -Context $ctx
    if (-not $after -or $after.Status -ne 'Running') { throw "$Name запустилась, но завершилась сразу после запуска." }
}

function Get-StateAutoHostlist {
    param($StateObj)
    return ($null -ne $StateObj -and ($StateObj.PSObject.Properties.Name -contains 'AutoHostlist') -and [bool]$StateObj.AutoHostlist)
}

function Get-NetFixWebListsEnabled {
    param($StateObj)
    return ($null -ne $StateObj -and $StateObj.PSObject.Properties['WebLists'] -and $StateObj.WebLists -is [bool] -and $StateObj.WebLists)
}

function Get-AutoHostlistPath {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.RunDir) { return '' }
    return (Join-Path $ctx.RunDir 'lists\autohostlist.txt')
}

function Get-AutoHostlistDebugPath {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.RunDir) { return '' }
    return (Join-Path $ctx.RunDir 'lists\autohostlist-debug.log')
}

function Get-AutoHostlistDomains {
    param([psobject]$Context = $null)
    $p = Get-AutoHostlistPath -Context $Context
    if (-not $p -or -not [IO.File]::Exists($p)) { return @() }
    return @([IO.File]::ReadAllLines($p, $script:Utf8) | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
}

function Get-ProfileText {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $avail = @(Get-AvailableProfiles -Context $ctx -RunDir $ctx.RunDir)
    if ($Name -notin $avail) { throw "Неизвестный профиль: $Name." }
    $key = 'profiles\' + $Name + '.conf'
    if ($ctx.RunDir) {
        $path = Join-Path $ctx.RunDir $key
        $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
        if (-not $manifest.Contains($key)) { throw "Профиля нет в манифесте: $Name" }
        Assert-PlainPath $path
        Test-NetFixFileHash -Path $path -Expected $manifest[$key]
        return [IO.File]::ReadAllText($path, $script:Utf8)
    }
    if ($ctx.BaseDir) {
        $srcPath = Join-Path (Join-Path $ctx.BaseDir 'payload') $key
        if ([IO.File]::Exists($srcPath)) {
            if (-not $ctx.Files.Contains($key)) { throw "Профиля нет в манифесте: $Name" }
            Assert-PlainPath $srcPath
            Test-NetFixFileHash -Path $srcPath -Expected $ctx.Files[$key]
            return [IO.File]::ReadAllText($srcPath, $script:Utf8)
        }
    }
    throw "Не задан каталог выполнения или файл профиля $Name."
}

function Get-NetFixDiscordProfileHash {
    param($Context, [string]$RunDir)
    if ($Context -and $Context.State -and $Context.State.PSObject.Properties['AppVersion'] -and
        $Context.State.AppVersion -eq '2.1.5' -and [IO.Path]::GetFileName($RunDir) -ceq $Context.State.Id) {
        # Только для проверки и возврата активного снимка пилота 2.1.5.
        return '598c2b43be343ba401b629a2da875620e78a817e32da897edebfa8acef63ef90'
    }
    return $script:NetFixDefaultFiles['profiles\Discord-LAN.conf']
}

function Assert-NetFixSafeProfile {
    param([string]$Base, [string]$Text, [string]$Name = 'VPN-Safe', $Context = $null)
    # Pin the complete, reviewed profile and its managed lists. User lists remain separate.
    $files = @(
        "profiles\$Name.conf", 'lists\managed-direct-ip.txt',
        'lists\managed-direct.txt', 'lists\managed-web.txt'
    )
    $legacy = Get-NetFixLegacyDirectPair $Context $Base
    foreach ($rel in $files) {
        $item = Join-Path $Base $rel
        Assert-PlainPath $item
        $hash = if ($rel -eq 'profiles\Discord-LAN.conf') { Get-NetFixDiscordProfileHash $Context $Base }
                elseif ($legacy -and $legacy.Contains($rel)) { $legacy[$rel] }
                else { $script:NetFixDefaultFiles[$rel] }
        Test-NetFixFileHash -Path $item -Expected $hash
    }
    if ($Name -eq 'Discord-LAN') { return }
    if ($Text -match '--(wf-udp|filter-udp|wf-tcp-in|hostlist-auto|ipset=)' -or
        $Text -notmatch ' --wf-tcp-out=443 ' -or $Text -match '-user\.txt"(?<!exclude-user\.txt")') {
        throw 'В VPN-Safe обнаружено расширение области обработки.'
    }
}

function Get-ProfileArgs {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [bool]$AutoHostlist = $false,
        [switch]$ForDryRun,
        [switch]$WithDebugLog,
        [psobject]$Context = $null,
        [Nullable[bool]]$WebLists = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ($Name -in @('VPN-Safe','Discord-LAN') -and $AutoHostlist) {
        throw "Профиль $Name не поддерживает автообучение. Список изученных доменов сохраняется."
    }
    $raw = Get-ProfileText -Name $Name -Context $ctx
    $dirForArgs = if ($ctx.RunDir) { $ctx.RunDir } elseif ($ctx.BaseDir) { Join-Path $ctx.BaseDir 'payload' } else { '' }
    if (-not $dirForArgs) { throw 'Не задан каталог выполнения.' }
    $runFwd = ($dirForArgs -replace '\\', '/').TrimEnd('/')
    if ($runFwd -match '"') { throw 'Недопустимые кавычки в пути выполнения.' }
    $flat = ($raw -replace '\r?\n', ' ').Trim()
    $sb = [Text.StringBuilder]::new($flat.Length + $runFwd.Length + 16)
    $inQ = $false; $prevSp = $false
    for ($i = 0; $i -lt $flat.Length; $i++) {
        $ch = $flat[$i]
        if ($ch -eq '"') { $inQ = -not $inQ; $prevSp = $false; [void]$sb.Append($ch); continue }
        if (-not $inQ -and ($ch -eq ' ' -or $ch -eq "`t")) {
            if (-not $prevSp) { [void]$sb.Append(' '); $prevSp = $true }
            continue
        }
        $prevSp = $false; [void]$sb.Append($ch)
    }
    $argsText = $sb.ToString()
    if ($Name -in @('VPN-Safe','Discord-LAN')) {
        Assert-NetFixSafeProfile $dirForArgs $argsText $Name $ctx
        if ($null -eq $WebLists) { $WebLists = Get-NetFixWebListsEnabled $ctx.State }
        if ($WebLists) {
            # Только два фиксированных пути в уже проверенном правиле HTTPS.
            # Содержимое списка не попадает в команду. Исключения и область UDP не меняются.
            $anchor = '--hostlist="../lists/managed-web.txt"'
            if ($argsText.IndexOf($anchor, [StringComparison]::Ordinal) -lt 0 -or
                $argsText.IndexOf($anchor, [StringComparison]::Ordinal) -ne $argsText.LastIndexOf($anchor, [StringComparison]::Ordinal)) {
                throw 'В этом профиле нет однозначного правила для личных списков.'
            }
            $argsText = $argsText.Replace($anchor, ($anchor + ' --hostlist="../lists/list-general-user.txt" --hostlist="../lists/list-custom-user.txt"'))
        }
    }
    $chdirOpt = '--chdir="' + $runFwd + '"'
    if ($argsText -eq '--chdir') {
        $argsText = $chdirOpt
    } elseif ($argsText.StartsWith('--chdir ', [StringComparison]::Ordinal)) {
        $argsText = $chdirOpt + $argsText.Substring(7)
    } else {
        $argsText = $chdirOpt + ' ' + $argsText
    }
    $argsText = ($argsText -replace '"\.\./', '"')
    if ($AutoHostlist) {
        if ($argsText -notmatch '--wf-tcp-in=') {
            $tcpOutRx = [regex]::new('--wf-tcp-out=\S+')
            $argsText = $tcpOutRx.Replace($argsText, [Text.RegularExpressions.MatchEvaluator]{ param($m) $m.Value + ' --wf-tcp-in=80,443' }, 1)
        }
        if ($argsText -notmatch '--wf-udp-in=') {
            $udpOutRx = [regex]::new('--wf-udp-out=\S+')
            $argsText = $udpOutRx.Replace($argsText, [Text.RegularExpressions.MatchEvaluator]{ param($m) $m.Value + ' --wf-udp-in=443' }, 1)
        }
        if ($WithDebugLog -and -not $ForDryRun) {
            $argsText = $chdirOpt + ' --hostlist-auto-debug="lists/autohostlist-debug.log"' + $argsText.Substring($chdirOpt.Length)
        }
        $sections = $argsText -split ' --new '
        $hasTls = $false; $hasQuic = $false
        for ($s = 0; $s -lt $sections.Count; $s++) {
            if ($sections[$s] -match '--name="Domain TLS"') {
                $sections[$s] = $sections[$s] + ' --hostlist-auto="lists/autohostlist.txt"'
                $hasTls = $true
            } elseif ($sections[$s] -match '--name="Domain Quic"') {
                $sections[$s] = $sections[$s] + ' --hostlist-auto="lists/autohostlist.txt"'
                $hasQuic = $true
            }
        }
        if (-not ($hasTls -and $hasQuic)) { throw "Профиль $Name не поддерживает autohostlist (не найдены секции Domain TLS / Domain Quic)." }
        $argsText = $sections -join ' --new '
    }
    return $argsText
}

function Get-ActiveArgsPath {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    return (Join-Path $ctx.RunDir 'active.args')
}

function Get-LegacyOwnImage {
    param(
        [string]$Name = '',
        $AutoHostlist = $null,
        [switch]$WithDebugLog,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $Name) {
        if ($ctx.State -and $ctx.State.Profile) { $Name = $ctx.State.Profile }
        else { throw 'Не задан профиль для команды службы.' }
    }
    $ahl = if ($null -ne $AutoHostlist) { [bool]$AutoHostlist } elseif ($ctx.State) { Get-StateAutoHostlist $ctx.State } else { $false }
    return ('"' + (Join-Path $ctx.RunDir 'bin\winws2.exe') + '" ' + (Get-ProfileArgs -Name $Name -AutoHostlist $ahl -WithDebugLog:$WithDebugLog -Context $ctx))
}

function Get-RunOwnImage {
    param([string]$Dir)
    return ('"' + (Join-Path $Dir 'bin\winws2.exe') + '" @"' + (Join-Path $Dir 'active.args') + '"')
}

function Get-OwnImage {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    return (Get-RunOwnImage -Dir $ctx.RunDir)
}

function Assert-Owned {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $v = Read-Svc -Name $ctx.ServiceName -Context $ctx
    if (-not $v) { return $null }
    if (-not $ctx.State -or -not $ctx.State.Profile) {
        throw "Команда службы $($ctx.ServiceName) обнаружена без состояния пакета. Чужая конфигурация оставлена на месте."
    }
    $allowed = @()
    if ($ctx.State.Id -cmatch '^[a-f0-9]{32}$') {
        $stateImg = Get-RunOwnImage -Dir (Join-Path (Join-Path $ctx.EngineRoot 'runs') $ctx.State.Id)
        if ($allowed -cnotcontains $stateImg) { $allowed += @($stateImg) }
    }
    if ($ctx.State.Phase -in @('Updating','Restoring') -and ($ctx.State.PSObject.Properties.Name -contains 'PendingRunId') -and $ctx.State.PendingRunId -cmatch '^[a-f0-9]{32}$') {
        $pendImg = Get-RunOwnImage -Dir (Join-Path (Join-Path $ctx.EngineRoot 'runs') $ctx.State.PendingRunId)
        if ($allowed -cnotcontains $pendImg) { $allowed += @($pendImg) }
    }
    if (-not $ctx.RunDir -or $allowed -cnotcontains (Get-OwnImage -Context $ctx)) {
        throw 'Рабочая папка не соответствует снимку службы NetFix.'
    }
    if ($allowed -ccontains $v.Image) { return $v }
    $curAhl = Get-StateAutoHostlist $ctx.State
    $legacyCur = Get-LegacyOwnImage -Name $ctx.State.Profile -AutoHostlist $curAhl -Context $ctx
    if ($allowed -cnotcontains $legacyCur) { $allowed += @($legacyCur) }
    if ($curAhl) {
        $legacyDbg = Get-LegacyOwnImage -Name $ctx.State.Profile -AutoHostlist $true -WithDebugLog -Context $ctx
        if ($allowed -cnotcontains $legacyDbg) { $allowed += @($legacyDbg) }
    }
    if ($ctx.State.Phase -in @('Switching', 'Restoring')) {
        $avail = @(Get-AvailableProfiles -Context $ctx -RunDir $ctx.RunDir)
        $pendProf = if ($ctx.State.Pending -in $avail) { $ctx.State.Pending } else { $ctx.State.Profile }
        $pendAhl = if (($ctx.State.PSObject.Properties.Name -contains 'PendingAutoHostlist') -and $null -ne $ctx.State.PendingAutoHostlist) { [bool]$ctx.State.PendingAutoHostlist } else { $curAhl }
        $cands = @((Get-LegacyOwnImage -Name $pendProf -AutoHostlist $pendAhl -Context $ctx))
        if ($pendAhl) { $cands += @((Get-LegacyOwnImage -Name $pendProf -AutoHostlist $true -WithDebugLog -Context $ctx)) }
        if ($pendProf -ne $ctx.State.Profile -and $pendAhl -ne $curAhl) {
            $cands += @((Get-LegacyOwnImage -Name $ctx.State.Profile -AutoHostlist $pendAhl -Context $ctx), (Get-LegacyOwnImage -Name $pendProf -AutoHostlist $curAhl -Context $ctx))
            if ($pendAhl) { $cands += @((Get-LegacyOwnImage -Name $ctx.State.Profile -AutoHostlist $true -WithDebugLog -Context $ctx)) }
            if ($curAhl) { $cands += @((Get-LegacyOwnImage -Name $pendProf -AutoHostlist $true -WithDebugLog -Context $ctx)) }
        }
        foreach ($cand in $cands) {
            if ($allowed -cnotcontains $cand) { $allowed += @($cand) }
        }
    }
    if ($allowed -cnotcontains $v.Image) {
        throw "Команда службы $($ctx.ServiceName) изменилась вне пакета. Чужая конфигурация оставлена на месте."
    }
    return $v
}

function Set-OwnImage {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $cur = Assert-Owned -Context $ctx
    if (-not $cur) { throw "Собственная служба $($ctx.ServiceName) не найдена." }
    $target = Get-OwnImage -Context $ctx
    if ($cur.Image -ceq $target) { return }
    $ctx.ServiceRunner.SetImagePath($ctx.ServiceName, $target)
    $after = Read-Svc -Name $ctx.ServiceName -Context $ctx
    if (-not $after -or $after.Image -cne $target) {
        throw "Ошибка проверки команды запуска службы $($ctx.ServiceName)."
    }
}

function Add-Own {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (Read-Svc -Name $ctx.ServiceName -Context $ctx) { throw 'Имя службы занято.' }
    $ctx.ServiceRunner.CreateService($ctx.ServiceName, 'NetFix FriendPack 2', (Get-OwnImage -Context $ctx), 'Manual')
    if (-not (Assert-Owned -Context $ctx)) { throw 'Служба не зарегистрирована.' }
}

function Remove-Own {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $owned = Assert-Owned -Context $ctx
    if (-not $owned) { return }
    if ($owned.DependentCount -gt 0) { throw 'Удаление отменено. У службы есть зависимости.' }
    if ($owned.Mode -in @('auto','delayed-auto')) {
        Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
    }
    if (-not (Assert-Owned -Context $ctx)) { return }
    Stop-One -Name $ctx.ServiceName -Context $ctx
    if (Assert-Owned -Context $ctx) { $ctx.ServiceRunner.DeleteService($ctx.ServiceName) }
    Wait-Svc -Name $ctx.ServiceName -Status 'Absent' -Context $ctx
}

function Get-Previous {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $v = Read-Svc -Name $ctx.LegacyServiceName -Context $ctx
    if (-not $v) { return $null }
    if ($v.Status -notin @('Running', 'Stopped') -or $v.DependentCount -ne 0 -or ($v.Mode -eq 'disabled' -and $v.Status -eq 'Running')) {
        throw 'Прежняя служба занята, отключена при работающем процессе или имеет зависимые службы. Изменения отменены.'
    }
    if ($v.Image -notmatch '^\s*(?:"([a-z]:\\[^"]+\\winws2\.exe)"|([a-z]:\\[^"\s]+\\winws2\.exe))(?:\s|$)') {
        throw 'Найдена другая служба zapret. Пакет не может подтвердить её происхождение. Конфигурация сохранена.'
    }
    $oldExe = $Matches[1] + $Matches[2]
    Assert-PlainPath $oldExe
    $manifest = Get-RunFileManifest -Context $ctx
    if (-not [IO.File]::Exists($oldExe) -or (Get-FileSha256 $oldExe) -ine $manifest['bin\winws2.exe']) {
        throw 'Прежний zapret использует другую версию ядра. Сначала удалите его службу штатным средством этой версии, сохранив свою папку.'
    }
    return [pscustomobject]@{
        Mode       = $v.Mode
        WasRunning = ($v.Status -eq 'Running')
        Image      = $v.Image
        Exe        = $oldExe
        ExeHash    = $manifest['bin\winws2.exe']
    }
}

function Assert-NoConflict {
    param(
        $Old,
        [switch]$OwnAllowed,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $exceptIds = @()
    if ($Old -and $Old.WasRunning) {
        $oldSvc = $ctx.ServiceRunner.GetService($ctx.LegacyServiceName)
        $exceptId = if ($oldSvc) { [int]$oldSvc.ProcessId } else { 0 }
        if ($exceptId -le 0) { throw 'Не удалось подтвердить процесс прежней службы zapret.' }
        $exceptIds += @($exceptId)
    }
    if ($OwnAllowed) {
        $own = Assert-Owned -Context $ctx
        if (-not $own -or $own.Status -ne 'Running') { throw 'Не подтверждена собственная служба в пробном режиме.' }
        $ownId = [int]$own.ProcessId
        if ($ownId -le 0) { throw 'Не найден собственный подтверждённый процесс пробной службы.' }
        if (-not $ctx.IsSandbox) {
            if ((Get-Process -Id $ownId -ErrorAction Stop).ProcessName -ne 'winws2') {
                throw 'Не найден собственный подтверждённый процесс пробной службы.'
            }
        }
        $exceptIds += @($ownId)
    }
    $others = @($ctx.ServiceRunner.GetConflictingProcesses($exceptIds))
    if ($others.Count) {
        throw 'Уже работает другой экземпляр winws или GoodbyeDPI. Закройте его штатно и повторите. Процессы не завершались.'
    }
}

function Suspend-Previous {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $p = $ctx.State.Previous
    if (-not $p) { return }
    $now = Get-Previous -Context $ctx
    if (-not $now -or $now.Image -cne $p.Image -or $now.WasRunning -ne $p.WasRunning -or $now.Mode -ne $p.Mode) {
        throw 'Прежняя служба изменилась с момента проверки.'
    }
    if ($p.WasRunning) {
        $ctx.State.LegacyTouched = $true
        Save-State -Context $ctx
        Stop-One -Name $ctx.LegacyServiceName -Context $ctx
    }
}

function Commit-Previous {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $p = $ctx.State.Previous
    if (-not $p) { return }
    $now = Get-Previous -Context $ctx
    if (-not $now -or $now.Image -cne $p.Image -or $now.WasRunning -or $now.Mode -ne $p.Mode) {
        throw 'Прежняя служба изменилась во время пробы. Изменения не будут сохранены.'
    }
    if ($p.Mode -ne 'disabled') {
        if (-not $ctx.State.LegacyTouched) {
            $ctx.State.LegacyTouched = $true
            Save-State -Context $ctx
        }
        Set-SvcMode -Name $ctx.LegacyServiceName -Mode 'disabled' -Context $ctx
    }
}

function Resume-Previous {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $p = $ctx.State.Previous
    if (-not $p) { return }
    $v = Read-Svc -Name $ctx.LegacyServiceName -Context $ctx
    if (-not $v) { throw 'Старая служба удалена извне. Её снимок сохранён в before.json. Автоматический запуск отсутствующей службы невозможен.' }
    if ($v.Image -cne $p.Image -or $v.Mode -notin @('disabled', $p.Mode)) {
        throw 'Прежняя служба изменена другим приложением. Её настройки оставлены без изменений.'
    }
    Assert-PlainPath $p.Exe
    $expectedHash = if ($p.PSObject.Properties['ExeHash']) { $p.ExeHash } else {
        (Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir)['bin\winws2.exe']
    }
    Test-NetFixFileHash -Path $p.Exe -Expected $expectedHash
    if ($v.Status -ne 'Running' -and ($p.WasRunning -or $p.Mode -in @('auto', 'delayed-auto'))) {
        Assert-NoConflict -Old $null -Context $ctx
    }
    if ($v.Mode -ne $p.Mode) { Set-SvcMode -Name $ctx.LegacyServiceName -Mode $p.Mode -Context $ctx }
    if ($p.WasRunning -and $v.Status -ne 'Running') { Start-One -Name $ctx.LegacyServiceName -Context $ctx }
    $now = Read-Svc -Name $ctx.LegacyServiceName -Context $ctx
    if ($now.Mode -ne $p.Mode -or $now.Image -cne $p.Image -or $p.WasRunning -ne ($now.Status -eq 'Running')) {
        throw 'Статус прежней службы отличается от исходного. Снимок сохранён.'
    }
    Say 'Подтверждены исходный режим и состояние службы zapret.' OK $ctx
}

function Restore-NetFixFileChange {
    param($Changed)
    $why = ''
    # Не затираем изменения, появившиеся между записью NetFix и откатом.
    for ($i = $changed.Count - 1; $i -ge 0; $i--) {
        $item = $changed[$i]
        try {
            Assert-PlainPath $item.Path
            Test-NetFixFileHash -Path $item.Path -Expected $item.Hash
            if ($item.Existed) { Write-NetFixBytes -Path $item.Path -Bytes $item.Previous }
            else { [IO.File]::Delete($item.Path) }
        } catch { $why += " Не восстановлен $($item.Path). $($_.Exception.Message)" }
    }
    return $why
}

function Sync-RescueFiles {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $rescue = Join-Path $ctx.InstallDir 'scripts'
    Assert-PlainPath $ctx.InstallDir
    [void][IO.Directory]::CreateDirectory($rescue)
    Assert-PlainPath $rescue

    $changed = [Collections.Generic.List[object]]::new()
    try {
        foreach ($rel in (Get-NetFixShellFiles)) {
            $to = Join-Path $ctx.InstallDir $rel
            $from = Join-Path $ctx.BaseDir $rel
            if ($to -ieq $from) { continue }
            Assert-PlainPath $from
            Assert-PlainPath $to
            if (-not [IO.File]::Exists($from)) {
                if ($ctx.IsSandbox) { continue }
                throw "В пакете не найден $rel."
            }
            $hash = Get-FileSha256 $from
            $existed = [IO.File]::Exists($to)
            if ($existed -and (Get-FileSha256 $to) -eq $hash) { continue }
            $item = [pscustomobject]@{ Path=$to; Existed=$existed; Previous=$null; Hash=$hash }
            if ($existed) { $item.Previous = [IO.File]::ReadAllBytes($to) }
            Write-NetFixBytes -Path $to -Bytes ([IO.File]::ReadAllBytes($from))
            $changed.Add($item)
            Test-NetFixFileHash -Path $to -Expected $hash
        }
    } catch {
        $why = $_.Exception.Message
        $why += Restore-NetFixFileChange $changed
        throw "Ошибка синхронизации копии восстановления. $why"
    }
    return $changed.Count
}

function Get-WinDivertInfo {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    return $ctx.ServiceRunner.GetWinDivertInfo()
}

function Test-OwnedWinDivertPath {
    param(
        [string]$FilePath,
        [string]$EngineRoot = '',
        $State = $null,
        [psobject]$Context = $null
    )
    if ([string]::IsNullOrWhiteSpace($FilePath)) { return $false }
    if (-not $EngineRoot -or $null -eq $State) {
        $ctx = Resolve-NetFixContext $Context
        if (-not $EngineRoot) { $EngineRoot = $ctx.EngineRoot }
        if ($null -eq $State) { $State = $ctx.State }
    }
    try {
        $norm = [IO.Path]::GetFullPath($FilePath)
        if ([IO.Path]::GetFileName($norm) -ine 'WinDivert64.sys') { return $false }
        Assert-PlainPath $norm
        if (-not $State) { return $false }
        $ids = @($State.Id)
        if ($State.Phase -in @('Updating','Restoring') -and $State.PSObject.Properties['PendingRunId']) {
            $ids += $State.PendingRunId
        }
        foreach ($id in $ids) {
            if ($id -cmatch '^[a-f0-9]{32}$' -and $norm -ieq (Join-Path $EngineRoot "runs\$id\bin\WinDivert64.sys")) { return $true }
        }
        if ($State -and $State.Previous -and $State.Previous.Exe) {
            $prevSys = [IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetDirectoryName($State.Previous.Exe)) 'WinDivert64.sys'))
            if ($norm -ieq $prevSys) { return $true }
        }
    } catch { return $false }
    return $false
}

function Reset-OwnedWinDivert {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $ctx.ServiceRunner.ResetOwnedWinDivert($ctx.EngineRoot, $ctx.State)
}

function Assert-NetFixPlainTree {
    param([string]$Path)
    Assert-PlainPath $Path
    $pending = [Collections.Generic.Stack[string]]::new()
    $pending.Push($Path)
    while ($pending.Count) {
        foreach ($child in [IO.Directory]::EnumerateFileSystemEntries($pending.Pop())) {
            $attr = [IO.File]::GetAttributes($child)
            if ($attr -band [IO.FileAttributes]::ReparsePoint) { throw "Обнаружена ссылка: $child" }
            if ($attr -band [IO.FileAttributes]::Directory) { $pending.Push($child) }
        }
    }
}

function Test-NetFixRunSnapshot {
    param([string]$Path)
    try {
        Assert-NetFixPlainTree $Path
        $meta = Join-Path $Path 'before.json'
        if (-not [IO.File]::Exists($meta) -or (Get-Item -LiteralPath $meta).Length -gt 2MB -or
            -not [IO.File]::Exists((Join-Path $Path 'bin\winws2.exe'))) { return $false }
        $saved = [IO.File]::ReadAllText($meta, $script:Utf8) | ConvertFrom-Json -ErrorAction Stop
        # before.json сохраняет Id самой первой установки и переносится при каждом обновлении.
        return ($saved.Format -ceq 'NetFix-2.1' -and $saved.Phase -ceq 'Prepared' -and
            $saved.Id -is [string] -and $saved.Id -cmatch '^[a-f0-9]{32}\z')
    } catch { return $false }
}

function Get-NetFixInactiveRun {
    param([psobject]$Context = $null, [string]$OnlyId = '')
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { return }
    $runsDir = Join-Path $ctx.EngineRoot 'runs'
    if (-not [IO.Directory]::Exists($runsDir)) { return }
    Assert-PlainPath $runsDir
    # Просмотр и удаление используют одно правило. Чужая либо недоступная служба блокирует очистку.
    if (-not (Assert-Owned -Context $ctx)) { throw 'Не удалось подтвердить службу NetFix. Очистка пропущена.' }
    $protected = @()
    $states = @($ctx.State)
    $prev = $ctx.StatePath + '.prev'
    Assert-PlainPath $prev
    if ([IO.File]::Exists($prev)) {
        if ((Get-Item -LiteralPath $prev).Length -gt 2MB) { throw 'Очистка пропущена. Проверьте state.json.prev.' }
        $prior = [IO.File]::ReadAllText($prev, $script:Utf8) | ConvertFrom-Json -ErrorAction Stop
        if ($prior.Format -cne 'NetFix-2.1' -or $prior.Id -cnotmatch '^[a-f0-9]{32}\z') { throw 'Очистка пропущена. Проверьте state.json.prev.' }
        # После явного Confirm-ZapretEngine в .prev ещё записана уже завершённая проба.
        # Защищаем отдельную резервную копию, но не удерживаем старый движок этой пробы.
        $confirmed = $prior.Phase -ceq 'Updating' -and $prior.PSObject.Properties['EngineRollback'] -and
            $prior.EngineRollback -and $prior.EngineRollback.PreviousRunId -ceq $prior.Id -and
            $prior.PendingRunId -ceq $ctx.State.Id
        if (-not $confirmed) { $states += $prior }
        elseif ($prior.PSObject.Properties['CompatBackupId']) { $protected += [string]$prior.CompatBackupId }
    }
    foreach ($s in $states) {
        foreach ($key in @('Id','PendingRunId','CompatBackupId')) {
            if ($s.PSObject.Properties[$key]) { $protected += [string]$s.$key }
        }
    }
    $pinned = @()
    if ($ctx.State.Previous) { $pinned += [IO.Path]::GetFullPath($ctx.State.Previous.Exe) }
    $wd = Get-WinDivertInfo -Context $ctx
    if ($wd) {
        if (-not $wd.FilePath -or $wd.FilePath -notmatch '^[a-z]:\\') {
            throw 'Путь драйвера WinDivert не подтверждён. Очистка пропущена.'
        }
        $pinned += [IO.Path]::GetFullPath($wd.FilePath)
    }

    foreach ($d in (Get-ChildItem -LiteralPath $runsDir -Directory -ErrorAction Stop | Sort-Object LastWriteTimeUtc -Descending)) {
        if ($d.Name -cnotmatch '^[a-f0-9]{32}\z' -or ($OnlyId -and $d.Name -cne $OnlyId) -or
            $d.Name -in $protected -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
        $prefix = $d.FullName + '\'
        if ($pinned | Where-Object { $_.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) }) { continue }
        if (-not (Test-NetFixRunSnapshot $d.FullName)) { continue }
        try {
            $manifest = Get-RunFileManifest -Context $ctx -RunDir $d.FullName
            $extra = @('before.json','active.args','active.conf','engine-manifest.json','netfix.log','lists\autohostlist.txt','lists\autohostlist-debug.log')
            $known = $true
            $size = 0L
            $stamp = [Text.StringBuilder]::new()
            [void]$stamp.AppendLine("$($ctx.State.Id) $($d.Name) $($d.CreationTimeUtc.Ticks)")
            foreach ($item in (Get-ChildItem -LiteralPath $d.FullName -Recurse -Force -ErrorAction Stop | Sort-Object FullName)) {
                $rel = $item.FullName.Substring($prefix.Length)
                if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { $known = $false; break }
                if ($item.PSIsContainer) {
                    if ($rel -notin @('bin','lists','lua','profiles') -and -not ($manifest.Keys | Where-Object { $_.StartsWith($rel + '\', [StringComparison]::OrdinalIgnoreCase) })) {
                        $known = $false; break
                    }
                    continue
                }
                $name = $rel -replace '\.prev\z',''
                if ($name -notin $extra -and -not $manifest.Contains($name)) { $known = $false; break }
                $size += $item.Length
                [void]$stamp.AppendLine("$rel $($item.Length) $($item.LastWriteTimeUtc.Ticks)")
            }
            if (-not $known) { continue }
            [pscustomobject]@{
                Id      = $d.Name
                Bytes   = $size
                Stamp   = Get-NetFixBytesHash ([Text.Encoding]::UTF8.GetBytes($stamp.ToString()))
                Display = '{0:dd.MM.yyyy HH:mm}  •  {1:N1} МБ  •  {2}' -f $d.LastWriteTime, ($size / 1MB), $d.Name
            }
        } catch { continue } # Незнакомые и недоступные файлы оставляем на месте.
    }
}

function Remove-InactiveRuns {
    param(
        [switch]$Silent,
        [psobject]$Context = $null,
        [string]$OnlyId = '',
        [string]$ExpectedStamp = ''
    )
    $ctx = Resolve-NetFixContext $Context
    $single = $PSBoundParameters.ContainsKey('OnlyId') -or $PSBoundParameters.ContainsKey('ExpectedStamp')
    if ($single -and ($OnlyId -cnotmatch '^[a-f0-9]{32}\z' -or $ExpectedStamp -cnotmatch '^[a-f0-9]{64}\z')) {
        throw 'Повторно выберите снимок для удаления.'
    }
    try { $oldRuns = @(Get-NetFixInactiveRun -Context $ctx -OnlyId $OnlyId) }
    catch {
        if ($single) { throw }
        Say "Очистка пропущена. $($_.Exception.Message)" WARN $ctx
        return
    }
    if ($single -and ($oldRuns.Count -ne 1 -or $oldRuns[0].Stamp -cne $ExpectedStamp)) {
        throw 'Снимок изменён или используется. Обновите список. Ничего не удалено.'
    }
    if (-not $oldRuns.Count) { return }
    $mb = [Math]::Round(($oldRuns | Measure-Object Bytes -Sum).Sum / 1MB, 1)
    if (-not $Silent -and -not (Ask "Найдено $($oldRuns.Count) старых неактивных папок в runs\ (~$mb МБ). Удалить их для освобождения места?" $ctx)) { return }
    $removed = 0
    foreach ($run in $oldRuns) {
        try {
            # При долгом диалоге или пакетной очистке проверяем выбор ещё раз.
            if (-not $Silent -or $oldRuns.Count -gt 1) {
                $fresh = Get-NetFixInactiveRun -Context $ctx -OnlyId $run.Id
                if (-not $fresh -or $fresh.Stamp -cne $run.Stamp) { throw 'Снимок изменился или используется.' }
            }
            $root = [IO.Path]::GetFullPath((Join-Path $ctx.EngineRoot 'runs'))
            $path = [IO.Path]::GetFullPath((Join-Path $root $run.Id))
            if ([IO.Path]::GetDirectoryName($path) -ine $root -or $run.Id -cnotmatch '^[a-f0-9]{32}\z') { throw 'Неверный путь снимка.' }
            Assert-NetFixPlainTree $path
            Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop
            $removed++
        } catch {
            if ($single) { throw }
            Say "Не удалось удалить $($run.Id): $($_.Exception.Message)" WARN $ctx
        }
    }
    if ($removed -gt 0 -or -not $Silent) {
        Say "Удалено старых папок в runs\: $removed из $($oldRuns.Count)." OK $ctx
    }
}

function Copy-Engine {
    param(
        [switch]$SkipRescueSync,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (Test-Path -LiteralPath $ctx.RunDir) { throw 'Каталог для этой установки уже существует.' }
    foreach ($key in $ctx.Files.Keys) {
        $dst = Join-Path $ctx.RunDir $key
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
        [IO.File]::Copy((Join-Path (Join-Path $ctx.BaseDir 'payload') $key), $dst, $false)
        Test-NetFixFileHash -Path $dst -Expected $ctx.Files[$key]
    }
    # Сохраняем эталон пакета, чтобы будущая версия проверяла прежний движок по его составу.
    Write-Atomic -Path (Join-Path $ctx.RunDir 'engine-manifest.json') -Content ($ctx.Files | ConvertTo-Json -Depth 4)
    $ctx.Profiles = @(Get-AvailableProfiles -Context $ctx -RunDir $ctx.RunDir)
    $ctx.LogFile = Join-Path $ctx.RunDir 'netfix.log'
    if (-not $SkipRescueSync) { [void](Sync-RescueFiles -Context $ctx) }
}

function Get-CheckedLegacyRoot {
    param([string]$Exe)
    $path = [IO.Path]::GetFullPath($Exe)
    if ([IO.Path]::GetFileName($path) -ine 'winws2.exe') { throw 'Неподдерживаемое имя исполняемого файла.' }
    $bin = [IO.Path]::GetDirectoryName($path)
    if ([IO.Path]::GetFileName($bin) -ine 'bin') { return $null }
    $base = [IO.Path]::GetDirectoryName($bin)
    if (-not $base -or -not [IO.Directory]::Exists((Join-Path $base 'lists'))) { return $null }
    Assert-PlainPath $base
    return $base
}

function Merge-PreviousLists {
    param(
        $Previous,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $Previous) { return }
    $where = Get-CheckedLegacyRoot $Previous.Exe
    if (-not $where) { Say 'Неизвестная структура прежнего пакета. Его файлы оставлены на месте.' WARN $ctx; return }
    $count = 0
    foreach ($name in @('list-custom-user.txt', 'list-general-user.txt', 'list-exclude-user.txt', 'ipset-exclude-user.txt')) {
        $key = 'lists\' + $name
        $old = Join-Path $where $key
        if (-not [IO.File]::Exists($old)) { continue }
        Assert-PlainPath $old
        if ((Get-Item -LiteralPath $old).Length -gt 2097152) { throw "Слишком большой список $name. Исходные данные не изменены." }
        $dst = Join-Path $ctx.RunDir $key
        $countBefore = $count; $seen = @{}
        $lines = [Collections.Generic.List[string]]::new()
        foreach ($file in @($dst, $old)) {
            if (-not [IO.File]::Exists($file)) { continue }
            foreach ($text in [IO.File]::ReadAllLines($file)) {
                $line = ($text -replace '\s*#.*$', '').Trim()
                if (-not $line -or $seen.ContainsKey($line)) { continue }
                if ($file -eq $old) {
                    if ($name -like 'ipset-*') {
                        if ($line -notmatch '^[0-9a-f:.]+(?:/[0-9]{1,3})?$') { throw "Неизвестный формат IP в $name. Список не заменён." }
                    } elseif ($line -notmatch '^\^?[a-z0-9._-]{1,253}$') {
                        throw "Неизвестный формат домена в $name. Список не заменён."
                    }
                    $count++
                }
                $seen[$line] = $true
                $lines.Add($line)
            }
        }
        if ($count -gt $countBefore) { [IO.File]::WriteAllLines($dst, $lines.ToArray(), $script:Utf8) }
    }
    $src = Join-Path $where 'bin\ACTIVE_DISCORD_UDP.bin'
    if ([IO.File]::Exists($src)) {
        Assert-PlainPath $src
        $h = Get-FileSha256 $src
        $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
        $known = @($manifest.Keys | Where-Object { $_ -like 'bin\*.bin' -and $_ -ine 'bin\ACTIVE_DISCORD_UDP.bin' -and $manifest[$_] -ieq $h })
        if ($known.Count) {
            $blob = Join-Path $ctx.RunDir 'bin\ACTIVE_DISCORD_UDP.bin'
            if ((Get-FileSha256 $blob) -ine $h) { [IO.File]::Copy((Join-Path $ctx.RunDir $known[0]), $blob, $true) }
            Test-NetFixFileHash -Path $blob -Expected $h
            Say 'Сохранён выбор штатного шаблона Discord.' OK $ctx
        } else {
            Say 'Шаблон Discord не распознан. В новой папке используется комплектный, старый файл сохранён.' WARN $ctx
        }
    }
    Say "Перенос пользовательских списков завершён. Добавлено строк: $count." OK $ctx
}

function Test-Engine {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
    foreach ($key in $manifest.Keys) {
        $path = Join-Path $ctx.RunDir $key
        Assert-PlainPath $path
        if ($key -like 'lists\*-user.txt') {
            if (-not [IO.File]::Exists($path) -or (Get-Item -LiteralPath $path).Length -eq 0) {
                throw "Файл списка пуст или отсутствует: $key"
            }
        } elseif ($key -in @('lists\autohostlist.txt', 'lists\autohostlist-debug.log')) {
            continue
        } elseif ($key -eq 'bin\ACTIVE_DISCORD_UDP.bin') {
            if (-not [IO.File]::Exists($path)) { throw "Нет файла $path." }
            $hash = Get-FileSha256 $path
            $known = @($manifest.Keys | Where-Object { $_ -like 'bin\*.bin' -and $manifest[$_] -ieq $hash })
            if (-not $known.Count) {
                $knownFallback = @($ctx.Files.Keys | Where-Object { $_ -like 'bin\*.bin' -and $ctx.Files[$_] -ieq $hash })
                if (-not $knownFallback.Count) { throw 'Неизвестный файл шаблона Discord.' }
            }
        } else {
            Test-NetFixFileHash -Path $path -Expected $manifest[$key]
        }
    }
}

function Test-Profile {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        $AutoHostlist = $null,
        [psobject]$Context = $null,
        [Nullable[bool]]$WebLists = $null
    )
    $ctx = Resolve-NetFixContext $Context
    Test-Engine -Context $ctx
    $ahl = if ($null -ne $AutoHostlist) { [bool]$AutoHostlist } elseif ($ctx.State) { Get-StateAutoHostlist $ctx.State } else { $false }
    if ($null -eq $WebLists) { $WebLists = Get-NetFixWebListsEnabled $ctx.State }
    if ($WebLists -and $Name -in @('VPN-Safe','Discord-LAN')) {
        foreach ($list in @('list-general-user.txt','list-custom-user.txt')) {
            $file = Join-Path $ctx.RunDir "lists\$list"
            Assert-PlainPath $file
            if ((Get-Item -LiteralPath $file).Length -gt 2MB) { throw "Список $list больше 2 МиБ." }
            Assert-NetFixBackupList $list ([IO.File]::ReadAllBytes($file))
        }
    }
    $probeContent = '--dry-run --wf-dup-check=0 ' + (Get-ProfileArgs -Name $Name -AutoHostlist $ahl -ForDryRun -Context $ctx -WebLists $WebLists)
    $probe = Join-Path $ctx.RunDir ('probe-' + [guid]::NewGuid().ToString('N') + '.args')
    try {
        [IO.File]::WriteAllText($probe, $probeContent, $script:Utf8)
        $winws2 = Join-Path $ctx.RunDir 'bin\winws2.exe'
        $workDir = Join-Path $ctx.RunDir 'bin'
        $res = $ctx.DryRunRunner.TestArgs($winws2, $probe, $workDir)
        if ($null -eq $res) { throw "Проверка профиля $Name не вернула результат." }
        if ([int]$res.ExitCode -ne 0) {
            $stdout = [string]$res.StdOut
            $stderr = [string]$res.StdErr
            $combined = (@($stderr, $stdout) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join [Environment]::NewLine
            if ($ctx.LogFile -and $combined) {
                Write-NetFixLog -Line ((Get-Date -Format s) + " [WINWS2] $Name (exit $($res.ExitCode)):" + [Environment]::NewLine + $combined.Trim()) -Context $ctx
            }
            $errLines = @($stderr -split '\r?\n' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            $outLines = @($stdout -split '\r?\n' | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^github version ' })
            $detail = if ($errLines.Count) { $errLines -join ' | ' } elseif ($outLines.Count) { $outLines -join ' | ' } else { '' }
            if ($detail.Length -gt 400) { $detail = $detail.Substring(0, 400) + '...' }
            if ($detail) { throw "Профиль $Name не прошёл проверку winws2, код $($res.ExitCode): $detail" }
            throw "Профиль $Name не прошёл проверку winws2, код $($res.ExitCode)."
        }
    } finally {
        if ([IO.File]::Exists($probe)) {
            try { [IO.File]::Delete($probe) } catch { Say 'Не удалось удалить временный файл проверки профиля.' WARN $ctx }
        }
    }
    Say "Профиль $Name прошёл проверку параметров winws2." OK $ctx
}

function Set-ActiveProfile {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        $AutoHostlist = $null,
        [psobject]$Context = $null,
        [Nullable[bool]]$WebLists = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $txt = Get-ProfileText -Name $Name -Context $ctx
    $cfg = Join-Path $ctx.RunDir 'active.conf'
    Write-Atomic -Path $cfg -Content $txt
    $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
    $key = 'profiles\' + $Name + '.conf'
    if ($manifest.Contains($key)) {
        Test-NetFixFileHash -Path $cfg -Expected $manifest[$key]
    }
    $ahl = if ($null -ne $AutoHostlist) { [bool]$AutoHostlist } elseif ($ctx.State) { Get-StateAutoHostlist $ctx.State } else { $false }
    $argsContent = Get-ProfileArgs -Name $Name -AutoHostlist $ahl -Context $ctx -WebLists $WebLists
    $argsPath = Get-ActiveArgsPath -Context $ctx
    Write-Atomic -Path $argsPath -Content $argsContent
    if ([IO.File]::ReadAllText($argsPath, $script:Utf8) -cne $argsContent) {
        throw 'Не удалось подтвердить запись active.args.'
    }
}

function Test-TcpTimestampsEnabled {
    $netsh = Join-Path ([Environment]::SystemDirectory) 'netsh.exe'
    try {
        $txt = (& $netsh interface tcp show global 2>$null) -join ' '
        return ($LASTEXITCODE -eq 0 -and $txt -match '1323[^:]*:\s*(enabled|вкл)')
    } catch { return $false }
}

function Get-NetFixConnectionMode {
    # Never infer a live VPN from the mere presence of a process.
    try {
        $routes = @(Get-NetRoute -AddressFamily IPv4 -PolicyStore ActiveStore -ErrorAction Stop |
            Where-Object { $_.DestinationPrefix -in @('0.0.0.0/0','0.0.0.0/1','128.0.0.0/1','0.0.0.0/2','64.0.0.0/2','128.0.0.0/2','192.0.0.0/2') })
        $tunnels = @($routes | Where-Object { $_.InterfaceAlias -match '^(tun[0-9]*|Hiddify.*|Mihomo.*|Clash.*|Wintun.*)$' } |
            Select-Object -ExpandProperty InterfaceIndex -Unique)
        $key = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings' -ErrorAction Stop
        $proxy = ($key.PSObject.Properties['ProxyEnable'] -and $key.ProxyEnable -eq 1)
        if ($tunnels.Count -gt 1) { return 'CONFLICT' }
        if ($tunnels.Count -eq 1) {
            if ($proxy) { return 'TUN+PROXY' }
            return 'TUN'
        }
        if ($proxy -or $env:HTTPS_PROXY -or $env:HTTP_PROXY -or $env:ALL_PROXY) { return 'PROXY' }
        if ($routes.Count -eq 0 -or ($key.PSObject.Properties['AutoConfigURL'] -and $key.AutoConfigURL)) { return 'UNKNOWN' }
        return 'NO_KNOWN_TUN'
    } catch { return 'UNKNOWN' }
}

function Get-NetFixPrimaryInterface {
    param([object[]]$Routes)
    $best = $null
    $index = $null
    foreach ($route in $Routes) {
        if ($null -eq $route.InterfaceMetric -or $null -eq $route.RouteMetric) { return }
        $cost = [long]$route.InterfaceMetric + [long]$route.RouteMetric
        if ($null -eq $best -or $cost -lt $best) {
            $best = $cost
            $index = $route.InterfaceIndex
        } elseif ($cost -eq $best -and $route.InterfaceIndex -ne $index) {
            $index = $null
        }
    }
    # Не угадываем между равнозначными маршрутами через разные адаптеры.
    if ($index) { return $index }
}

function Test-NetFixDiscordLanAvailable {
    param([switch]$PrimaryRoute)
    # Не привязываемся к индексу интерфейса или языку Windows.
    try {
        $addresses = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction Stop | Where-Object {
            $_.AddressState -eq 'Preferred' -and $_.IPAddress -like '192.168.*'
        })
        if (-not $addresses.Count) { return $false }
        $wired = @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object {
            $_.InterfaceType -eq 6 -and $_.Status -eq 'Up'
        } | Select-Object -ExpandProperty InterfaceIndex)
        if ($PrimaryRoute) {
            # Кабель может быть подключён для локальной сети, пока интернет идёт через Wi-Fi.
            $routes = @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' -PolicyStore ActiveStore -ErrorAction Stop)
            $primary = Get-NetFixPrimaryInterface $routes
            if (-not $primary -or $primary -notin $wired) { return $false }
            $wired = @($primary)
        }
        foreach ($addr in $addresses) {
            if ($wired -contains $addr.InterfaceIndex -and (-not $PrimaryRoute -or -not $addr.SkipAsSource)) { return $true }
        }
        return $false
    } catch { return $false }
}

function Assert-NetFixRestartAllowed {
    param($Context)
    if ($Context.IsSandbox) { return }
    $game = Get-Process -Name 'PioneerGame','PioneerGame-d' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($game) {
        throw "Чтобы не прервать подключение, закройте запущенную игру ($($game.ProcessName).exe) и повторите действие."
    }
}

function Assert-NetFixModeChange {
    param($Context,[string]$Target)
    if ($Context.IsSandbox) { return }
    Assert-NetFixRestartAllowed $Context
    if ($Target -eq 'Discord-LAN') {
        if (-not (Test-NetFixDiscordLanAvailable)) {
            throw 'Для Discord-LAN нужен активный проводной Ethernet с адресом 192.168.x.x. Проверьте подключение или выберите VPN-Safe.'
        }
        return
    }
    $mode = Get-NetFixConnectionMode
    if ($Target -ne 'VPN-Safe' -and $mode -ne 'NO_KNOWN_TUN') {
        throw "Режим сети $mode. Для работы вместе с VPN выберите VPN-Safe. Текущая служба не изменена."
    }
}

function Get-NetFixProfileRecommendation {
    param([string[]]$Available, [string]$Mode = '', [switch]$Sandbox)
    if (-not $Mode) { $Mode = if ($Sandbox) { 'UNKNOWN' } else { Get-NetFixConnectionMode } }
    $name = 'VPN-Safe'
    $reason = switch ($Mode) {
        'PROXY'         { 'Включён прокси. Для сайтов достаточно веб-профиля. Голос Discord проверяйте отдельно.' }
        'TUN'           { 'Обнаружен сетевой туннель. Выбран веб-профиль без обработки голосовых звонков.' }
        'TUN+PROXY'     { 'Активны туннель и прокси. Выбран веб-профиль.' }
        'CONFLICT'      { 'Обнаружено несколько туннелей. Проверьте подключения VPN.' }
        'NO_KNOWN_TUN'  { 'Основной маршрут через подходящий Ethernet не подтверждён.' }
        default         { 'Маршрут не определён. Для начала рекомендуем веб-профиль.' }
    }
    if ($Mode -in @('NO_KNOWN_TUN','PROXY') -and 'Discord-LAN' -in $Available -and
        -not $Sandbox -and (Test-NetFixDiscordLanAvailable -PrimaryRoute)) {
        $name = 'Discord-LAN'
        $reason = 'Основное подключение по кабелю подходит для сайтов и звонков Discord.'
        if ($Mode -eq 'PROXY') { $reason += ' Активен прокси. Проверьте голос в звонке.' }
    }
    if ($name -notin $Available) {
        $name = ''
        $reason = 'В этом комплекте нет подходящего автоматического варианта. Выберите профиль вручную.'
    }
    return [pscustomobject]@{ Name=$name; Reason=$reason; Mode=$Mode }
}

function Get-DefaultProfile {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $avail = @(Get-AvailableProfiles -Context $ctx -RunDir $ctx.RunDir)
    $pick = Get-NetFixProfileRecommendation -Available $avail -Sandbox:$ctx.IsSandbox
    if ($pick.Name) { return $pick.Name }
    if (Test-TcpTimestampsEnabled) {
        if ('Hybrid' -in $avail) { return 'Hybrid' }
    }
    if ('ALT2' -in $avail) { return 'ALT2' }
    if ($avail.Count -gt 0) { return $avail[0] }
    return 'ALT2'
}

function Verify-Own {
    param(
        [ValidateSet('auto', 'demand','either')][string]$ExpectedMode = 'either',
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $v = Assert-Owned -Context $ctx
    if (-not $v -or $v.Status -ne 'Running' -or $v.Mode -notin @('auto','demand') -or
        ($ExpectedMode -ne 'either' -and $v.Mode -ne $ExpectedMode)) {
        throw 'Не подтверждены работа и требуемый режим запуска службы NetFix.'
    }
    if ($v.ProcessId -le 0) {
        throw 'Не подтверждён процесс службы winws2.'
    }
    if (-not $ctx.IsSandbox) {
        $scExe = Join-Path ([Environment]::SystemDirectory) 'sc.exe'
        $out = & $scExe qc $ctx.ServiceName 2>&1
        if ($LASTEXITCODE -ne 0) { throw "sc.exe qc $($ctx.ServiceName) вернул $LASTEXITCODE. $($out -join ' ')" }
        if ((Get-Process -Id $v.ProcessId -ErrorAction Stop).ProcessName -ne 'winws2') {
            throw 'Не подтверждён процесс службы winws2.'
        }
    }
}

function Start-OwnSafely {
    param(
        [ValidateSet('auto', 'demand')][string]$FinalMode = 'auto',
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $before = Assert-Owned -Context $ctx
    if (-not $before -or $before.Status -ne 'Stopped' -or $before.Mode -ne 'demand') {
        throw 'Перед безопасным запуском не подтверждена остановленная собственная служба в ручном режиме.'
    }
    Assert-NoConflict -Old $null -Context $ctx
    try {
        Start-One -Name $ctx.ServiceName -Context $ctx
        Verify-Own -ExpectedMode 'demand' -Context $ctx
        Assert-NoConflict -Old $null -OwnAllowed -Context $ctx
        if ($FinalMode -eq 'auto') {
            Set-SvcMode -Name $ctx.ServiceName -Mode 'auto' -Context $ctx
            Verify-Own -ExpectedMode 'auto' -Context $ctx
        }
    } catch {
        if (Assert-Owned -Context $ctx) {
            Stop-One -Name $ctx.ServiceName -Context $ctx
            Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
        }
        throw
    }
}

function Start-NetFixService {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State) { [void](Read-State -Context $ctx) }
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') {
        throw 'Нет активной установки NetFix.'
    }
    $own = Assert-Owned -Context $ctx
    if (-not $own) { throw "Собственная служба $($ctx.ServiceName) не найдена." }
    if ($own.Status -eq 'Running') {
        Say 'Служба NetFix уже запущена.' OK $ctx
        return
    }
    if ($own.Mode -notin @('auto','demand')) { throw 'Запуск отключён или изменён извне. Проверьте конфигурацию службы.' }
    Assert-NetFixModeChange $ctx $ctx.State.Profile
    Assert-ActiveNetFixFiles $ctx $ctx.State.Profile (Get-StateAutoHostlist $ctx.State)
    Assert-NoConflict -Old $null -Context $ctx
    if ($own.Mode -ne 'demand') {
        Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
    }
    Start-OwnSafely -FinalMode $own.Mode -Context $ctx
    Say 'Служба NetFix запущена.' OK $ctx
}

function Stop-NetFixService {
    param(
        [switch]$ResetWinDivert,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State) { [void](Read-State -Context $ctx) }
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') {
        throw 'Нет активной установки NetFix.'
    }
    $own = Assert-Owned -Context $ctx
    if (-not $own) { throw "Собственная служба $($ctx.ServiceName) не найдена." }
    if ($own.Status -ne 'Stopped') {
        Stop-One -Name $ctx.ServiceName -Context $ctx
    }
    if ($ResetWinDivert) {
        try { Reset-OwnedWinDivert -Context $ctx } catch { Say "Не удалось выгрузить драйвер: $($_.Exception.Message)" WARN $ctx }
    }
    Say 'Служба NetFix остановлена.' OK $ctx
}

function Restore-NetFix {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -eq 'Restored') {
        if (Read-Svc -Name $ctx.ServiceName -Context $ctx) {
            throw 'У службы нет действующего снимка. Автоматическое удаление отменено.'
        }
        Say 'Активных изменений NetFix нет.' OK $ctx
        return
    }
    # Verify the original run while pending update IDs are still available.
    $owned = Assert-Owned -Context $ctx
    if ($owned -and $owned.DependentCount -gt 0) { throw 'Есть зависимые службы. Откат не начат.' }
    $originalPhase = $ctx.State.Phase
    $ctx.State.Phase = 'Restoring'
    try { Save-State -Context $ctx } catch {
        $ctx.State.Phase = $originalPhase
        throw
    }
    $failures = [Collections.Generic.List[string]]::new()
    try { Undo-Policies -Context $ctx } catch { $failures.Add($_.Exception.Message) }
    $safe = $false
    try { Remove-Own -Context $ctx; $safe = $true } catch { $failures.Add($_.Exception.Message) }
    if ($safe) { try { Reset-OwnedWinDivert -Context $ctx } catch { $failures.Add($_.Exception.Message) } }
    if ($safe -and $ctx.State.LegacyTouched) {
        try { Resume-Previous -Context $ctx } catch { $failures.Add($_.Exception.Message) }
    }
    if ($failures.Count) {
        throw ('Откат неполный. Состояние оставлено для повторного UNDO. ' + ($failures -join ' / '))
    }
    $ctx.State.Phase = 'Restored'
    $ctx.State.Pending = ''
    if ($ctx.State.PSObject.Properties.Name -contains 'PendingRunId') { $ctx.State.PendingRunId = '' }
    if ($ctx.State.PSObject.Properties.Name -contains 'EngineRollback') { $ctx.State.EngineRollback = $null }
    try { Save-State -Context $ctx } catch { $ctx.State.Phase = 'Restoring'; throw }
    Say 'Служба NetFix удалена. Откат подтверждён. Если меняли DNS браузеров, полностью перезапустите их.' OK $ctx
    Say "Снимки и неактивные файлы оставлены в $($ctx.InstallDir). Если пакет больше не нужен, эту папку можно удалить после выхода." INFO $ctx
}

function Undo-NetFix {
    param([psobject]$Context = $null)
    Restore-NetFix -Context $Context
}

function Get-NetFixInstallStamp {
    param($Context)
    Assert-PlainPath $Context.StatePath
    if (-not [IO.File]::Exists($Context.StatePath)) { return 'new' }
    return Get-FileSha256 $Context.StatePath
}

function Get-NetFixInstallCommandLine {
    param($Context, [string]$TargetProfile)
    $scriptFile = Join-Path $Context.BaseDir 'scripts\NetFix.ps1'
    Assert-PlainPath $scriptFile
    if ($TargetProfile -and ($TargetProfile -cnotmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,63}\z' -or
        -not $Context.Files.Contains("profiles\$TargetProfile.conf"))) {
        throw 'Выбранного профиля нет в этой версии NetFix. Обновите список профилей.'
    }
    $arguments = '-NoLogo -NoProfile -NonInteractive -STA -ExecutionPolicy Bypass -File "' + $scriptFile + '" -Action Install -GuiPrompt'
    $arguments += ' -InstallStamp ' + (Get-NetFixInstallStamp -Context $Context)
    if ($TargetProfile) { $arguments += ' -InstallProfile ' + $TargetProfile }
    if ($Context.Offline) { $arguments += ' -Offline' }
    return $arguments
}

function Invoke-NetFixElevatedInstall {
    param($Context, [string]$TargetProfile)
    if ($Context.IsSandbox) { throw 'Запрос прав запрещён в тестовом режиме.' }
    Test-Extracted -Context $Context
    $exe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
    $arguments = Get-NetFixInstallCommandLine -Context $Context -TargetProfile $TargetProfile
    try {
        $child = Start-Process -FilePath $exe -ArgumentList $arguments -Verb RunAs -PassThru -WindowStyle Hidden -ErrorAction Stop
    } catch {
        $reason = $_.Exception.GetBaseException()
        if ($reason -is [ComponentModel.Win32Exception] -and $reason.NativeErrorCode -eq 1223) {
            throw [OperationCanceledException]::new('Запрос Windows отменён.')
        }
        throw "Windows не смогла запустить установку. $($reason.Message)"
    }
    # Ждём только установщик. Запущенная им служба должна работать и после закрытия окна.
    try { $child.WaitForExit(); $code = $child.ExitCode } finally { $child.Dispose() }
    if ($code -eq 4) { throw [OperationCanceledException]::new('Установка отменена.') }
    if ($code -eq 5) { return 'Установка не завершена. Причина показана в окне установки.' }
    if ($code -ne 0) { throw "Установщик завершился с кодом $code. Распакуйте архив целиком и повторите запуск." }
    [void](Read-State -Context $Context)
    if (-not $Context.State -or $Context.State.Phase -ne 'Active') {
        throw [OperationCanceledException]::new('Установка отменена или восстановлена исходная конфигурация.')
    }
    return "Установленная версия $($Context.State.AppVersion). Профиль $($Context.State.Profile)."
}

function Install-NetFix {
    param(
        [psobject]$Context = $null,
        [string]$TargetProfile = '',
        [bool]$AutoHostlist = $false,
        [switch]$AutoConfirm,
        [switch]$SkipConfirm
    )
    $ctx = Resolve-NetFixContext $Context
    $confirmAll = $ctx.IsSandbox -and ($AutoConfirm -or $SkipConfirm)
    if ($ctx.State -and $ctx.State.Phase -in @('Prepared', 'Installing', 'TrialInstall', 'CommittingInstall', 'Restoring')) {
        Restore-NetFix -Context $ctx
        Say 'Незавершённое подтверждение первой установки: возвращена исходная конфигурация.' WARN $ctx
        return
    }
    if ($ctx.State -and $ctx.State.Phase -ne 'Restored') {
        if ($ctx.State.Phase -eq 'Active') {
            $installedVer = [version]'0.0.0'
            if (($ctx.State.PSObject.Properties.Name -contains 'AppVersion') -and $ctx.State.AppVersion -cmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}$') {
                $installedVer = [version]$ctx.State.AppVersion
            }
            $packVer = [version]$ctx.AppVersion
            if ($packVer -lt $installedVer) {
                Say "На ПК уже установлена более новая версия $installedVer (эта папка: $packVer). Откат версии через INSTALL.bat не выполняется; файлы в $($ctx.InstallDir) оставлены без изменений." WARN $ctx
                return
            }
            if ($packVer -gt $installedVer -and [IO.Directory]::Exists((Join-Path $ctx.BaseDir 'payload'))) {
                Say "Обнаружена активная версия $installedVer; обновляю до $packVer с проверкой совместимости и сохранением списков..." INFO $ctx
                Apply-NetFixUpdate -Context $ctx
                return
            }
            if (!$ctx.IsSandbox -and $ctx.State.Profile -ne 'VPN-Safe') { Assert-NetFixModeChange $ctx $ctx.State.Profile }
            if ($ctx.BaseDir -ine $ctx.InstallDir) { Test-Source -Context $ctx }
            Test-Engine -Context $ctx
            $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
            $profKey = 'profiles\' + $ctx.State.Profile + '.conf'
            if ($manifest.Contains($profKey)) {
                Test-NetFixFileHash -Path (Join-Path $ctx.RunDir 'active.conf') -Expected $manifest[$profKey]
            }
            Verify-Own -Context $ctx
            $updated = Sync-RescueFiles -Context $ctx
            if ($updated -gt 0) { Say "Обновлены файлы оболочки в $($ctx.InstallDir) ($updated шт.)." OK $ctx }
            $argsPath = Get-ActiveArgsPath -Context $ctx
            Assert-PlainPath $argsPath
            $expectedArgs = Get-ProfileArgs -Name $ctx.State.Profile -AutoHostlist (Get-StateAutoHostlist $ctx.State) -Context $ctx
            $legacy = (Assert-Owned -Context $ctx).Image -cne (Get-OwnImage -Context $ctx)
            if ($legacy -or -not [IO.File]::Exists($argsPath) -or [IO.File]::ReadAllText($argsPath, $script:Utf8) -cne $expectedArgs) {
                Switch-Profile -Name $ctx.State.Profile -RefreshLaunch -AutoAccept -Context $ctx
                if ($legacy) {
                    $oldDbg = Get-AutoHostlistDebugPath -Context $ctx
                    if ($oldDbg -and [IO.File]::Exists($oldDbg)) {
                        try { Assert-PlainPath $oldDbg; [IO.File]::Delete($oldDbg) }
                        catch { Say 'Старый отладочный журнал оставлен на диске.' WARN $ctx }
                    }
                }
            }
            Remove-InactiveRuns -Silent:$confirmAll -Context $ctx
            if (-not ($ctx.State.PSObject.Properties.Name -contains 'AppVersion') -or $ctx.State.AppVersion -cne $ctx.AppVersion) {
                $ctx.State | Add-Member -NotePropertyName AppVersion -NotePropertyValue $ctx.AppVersion -Force
                Save-State -Context $ctx
            }
            Say "Версия $($ctx.AppVersion) уже установлена; файлы оболочки и служба в актуальном состоянии. Настройки доступны в OPTIONS.bat." OK $ctx
            return
        }
        throw 'Предыдущая операция не завершилась. Используйте UNDO.bat, затем повторите установку.'
    }
    if (Read-Svc -Name $ctx.ServiceName -Context $ctx) { throw 'Имя службы занято другой установкой. Система не изменена.' }
    Test-Source -Context $ctx
    $old = Get-Previous -Context $ctx
    Assert-NoConflict -Old $old -Context $ctx
    if (-not $ctx.IsSandbox) {
        $ctx.EngineRoot = $ctx.InstallDir
    }
    $parentPath = ''; $selector = Join-Path $ctx.BaseDir 'INSTALL-PATH.txt'
    if ([IO.File]::Exists($selector)) {
        Assert-PlainPath $selector
        if ((Get-Item -LiteralPath $selector).Length -gt 1024) { throw 'INSTALL-PATH.txt слишком длинный.' }
        $parentPath = Test-NetFixProtectedDir -Path ([IO.File]::ReadAllText($selector).Trim()) -Context $ctx
        $ctx.EngineRoot = Join-Path $parentPath 'NetFix FriendPack 2'
        if ([IO.Directory]::Exists($ctx.EngineRoot)) { [void](Test-NetFixProtectedDir -Path $ctx.EngineRoot -Context $ctx) }
    }
    foreach ($d in @($ctx.InstallDir, (Join-Path $ctx.InstallDir 'scripts'), $ctx.EngineRoot, (Join-Path $ctx.EngineRoot 'runs')) | Select-Object -Unique) {
        if ([IO.Directory]::Exists($d)) { [void](Test-NetFixProtectedDir -Path $d -Context $ctx) }
    }
    Say ("Рабочие файлы: " + $ctx.EngineRoot + '. Чужие файлы не перезаписываются.') INFO $ctx
    $which = if ($TargetProfile) { $TargetProfile } else { Get-DefaultProfile -Context $ctx }
    Assert-NetFixModeChange $ctx $which
    if ($which -in @('VPN-Safe','Discord-LAN')) { $AutoHostlist = $false }
    Say "Выбран профиль $which. Автообучение включено: $AutoHostlist." INFO $ctx
    Say 'Сначала NetFix запустится для проверки. Автозапуск включится только с вашего согласия.' INFO $ctx
    Say 'DNS и политики браузеров, питание, порты и настройки адаптера не меняются.' INFO $ctx
    if ($old) { Say 'Обнаружена прежняя служба zapret. На время пробы она будет остановлена, а её автозапуск сохранён до принятия. UNDO вернёт исходный режим и состояние. Файлы не удаляются.' WARN $ctx }
    if ($old -and -not $confirmAll -and -not (Ask 'Остановить прежнюю службу на время работы новой и сохранить её для отката?' $ctx)) {
        Say 'Установка отменена.' INFO $ctx
        return
    }
    Assert-NetFixModeChange $ctx $which
    $oldState = $ctx.State
    $preparedId = [guid]::NewGuid().ToString('N')
    $preparedDir = Join-Path (Join-Path $ctx.EngineRoot 'runs') $preparedId
    if (Test-Path -LiteralPath $preparedDir) { throw 'Папка нового снимка уже существует.' }
    try {
        [void](Use-Run -Id $preparedId -Context $ctx)
        Copy-Engine -Context $ctx
        if ($old) { Merge-PreviousLists -Previous $old -Context $ctx }
        Test-Profile -Name $which -AutoHostlist $AutoHostlist -Context $ctx -WebLists $false
        Set-ActiveProfile -Name $which -AutoHostlist $AutoHostlist -Context $ctx -WebLists $false
        $ahlPath = Get-AutoHostlistPath -Context $ctx
        if (-not [IO.File]::Exists($ahlPath)) { [IO.File]::WriteAllText($ahlPath, '', $script:Utf8) }
    } catch {
        $setupErr = $_.Exception.Message
        if ($ctx.LogFile -and [IO.File]::Exists($ctx.LogFile)) {
            try {
                $lastErr = Join-Path $ctx.InstallDir 'last-install-error.log'
                Write-NetFixBytes -Path $lastErr -Bytes ([IO.File]::ReadAllBytes($ctx.LogFile))
                if (-not $ctx.IsSandbox) { Write-Host "Журнал ошибки установки сохранён: $lastErr" -ForegroundColor Yellow }
            } catch { $setupErr += ' Не удалось сохранить копию журнала ошибки установки.' }
        }
        $ctx.LogFile = $null
        if ([IO.Directory]::Exists($preparedDir)) {
            try {
                Assert-NetFixPlainTree $preparedDir
                Remove-Item -LiteralPath $preparedDir -Recurse -Force -ErrorAction Stop
            } catch { Say "Папка незавершённой установки сохранена: $preparedDir" WARN $ctx }
        }
        $ctx.RunDir = $null
        throw $setupErr
    }
    $ctx.State = [pscustomobject]@{
        Format              = 'NetFix-2.1'
        AppVersion          = $ctx.AppVersion
        EngineParent        = $parentPath
        Id                  = (Split-Path -Leaf $ctx.RunDir)
        Created             = (Get-Date -Format o)
        Phase               = 'Prepared'
        Profile             = $which
        Pending             = ''
        PendingRunId        = ''
        AutoHostlist        = $AutoHostlist
        PendingAutoHostlist = $null
        Previous            = $old
        LegacyTouched       = $false
        Policies            = @()
        EngineRollback      = $null
    }
    try {
        Write-Atomic -Path (Join-Path $ctx.RunDir 'before.json') -Content ($ctx.State | ConvertTo-Json -Depth 10)
        Save-State -Context $ctx
    } catch {
        $why = $_.Exception.Message
        $ctx.LogFile = $null
        $ctx.State = $oldState
        # При сбое чтения после замены state.json снимок может уже использоваться журналом.
        if (-not [IO.File]::Exists($ctx.StatePath)) {
            try {
                Assert-NetFixPlainTree $preparedDir
                Remove-Item -LiteralPath $preparedDir -Recurse -Force -ErrorAction Stop
            } catch { Say "Папка незавершённой установки сохранена: $preparedDir" WARN $ctx }
        }
        $ctx.RunDir = $null
        throw "Не удалось записать журнал установки. Службы не изменены. $why"
    }
    try {
        $ctx.State.Phase = 'Installing'
        Save-State -Context $ctx
        Add-Own -Context $ctx
        if ($old) { Suspend-Previous -Context $ctx }
        Reset-OwnedWinDivert -Context $ctx
        Start-OwnSafely -FinalMode 'demand' -Context $ctx
        $ctx.State.Phase = 'TrialInstall'
        Save-State -Context $ctx
    } catch {
        $why = $_.Exception.Message
        Say "Не удалось закончить установку. $why" FAIL $ctx
        Restore-NetFix -Context $ctx
        throw 'Установка не выполнена. Исходное состояние служб восстановлено.'
    }
    Say "NetFix запущен. Выбран профиль $which." OK $ctx
    Say 'Для проверки подключения запустите CHECK.bat. Настройки доступны в OPTIONS.bat.' INFO $ctx
    Say "Копия UNDO.bat находится в $($ctx.InstallDir)" INFO $ctx
    Say 'Повторите действие, которое раньше не удавалось. Например, запустите видео или начните звонок.' INFO $ctx
    $confirmed = $confirmAll
    if (-not $confirmed) {
        try {
            $confirmed = Ask 'Откройте нужный сайт или приложение. Убедитесь, что другие сайты открываются как раньше. Всё работает? «Да» сохранит настройки и включит запуск вместе с Windows. «Нет» отменит установку.' $ctx
        } catch {
            Restore-NetFix -Context $ctx
            throw
        }
    }
    if (-not $confirmed) {
        Restore-NetFix -Context $ctx
        Say 'Пробный запуск отменён. Прежняя конфигурация восстановлена.' WARN $ctx
        return
    }
    try {
        $ctx.State.Phase = 'CommittingInstall'; Save-State -Context $ctx
        Verify-Own -ExpectedMode 'demand' -Context $ctx
        Assert-NoConflict -Old $null -OwnAllowed -Context $ctx
        Commit-Previous -Context $ctx
        Set-SvcMode -Name $ctx.ServiceName -Mode 'auto' -Context $ctx
        Verify-Own -ExpectedMode 'auto' -Context $ctx
        $ctx.State.Phase = 'Active'; Save-State -Context $ctx
    } catch {
        Restore-NetFix -Context $ctx
        throw 'Не удалось сохранить подтверждённую установку. Исходная конфигурация восстановлена.'
    }
    Say 'Настройки сохранены. NetFix будет запускаться вместе с Windows.' OK $ctx
}

function Switch-Profile {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [switch]$Revert,
        [switch]$AutoAccept,
        [Nullable[bool]]$ConfirmDecision = $null,
        [switch]$SkipTrial,
        [psobject]$Context = $null,
        [switch]$RefreshLaunch,
        [Nullable[bool]]$WebLists = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { throw 'Нет активной установки.' }
    $previous = $ctx.State.Profile
    if ($RefreshLaunch -and $Name -ne $previous) { throw 'Восстановление команды запуска возможно только для текущего профиля.' }
    $editingLists = $null -ne $WebLists
    if ($editingLists) {
        if ($Name -ne $previous -or $Name -notin @('VPN-Safe','Discord-LAN') -or $RefreshLaunch -or $Revert) {
            throw 'Изменить подключение личных списков можно только для текущего веб-профиля.'
        }
        if ([bool]$WebLists -eq (Get-NetFixWebListsEnabled $ctx.State)) { return }
        Assert-ActiveNetFixFiles $ctx $previous (Get-StateAutoHostlist $ctx.State)
    } elseif ($Name -eq $previous -and -not $RefreshLaunch) { Say 'Этот профиль уже выбран.' INFO $ctx; return }
    Assert-NetFixModeChange $ctx $Name
    $oldAhl = Get-StateAutoHostlist $ctx.State
    $ahl = $oldAhl -and $Name -notin @('VPN-Safe','Discord-LAN')
    Verify-Own -Context $ctx
    $originalService = Assert-Owned -Context $ctx
    if (-not $originalService -or $originalService.DependentCount) { throw 'Служба не подтверждена или от неё зависят другие службы.' }
    $mode = $originalService.Mode
    Test-Profile -Name $Name -AutoHostlist $ahl -Context $ctx -WebLists $WebLists
    $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
    $prevKey = 'profiles\' + $previous + '.conf'
    if ($manifest.Contains($prevKey)) {
        Test-NetFixFileHash -Path (Join-Path $ctx.RunDir 'active.conf') -Expected $manifest[$prevKey]
    }
    if ($RefreshLaunch) {
        # Исправляем только аргументы из проверенного профиля. При блокировке файла служба не останавливается.
        $path = Get-ActiveArgsPath -Context $ctx
        Assert-PlainPath $path
        $expected = Get-ProfileArgs -Name $Name -AutoHostlist $ahl -Context $ctx
        if (-not [IO.File]::Exists($path) -or [IO.File]::ReadAllText($path, $script:Utf8) -cne $expected) {
            Write-Atomic -Path $path -Content $expected
        }
        Assert-ActiveNetFixFiles $ctx $Name $ahl
    }
    $useTrial = (-not $editingLists -and -not $Revert -and -not $SkipTrial -and -not $AutoAccept -and $null -eq $ConfirmDecision)
    $baseline = if ($useTrial) { Start-ProfileTrial -Context $ctx } else { $null }
    $saved = $ctx.State.PSObject.Copy()
    $ctx.State.Pending = $Name
    $ctx.State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $ahl -Force
    $ctx.State | Add-Member -NotePropertyName PreviousMode -NotePropertyValue $mode -Force
    $ctx.State.Phase = 'Switching'
    try { Save-State -Context $ctx } catch { $ctx.State = $saved; throw }
    $trial = $ctx.State.PSObject.Copy()
    $rollbackReason = $null
    $rejected = $false
    $stopped = $false
    try {
        Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
        Stop-One -Name $ctx.ServiceName -Context $ctx
        $stopped = $true
        if (-not $RefreshLaunch) { Set-ActiveProfile -Name $Name -AutoHostlist $ahl -Context $ctx -WebLists $WebLists }
        Set-OwnImage -Context $ctx
        Start-OwnSafely -FinalMode 'demand' -Context $ctx
        if (-not $RefreshLaunch -and -not $editingLists) { Say 'Проверьте нужный сайт или приложение с новым профилем. Убедитесь, что другие сайты открываются как раньше.' INFO $ctx }
        $accepted = $true
        if ($null -ne $ConfirmDecision) {
            $accepted = [bool]$ConfirmDecision
        } elseif ($AutoAccept -or $Revert) {
            $accepted = $true
        } elseif ($editingLists) {
            $accepted = Ask 'Проверьте нужный сайт. Оставить изменение списков? «Нет» вернёт прежний режим.' $ctx
        } else {
            $accepted = Confirm-ProfileTrial -Before $baseline -Context $ctx
        }
        if (-not $accepted) {
            $rejected = $true
        } else {
            Assert-NoConflict -Old $null -OwnAllowed -Context $ctx
            if ($mode -eq 'auto') { Set-SvcMode -Name $ctx.ServiceName -Mode 'auto' -Context $ctx }
            Verify-Own -ExpectedMode $mode -Context $ctx
            $ctx.State | Add-Member -NotePropertyName AutoHostlist -NotePropertyValue $ahl -Force
            if ($editingLists) { $ctx.State | Add-Member -NotePropertyName WebLists -NotePropertyValue ([bool]$WebLists) -Force }
            elseif (-not $RefreshLaunch) { $ctx.State | Add-Member -NotePropertyName PreviousProfile -NotePropertyValue $previous -Force }
            $ctx.State.Profile = $Name
            $ctx.State.Pending = ''
            $ctx.State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
            $ctx.State.Phase = 'Active'
            Save-State -Context $ctx
            if ($RefreshLaunch) { Say 'Команда запуска и active.args синхронизированы. Служба проверена.' OK $ctx }
            elseif ($editingLists) { Say 'Изменение личных списков применено. Профиль сохранён.' OK $ctx }
            else { Say "Выбран профиль $Name. Чтобы вернуть прежние настройки подключения, выберите $previous." OK $ctx }
            return
        }
    } catch {
        $rollbackReason = $_.Exception.Message
        if (-not $stopped -and (Restore-NetFixUnstoppedService $ctx $originalService $saved)) {
            throw "Переключение отменено до остановки службы. Прежний режим сохранён. $rollbackReason"
        }
        if ($RefreshLaunch) { Say 'Сбой синхронизации запуска. Восстанавливаю работу службы.' WARN $ctx }
        elseif ($editingLists) { Say 'Не удалось изменить списки. Восстанавливаю прежний режим.' WARN $ctx }
        else { Say 'Смена профиля не удалась. Возвращаю прежний.' WARN $ctx }
    }
    $ctx.State = $trial
    if (-not (Assert-Owned -Context $ctx)) { throw 'Собственная служба исчезла во время пробы; журнал сохранён. Необходимо восстановление.' }
    Stop-One -Name $ctx.ServiceName -Context $ctx
    if (-not $RefreshLaunch) { Set-ActiveProfile -Name $previous -AutoHostlist $oldAhl -Context $ctx }
    else { Assert-ActiveNetFixFiles $ctx $previous $oldAhl }
    if ($originalService.Image -ceq (Get-OwnImage -Context $ctx)) {
        Set-OwnImage -Context $ctx
    } elseif ((Assert-Owned -Context $ctx).Image -cne $originalService.Image) {
        # Восстанавливаем только ранее подтверждённую Assert-Owned длинную команду.
        $ctx.ServiceRunner.SetImagePath($ctx.ServiceName, $originalService.Image)
        if ((Assert-Owned -Context $ctx).Image -cne $originalService.Image) { throw 'Не удалось вернуть команду запуска службы.' }
    }
    Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
    try {
        Start-OwnSafely -FinalMode $mode -Context $ctx
    } catch {
        Say 'Не удалось безопасно запустить прежний профиль. Конфигурация сохранена, служба оставлена остановленной до устранения препятствия. Повторите INSTALL/OPTIONS для восстановления. Не завершайте чужие процессы принудительно.' WARN $ctx
        throw
    }
    $ctx.State = $saved
    try { Save-State -Context $ctx } catch { $ctx.State = $trial; throw }
    if ($rejected) {
        if ($editingLists) { Say 'Восстановлен прежний режим личных списков.' INFO $ctx; return }
        Say "Профиль $Name не принят. Восстановлен $previous." WARN $ctx
        return
    }
    if ($RefreshLaunch) { throw "Сбой синхронизации запуска. Прежний профиль $previous работает. $rollbackReason" }
    if ($editingLists) { throw "Режим списков восстановлен. $rollbackReason" }
    throw "Профиль не сменился. Восстановлен $previous. $rollbackReason"
}

function Set-NetFixWebListMode {
    [CmdletBinding(SupportsShouldProcess=$true)]
    param([Parameter(Mandatory=$true)][bool]$Enabled, [psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active' -or $ctx.State.Profile -notin @('VPN-Safe','Discord-LAN')) {
        throw 'Для этого действия нужен активный профиль VPN-Safe или Discord-LAN.'
    }
    if ($Enabled -eq (Get-NetFixWebListsEnabled $ctx.State)) { return }
    if (-not $PSCmdlet.ShouldProcess($ctx.State.Profile, 'Изменить подключение личных списков и перезапустить службу')) { return }
    $question = if ($Enabled) {
        'Подключить общий и дополнительный списки для HTTPS в VPN-Safe и Discord-LAN? Будут использоваться все записи, включая примеры из комплекта. Исключения сохранятся.'
    } else {
        'Отключить общий и дополнительный списки в VPN-Safe и Discord-LAN? Адреса останутся сохранены.'
    }
    if (-not (Ask "$question Служба перезапустится для проверки." $ctx)) { return }
    # Журнал Switching сохраняет прежний режим вплоть до успешного подтверждения.
    Switch-Profile -Name $ctx.State.Profile -WebLists $Enabled -Context $ctx
}

function Set-AutoHostlist {
    param(
        [Parameter(Mandatory = $true)][bool]$Enabled,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { throw 'Нет активной установки.' }
    if ($Enabled -and $ctx.State.Profile -in @('VPN-Safe','Discord-LAN')) {
        throw "Профиль $($ctx.State.Profile) не поддерживает автообучение."
    }
    Verify-Own -Context $ctx
    if ($Enabled) { Assert-NetFixModeChange $ctx $ctx.State.Profile }
    else { Assert-NetFixRestartAllowed $ctx }
    $prev = Get-StateAutoHostlist $ctx.State
    if ($Enabled -eq $prev) { Say ('Autohostlist уже ' + $(if ($Enabled) { 'включён.' } else { 'выключен.' })) INFO $ctx; return }
    $prof = $ctx.State.Profile
    Test-Profile -Name $prof -AutoHostlist $Enabled -Context $ctx
    $ahlPath = Get-AutoHostlistPath -Context $ctx
    if ($Enabled -and -not [IO.File]::Exists($ahlPath)) { [IO.File]::WriteAllText($ahlPath, '', $script:Utf8) }
    $originalService = Assert-Owned -Context $ctx
    if (-not $originalService -or $originalService.DependentCount) { throw 'Служба не подтверждена или от неё зависят другие службы.' }
    $mode = $originalService.Mode
    $saved = $ctx.State.PSObject.Copy()
    $ctx.State | Add-Member -NotePropertyName PreviousMode -NotePropertyValue $mode -Force
    $ctx.State.Pending = $prof
    $ctx.State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $Enabled -Force
    $ctx.State.Phase = 'Switching'
    try { Save-State -Context $ctx } catch { $ctx.State = $saved; throw }
    $trial = $ctx.State.PSObject.Copy()
    $why = ''
    $stopped = $false
    try {
        Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
        Stop-One -Name $ctx.ServiceName -Context $ctx
        $stopped = $true
        Set-ActiveProfile -Name $prof -AutoHostlist $Enabled -Context $ctx
        Set-OwnImage -Context $ctx
        Start-OwnSafely -FinalMode $mode -Context $ctx
        $ctx.State | Add-Member -NotePropertyName AutoHostlist -NotePropertyValue $Enabled -Force
        $ctx.State.Pending = ''
        $ctx.State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
        $ctx.State.Phase = 'Active'
        Save-State -Context $ctx
        Say ('Автоопределение заблокированных сайтов (autohostlist): ' + $(if ($Enabled) { 'ВКЛ.' } else { 'ВЫКЛ.' })) OK $ctx
        return
    } catch {
        $why = $_.Exception.Message
        if (-not $stopped -and (Restore-NetFixUnstoppedService $ctx $originalService $saved)) {
            throw "Изменение автообучения отменено до остановки службы. Прежний режим сохранён. $why"
        }
        Say 'Переключение autohostlist не удалось. Возвращаю прежнее состояние.' WARN $ctx
    }
    $ctx.State = $trial
    if (-not (Assert-Owned -Context $ctx)) { throw 'Собственная служба исчезла во время переключения autohostlist; журнал сохранён.' }
    Stop-One -Name $ctx.ServiceName -Context $ctx
    Set-ActiveProfile -Name $prof -AutoHostlist $prev -Context $ctx
    Set-OwnImage -Context $ctx
    Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
    try {
        Start-OwnSafely -FinalMode $mode -Context $ctx
    } catch {
        Say 'Не удалось безопасно запустить прежнюю конфигурацию. Повторите INSTALL/OPTIONS для восстановления.' WARN $ctx
        throw
    }
    $ctx.State = $saved
    try { Save-State -Context $ctx } catch { $ctx.State = $trial; throw }
    throw "Не удалось переключить autohostlist. Восстановлено прежнее состояние. $why"
}

function Assert-NetFixListLine {
    param([string]$Name, [string]$Line)
    if ($Line -match '[\r\n\x00]') { throw 'Перенос строки или нулевой байт внутри записи.' }
    $val = ($Line -replace '\s*#.*$', '').Trim()
    if (-not $val) { return }
    if ($Name -like 'ipset-*') {
        $parts = $val.Split('/')
        $ip = $null
        if ($parts.Count -gt 2 -or $parts[0] -notmatch '^[0-9a-f:.]+$' -or
            -not [Net.IPAddress]::TryParse($parts[0], [ref]$ip) -or
            ($ip.AddressFamily -eq 'InterNetwork' -and $ip.ToString() -cne $parts[0]) -or
            ($parts.Count -eq 2 -and ($parts[1] -notmatch '^(0|[1-9][0-9]{0,2})$' -or
                [int]$parts[1] -gt (8 * $ip.GetAddressBytes().Length)))) {
            throw "Неверный IP-адрес или префикс CIDR: $val"
        }
    } else {
        if ($val.StartsWith('^')) { $val = $val.Substring(1) }
        [void](Test-NetFixHostName $val)
    }
}

function Assert-ActiveNetFixFiles {
    param([psobject]$Context, [string]$Name, [bool]$AutoHostlist)
    $ctx = Resolve-NetFixContext $Context
    Test-Engine -Context $ctx
    $manifest = Get-RunFileManifest -Context $ctx
    Test-NetFixFileHash -Path (Join-Path $ctx.RunDir 'active.conf') -Expected $manifest["profiles\$Name.conf"]
    $argsPath = Get-ActiveArgsPath -Context $ctx
    Assert-PlainPath $argsPath
    $expected = Get-ProfileArgs -Name $Name -AutoHostlist $AutoHostlist -Context $ctx
    if (-not [IO.File]::Exists($argsPath) -or [IO.File]::ReadAllText($argsPath, $script:Utf8) -cne $expected) {
        throw 'Файл active.args не соответствует выбранному профилю. Проверьте установку через INSTALL.bat.'
    }
}

# Списки и шаблон меняются одной операцией. При ошибке возвращаем исходные байты, включая BOM и комментарии.
function Test-NetFixListInUse {
    param([string]$Name, $Context)
    if ($Name -eq 'autohostlist.txt') { return (Get-StateAutoHostlist $Context.State) }
    if ($Context.State.Profile -in @('VPN-Safe','Discord-LAN') -and $Name -in @('list-general-user.txt','list-custom-user.txt')) {
        return Get-NetFixWebListsEnabled $Context.State
    }
    $profileText = Get-ProfileText -Name $Context.State.Profile -Context $Context
    return $profileText -match ('[/\\]' + [regex]::Escape($Name) + '(?=["\s]|$)')
}

function Set-NetFixRunFiles {
    param([Collections.IDictionary]$Files, [switch]$Restart, [scriptblock]$ConfirmChange, [psobject]$Context, [hashtable]$Expected = @{})
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active' -or -not $ctx.RunDir) { throw 'Нет активной установки.' }
    $previous = @{}
    $changed = [Collections.Generic.List[string]]::new()
    foreach ($rel in $Files.Keys) {
        if ($rel -notin @('lists\list-general-user.txt','lists\list-custom-user.txt','lists\list-exclude-user.txt',
            'lists\ipset-exclude-user.txt','lists\autohostlist.txt','bin\ACTIVE_DISCORD_UDP.bin')) { throw "Недопустимый файл: $rel" }
        $path = Join-Path $ctx.RunDir $rel
        Assert-PlainPath $path
        if (-not [IO.File]::Exists($path)) { throw "Файл отсутствует: $path" }
        if ((Get-Item -LiteralPath $path).Length -gt 2MB -or $Files[$rel].Length -gt 2MB) { throw "Файл больше 2 МиБ: $rel" }
        $bytes = [IO.File]::ReadAllBytes($path)
        if ($Expected.ContainsKey($rel) -and (Get-FileSha256 $path) -ine $Expected[$rel]) { throw "Файл уже изменился: $rel. Обновите список." }
        if (-not [Linq.Enumerable]::SequenceEqual([byte[]]$bytes, [byte[]]$Files[$rel])) { $previous[$rel] = $bytes }
    }
    if (-not $previous.Count) { return }
    $own = Assert-Owned -Context $ctx
    if (-not $own -or $own.Status -notin @('Running','Stopped')) { throw 'Служба отсутствует или занята.' }
    $restartNow = $Restart -and $own.Status -eq 'Running'
    if ($restartNow) {
        $restartNow = $false
        foreach ($rel in $previous.Keys) {
            if ($rel -notlike 'lists\*' -or (Test-NetFixListInUse ([IO.Path]::GetFileName($rel)) $ctx)) {
                $restartNow = $true
                break
            }
        }
        if (-not $restartNow) { Say "Профиль $($ctx.State.Profile) не читает изменённый список. Служба продолжит работу без перезапуска." INFO $ctx }
    }
    if ($restartNow) {
        Assert-NetFixModeChange $ctx $ctx.State.Profile
        Verify-Own -ExpectedMode $own.Mode -Context $ctx
        Assert-ActiveNetFixFiles $ctx $ctx.State.Profile (Get-StateAutoHostlist $ctx.State)
    }
    $rejected = $false
    try {
        if ($restartNow) { Stop-One -Name $ctx.ServiceName -Context $ctx }
        foreach ($rel in $previous.Keys) {
            $path = Join-Path $ctx.RunDir $rel
            if (-not [Linq.Enumerable]::SequenceEqual([byte[]]$previous[$rel], [IO.File]::ReadAllBytes($path))) {
                throw "Файл изменился параллельно: $rel. Повторите операцию."
            }
            Write-NetFixBytes -Path $path -Bytes $Files[$rel] -KeepPrevious
            $changed.Add($rel)
            if (-not [Linq.Enumerable]::SequenceEqual([byte[]]$Files[$rel], [IO.File]::ReadAllBytes($path))) {
                throw "Запись не подтверждена: $rel"
            }
        }
        if ($restartNow) {
            Assert-NoConflict -Old $null -Context $ctx
            Start-One -Name $ctx.ServiceName -Context $ctx
            Verify-Own -ExpectedMode $own.Mode -Context $ctx
        }
        if (-not $ConfirmChange -or (& $ConfirmChange)) { return }
        $rejected = $true
        throw 'Пользователь отменил пробу.'
    } catch {
        $why = $_.Exception.Message
        try {
            if ($restartNow -and $changed.Count) { Stop-One -Name $ctx.ServiceName -Context $ctx }
            foreach ($rel in $changed) { Write-NetFixBytes -Path (Join-Path $ctx.RunDir $rel) -Bytes $previous[$rel] }
            if ($restartNow) {
                if ((Assert-Owned -Context $ctx).Status -eq 'Stopped') { Assert-NoConflict -Old $null -Context $ctx }
                Start-One -Name $ctx.ServiceName -Context $ctx
                Verify-Own -ExpectedMode $own.Mode -Context $ctx
            }
        } catch { throw "Не удалось полностью отменить изменения: $($_.Exception.Message). Исходная ошибка: $why" }
        if ($rejected) { Say 'Проба отменена. Восстановлены прежние файлы.' WARN $ctx; return }
        throw "Изменения отменены. $why"
    }
}

function Read-UserList {
    param(
        [Parameter(Mandatory = $true)][string]$ListFileName,
        [psobject]$Context = $null,
        [switch]$IncludeComments
    )
    $ctx = Resolve-NetFixContext $Context
    $allowed = @(
        'list-general.txt', 'list-google.txt', 'list-exclude.txt', 'ipset-all.txt', 'ipset-exclude.txt',
        'list-general-user.txt', 'list-custom-user.txt', 'list-exclude-user.txt', 'ipset-exclude-user.txt',
        'managed-web.txt', 'managed-direct.txt', 'managed-direct-ip.txt', 'autohostlist.txt'
    )
    if ($ListFileName -notin $allowed) { throw "Недопустимое имя списка: $ListFileName" }
    $path = if ($ctx.RunDir -and [IO.Directory]::Exists((Join-Path $ctx.RunDir 'lists'))) {
        Join-Path $ctx.RunDir ('lists\' + $ListFileName)
    } else {
        Join-Path $ctx.BaseDir ('payload\lists\' + $ListFileName)
    }
    if (-not [IO.File]::Exists($path)) { return @() }
    Assert-PlainPath $path
    if ((Get-Item -LiteralPath $path).Length -gt 2MB) { throw "Список больше 2 МиБ: $path" }
    if ($IncludeComments) { return [IO.File]::ReadAllLines($path, [Text.UTF8Encoding]::new($false,$true)) }
    return @([IO.File]::ReadAllLines($path, $script:Utf8) | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') })
}

function Save-UserList {
    param(
        [Parameter(Mandatory = $true)][string]$ListFileName,
        [AllowEmptyCollection()][string[]]$Lines,
        [switch]$RestartServiceIfActive,
        [psobject]$Context = $null,
        [string]$ExpectedHash = ''
    )
    $ctx = Resolve-NetFixContext $Context
    $editable = @('list-general-user.txt', 'list-custom-user.txt', 'list-exclude-user.txt', 'ipset-exclude-user.txt', 'autohostlist.txt')
    if ($ListFileName -notin $editable) { throw "Список $ListFileName доступен только для чтения." }
    $clean = [Collections.Generic.List[string]]::new()
    $i = 0
    foreach ($raw in $Lines) {
        $i++
        try { Assert-NetFixListLine $ListFileName $raw } catch { throw "$ListFileName, строка $($i): $($_.Exception.Message)" }
        if ($raw.Trim()) { $clean.Add($raw) }
    }
    $text = if ($clean.Count) { ($clean.ToArray() -join "`r`n") + "`r`n" } elseif ($ListFileName -eq 'autohostlist.txt') { '' } else { "# NetFix user list`r`n" }
    $rel = "lists\$ListFileName"
    $expected = @{}
    if ($ExpectedHash) { $expected[$rel] = $ExpectedHash }
    Set-NetFixRunFiles -Files @{ $rel = $script:Utf8.GetBytes($text) } -Expected $expected -Restart:$RestartServiceIfActive -Context $ctx
    return $clean.Count
}

function Add-NetFixDomainChange {
    param($Changes, $Expected, [string]$Name, [string]$Domain, $Context)
    if ($Name -notin @('list-general-user.txt','list-custom-user.txt','list-exclude-user.txt','autohostlist.txt')) { throw "Нельзя добавлять домены в $Name." }
    $rel = "lists\$Name"
    $expected[$rel] = Get-FileSha256 (Join-Path $Context.RunDir $rel)
    $lines = @(Read-UserList -ListFileName $Name -IncludeComments -Context $Context)
    foreach ($line in $lines) {
        if (($line -replace '#.*$', '').Trim().TrimStart('^') -ieq $Domain) { return }
    }
    $Changes[$rel] = $script:Utf8.GetBytes((($lines + $Domain) -join "`r`n") + "`r`n")
}

function Add-DomainToUserList {
    param(
        [Parameter(Mandatory = $true)][string]$ListFileName,
        [Parameter(Mandatory = $true)][string]$Domain,
        [psobject]$Context = $null,
        [switch]$RestartServiceIfActive
    )
    $ctx = Resolve-NetFixContext $Context
    $dom = Test-NetFixHostName $Domain
    $changes = @{}
    $expected = @{}
    Add-NetFixDomainChange $changes $expected $ListFileName $dom $ctx
    if (-not $changes.Count) { return $false }
    Set-NetFixRunFiles -Files $changes -Expected $expected -Restart:$RestartServiceIfActive -Context $ctx
    return $true
}

function Add-NetFixGeneralSite {
    param([Parameter(Mandatory=$true)][string]$Domain, [psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $dom = Test-NetFixHostName $Domain
    $used = Test-NetFixListInUse 'list-general-user.txt' $ctx
    $excluded = ''
    foreach ($name in @('list-exclude.txt','list-exclude-user.txt','managed-direct.txt')) {
        if (-not (Test-NetFixListInUse $name $ctx)) { continue }
        foreach ($line in (Read-UserList -ListFileName $name -Context $ctx)) {
            $rule = ($line -replace '#.*$', '').Trim().ToLowerInvariant()
            if ($rule -and ($dom -eq $rule.TrimStart('^') -or
                (-not $rule.StartsWith('^') -and $dom.EndsWith('.' + $rule, [StringComparison]::OrdinalIgnoreCase)))) {
                $excluded = $name
                break
            }
        }
        if ($excluded) { break }
    }
    $added = Add-DomainToUserList -ListFileName 'list-general-user.txt' -Domain $dom -RestartServiceIfActive -Context $ctx
    $message = if ($added) { 'Адрес сохранён в общем списке.' } else { 'Этот адрес уже есть в общем списке.' }
    if ($excluded) { $message += " Проверьте исключения в $excluded. Они имеют приоритет для этого правила." }
    if (-not $used) {
        $message += if ($ctx.State.Profile -in @('VPN-Safe','Discord-LAN')) { ' Для применения подключите личные списки.' }
                    else { ' Текущий профиль этот список не использует.' }
    } elseif ($added -and (Assert-Owned -Context $ctx).Status -eq 'Stopped') { $message += ' Изменение вступит в силу после запуска службы.' }
    return [pscustomobject]@{ Message=$message; Warning=([bool]$excluded -or -not $used); Added=$added }
}

function Remove-DomainFromAutoHostlist {
    param(
        [Parameter(Mandatory = $true)][string]$Domain,
        [switch]$AddToExclude,
        [switch]$RestartServiceIfActive,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $dom = Test-NetFixHostName $Domain
    $changes = @{}
    $rel = 'lists\autohostlist.txt'
    $expected = @{ $rel = Get-FileSha256 (Get-AutoHostlistPath -Context $ctx) }
    $lines = @(Read-UserList -ListFileName 'autohostlist.txt' -IncludeComments -Context $ctx)
    $kept = @($lines | Where-Object { ($_ -replace '#.*$', '').Trim().TrimStart('^') -ine $dom })
    if ($kept.Count -ne $lines.Count) {
        $text = if ($kept.Count) { ($kept -join "`r`n") + "`r`n" } else { '' }
        $changes[$rel] = $script:Utf8.GetBytes($text)
    }
    if ($AddToExclude) { Add-NetFixDomainChange $changes $expected 'list-exclude-user.txt' $dom $ctx }
    Set-NetFixRunFiles -Files $changes -Expected $expected -Restart:$RestartServiceIfActive -Context $ctx
}

function Clear-AutoHostlist {
    param(
        [switch]$RestartServiceIfActive,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $restart = $RestartServiceIfActive -and (Get-StateAutoHostlist $ctx.State)
    Set-NetFixRunFiles -Files @{ 'lists\autohostlist.txt' = [byte[]]@() } -Restart:$restart -Context $ctx
}

function Manage-AutoHostlist {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { throw 'Нет активной установки.' }
    $on = Get-StateAutoHostlist $ctx.State
    $path = Get-AutoHostlistPath -Context $ctx
    $dbg = Get-AutoHostlistDebugPath -Context $ctx
    $domains = @(Get-AutoHostlistDomains -Context $ctx)
    Say ('Autohostlist: ' + $(if ($on) { 'ВКЛ' } else { 'ВЫКЛ' }) + ". Файл: $path. Доменов: $($domains.Count).") INFO $ctx
    if ($domains.Count) {
        $show = $domains | Select-Object -First 40
        $show | ForEach-Object { Write-Host "  - $_" }
        if ($domains.Count -gt 40) { Write-Host "  ... и ещё $($domains.Count - 40)" }
    } else {
        Write-Host '  (пока пуст — домены добавляются автоматически при повторных признаках блокировки DPI)'
    }
    if ($dbg -and [IO.File]::Exists($dbg)) {
        $tail = @([IO.File]::ReadAllLines($dbg, $script:Utf8) | Select-Object -Last 10)
        if ($tail.Count) {
            Write-Host 'Последние записи autohostlist-debug.log:'
            $tail | ForEach-Object { Write-Host "  $_" }
        }
    }
    Write-Host '1. Очистить весь автосписок (начать сбор заблокированных сайтов заново)'
    Write-Host '2. Убрать сайт из автосписка и добавить в исключения'
    $menu = '3. Добавить домен в общий список'
    if ($ctx.State.Profile -in @('VPN-Safe','Discord-LAN')) {
        $mode = if (Get-NetFixWebListsEnabled $ctx.State) { 'Отключить' } else { 'Подключить' }
        $menu += "`r`n4. $mode личные списки для VPN-Safe и Discord-LAN"
    }
    Write-Host $menu
    switch (Read-Host 'Номер или Enter для выхода') {
        '1' {
            if (-not (Ask 'Очистить автосписок autohostlist.txt?' $ctx)) { return }
            Clear-AutoHostlist -RestartServiceIfActive -Context $ctx
            Say 'Автосписок очищен.' OK $ctx
        }
        '2' {
            $dom = Test-NetFixHostName (Read-Host 'Введите домен без пути')
            Remove-DomainFromAutoHostlist -Domain $dom -AddToExclude -RestartServiceIfActive -Context $ctx
            Say "Домен $dom добавлен в исключения и убран из автосписка." OK $ctx
        }
        '3' {
            $dom = Test-NetFixHostName (Read-Host 'Введите домен без пути (например example.org)')
            $result = Add-NetFixGeneralSite -Domain $dom -Context $ctx
            Say $result.Message $(if ($result.Warning) { 'WARN' } else { 'INFO' }) $ctx
        }
        '4' { Set-NetFixWebListMode -Enabled (-not (Get-NetFixWebListsEnabled $ctx.State)) -Context $ctx }
        '' { return }
        default { throw 'Неверный пункт.' }
    }
}

function Read-NetFixDnsName {
    param([byte[]]$B, [int]$Start)
    $labels = [Collections.Generic.List[string]]::new()
    $pos = $Start; $after = -1; $hops = 0; $wire = 0
    while ($true) {
        if ($pos -ge $B.Length -or (++$hops) -gt 128) { throw 'bad DNS name' }
        $size = [int]$B[$pos]; $pos++
        if ($size -eq 0) { if ($after -lt 0) { $after = $pos }; break }
        if (($size -band 192) -eq 192) {
            if ($pos -ge $B.Length) { throw 'short DNS pointer' }
            $to = (($size -band 63) * 256) + [int]$B[$pos]
            if ($to -lt 12 -or $to -ge $pos - 1) { throw 'bad DNS pointer' }
            $pos++; if ($after -lt 0) { $after = $pos }; $pos = $to; continue
        }
        if ($size -gt 63 -or $pos + $size -gt $B.Length) { throw 'bad DNS label' }
        $label = [Text.Encoding]::ASCII.GetString($B, $pos, $size)
        if ($label -notmatch '^[A-Za-z0-9_-]+$') { throw 'unexpected hostname' }
        $wire += $size + 1; if ($wire -gt 254) { throw 'long DNS name' }
        $labels.Add($label.ToLowerInvariant()); $pos += $size
    }
    return [pscustomobject]@{ Name = ($labels -join '.'); Next = $after }
}

function Test-NetFixPublicV4 {
    param([int]$x, [int]$y, [int]$z)
    return -not ($x -in @(0, 10, 127) -or $x -ge 224 -or ($x -eq 100 -and $y -ge 64 -and $y -le 127) -or ($x -eq 169 -and $y -eq 254) -or ($x -eq 172 -and $y -ge 16 -and $y -le 31) -or ($x -eq 192 -and ($y -eq 168 -or ($y -eq 0 -and $z -in @(0, 2)) -or ($y -eq 88 -and $z -eq 99))) -or ($x -eq 198 -and ($y -in @(18, 19) -or ($y -eq 51 -and $z -eq 100))) -or ($x -eq 203 -and $y -eq 0 -and $z -eq 113))
}

function Test-DnsBody {
    param(
        [byte[]]$Bytes,
        [string]$QuestionBase64 = ''
    )
    try {
        if (-not $QuestionBase64) { $QuestionBase64 = $script:NetFixDefaultQuestion }
        $q = [Convert]::FromBase64String($QuestionBase64)
        if ($null -eq $Bytes -or $Bytes.Length -lt $q.Length -or $Bytes.Length -gt 65535 -or $Bytes[0] -ne $q[0] -or $Bytes[1] -ne $q[1] -or ($Bytes[2] -band 250) -ne 128 -or ($Bytes[3] -band 15) -or $Bytes[4] -or $Bytes[5] -ne 1) { return $false }
        for ($i = 12; $i -lt $q.Length; $i++) { if ($q[$i] -ne $Bytes[$i]) { return $false } }
        $name = (Read-NetFixDnsName $q 12).Name
        $counts = @((256 * [int]$Bytes[6] + $Bytes[7]), (256 * [int]$Bytes[8] + $Bytes[9]), (256 * [int]$Bytes[10] + $Bytes[11]))
        $pos = $q.Length; $aliases = @{}; $addresses = @{}
        for ($set = 0; $set -lt 3; $set++) {
            for ($i = 0; $i -lt $counts[$set]; $i++) {
                $rr = Read-NetFixDnsName $Bytes $pos; $pos = $rr.Next
                if ($pos + 10 -gt $Bytes.Length) { return $false }
                $type = 256 * [int]$Bytes[$pos] + $Bytes[$pos + 1]
                $class = 256 * [int]$Bytes[$pos + 2] + $Bytes[$pos + 3]
                $len = 256 * [int]$Bytes[$pos + 8] + $Bytes[$pos + 9]; $pos += 10
                if ($pos + $len -gt $Bytes.Length) { return $false }
                if ($set -eq 0 -and $class -eq 1) {
                    if ($type -eq 5) {
                        $a = Read-NetFixDnsName $Bytes $pos
                        if ($a.Next -ne $pos + $len -or ($aliases.ContainsKey($rr.Name) -and $aliases[$rr.Name] -ne $a.Name)) { return $false }
                        $aliases[$rr.Name] = $a.Name
                    }
                    if ($type -eq 1) {
                        if ($len -ne 4) { return $false }
                        $ok = Test-NetFixPublicV4 $Bytes[$pos] $Bytes[$pos + 1] $Bytes[$pos + 2]
                        if ($addresses.ContainsKey($rr.Name)) { $ok = $ok -and $addresses[$rr.Name] }
                        $addresses[$rr.Name] = $ok
                    }
                }
                $pos += $len
            }
        }
        if ($pos -ne $Bytes.Length) { return $false }
        for ($i = 0; $i -lt 12; $i++) {
            if ($addresses.ContainsKey($name)) { return ($addresses[$name] -and -not $aliases.ContainsKey($name)) }
            if (-not $aliases.ContainsKey($name)) { return $false }
            $name = $aliases[$name]
        }
        return $false
    } catch { return $false }
}

function Read-NetFixProbeBody {
    param([IO.Stream]$Stream, [int]$Code, [int]$MaxBytes = 32768, [int]$TimeoutMs = 7000)
    $buf = New-Object byte[] 8192
    $total = 0
    $cts = [Threading.CancellationTokenSource]::new($TimeoutMs)
    try {
        while ($total -lt $MaxBytes) {
            $want = [Math]::Min($buf.Length, $MaxBytes - $total)
            $read = $Stream.ReadAsync($buf, 0, $want, $cts.Token).GetAwaiter().GetResult()
            if ($read -le 0) { break }
            $total += $read
        }
        return [pscustomobject]@{ Ok = $true; Code = $Code; BytesRead = $total; Note = "HTTP $Code ($total Б)" }
    } catch {
        $e = $_.Exception
        while ($e) {
            if ($e -is [OperationCanceledException] -or $e -is [TimeoutException]) {
                return [pscustomobject]@{ Ok = $false; Code = $Code; BytesRead = $total; Note = "HTTP $Code, но чтение ответа зависло после $total Б (возможна дросселяция/ТСПУ)" }
            }
            if ($e -is [IO.IOException] -or $e -is [Net.Sockets.SocketException]) {
                return [pscustomobject]@{ Ok = $false; Code = $Code; BytesRead = $total; Note = "HTTP $Code, обрыв соединения после $total Б" }
            }
            $e = $e.InnerException
        }
        return [pscustomobject]@{ Ok = $false; Code = $Code; BytesRead = $total; Note = "HTTP $Code, ошибка чтения тела после $total Б: $($_.Exception.GetBaseException().Message)" }
    } finally {
        $cts.Dispose()
    }
}

function Get-NetFixWebReason {
    param([Exception]$Err, [int]$Code)
    if ($Code -in @(401, 403)) { return "HTTP $Code : сервер ответил, но отказал в доступе. Возможны права, авторизация или защита сайта." }
    if ($Code -eq 429) { return 'HTTP 429: сервер ограничил частоту запросов.' }
    if ($Code -ge 500) { return "HTTP $Code : ошибка сервера или его шлюза." }
    $e = $Err
    while ($e) {
        if ($e -is [Security.Authentication.AuthenticationException]) { return 'Ошибка TLS: сертификат или защищённое соединение не подтверждены.' }
        if ($e -is [Net.WebException] -and $e.Status -in @('TrustFailure', 'SecureChannelFailure')) { return 'Ошибка проверки TLS.' }
        if ($e -is [Net.Sockets.SocketException]) { return ('Сетевая ошибка: ' + $e.SocketErrorCode + '. Причина блокировки не определена.') }
        if ($e -is [OperationCanceledException] -or $e -is [TimeoutException]) { return 'Тайм-аут. Это не доказывает блокировку.' }
        $e = $e.InnerException
    }
    return $Err.GetBaseException().Message
}

function Invoke-WebProbe {
    param(
        [Parameter(Mandatory = $true)][uri]$Address,
        [switch]$Dns,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (Get-Command Invoke-DirectWebProbe -ErrorAction SilentlyContinue) {
        return (Invoke-DirectWebProbe -Uri $Address -Dns:$Dns -Context $ctx)
    }
    Add-Type -AssemblyName System.Net.Http
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $handler.UseCookies = $false
    $handler.UseProxy = $false
    $handler.Proxy = $null
    $client = [Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(7)
    $client.MaxResponseContentBufferSize = 65536
    $resp = $null
    $code = 0
    $saveTls = [Net.ServicePointManager]::SecurityProtocol
    try {
        $tls = [Net.SecurityProtocolType]::Tls12
        if ([Enum]::IsDefined([Net.SecurityProtocolType], 'Tls13')) { $tls = $tls -bor [Net.SecurityProtocolType]::Tls13 }
        [Net.ServicePointManager]::SecurityProtocol = $tls
        if ($Dns) { $client.DefaultRequestHeaders.Accept.ParseAdd('application/dns-message') }
        $nextUri = $Address
        for ($step = 0; $step -lt 4; $step++) {
            if ($nextUri.Scheme -ne 'https' -or $nextUri.Port -ne 443 -or $nextUri.Host -ine $Address.Host) {
                throw 'Переход за пределы исходного сайта не проверялся.'
            }
            if ($Dns) {
                $resp = $client.GetAsync($nextUri).GetAwaiter().GetResult()
            } else {
                $resp = $client.GetAsync($nextUri, [Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
            }
            $code = [int]$resp.StatusCode
            if (-not $Dns -and $code -in @(301, 302, 303, 307, 308) -and $resp.Headers.Location) {
                $nextUri = [uri]::new($nextUri, $resp.Headers.Location)
                $resp.Dispose(); $resp = $null
                continue
            }
            if ($code -lt 200 -or $code -gt 299) { throw "HTTP $code" }
            if ($Dns) {
                if ($code -ne 200 -or $resp.Content.Headers.ContentType.MediaType -ine 'application/dns-message') { throw 'Не получен ответ DNS.' }
                $data = $resp.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
                if (-not (Test-DnsBody -Bytes $data -QuestionBase64 $ctx.Question)) { throw 'DNS не вернул подходящую запись A.' }
                return [pscustomobject]@{ Ok = $true; Code = $code; BytesRead = $data.Length; Note = "HTTP $code" }
            }
            $bodyStream = $resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
            try {
                return (Read-NetFixProbeBody -Stream $bodyStream -Code $code -MaxBytes 32768 -TimeoutMs 7000)
            } finally {
                if ($bodyStream) { $bodyStream.Dispose() }
            }
        }
        throw 'Слишком много перенаправлений.'
    } catch {
        return [pscustomobject]@{ Ok = $false; Code = $code; BytesRead = 0; Note = (Get-NetFixWebReason $_.Exception $code) }
    } finally {
        if ($resp) { $resp.Dispose() }
        $client.Dispose()
        [Net.ServicePointManager]::SecurityProtocol = $saveTls
    }
}

function Find-Resolver {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    foreach ($d in $ctx.Resolvers) {
        $r = Invoke-WebProbe -Address ([uri]($d + '?dns=' + $ctx.Question)) -Dns -Context $ctx
        if ($r.Ok) { Say "Подтверждён ответ DNS через $d" OK $ctx; return $d }
        Say "$d — $($r.Note)" WARN $ctx
    }
    throw 'Проверка DNS не пройдена. Политики не менялись.'
}

function Get-PolicyPath {
    param([ValidateSet('Chrome', 'Firefox')][string]$Browser)
    if ($Browser -eq 'Chrome') { return 'SOFTWARE\Policies\Google\Chrome' }
    return 'SOFTWARE\Policies\Mozilla\Firefox\DNSOverHTTPS'
}

function Get-PolicySpec {
    param(
        [ValidateSet('Chrome', 'Firefox')][string]$Browser,
        [string]$Resolver,
        [ValidateSet('automatic', 'secure')][string]$Mode = 'secure',
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ($Resolver -notin $ctx.Resolvers) { throw 'Неизвестный адрес резолвера.' }
    if ($Browser -eq 'Chrome') {
        [pscustomobject]@{ Name = 'DnsOverHttpsTemplates'; Kind = 'String'; Value = $Resolver + '{?dns}' }
        [pscustomobject]@{ Name = 'DnsOverHttpsMode'; Kind = 'String'; Value = $Mode }
    } else {
        [pscustomobject]@{ Name = 'ProviderURL'; Kind = 'String'; Value = $Resolver }
        [pscustomobject]@{ Name = 'Fallback'; Kind = 'DWord'; Value = $(if ($Mode -eq 'automatic') { 1 } else { 0 }) }
        [pscustomobject]@{ Name = 'Enabled'; Kind = 'DWord'; Value = 1 }
    }
}

function Read-PolicyValue {
    param(
        [string]$Browser,
        [string]$Name,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    return $ctx.PolicyStore.ReadValue($Browser, $Name)
}

function Add-PolicyValue {
    param(
        [string]$Browser,
        $Spec,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $ctx.PolicyStore.WriteValue($Browser, $Spec.Name, $Spec.Kind, $Spec.Value)
}

function Remove-MatchingPolicy {
    param(
        [string]$Browser,
        $Spec,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $actual = $ctx.PolicyStore.ReadValue($Browser, $Spec.Name)
    if ($null -eq $actual) { return }
    if ([string]$actual.Kind -cne [string]$Spec.Kind -or [string]$actual.Value -cne [string]$Spec.Value) {
        Say ("Другой администратор изменил " + $Browser + '/' + $Spec.Name + '. Оставлено как есть.') WARN $ctx
        return
    }
    $ctx.PolicyStore.DeleteValue($Browser, $Spec.Name)
}

function Remove-EmptyPolicyKey {
    param(
        [string]$Browser,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $ctx.PolicyStore.DeleteKeyIfEmpty($Browser)
}

function Test-UnmanagedBrowser {
    param(
        [string]$Browser,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ($ctx.PolicyStore.IsDomainJoined()) { throw 'ПК в домене. Управляемые настройки не меняются.' }
    if ($ctx.PolicyStore.HasAnyForeignPolicy($Browser)) {
        throw "$Browser уже имеет ключ политик. Существующую конфигурацию не меняю."
    }
    $versions = @($ctx.PolicyStore.GetInstalledBrowserVersions($Browser))
    if (-not $versions.Count) { throw "$Browser в стандартном каталоге не найден. Настройки не изменены." }
    foreach ($major in $versions) {
        if (($Browser -eq 'Chrome' -and [int]$major -lt 83) -or ($Browser -eq 'Firefox' -and [int]$major -lt 124)) {
            throw 'Сначала обновите браузер.'
        }
    }
}

function Undo-Policies {
    param(
        [string]$Only = '',
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State) { return }
    foreach ($entry in @($ctx.State.Policies)) {
        if ($Only -and $entry.Browser -ne $Only) { continue }
        $browser = [string]$entry.Browser
        if ($browser -notin @('Chrome', 'Firefox')) { throw 'Неизвестная запись браузера в журнале; автоматический откат остановлен.' }
        $mode = if (($entry.PSObject.Properties.Name -contains 'Mode') -and $entry.Mode) { [string]$entry.Mode } else { 'secure' }
        if ($mode -notin @('automatic', 'secure')) { throw 'Неизвестный режим DNS в журнале; автоматический откат остановлен.' }
        $spec = @(Get-PolicySpec -Browser $browser -Resolver $entry.Resolver -Mode $mode -Context $ctx)
        foreach ($key in @($entry.Names)) {
            if ($key -notin $spec.Name) { throw 'Неизвестное имя настройки в журнале.' }
        }
        [array]::Reverse($spec)
        foreach ($s in $spec) {
            if ($entry.Names -contains $s.Name) { Remove-MatchingPolicy -Browser $browser -Spec $s -Context $ctx }
        }
        Remove-EmptyPolicyKey -Browser $browser -Context $ctx
        $ctx.State.Policies = @($ctx.State.Policies | Where-Object { $_.Browser -ne $browser })
        Save-State -Context $ctx
    }
}

function Set-NetFixBrowser {
    param(
        [Parameter(Mandatory = $true)][ValidateSet('Chrome', 'Firefox')][string]$Browser,
        [ValidateSet('', 'automatic', 'secure')][string]$Mode = '',
        [string]$Resolver = '',
        [switch]$SkipConfirm,
        [switch]$SkipProbe,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { throw 'Сначала завершите установку.' }
    if (@($ctx.State.Policies | Where-Object { $_.Browser -eq $Browser }).Count) {
        throw "DNS уже отмечен для $Browser; сначала выберите отмену DNS."
    }
    Test-UnmanagedBrowser -Browser $Browser -Context $ctx
    if (-not $Mode) {
        Say "Это необязательная политика Windows для ВСЕХ профилей $Browser на этом домашнем ПК (в меню браузера появится надпись «управляется организацией»). Другой браузер и системный DNS не меняются." INFO $ctx
        Write-Host 'Выберите режим защищённого DNS (DoH):'
        Write-Host '  1. Мягкий (рекомендуется) — использует Google/Cloudflare/Quad9, а при сбое или для локальной сети сам вернётся к обычному DNS'
        Write-Host '  2. Строгий — только Google/Cloudflare/Quad9 без отката (если сервер DNS недоступен, сайты в браузере не откроются)'
        $modePick = Read-Host 'Номер режима (Enter = отмена)'
        $Mode = switch ($modePick) {
            '1' { 'automatic' }
            '2' { 'secure' }
            '' { return }
            default { throw 'Неверный выбор режима.' }
        }
    }
    $modeRu = if ($Mode -eq 'automatic') { 'мягкий' } else { 'строгий' }
    if ($Mode -eq 'automatic') {
        Say 'В мягком режиме браузер сам не показывает всплывающее окно при переходе на обычный DNS — проверить, жив ли сервер DoH, можно через CHECK.bat.' WARN $ctx
    } else {
        Say 'Будет строгий DNS поверх HTTPS. Если провайдер DNS станет недоступен, сайты могут перестать открываться. Вернуть: OPTIONS → 4, либо UNDO.' WARN $ctx
    }
    if (-not $SkipConfirm -and -not (Ask "Проверить Google / Cloudflare / Quad9 по HTTPS и включить $modeRu DoH для $Browser?" $ctx)) { return }
    $dns = if ($Resolver) {
        if ($Resolver -notin $ctx.Resolvers) { throw "Неизвестный адрес резолвера: $Resolver" }
        if (-not $SkipProbe) {
            $pr = Invoke-WebProbe -Address ([uri]($Resolver + '?dns=' + $ctx.Question)) -Dns -Context $ctx
            if (-not $pr.Ok) { throw "Резолвер $Resolver не ответил: $($pr.Note)" }
        }
        $Resolver
    } else {
        Find-Resolver -Context $ctx
    }
    $spec = @(Get-PolicySpec -Browser $Browser -Resolver $dns -Mode $Mode -Context $ctx)
    Test-UnmanagedBrowser -Browser $Browser -Context $ctx
    $entry = [pscustomobject]@{ Browser = $Browser; Resolver = $dns; Mode = $Mode; Names = @() }
    $ctx.State.Policies = @($ctx.State.Policies) + @($entry)
    try { Save-State -Context $ctx } catch {
        $ctx.State.Policies = @($ctx.State.Policies | Where-Object { $_ -ne $entry })
        throw
    }
    try {
        foreach ($s in $spec) {
            if ($null -ne (Read-PolicyValue -Browser $Browser -Name $s.Name -Context $ctx)) { throw 'Конфликт настроек.' }
            $entry.Names = @($entry.Names) + @($s.Name)
            Save-State -Context $ctx
            Add-PolicyValue -Browser $Browser -Spec $s -Context $ctx
            $actual = Read-PolicyValue -Browser $Browser -Name $s.Name -Context $ctx
            if (-not $actual -or $actual.Kind -cne $s.Kind -or [string]$actual.Value -cne [string]$s.Value) {
                throw 'Запись политики не подтвердилась.'
            }
        }
    } catch {
        $why = $_.Exception.Message
        Undo-Policies -Only $Browser -Context $ctx
        throw "Не удалось записать DNS: $why"
    }
    Say "Для $Browser записан $modeRu режим DoH ($dns). Перезапустите браузер (отключить можно через OPTIONS → 4). Проверить применение: chrome://policy либо about:policies." OK $ctx
}

function Test-NetFixHostName {
    param([string]$InputText)
    $s = $InputText.Trim().TrimEnd('.').ToLowerInvariant()
    if ($s.Length -lt 4 -or $s.Length -gt 253 -or $s -notmatch '^(?:(?!-)[a-z0-9-]{1,63}(?<!-)\.)+[a-z]{2,63}$' -or $s -match '(?:^|\.)(?:localhost|local|internal|onion|test|invalid|example|home|lan|arpa)$') {
        throw 'Нужен публичный домен без пути, порта, IP или ссылок с токенами.'
    }
    return $s
}

function Get-WorkshopUri {
    param([string]$Id)
    $idTrim = if ($null -ne $Id) { $Id.Trim() } else { '' }
    if (-not $idTrim) { return [uri]'https://steamcommunity.com/workshop/' }
    if ($idTrim -cnotmatch '^[1-9][0-9]{0,18}$') { throw 'Нужен только публичный числовой id предмета, без ссылки, cookie и личных данных.' }
    return [uri]('https://steamcommunity.com/sharedfiles/filedetails/?id=' + $idTrim)
}

function Test-OneHostDns {
    param([string]$Name, [psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $clean = Test-NetFixHostName $Name
    try {
        $wait = [Net.Dns]::GetHostAddressesAsync($clean)
        if (-not $wait.Wait(5000)) { throw [TimeoutException]::new('DNS: тайм-аут') }
        $addresses = @($wait.GetAwaiter().GetResult())
        if (-not $addresses.Count) { throw 'Нет записей A/AAAA.' }
        Say ('DNS ' + $clean + ' : ' + $addresses.Count + ' адрес(ов); это ещё не проверка страницы.') INFO $ctx
        return $true
    } catch {
        Say ('DNS ' + $clean + ' : ' + $_.Exception.GetBaseException().Message) WARN $ctx
        return $false
    }
}

function Parse-UpdateRepoText {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    foreach ($raw in ($Text -split '\r?\n')) {
        $line = $raw.Trim()
        if (-not $line -or $line.StartsWith('#')) { continue }
        $line = $line -replace '^https?://github\.com/', ''
        $line = ($line.Trim('/') -replace '\.git$', '')
        if ($line -cnotmatch '^(?!\.{1,2}/)(?![^/]+/\.{1,2}\z)[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\z') {
            throw "Неверный формат репозитория GitHub в UPDATE-REPO.txt. Нужен формат owner/repo."
        }
        return $line
    }
    return $null
}

function Get-UpdateRepo {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    foreach ($cand in @((Join-Path $ctx.BaseDir 'UPDATE-REPO.txt'), (Join-Path $ctx.InstallDir 'UPDATE-REPO.txt'))) {
        if ($cand -and [IO.File]::Exists($cand)) {
            Assert-PlainPath $cand
            $r = Parse-UpdateRepoText ([IO.File]::ReadAllText($cand, $script:Utf8))
            if ($r) { return $r }
        }
    }
    return $null
}

function Assert-NetFixMigratedLists {
    param([string]$OldRunDir, [string]$NewRunDir)
    # Служба могла дописать autohostlist.txt, пока проверялся новый снимок.
    foreach ($rel in @('lists\list-custom-user.txt','lists\list-general-user.txt','lists\list-exclude-user.txt',
        'lists\ipset-exclude-user.txt','lists\autohostlist.txt')) {
        $old = Join-Path $OldRunDir $rel
        $new = Join-Path $NewRunDir $rel
        Assert-PlainPath $old
        Assert-PlainPath $new
        if ($rel -eq 'lists\autohostlist.txt' -and -not [IO.File]::Exists($old) -and
            [IO.File]::Exists($new) -and (Get-Item -LiteralPath $new).Length -eq 0) { continue }
        if (-not [IO.File]::Exists($old) -or -not [IO.File]::Exists($new) -or (Get-FileSha256 $old) -ne (Get-FileSha256 $new)) {
            throw "Список $rel изменился во время подготовки. Повторите обновление."
        }
    }
}

function Copy-NetFixUserFiles {
    param([string]$OldRunDir, [string]$NewRunDir)
    if (-not [IO.Directory]::Exists($OldRunDir)) { throw "Нет исходного снимка: $OldRunDir" }
    Assert-PlainPath $OldRunDir
    Assert-PlainPath $NewRunDir
    # Это уже пользовательские файлы. Слияние с чистой поставкой возвращало удалённые строки.
    foreach ($rel in @('lists\list-custom-user.txt','lists\list-general-user.txt','lists\list-exclude-user.txt',
        'lists\ipset-exclude-user.txt','lists\autohostlist.txt','before.json')) {
        $src = Join-Path $OldRunDir $rel
        $dst = Join-Path $NewRunDir $rel
        Assert-PlainPath $src
        Assert-PlainPath $dst
        if (-not [IO.File]::Exists($src)) {
            if ($rel -eq 'before.json') { continue }
            if ($rel -eq 'lists\autohostlist.txt') { Write-NetFixBytes -Path $dst -Bytes @(); continue }
            throw "В прежней установке отсутствует $src. Обновление остановлено."
        }
        if ((Get-Item -LiteralPath $src).Length -gt 2MB) { throw "Невозможно перенести файл больше 2 МиБ: $src" }
        $hash = Get-FileSha256 $src
        if ($rel -ne 'before.json') {
            $i = 0
            foreach ($line in [IO.File]::ReadAllLines($src, [Text.UTF8Encoding]::new($false,$true))) {
                $i++
                try { Assert-NetFixListLine ([IO.Path]::GetFileName($rel)) $line }
                catch { throw "$src, строка $($i): $($_.Exception.Message)" }
            }
        }
        [IO.File]::Copy($src, $dst, $true)
        Test-NetFixFileHash -Path $dst -Expected $hash
    }
    $blob = Join-Path $OldRunDir 'bin\ACTIVE_DISCORD_UDP.bin'
    if ([IO.File]::Exists($blob)) {
        Assert-PlainPath $blob
        $hash = Get-FileSha256 $blob
        $binDir = Join-Path $NewRunDir 'bin'
        $dst = Join-Path $binDir 'ACTIVE_DISCORD_UDP.bin'
        if ([IO.File]::Exists($dst) -and (Get-FileSha256 $dst) -eq $hash) { return }
        foreach ($candidate in (Get-ChildItem -LiteralPath $binDir -File -Filter '*.bin')) {
            if ((Get-FileSha256 $candidate.FullName) -eq $hash) {
                [IO.File]::Copy($candidate.FullName, $dst, $true)
                Test-NetFixFileHash -Path $dst -Expected $hash
                return
            }
        }
        throw 'Выбранного шаблона Discord нет в новом пакете. Выберите совместимый шаблон перед обновлением.'
    }
}

function Copy-UserCustomizations {
    param([string]$OldRunDir, [psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    Copy-NetFixUserFiles -OldRunDir $OldRunDir -NewRunDir $ctx.RunDir
    Say 'Списки и снимок исходной установки перенесены с проверкой контрольных сумм.' OK $ctx
}

function Resolve-NetFixSyncBase {
    param([string]$Path)
    if ($Path -notmatch '^[A-Za-z]:\\[^\\]' -or $Path.Substring(2) -match '[:\x00-\x1f"<>|?*]') {
        throw 'Для синхронизации нужна обычная локальная папка пакета.'
    }
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    if ($full.Length -le 3) { throw 'Нельзя использовать корень диска.' }
    Assert-PlainPath $full
    return $full
}

function Sync-PackFolder {
    param(
        [string]$TargetBase,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ([string]::IsNullOrWhiteSpace($TargetBase)) { return }
    try {
        $dst = Resolve-NetFixSyncBase $TargetBase
        if (-not [IO.Directory]::Exists($dst) -or $dst -ieq $ctx.BaseDir -or $dst -ieq $ctx.InstallDir) { return }
        if (Test-Path -LiteralPath (Join-Path $dst '.git')) {
            Say 'Папка запуска содержит Git. Рабочая копия оставлена без изменений.' INFO $ctx
            return
        }
        $oldSums = Join-Path $dst 'SHA256SUMS.txt'
        $newSums = Join-Path $ctx.BaseDir 'SHA256SUMS.txt'
        $launcher = Join-Path $dst 'scripts\NetFix.ps1'
        if (-not [IO.File]::Exists($oldSums) -or -not [IO.File]::Exists($launcher)) { return }
        Assert-PlainPath $oldSums
        Assert-PlainPath $launcher
        if ((Get-Item -LiteralPath $oldSums).Length -gt 2MB -or (Get-Item -LiteralPath $launcher).Length -gt 4MB) {
            throw 'Неожиданный размер файлов в папке запуска.'
        }
        $oldSumsHash = Get-FileSha256 $oldSums
        $text = [IO.File]::ReadAllText($launcher, $script:Utf8)
        if ($text -match '(?m)^\$script:AppVersion\s*=\s*''(\d{1,4}\.\d{1,4}\.\d{1,4})''' -and
            [version]$Matches[1] -gt [version]$ctx.AppVersion) {
            Say "В папке запуска версия $($Matches[1]) новее установленной. Её файлы оставлены без изменений." INFO $ctx
            return
        }
        # Сначала проверяем весь план. Не затираем локальные изменения и не удаляем файлы по старому манифесту.
        $old = @{}
        foreach ($raw in [IO.File]::ReadAllLines($oldSums, $script:Utf8)) {
            if (-not $raw.Trim()) { continue }
            if ($raw -notmatch '^([a-f0-9]{64})\s+\*?(.+)$') { throw 'Повреждён исходный SHA256SUMS.txt.' }
            $rel = $Matches[2].Replace('/', '\')
            $hash = $Matches[1]
            Assert-NetFixRelativePath $rel
            if ($old.ContainsKey($rel)) { throw "Повтор в старом манифесте: $rel" }
            $old[$rel] = $hash
        }
        $plan = [ordered]@{}
        $present = @{}
        $shellFiles = Get-NetFixShellFiles
        foreach ($raw in [IO.File]::ReadAllLines($newSums, $script:Utf8)) {
            if (-not $raw.Trim()) { continue }
            if ($raw -notmatch '^([a-f0-9]{64})\s+\*?(.+)$') { throw 'Повреждён новый SHA256SUMS.txt.' }
            $rel = $Matches[2].Replace('/', '\')
            $hash = $Matches[1]
            Assert-NetFixRelativePath $rel
            if ($rel -notin $shellFiles -and ($rel -notlike 'payload\*' -or -not $ctx.Files.Contains($rel.Substring(8)))) {
                throw "Неизвестный файл пакета: $rel"
            }
            $to = Join-Path $dst $rel
            Assert-PlainPath $to
            $present[$rel] = [IO.File]::Exists($to)
            if ($present[$rel]) {
                $current = Get-FileSha256 $to
                if ($current -ieq $hash) { continue }
                if ($current -ine $old[$rel]) { throw "Локальные изменения в $rel оставлены без изменений" }
            }
            Test-NetFixFileHash -Path (Join-Path $ctx.BaseDir $rel) -Expected $hash
            $plan[$rel] = $hash
        }
        $plan['SHA256SUMS.txt'] = Get-FileSha256 $newSums
        $old['SHA256SUMS.txt'] = $oldSumsHash
        $present['SHA256SUMS.txt'] = $true
        $changed = [Collections.Generic.List[object]]::new()
        $backupBytes = 0L
        try {
            foreach ($rel in $plan.Keys) {
                $to = Join-Path $dst $rel
                Assert-PlainPath $to
                $item = [pscustomobject]@{ Path=$to; Existed=$present[$rel]; Previous=$null; Hash=$plan[$rel] }
                if ($item.Existed) {
                    $backupBytes += (Get-Item -LiteralPath $to -ErrorAction Stop).Length
                    if ($backupBytes -gt 64MB) { throw 'Папка запуска слишком велика для безопасного отката.' }
                    $item.Previous = [IO.File]::ReadAllBytes($to)
                    if ((Get-NetFixBytesHash $item.Previous) -ine $old[$rel]) { throw "Файл $rel изменён в другом окне." }
                } elseif (Test-Path -LiteralPath $to) { throw "В папке запуска уже появился $rel." }
                $bytes = [IO.File]::ReadAllBytes((Join-Path $ctx.BaseDir $rel))
                if ((Get-NetFixBytesHash $bytes) -ine $item.Hash) { throw "Изменился исходный файл $rel." }
                Write-NetFixBytes -Path $to -Bytes $bytes
                $changed.Add($item)
                Test-NetFixFileHash $to $item.Hash
            }
        } catch {
            $why = $_.Exception.Message
            $why += Restore-NetFixFileChange $changed
            throw $why
        }
        Say "Папка запуска обновлена: $dst." OK $ctx
    } catch {
        Say "Не удалось обновить папку запуска ($TargetBase): $($_.Exception.Message). Служба в $($ctx.InstallDir) уже обновлена." WARN $ctx
    }
}

function Get-NetFixBytesHash {
    param([byte[]]$Bytes)
    $hash = [Security.Cryptography.SHA256]::Create()
    try { return [BitConverter]::ToString($hash.ComputeHash($Bytes)).Replace('-','').ToLowerInvariant() }
    finally { $hash.Dispose() }
}

# Содержимое резервной копии ограничено данными. Имена, пути и шаблоны задаёт установленный движок.
function Get-NetFixBackupListName {
    return @('list-custom-user.txt','list-general-user.txt','list-exclude-user.txt','ipset-exclude-user.txt','autohostlist.txt')
}

function Assert-NetFixBackupList {
    param([string]$Name, [byte[]]$Bytes)
    if ($Bytes.Length -gt 2MB -or ($Name -ne 'autohostlist.txt' -and -not $Bytes.Length)) { throw "Неверный размер списка $Name." }
    $text = [Text.UTF8Encoding]::new($false,$true).GetString($Bytes)
    if ($text.StartsWith([string][char]0xFEFF, [StringComparison]::Ordinal)) { $text = $text.Substring(1) }
    $reader = [IO.StringReader]::new($text)
    $i = 0
    try {
        while ($null -ne ($line = $reader.ReadLine())) {
            $i++
            if ($line.Length -gt 8192) { throw 'Слишком длинная запись.' }
            Assert-NetFixListLine $Name $line
        }
    } catch { throw "Копия содержит неверную запись. Файл $Name, строка $i." }
    finally { $reader.Dispose() }
}

function Resolve-NetFixBackupPath {
    param([string]$Path)
    if ($Path -notmatch '^[a-z]:\\' -or $Path.Substring(2) -match '[:\x00-\x1f]' -or $Path -notmatch '\.zip\z') {
        throw 'Для настроек выберите ZIP на локальном диске.'
    }
    $file = [IO.Path]::GetFullPath($Path)
    if ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($file)).DriveType -eq 'Network') { throw 'Сетевые диски для копий не поддерживаются.' }
    Assert-PlainPath $file
    return $file
}

function Get-NetFixSettingsFileMap {
    param([string]$RunDir)
    $files = [ordered]@{}
    foreach ($name in (Get-NetFixBackupListName)) {
        $path = Join-Path $RunDir "lists\$name"
        Assert-PlainPath $path
        if ($name -eq 'autohostlist.txt' -and -not [IO.File]::Exists($path)) { $files[$name] = [byte[]]@(); continue }
        if ((Get-Item -LiteralPath $path -ErrorAction Stop).Length -gt 2MB) { throw "Список $name больше 2 МиБ." }
        $files[$name] = [IO.File]::ReadAllBytes($path)
    }
    return $files
}

function Export-NetFixBackup {
    param([string]$Path, [psobject]$Context)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active' -or -not $ctx.RunDir) { throw 'Для резервной копии нужна действующая установка.' }
    $file = Resolve-NetFixBackupPath $Path
    if ([IO.File]::Exists($file)) { throw 'Копия уже существует. Выберите другое имя.' }
    $tpl = Get-ActiveDiscordUdpTemplate $ctx
    if (-not $tpl) { throw 'Не удалось определить сохранённый шаблон Discord.' }
    $files = Get-NetFixSettingsFileMap $ctx.RunDir
    $legacy = Get-NetFixLegacyDirectPair $ctx $ctx.RunDir
    if ($legacy) { Merge-NetFixLegacyExclusionList $ctx.RunDir (Join-Path $ctx.BaseDir 'payload') $legacy $files }
    $sums = [ordered]@{}
    foreach ($name in $files.Keys) {
        Assert-NetFixBackupList $name $files[$name]
        $sums[$name] = Get-NetFixBytesHash $files[$name]
    }
    $meta = [ordered]@{
        Format='NetFix-Settings-1'; Profile=$ctx.State.Profile; Template=$tpl.Key
        AutoHostlist=(Get-StateAutoHostlist $ctx.State)
        AutoStage=[bool]($ctx.State.PSObject.Properties['AutoStage'] -and $ctx.State.AutoStage)
        Sha256=$sums
    }
    # Необязательное поле позволяет читать прежние копии. По умолчанию их списки отключены.
    if (Get-NetFixWebListsEnabled $ctx.State) { $meta['WebLists'] = $true }
    $files['settings.json'] = $script:Utf8.GetBytes(($meta | ConvertTo-Json -Depth 4))
    Add-Type -AssemblyName System.IO.Compression
    $tmp = Join-Path ([IO.Path]::GetDirectoryName($file)) ([guid]::NewGuid().ToString('N') + '.tmp')
    $stream = [IO.File]::Open($tmp, 'CreateNew', 'Write', 'None')
    try {
        try {
            $zip = [IO.Compression.ZipArchive]::new($stream, 'Create', $true)
            try {
                foreach ($name in $files.Keys) {
                    $part = $zip.CreateEntry($name).Open()
                    try { $part.Write($files[$name], 0, $files[$name].Length) } finally { $part.Dispose() }
                }
            } finally { $zip.Dispose() }
            $stream.Flush($true)
        } finally { $stream.Dispose() }
        [IO.File]::Move($tmp, $file)
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}

function Read-NetFixSettingsBackup {
    param([string]$Path, [psobject]$Context)
    $ctx = Resolve-NetFixContext $Context
    $file = Resolve-NetFixBackupPath $Path
    $lists = @(Get-NetFixBackupListName)
    $allowed = $lists + 'settings.json'
    $files = @{}
    Add-Type -AssemblyName System.IO.Compression
    $stream = [IO.File]::Open($file, 'Open', 'Read', 'Read')
    try {
        if ($stream.Length -gt 12MB) { throw 'ZIP с настройками больше 12 МиБ.' }
        $zip = [IO.Compression.ZipArchive]::new($stream, 'Read', $true)
        try {
            if ($zip.Entries.Count -ne $allowed.Count) { throw 'В копии должен быть файл настроек и пять списков.' }
            foreach ($entry in $zip.Entries) {
                $name = $entry.FullName
                if ($name -cnotin $allowed -or $files.ContainsKey($name)) { throw 'Лишняя или повторная запись в копии.' }
                $limit = if ($name -eq 'settings.json') { 8KB } else { 2MB }
                if ($entry.Length -gt $limit) { throw "Слишком большой файл $name." }
                # Читаем ровно объявленную длину и проверяем фактический конец потока. Ничего не распаковываем на диск.
                $bytes = [byte[]]::new([int]$entry.Length)
                $part = $entry.Open()
                try {
                    $offset = 0
                    while ($offset -lt $bytes.Length) {
                        $n = $part.Read($bytes, $offset, $bytes.Length - $offset)
                        if (-not $n) { throw "Не удалось дочитать $name." }
                        $offset += $n
                    }
                    if ($part.ReadByte() -ne -1) { throw "Длина $name не совпала с указанной в ZIP." }
                } finally { $part.Dispose() }
                $files[$name] = $bytes
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    try { $meta = [Text.UTF8Encoding]::new($false,$true).GetString($files['settings.json']) | ConvertFrom-Json -ErrorAction Stop }
    catch { throw 'Не удалось прочитать описание настроек в ZIP.' }
    $files.Remove('settings.json')
    $fields = @('Format','Profile','Template','AutoHostlist','AutoStage','Sha256')
    if ($meta -is [pscustomobject] -and $meta.PSObject.Properties['WebLists']) {
        if ($meta.WebLists -isnot [bool]) { throw 'Неверный режим личных списков в копии.' }
        $fields += 'WebLists'
    }
    if ($meta -isnot [pscustomobject] -or @($meta.PSObject.Properties).Count -ne $fields.Count -or
        @($meta.PSObject.Properties.Name | Where-Object { $_ -cnotin $fields }).Count -or
        $meta.Format -isnot [string] -or $meta.Format -cne 'NetFix-Settings-1' -or
        $meta.AutoHostlist -isnot [bool] -or $meta.AutoStage -isnot [bool] -or
        $meta.Profile -isnot [string] -or $meta.Profile -cnotin $ctx.Profiles -or
        ($meta.AutoHostlist -and $meta.Profile -in @('VPN-Safe','Discord-LAN')) -or
        $meta.Template -isnot [string] -or $meta.Sha256 -isnot [pscustomobject] -or
        @($meta.Sha256.PSObject.Properties).Count -ne $lists.Count) { throw 'Несовместимый профиль или формат настроек.' }
    $tpl = @(Get-DiscordUdpTemplates $ctx | Where-Object { $_.Key -ceq $meta.Template })
    if ($tpl.Count -ne 1) { throw 'Шаблон из копии недоступен в этом движке.' }
    foreach ($name in $lists) {
        $expected = $meta.Sha256.PSObject.Properties[$name]
        if (-not $expected -or $expected.Value -isnot [string] -or $expected.Value -cne (Get-NetFixBytesHash $files[$name])) {
            throw "Контрольная сумма $name в копии неверна."
        }
        Assert-NetFixBackupList $name $files[$name]
    }
    return [pscustomobject]@{ Profile=$meta.Profile; Template=$tpl[0]; AutoHostlist=$meta.AutoHostlist; AutoStage=$meta.AutoStage; WebLists=(Get-NetFixWebListsEnabled $meta); Lists=$files }
}

function Import-NetFixBackup {
    param([string]$Path, [psobject]$Context)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { throw 'Сначала завершите установку.' }
    Assert-ScriptMatchesInstalledVersion 'Импорт' $ctx
    Verify-Own -Context $ctx
    $data = Read-NetFixSettingsBackup $Path $ctx
    $ahl = if ($data.AutoHostlist) { 'вкл.' } else { 'выкл.' }
    $stage = if ($data.AutoStage) { 'вкл.' } else { 'выкл.' }
    $sites = if ($data.WebLists) { 'включены' } else { 'отключены' }
    $message = "Заменить пять списков и вернуть профиль $($data.Profile)? Шаблон Discord — $($data.Template.Label). Автообучение — $ahl Проверка обновлений — $stage Личные списки для VPN-Safe и Discord-LAN будут $sites. Служба перезапустится. Прежний снимок останется на диске. Используйте только свою копию."
    if (-not (Ask $message $ctx)) { return $false }
    Apply-NetFixUpdate -Context $ctx -Settings $data
    return $true
}

function Copy-NetFixSettingsRun {
    param($Context, [string]$Source, $Settings)
    # Обновляем только данные. Движок, шаблоны и профиль берём из уже проверенной установки.
    $map = Get-RunFileManifest -Context $Context -RunDir $Source
    $dst = $Context.RunDir
    foreach ($rel in $map.Keys) {
        if ($rel -like 'lists\*-user.txt' -or $rel -in @('bin\ACTIVE_DISCORD_UDP.bin','lists\autohostlist.txt','lists\autohostlist-debug.log')) { continue }
        $from = Join-Path $Source $rel
        $to = Join-Path $dst $rel
        Assert-PlainPath $from
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
        [IO.File]::Copy($from, $to, $false)
        Test-NetFixFileHash $to $map[$rel]
    }
    $before = Join-Path $Source 'before.json'
    Assert-PlainPath $before
    [IO.File]::Copy($before, (Join-Path $dst 'before.json'), $false)
    Write-Atomic (Join-Path $dst 'engine-manifest.json') ($map | ConvertTo-Json -Depth 4)
    $Context.LogFile = Join-Path $dst 'netfix.log'
    foreach ($name in (Get-NetFixBackupListName)) {
        $path = Join-Path $dst "lists\$name"
        Write-NetFixBytes -Path $path -Bytes $Settings.Lists[$name]
        Test-NetFixFileHash $path (Get-NetFixBytesHash $Settings.Lists[$name])
    }
    $template = Join-Path $dst $Settings.Template.Key
    Test-NetFixFileHash $template $Settings.Template.Hash
    [IO.File]::Copy($template, (Join-Path $dst 'bin\ACTIVE_DISCORD_UDP.bin'), $false)
    $Context.Profiles = @(Get-AvailableProfiles -Context $Context -RunDir $dst)
}

function Assert-NetFixOriginalListSet {
    param([string]$Source, $Expected)
    $actual = Get-NetFixSettingsFileMap $Source
    foreach ($name in $actual.Keys) {
        if (-not [Linq.Enumerable]::SequenceEqual([byte[]]$Expected[$name], [byte[]]$actual[$name])) {
            throw "Список $name изменился при подготовке. Повторите операцию."
        }
    }
}

function Get-NetFixUpdateProfile {
    param([string]$CurrentProfile, [string[]]$Available)
    # Совместимый выбор пользователя важнее рекомендации для новой установки.
    if ($CurrentProfile -in $Available) {
        if ($CurrentProfile -eq 'VPN-Safe') { return $CurrentProfile }
        if ($CurrentProfile -eq 'Discord-LAN' -and (Test-NetFixDiscordLanAvailable)) { return $CurrentProfile }
        if ($CurrentProfile -ne 'Discord-LAN' -and (Get-NetFixConnectionMode) -eq 'NO_KNOWN_TUN') { return $CurrentProfile }
    }
    $pick = Get-NetFixProfileRecommendation -Available $Available
    if ($pick.Name) { return $pick.Name }
    throw 'В обновлении нет подходящего профиля для текущего подключения. Служба не изменена.'
}

function Apply-NetFixUpdate {
    param([psobject]$Context = $null, [psobject]$Settings = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $Settings) { Test-Source -Context $ctx }
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') {
        throw 'Обновление службы возможно только при активной установке NetFix.'
    }
    if ($ctx.State.PSObject.Properties['AppVersion'] -and [version]$ctx.AppVersion -lt [version]$ctx.State.AppVersion) {
        throw 'Откат на более старую версию через ApplyUpdate запрещён.'
    }
    $owned = Assert-Owned -Context $ctx
    if (-not $owned -or $owned.DependentCount) { throw 'Служба не подтверждена или от неё зависят другие службы.' }
    $mode = $owned.Mode
    $saved = $ctx.State.PSObject.Copy()
    Verify-Own -Context $ctx
    $oldId = [string]$ctx.State.Id
    $oldRunDir = $ctx.RunDir
    $oldProfile = [string]$ctx.State.Profile
    $oldAhl = Get-StateAutoHostlist $ctx.State
    if ($owned.Image -ceq (Get-OwnImage -Context $ctx)) {
        Assert-ActiveNetFixFiles $ctx $oldProfile $oldAhl
    } else { Test-Engine -Context $ctx }
    $newId = [guid]::NewGuid().ToString('N')
    $newRunDir = Join-Path (Join-Path $ctx.EngineRoot 'runs') $newId
    $targetProfile = $oldProfile
    $legacy = Get-NetFixLegacyDirectPair $ctx $oldRunDir
    if ($legacy) {
        $originalLists = Get-NetFixSettingsFileMap $oldRunDir
        if (-not $ctx.IsSandbox -and -not (Ask 'В версии 2.1.6 найдены дополнительные исключения. Перенести эти адреса в ваши списки? При отказе обновление отменится, а служба продолжит работать.' $ctx)) {
            $ctx.UpdateCancelled = $true
            Say 'Перенос отменён. Установка сохранена.' INFO $ctx
            return
        }
    }
    if ($Settings) {
        $targetProfile = $Settings.Profile
        $originalLists = Get-NetFixSettingsFileMap $oldRunDir
    } elseif (-not $ctx.IsSandbox) {
        $incoming = @(Get-AvailableProfiles -Context $ctx -RunDir (Join-Path $ctx.BaseDir 'payload'))
        $targetProfile = Get-NetFixUpdateProfile -CurrentProfile $oldProfile -Available $incoming
        $prompt = if ($oldProfile -eq $targetProfile) {
            "Сохранится ваш профиль $oldProfile."
        } else {
            $reason = if ($oldProfile -notin $incoming) { "В новой версии нет профиля $oldProfile." }
                      else { "Профиль $oldProfile не подходит для текущего подключения." }
            "$reason Для проверки предлагается $targetProfile."
        }
        if ($oldAhl -and $targetProfile -in @('VPN-Safe','Discord-LAN')) { $prompt += ' Автообучение отключится.' }
        if (-not (Ask "$prompt Обновить NetFix и перезапустить службу? Списки сохранятся. Вы сможете отменить изменения после проверки." $ctx)) {
            Say 'Обновление отменено до изменения службы.' INFO $ctx
            $ctx | Add-Member -NotePropertyName UpdateCancelled -NotePropertyValue $true -Force
            return
        }
    }
    Assert-NetFixModeChange $ctx $targetProfile
    if (Test-Path -LiteralPath $newRunDir) { throw 'Папка нового снимка уже существует.' }
    try {
        [void](Use-Run -Id $newId -Context $ctx)
        if ($Settings) { Copy-NetFixSettingsRun $ctx $oldRunDir $Settings }
        else { Copy-Engine -SkipRescueSync -Context $ctx }
        $avail = @(Get-AvailableProfiles -Context $ctx -RunDir $newRunDir)
        if ($targetProfile -notin $avail) {
            throw "В подготовленном пакете нет выбранного профиля $targetProfile. Обновление отменено."
        }
        $targetAhl = $oldAhl -and ($targetProfile -notin @('VPN-Safe','Discord-LAN'))
        if ($Settings) { $targetAhl = $Settings.AutoHostlist }
        else {
            Copy-UserCustomizations -OldRunDir $oldRunDir -Context $ctx
            if ($legacy) {
                Assert-NetFixMigratedLists $oldRunDir $newRunDir
                $lists = Get-NetFixSettingsFileMap $newRunDir
                Merge-NetFixLegacyExclusionList $oldRunDir $newRunDir $legacy $lists
                foreach ($name in @('list-exclude-user.txt','ipset-exclude-user.txt')) {
                    $path = Join-Path $newRunDir "lists\$name"
                    Write-NetFixBytes $path $lists[$name]
                    Test-NetFixFileHash $path (Get-NetFixBytesHash $lists[$name])
                }
            }
        }
        $targetLists = if ($Settings) { Get-NetFixWebListsEnabled $Settings } else { Get-NetFixWebListsEnabled $ctx.State }
        Test-Profile -Name $targetProfile -AutoHostlist $targetAhl -Context $ctx -WebLists $targetLists
        Set-ActiveProfile -Name $targetProfile -AutoHostlist $targetAhl -Context $ctx -WebLists $targetLists
        Assert-NetFixModeChange $ctx $targetProfile
    } catch {
        $err = $_.Exception.Message
        $ctx.RunDir = $oldRunDir
        $ctx.Profiles = @(Get-AvailableProfiles -Context $ctx -RunDir $oldRunDir)
        $ctx.LogFile = Join-Path $oldRunDir 'netfix.log'
        if ([IO.Directory]::Exists($newRunDir)) { try { Assert-NetFixPlainTree $newRunDir; Remove-Item -LiteralPath $newRunDir -Recurse -Force -ErrorAction Stop } catch { Say "Снимок обновления оставлен для проверки: $newRunDir" WARN $ctx } }
        throw "Подготовка новой версии не удалась (действующая служба не останавливалась): $err"
    }
    $ctx.State | Add-Member -NotePropertyName PreviousMode -NotePropertyValue $mode -Force
    $ctx.State | Add-Member -NotePropertyName PendingRunId -NotePropertyValue $newId -Force
    $ctx.State.Pending = $targetProfile
    $ctx.State.Phase = 'Updating'
    try { Save-State -Context $ctx } catch {
        $why = $_.Exception.Message
        $ctx.State = $saved
        $ctx.RunDir = $oldRunDir
        $ctx.LogFile = Join-Path $oldRunDir 'netfix.log'
        $ctx.Profiles = @(Get-AvailableProfiles -Context $ctx -RunDir $oldRunDir)
        try {
            $disk = [IO.File]::ReadAllText($ctx.StatePath, $script:Utf8) | ConvertFrom-Json
            if ($disk.Phase -eq 'Active' -and $disk.Id -eq $oldId) {
                Assert-NetFixPlainTree $newRunDir
                Remove-Item -LiteralPath $newRunDir -Recurse -Force -ErrorAction Stop
            }
        } catch { Say "Снимок обновления оставлен для проверки: $newRunDir" WARN $ctx }
        throw "Не удалось сохранить журнал обновления. Служба не изменена. $why"
    }
    $trial = $ctx.State.PSObject.Copy()
    $switchErr = $null
    $stopped = $false
    try {
        Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
        Stop-One -Name $ctx.ServiceName -Context $ctx
        $stopped = $true
        if ($Settings -or $legacy) { Assert-NetFixOriginalListSet $oldRunDir $originalLists }
        else { Assert-NetFixMigratedLists $oldRunDir $newRunDir }
        Set-OwnImage -Context $ctx
        Reset-OwnedWinDivert -Context $ctx
        if ($ctx.IsSandbox) {
            Start-OwnSafely -FinalMode $mode -Context $ctx
        } else {
            Start-OwnSafely -FinalMode 'demand' -Context $ctx
            if (-not (Ask 'Проверьте, как открываются нужные сайты и работают приложения. Оставить изменения? Нажмите «Нет», чтобы вернуться к предыдущей версии и настройкам.' $ctx)) { throw 'Пользователь не подтвердил пробный запуск.' }
            Verify-Own -ExpectedMode 'demand' -Context $ctx
            if ($mode -eq 'auto') { Set-SvcMode -Name $ctx.ServiceName -Mode 'auto' -Context $ctx }
            Verify-Own -ExpectedMode $mode -Context $ctx
        }
        $ctx.State.Id = $newId
        $ctx.State | Add-Member -NotePropertyName AutoHostlist -NotePropertyValue $targetAhl -Force
        $ctx.State | Add-Member -NotePropertyName PreviousProfile -NotePropertyValue $oldProfile -Force
        if ($Settings) {
            $ctx.State | Add-Member -NotePropertyName AutoStage -NotePropertyValue $Settings.AutoStage -Force
            $ctx.State | Add-Member -NotePropertyName WebLists -NotePropertyValue $targetLists -Force
        }
        if ($Settings -or $targetProfile -in @('VPN-Safe','Discord-LAN')) {
            $ctx.State | Add-Member -NotePropertyName CompatBackupId -NotePropertyValue $oldId -Force
        }
        $ctx.State.Profile = $targetProfile
        $ctx.State.Pending = ''
        $ctx.State | Add-Member -NotePropertyName PendingRunId -NotePropertyValue '' -Force
        $ctx.State | Add-Member -NotePropertyName AppVersion -NotePropertyValue $ctx.AppVersion -Force
        $ctx.State.Phase = 'Active'
        Save-State -Context $ctx
    } catch {
        $ctx.State = $trial
        $switchErr = $_.Exception.Message
        Say "Запуск новой версии не удался ($switchErr). Выполняю автоматический откат на прежний снимок..." WARN $ctx
    }
    if ($switchErr) {
        $ctx.RunDir = $oldRunDir
        $ctx.Profiles = @(Get-AvailableProfiles -Context $ctx -RunDir $oldRunDir)
        $ctx.LogFile = Join-Path $oldRunDir 'netfix.log'
        try {
            if ($stopped -or -not (Restore-NetFixUnstoppedService $ctx $owned $saved)) {
                if (-not (Assert-Owned -Context $ctx)) { throw 'Служба исчезла во время проверки. Предыдущий снимок сохранён.' }
                Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
                if (Assert-Owned -Context $ctx) {
                    Stop-One -Name $ctx.ServiceName -Context $ctx
                    Set-OwnImage -Context $ctx
                    Reset-OwnedWinDivert -Context $ctx
                    Start-OwnSafely -FinalMode $mode -Context $ctx
                }
                $ctx.State = $saved
                try { Save-State -Context $ctx } catch { $ctx.State = $trial; throw }
            }
            if ([IO.Directory]::Exists($newRunDir)) { try { Assert-NetFixPlainTree $newRunDir; Remove-Item -LiteralPath $newRunDir -Recurse -Force -ErrorAction Stop } catch { Say "Снимок обновления оставлен для проверки: $newRunDir" WARN $ctx } }
        } catch {
            throw "Ошибка при откате обновления: $($_.Exception.Message). Запустите UNDO или OPTIONS для восстановления."
        }
        throw "Обновление отменено, прежняя версия восстановлена и работает. Причина: $switchErr"
    }
    if ($Settings) {
        Say "Настройки восстановлены. Активен профиль $targetProfile. Предыдущий снимок сохранён." OK $ctx
        return
    }
    try { [void](Sync-RescueFiles -Context $ctx) }
    catch { Say "Служба обновлена, но копия для восстановления не обновлена: $($_.Exception.Message). Сохраните папку пакета." WARN $ctx }
    if ($ctx.SyncBase) { Sync-PackFolder -TargetBase $ctx.SyncBase -Context $ctx }
    Say "NetFix успешно обновлён до версии $($ctx.AppVersion)! Профиль $targetProfile. Автообучение включено: $targetAhl. Пользовательские списки сохранены." OK $ctx
    if ($targetProfile -notin @('VPN-Safe','Discord-LAN')) { Remove-InactiveRuns -Silent -Context $ctx }
}

function Repair-PendingProfile {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Switching') { return }
    $name = $ctx.State.Profile; $pending = $ctx.State.Pending
    $prevAhl = Get-StateAutoHostlist $ctx.State
    $avail = @(Get-AvailableProfiles -Context $ctx -RunDir $ctx.RunDir)
    if ($name -notin $avail -or $pending -notin $avail) { throw 'Запись о профилях повреждена.' }
    if (-not (Assert-Owned -Context $ctx)) { throw 'Собственная служба не найдена. Используйте UNDO.' }
    $f = Join-Path $ctx.RunDir 'active.conf'
    $current = Get-FileSha256 $f
    $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
    $hName = $manifest['profiles\' + $name + '.conf']
    $hPend = $manifest['profiles\' + $pending + '.conf']
    if ($current -notin @($hName, $hPend)) {
        throw 'Активная конфигурация изменена извне, автоматической замены не будет.'
    }
    Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
    Stop-One -Name $ctx.ServiceName -Context $ctx
    Set-ActiveProfile -Name $name -AutoHostlist $prevAhl -Context $ctx
    Set-OwnImage -Context $ctx
    $mode = if ($ctx.State.PSObject.Properties['PreviousMode'] -and $ctx.State.PreviousMode -eq 'demand') { 'demand' } else { 'auto' }
    Start-OwnSafely -FinalMode $mode -Context $ctx
    $ctx.State.Pending = ''
    $ctx.State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
    $ctx.State.Phase = 'Active'
    $ctx.State | Add-Member -NotePropertyName TrialId -NotePropertyValue '' -Force
    Save-State -Context $ctx
    Say ("Незавершённая проба отменена. Снова включён " + $name + '.') OK $ctx
}

function Repair-PendingUpdate {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Updating') { return }
    $oldRunId = [string]$ctx.State.Id
    $oldProfile = [string]$ctx.State.Profile
    if (($ctx.State.PSObject.Properties.Name -contains 'EngineRollback') -and $ctx.State.EngineRollback) {
        if (($ctx.State.EngineRollback.PSObject.Properties.Name -contains 'PreviousRunId') -and $ctx.State.EngineRollback.PreviousRunId) {
            $oldRunId = [string]$ctx.State.EngineRollback.PreviousRunId
        }
        if (($ctx.State.EngineRollback.PSObject.Properties.Name -contains 'PreviousProfile') -and $ctx.State.EngineRollback.PreviousProfile) {
            $oldProfile = [string]$ctx.State.EngineRollback.PreviousProfile
        }
    }
    if ($oldRunId -cnotmatch '^[a-f0-9]{32}\z' -or $oldRunId -cne $ctx.State.Id -or $oldProfile -cne $ctx.State.Profile) {
        throw 'Идентификатор или профиль прежнего снимка не соответствует журналу.'
    }
    $oldRunDir = Join-Path (Join-Path $ctx.EngineRoot 'runs') $oldRunId
    $pendId = if ($ctx.State.PSObject.Properties.Name -contains 'PendingRunId') { [string]$ctx.State.PendingRunId } else { '' }
    Assert-PlainPath $oldRunDir
    $ctx.RunDir = $oldRunDir
    $ctx.LogFile = Join-Path $oldRunDir 'netfix.log'
    Test-Engine -Context $ctx
    $ctx.Profiles = @(Get-AvailableProfiles -Context $ctx -RunDir $oldRunDir)
    if (-not (Assert-Owned -Context $ctx)) {
        throw 'Собственная служба не найдена при восстановлении после прерванного обновления. Используйте UNDO.'
    }
    Set-SvcMode -Name $ctx.ServiceName -Mode 'demand' -Context $ctx
    Stop-One -Name $ctx.ServiceName -Context $ctx
    $ahl = Get-StateAutoHostlist $ctx.State
    Set-ActiveProfile -Name $oldProfile -AutoHostlist $ahl -Context $ctx
    Set-OwnImage -Context $ctx
    Reset-OwnedWinDivert -Context $ctx
    $mode = if ($ctx.State.PSObject.Properties['PreviousMode'] -and $ctx.State.PreviousMode -eq 'demand') { 'demand' } else { 'auto' }
    Start-OwnSafely -FinalMode $mode -Context $ctx
    $ctx.State.Id = $oldRunId
    $ctx.State.Profile = $oldProfile
    $ctx.State.Pending = ''
    $ctx.State | Add-Member -NotePropertyName PendingRunId -NotePropertyValue '' -Force
    $ctx.State | Add-Member -NotePropertyName EngineRollback -NotePropertyValue $null -Force
    $ctx.State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
    $ctx.State.Phase = 'Active'
    Save-State -Context $ctx
    if ($pendId -cmatch '^[a-f0-9]{32}$' -and $pendId -cne $oldRunId) {
        $pendDir = Join-Path (Join-Path $ctx.EngineRoot 'runs') $pendId
        if ([IO.Directory]::Exists($pendDir)) {
            $wd = Get-WinDivertInfo -Context $ctx
            $skipPend = -not (Test-NetFixRunSnapshot $pendDir)
            if ($skipPend) { Say "Не подтверждено происхождение папки $pendId. Она оставлена на диске." WARN $ctx }
            if ($wd -and $wd.FilePath) {
                try {
                    $pPrefix = ([IO.Path]::GetFullPath($pendDir).TrimEnd('\') + '\')
                    if (([IO.Path]::GetFullPath($wd.FilePath)).StartsWith($pPrefix, [StringComparison]::OrdinalIgnoreCase)) {
                        Say "Папка прерванного обновления $pendId оставлена: из неё сейчас загружен драйвер WinDivert ($($wd.FilePath))." WARN $ctx
                        $skipPend = $true
                    }
                } catch { $skipPend = $true }
            }
            if (-not $skipPend) {
                try {
                    Assert-NetFixPlainTree $pendDir
                    Remove-Item -LiteralPath $pendDir -Recurse -Force -ErrorAction Stop
                } catch { Say "Не удалось удалить временный снимок: $($_.Exception.Message)" WARN $ctx }
            }
        }
    }
    Say "Прерванное обновление отменено. Восстановлена прежняя рабочая версия ($oldProfile)." OK $ctx
}

function Get-DiscordUdpTemplates {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $manifest = Get-RunFileManifest -Context $ctx -RunDir $ctx.RunDir
    $preferred = [ordered]@{
        'bin\quic_initial_steamcommunity_com.bin' = 'Steam Community (по умолчанию)'
        'bin\quic_initial_rutube_ru.bin'          = 'Rutube'
        'bin\quic_initial_www_google_com_2.bin'   = 'Google #2'
        'bin\quic_initial_www_google_com.bin'     = 'Google'
        'bin\quic_initial_www_google_com_3.bin'   = 'Google #3'
        'bin\stun.bin'                            = 'STUN'
        'bin\stun2.bin'                           = 'STUN #2'
    }
    $extraLabels = @{
        'bin\quic_initial_steam_chat_com.bin'  = 'Steam Chat'
        'bin\quic_initial_steamstatic_com.bin' = 'Steam Static'
        'bin\quic_initial_4pda_to.bin'         = '4PDA'
        'bin\quic_initial_5ka_ru.bin'          = '5ka'
        'bin\quic_initial_lemana_pro.bin'      = 'Lemana Pro'
        'bin\quic_initial_tencent_com.bin'     = 'Tencent'
    }
    $list = [Collections.Generic.List[object]]::new()
    foreach ($k in $preferred.Keys) {
        if ($manifest.Contains($k)) {
            $list.Add([pscustomobject]@{ Key = $k; Label = $preferred[$k]; Hash = $manifest[$k] })
        }
    }
    $rest = @($manifest.Keys | Where-Object { ($_ -like 'bin\quic_initial_*.bin' -or $_ -like 'bin\stun*.bin') -and -not $preferred.Contains($_) } | Sort-Object)
    foreach ($k in $rest) {
        $lbl = if ($extraLabels.ContainsKey($k)) { $extraLabels[$k] } else { [IO.Path]::GetFileNameWithoutExtension($k) }
        $list.Add([pscustomobject]@{ Key = $k; Label = $lbl; Hash = $manifest[$k] })
    }
    return $list.ToArray()
}

function Get-ActiveDiscordUdpTemplate {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.RunDir) { return $null }
    $activePath = Join-Path $ctx.RunDir 'bin\ACTIVE_DISCORD_UDP.bin'
    if (-not [IO.File]::Exists($activePath)) { return $null }
    $curHash = Get-FileSha256 $activePath
    foreach ($tpl in (Get-DiscordUdpTemplates -Context $ctx)) {
        if ($tpl.Hash -ieq $curHash) { return $tpl }
    }
    return $null
}

function Test-NetFixDiscordTemplateInUse {
    param([psobject]$Context)
    $ctx = Resolve-NetFixContext $Context
    return (Get-ProfileText -Name $ctx.State.Profile -Context $ctx) -match '\bACTIVE_DISCORD(?:_UDP\.bin)?\b'
}

function Set-DiscordUdpTemplate {
    param(
        [string]$TemplateKey = '',
        [switch]$NoConfirm,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { throw 'Нет активной установки.' }
    Verify-Own -Context $ctx
    $templates = @(Get-DiscordUdpTemplates -Context $ctx)
    if (-not $templates.Count) { throw 'Не найдены встроенные шаблоны голоса Discord.' }
    $curTpl = Get-ActiveDiscordUdpTemplate -Context $ctx
    $activePath = Join-Path $ctx.RunDir 'bin\ACTIVE_DISCORD_UDP.bin'
    $curHash = if ([IO.File]::Exists($activePath)) { Get-FileSha256 $activePath } else { '' }

    $chosen = $null
    if ($TemplateKey) {
        $chosen = $templates | Where-Object { $_.Key -ieq $TemplateKey -or $_.Label -ieq $TemplateKey } | Select-Object -First 1
        if (-not $chosen) { throw "Неизвестный шаблон голоса Discord: $TemplateKey" }
    } else {
        Write-Host ''
        Say 'Выберите шаблон фейкового UDP-пакета для голоса Discord (ACTIVE_DISCORD_UDP.bin):' INFO $ctx
        for ($i = 0; $i -lt $templates.Count; $i++) {
            $mark = if ($curTpl -and $templates[$i].Key -eq $curTpl.Key) { ' [активен]' } else { '' }
            Write-Host ("{0}. {1}{2}" -f ($i + 1), $templates[$i].Label, $mark)
        }
        $sel = Read-Host 'Номер шаблона (Enter = отмена)'
        if (-not $sel) { return }
        $idx = 0
        if (-not [int]::TryParse($sel, [ref]$idx) -or $idx -lt 1 -or $idx -gt $templates.Count) { throw 'Неверный номер шаблона.' }
        $chosen = $templates[$idx - 1]
    }

    $targetHash = $chosen.Hash
    if ($curHash -ieq $targetHash) { Say 'Этот шаблон голоса Discord уже активен.' INFO $ctx; return }
    $srcPath = Join-Path $ctx.RunDir $chosen.Key
    Assert-PlainPath $srcPath
    Test-NetFixFileHash -Path $srcPath -Expected $targetHash
    $inUse = Test-NetFixDiscordTemplateInUse $ctx
    $action = if ($inUse) { 'Сменить шаблон и перезапустить службу' } else { 'Сохранить шаблон для других профилей без перезапуска' }
    if (-not $NoConfirm -and -not (Ask "$action ($($chosen.Label))?" $ctx)) { return }
    $confirm = $null
    if (-not $NoConfirm -and $inUse) {
        $confirm = { Ask "Проверьте голосовой канал в Discord. Оставить шаблон '$($chosen.Label)'?" $ctx }
    }
    $key = 'bin\ACTIVE_DISCORD_UDP.bin'
    Set-NetFixRunFiles -Files @{ $key = [IO.File]::ReadAllBytes($srcPath) } -Expected @{ $key = $curHash } -Restart:$inUse -ConfirmChange $confirm -Context $ctx
    if ((Get-FileSha256 $activePath) -eq $targetHash) {
        Say "Шаблон голоса Discord сохранён: $($chosen.Label)." OK $ctx
        if (-not $inUse) { Say 'Текущий профиль этот шаблон не использует.' INFO $ctx }
    }
}

function Assert-ScriptMatchesInstalledVersion {
    param(
        [string]$ActionLabel,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { return }
    if (($ctx.State.PSObject.Properties.Name -contains 'AppVersion') -and $ctx.State.AppVersion -cmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}$') {
        $installedVer = [version]$ctx.State.AppVersion
        $scriptVer = [version]$ctx.AppVersion
        if ($scriptVer -ne $installedVer) {
            throw "Запущен $ActionLabel от версии $($ctx.AppVersion), но на ПК установлена версия $installedVer. Запустите скрипт из $($ctx.InstallDir) (или обновите установку через INSTALL.bat более новой версии)."
        }
    }
}

function Get-NetFixRecoveryPlan {
    param($State)
    if (-not $State -or $State.Phase -in @('Active','Restored')) { return }
    $message = switch ($State.Phase) {
        'Switching' { "Смена профиля не завершена. Можно вернуть профиль $($State.Profile) и прежний режим запуска." }
        'Updating' { "Смена рабочего снимка не завершена. Можно вернуть прежний движок, профиль $($State.Profile) и списки." }
        'Restoring' { 'Откат прерван. Можно продолжить удаление службы NetFix и возврат прежних настроек.' }
        { $_ -in @('Prepared','Installing','TrialInstall','CommittingInstall') } {
            'Установка не подтверждена. Можно отменить её и вернуть состояние до установки NetFix.'
        }
        default { throw 'Этап операции не распознан. Автоматическое восстановление недоступно.' }
    }
    # Привязываем согласие к прочитанной версии журнала, включая Id пробы и снимка.
    return [pscustomobject]@{ Message=$message; Token=($State | ConvertTo-Json -Compress -Depth 10) }
}

function Invoke-NetFixRecovery {
    param($Context, [string]$ExpectedToken)
    # Вызывается после захвата общей блокировки и повторного чтения state.json.
    $plan = Get-NetFixRecoveryPlan $Context.State
    if (-not $plan -or $plan.Token -cne $ExpectedToken) {
        throw 'Операция уже изменилась в другом окне. Обновите статус и проверьте его перед восстановлением.'
    }
    switch ($Context.State.Phase) {
        'Switching' { Repair-PendingProfile -Context $Context }
        'Updating'  { Repair-PendingUpdate -Context $Context }
        default     { Restore-NetFix -Context $Context }
    }
}

function Get-NetFixStatus {
    param([psobject]$Context = $null, [ref]$AutoHostlistDomains)
    $ctx = Resolve-NetFixContext $Context
    $errMsg = ''
    $state = $null
    try { $state = Read-State -Context $ctx } catch { $errMsg = $_.Exception.Message }
    $svc = $null
    $serviceUnavailable = $false
    try {
        $svc = Read-Svc -Name $ctx.ServiceName -Context $ctx
        if ($svc -and $state -and $state.Phase -ne 'Restored') { [void](Assert-Owned -Context $ctx) }
    } catch {
        $serviceUnavailable = $null -eq $svc
        if (-not $errMsg) { $errMsg = $_.Exception.Message }
    }

    $phase = if ($state) { [string]$state.Phase } else { 'NotInstalled' }
    $installStatus = if ($errMsg) {
        'Incomplete'
    } elseif ($null -eq $svc -and ($null -eq $state -or $phase -eq 'Restored')) {
        'NotInstalled'
    } elseif ($state -and $phase -in @('Prepared', 'Installing', 'TrialInstall', 'CommittingInstall', 'Switching', 'Updating', 'Restoring')) {
        'PendingOperation'
    } elseif ($null -eq $svc -or $null -eq $state -or $phase -ne 'Active') {
        'Incomplete'
    } elseif ($svc.Status -eq 'Running') {
        'Running'
    } elseif ($svc.Status -eq 'Stopped') {
        'Stopped'
    } elseif ($svc.Status -eq 'Paused') {
        'Paused'
    } elseif ($svc.Status -in @('StartPending','StopPending','PausePending','ContinuePending')) {
        'Changing'
    } else {
        'Incomplete'
    }

    $installed = $state -and $phase -ne 'Restored'
    $ahl = $installed -and (Get-StateAutoHostlist $state)
    $ahlDomains = @()
    if ($ctx.RunDir) {
        try { $ahlDomains = @(Get-AutoHostlistDomains -Context $ctx) } catch { $ahlDomains = $null }
    }
    # Возвращаем домены только окну. Снимки статуса не должны содержать историю посещений.
    if ($null -ne $AutoHostlistDomains) { $AutoHostlistDomains.Value = $ahlDomains }
    $discTpl = $null
    if ($ctx.RunDir) {
        try { $discTpl = Get-ActiveDiscordUdpTemplate -Context $ctx } catch { Write-Verbose 'Текущий шаблон Discord недоступен.' }
    }
    $wd = $null
    $wdUnavailable = $false
    try { $wd = Get-WinDivertInfo -Context $ctx } catch { $wdUnavailable = $true }
    $proxy = $null
    try { $proxy = $ctx.ProxyProvider.GetActiveProxy() } catch { Write-Verbose 'Не удалось прочитать параметры прокси.' }

    return [pscustomobject]@{
        Phase              = $phase
        InstallStatus      = $installStatus
        ServiceStatus      = if ($svc) { [string]$svc.Status } elseif ($serviceUnavailable) { 'Unknown' } else { 'Absent' }
        ServiceMode        = if ($svc) { [string]$svc.Mode } else { '' }
        ServiceImage       = if ($svc) { [string]$svc.Image } else { '' }
        Profile            = if ($installed) { [string]$state.Profile } else { '' }
        PreviousProfile    = if ($installed -and ($state.PSObject.Properties.Name -contains 'PreviousProfile')) { [string]$state.PreviousProfile } else { '' }
        AutoHostlist       = $ahl
        AutoHostlistCount  = if ($null -ne $ahlDomains) { $ahlDomains.Count } else { $null }
        DiscordUdpTemplate = $discTpl
        DiscordUdpLabel    = if ($discTpl) { [string]$discTpl.Label } else { '' }
        Policies           = @(if ($installed -and $state.Policies) { $state.Policies })
        WinDivert          = $wd
        WinDivertUnavailable = $wdUnavailable
        ProxyStatus        = $proxy
        AppVersion         = [string]$ctx.AppVersion
        InstalledVersion   = if ($phase -eq 'Active' -and $svc -and -not $errMsg -and ($state.PSObject.Properties.Name -contains 'AppVersion')) { [string]$state.AppVersion } else { '' }
        RunDir             = if ($ctx.RunDir) { [string]$ctx.RunDir } else { '' }
        EngineRoot         = [string]$ctx.EngineRoot
        IsElevated         = (Test-NetFixIsElevated)
        Error              = $errMsg
    }
}

function Test-System {
    $os = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build = [int]$os.CurrentBuildNumber
    $arch = (Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment').PROCESSOR_ARCHITECTURE
    if ($build -lt 14393 -or $os.InstallationType -ne 'Client' -or $arch -ne 'AMD64' -or -not [Environment]::Is64BitProcess) {
        throw "Нужны Windows 10 версии 1607 или новее либо Windows 11, x64, Windows PowerShell 5.1 x64. Обнаружено: сборка $build, $arch."
    }
    Say "Windows $(if ($build -ge 22000) { '11' } else { '10' }) x64, сборка $build. PowerShell $($PSVersionTable.PSVersion)."
}

function Test-Extracted {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $p = [IO.Path]::GetFullPath($ctx.BaseDir).TrimEnd('\') + '\'
    $tmp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if ($p.StartsWith('\\') -or $p.StartsWith($tmp, [StringComparison]::OrdinalIgnoreCase) -or $p -match '(?i)\\(?:Temp|Rar\$[^\\]*|7z[Oo][^\\]*|[^\\]*\.zip)(?:\\|$)') {
        throw 'Извлеките весь ZIP в отдельную обычную папку на локальном диске, например на рабочий стол.'
    }
}

function Test-Ps1ScriptModule {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [switch]$Required
    )
    if (-not [IO.File]::Exists($Path)) {
        if ($Required) { throw "Отсутствует обязательный модуль скрипта: $Path" }
        return
    }
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ($bytes.Length -lt 3 -or $bytes[0] -ne 0xEF -or $bytes[1] -ne 0xBB -or $bytes[2] -ne 0xBF) {
        throw "Файл скрипта должен быть сохранён в UTF-8 с BOM: $Path"
    }
    $tokens = $null
    $parseErrors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$parseErrors)
    if ($parseErrors -and $parseErrors.Count -gt 0) {
        $msg = ($parseErrors | ForEach-Object { "line $($_.Extent.StartLineNumber): $($_.Message)" }) -join '; '
        throw "Синтаксическая ошибка AST в $Path : $msg"
    }
}

function Test-Source {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    $src = Join-Path $ctx.BaseDir 'payload'
    if (-not [IO.Directory]::Exists($src)) { throw 'Папка payload не найдена. Полностью извлеките архив.' }
    foreach ($key in $ctx.Files.Keys) {
        Test-NetFixFileHash -Path (Join-Path $src $key) -Expected $ctx.Files[$key]
    }
    $drvPath = Join-Path $src 'bin\WinDivert64.sys'
    $sig = $ctx.SignatureVerifier.Verify($drvPath)
    if (-not $sig -or -not $sig.Valid) {
        $st = if ($sig) { $sig.Status } else { 'Unknown' }
        throw "Не удалось подтвердить подпись WinDivert64.sys ($st). Установка остановлена. Не отключайте проверку подписей."
    }

    foreach ($rel in (Get-NetFixShellFiles)) {
        if ($rel -like 'scripts\*.ps1') {
            Test-Ps1ScriptModule -Path (Join-Path $ctx.BaseDir $rel) -Required
        }
    }

    $sumsPath = Join-Path $ctx.BaseDir 'SHA256SUMS.txt'
    if (-not $ctx.IsSandbox -or [IO.File]::Exists($sumsPath)) {
        Assert-PlainPath $sumsPath
        if (-not [IO.File]::Exists($sumsPath)) { throw 'Отсутствует SHA256SUMS.txt. Распакуйте пакет полностью.' }
        $required = @{}
        foreach ($rel in (Get-NetFixShellFiles)) { $required[$rel] = $true }
        foreach ($key in $ctx.Files.Keys) { $required['payload\' + $key] = $true }
        foreach ($raw in [IO.File]::ReadAllLines($sumsPath, $script:Utf8)) {
            if (-not $raw.Trim()) { continue }
            if ($raw -notmatch '^([0-9a-f]{64})\s+\*?(.+)$') { throw "Некорректная строка в SHA256SUMS.txt: $raw" }
            $expHash = $Matches[1]
            $rel = $Matches[2].Replace('/', '\')
            Assert-NetFixRelativePath $rel
            if (-not $required.ContainsKey($rel)) { throw "Повтор или лишняя запись в SHA256SUMS.txt: $rel" }
            $required.Remove($rel)
            $full = Join-Path $ctx.BaseDir $rel
            Assert-PlainPath $full
            Test-NetFixFileHash -Path $full -Expected $expHash
        }
        if ($required.Count) { throw "Неполный SHA256SUMS.txt. Не перечислены: $($required.Keys -join ', ')" }
    }

    Say "Целостность проверена. $($ctx.Files.Count) файлов, $($ctx.Profiles.Count) профилей, действительная подпись драйвера." OK $ctx
}

function Test-ConfiguredBrowserDoh {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.State -or -not @($ctx.State.Policies).Count) { return 0 }
    $cache = @{}
    $dohFails = 0
    foreach ($entry in @($ctx.State.Policies)) {
        $res = [string]$entry.Resolver
        if (-not $cache.ContainsKey($res)) {
            $cache[$res] = Invoke-WebProbe -Address ([uri]($res + '?dns=' + $ctx.Question)) -Dns -Context $ctx
        }
        $r = $cache[$res]
        $mode = if (($entry.PSObject.Properties.Name -contains 'Mode') -and $entry.Mode) { [string]$entry.Mode } else { 'secure' }
        $modeRu = if ($mode -eq 'automatic') { 'мягкий' } else { 'строгий' }
        if ($r.Ok) {
            Say "Защищённый DNS ($($entry.Browser), $modeRu, $res) — отвечает нормально." OK $ctx
        } else {
            $dohFails++
            if ($mode -eq 'automatic') {
                Say "ВНИМАНИЕ: сервер DoH $res НЕ отвечает ($($r.Note))! В мягком режиме $($entry.Browser) мог незаметно откатиться на обычный DNS провайдера." WARN $ctx
            } else {
                Say "ВНИМАНИЕ: сервер DoH $res НЕ отвечает ($($r.Note))! В строгом режиме $($entry.Browser) не сможет открывать сайты — отключите DoH через OPTIONS.bat → 4." WARN $ctx
            }
        }
    }
    return $dohFails
}

function Get-SampleSummary {
    param([int[]]$Values)
    if (-not $Values -or $Values.Count -ne 3) { throw 'Нужны три времени.' }
    return [int](@($Values | Sort-Object)[1])
}

function Compare-NetFixTiming {
    param([int]$Baseline, [int]$Trial)
    if ($Baseline -lt 0 -or $Trial -lt 0) { return 'unmeasured' }
    if ($Trial -gt $Baseline * 1.35 -and $Trial - $Baseline -gt 300) { return 'slower' }
    if ($Baseline -gt $Trial * 1.35 -and $Baseline - $Trial -gt 300) { return 'faster' }
    return 'similar'
}

function Get-TrialTimings {
    param(
        [uri]$Goal,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    $result = @{}
    foreach ($item in @(@('Target', $Goal), @('Control', [uri]'https://example.com/'))) {
        $samples = @()
        for ($i = 0; $i -lt 3; $i++) {
            $sw = [Diagnostics.Stopwatch]::StartNew()
            $r = Invoke-WebProbe -Address $item[1] -Context $ctx
            $sw.Stop()
            if (-not $r.Ok) {
                Say ('HTTP ' + $item[0] + ' : ' + $r.Note + '; причину блокировки это не устанавливает.') WARN $ctx
                break
            }
            $samples += [int]$sw.ElapsedMilliseconds
        }
        $result[$item[0]] = if ($samples.Count -eq 3) { Get-SampleSummary $samples } else { -1 }
    }
    return $result
}

function Select-TrialGoal {
    Write-Host 'Выберите сайт для сравнения или нажмите Enter, чтобы проверить связь самостоятельно. 1 — Steam Workshop, 2 — Discord, 3 — Spotify, 4 — YouTube.'
    $x = Read-Host 'Номер'
    switch ($x) {
        '1' { return Get-WorkshopUri (Read-Host 'ID публичного предмета либо Enter') }
        '2' { return [uri]'https://discord.com/' }
        '3' { return [uri]'https://open.spotify.com/' }
        '4' { return [uri]'https://www.youtube.com/' }
        '' { return $null }
        default { throw 'Неизвестный номер цели.' }
    }
}

function Format-TrialTiming {
    param($Timing)
    $goal = if ($null -eq $Timing.Target -or $Timing.Target -lt 0) { 'нет данных' } else { "$($Timing.Target) мс" }
    $control = if ($null -eq $Timing.Control -or $Timing.Control -lt 0) { 'нет данных' } else { "$($Timing.Control) мс" }
    return "цель $goal, контроль $control"
}

function Start-ProfileTrial {
    param([psobject]$Context = $null)
    $ctx = Resolve-NetFixContext $Context
    if (-not $ctx.TrialGoal) { return $null }
    Say 'Будет два коротких замера до/после: по три HTTPS-ответа от цели и example.com, без cookies/прокси. Время включает DNS/TLS/заголовки, но не полный рендер, звук или видео.' INFO $ctx
    if (-not (Ask 'Провести этот замер перед сменой и после?' $ctx)) { return $null }
    $pre = Get-TrialTimings -Goal $ctx.TrialGoal -Context $ctx
    Say ('До — ' + (Format-TrialTiming $pre)) INFO $ctx
    return $pre
}

function Confirm-ProfileTrial {
    param(
        $Before,
        [psobject]$Context = $null
    )
    $ctx = Resolve-NetFixContext $Context
    if ($Before) {
        $post = Get-TrialTimings -Goal $ctx.TrialGoal -Context $ctx
        Say ('После — ' + (Format-TrialTiming $post)) INFO $ctx
        if (($Before.Control -ge 0 -and $post.Control -lt 0) -or ($Before.Target -ge 0 -and $post.Target -lt 0)) {
            Say 'Один из сайтов перестал отвечать. Возвращаем прежний профиль.' WARN $ctx
            return $false
        }
        if ((Compare-NetFixTiming $Before.Control $post.Control) -eq 'slower' -or (Compare-NetFixTiming $Before.Target $post.Target) -eq 'slower') {
            Say 'Медиана стала хуже более чем на 35% и 300 мс. Это шумный сетевой замер, поэтому не оставляем изменение автоматически.' WARN $ctx
            return $false
        }
    }
    Say 'Проверьте связь в том же приложении или браузере, где возникла проблема. Убедитесь, что остальные сайты открываются как раньше.' INFO $ctx
    return (Ask 'Оставить новый профиль? Если стало хуже, нажмите «Нет», чтобы вернуть прежний.' $ctx)
}
