#requires -Version 5.1

$testsDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $testsDir

if (-not (Get-Command New-NetFixTestSandbox -ErrorAction SilentlyContinue)) {
    . (Join-Path $testsDir 'TestHelpers.ps1')
}
. (Join-Path $repoRoot 'scripts\NetFix.Core.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Diagnostics.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Updater.ps1')

Describe 'Профиль Discord-LAN в пилоте 2.1.6' {
    It 'ищет подходящий адрес на том же проводном адаптере независимо от его имени' {
        $fixture = @{
            Address = [pscustomobject]@{ InterfaceIndex = 21; IPAddress = '192.168.10.2'; AddressState = 'Preferred' }
            Adapter = [pscustomobject]@{ InterfaceIndex = 21; Name = 'Домашняя сеть'; InterfaceType = 6; Status = 'Up' }
        }
        function Get-NetIPAddress {
            param($AddressFamily, $ErrorAction)
            if ($AddressFamily -ne 'IPv4' -or $fixture.Unavailable) { throw 'Нет адресов' }
            return $fixture.Address
        }
        function Get-NetAdapter {
            param([switch]$Physical, $ErrorAction)
            if (-not $Physical) { throw 'Нужен физический адаптер' }
            return $fixture.Adapter
        }
        $fixture.Unavailable = $false
        Test-NetFixDiscordLanAvailable | Should Be $true
        $fixture.Adapter.InterfaceIndex = 22
        Test-NetFixDiscordLanAvailable | Should Be $false
        $fixture.Adapter.InterfaceIndex = 21
        $fixture.Adapter.InterfaceType = 71
        Test-NetFixDiscordLanAvailable | Should Be $false
        $fixture.Adapter.InterfaceType = 6
        $fixture.Adapter.Status = 'Down'
        Test-NetFixDiscordLanAvailable | Should Be $false
        $fixture.Adapter.Status = 'Up'
        $fixture.Address.AddressState = 'Tentative'
        Test-NetFixDiscordLanAvailable | Should Be $false
        $fixture.Address.AddressState = 'Preferred'
        $fixture.Address.IPAddress = '10.0.0.2'
        Test-NetFixDiscordLanAvailable | Should Be $false
        $fixture.Address.IPAddress = '192.168.10.2'
        $fixture.Unavailable = $true
        Test-NetFixDiscordLanAvailable | Should Be $false
    }

    It 'отключает обучение и сохраняет шаблон при переходе и обновлении, не останавливает службу ради неиспользуемого списка' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2' -AutoHostlist $true
            $template = 'bin\quic_initial_rutube_ru.bin'
            Set-DiscordUdpTemplate -TemplateKey $template -NoConfirm -Context $ctx
            Switch-Profile -Name 'Discord-LAN' -AutoAccept -Context $ctx
            $ctx.State.AutoHostlist | Should Be $false
            { Set-AutoHostlist -Enabled $true -Context $ctx } | Should Throw
            Assert-ActiveNetFixFiles $ctx 'Discord-LAN' $false
            $ctx.ServiceRunner.Faults.FailOnStop = $true
            Save-UserList 'list-general-user.txt' @('future.example.org') -RestartServiceIfActive -Context $ctx
            $ctx.ServiceRunner.Faults.FailOnStop = $false
            $oldId = $ctx.State.Id
            Apply-NetFixUpdate -Context $ctx
            [void](Read-State $ctx)
            $ctx.State.Id | Should Not Be $oldId
            $ctx.State.CompatBackupId | Should Be $oldId
            $ctx.State.Profile | Should Be 'Discord-LAN'
            $ctx.State.AutoHostlist | Should Be $false
            (Get-ActiveDiscordUdpTemplate $ctx).Key | Should Be $template
            [IO.File]::ReadAllText((Join-Path $ctx.RunDir 'lists\list-general-user.txt')).Trim() | Should Be 'future.example.org'
            Assert-ActiveNetFixFiles $ctx 'Discord-LAN' $false
            Verify-Own -Context $ctx
        } finally { $sb.Dispose() }
    }
}

Describe 'Надёжность NetFix при сбоях и повторных запусках' {
    It 'отбрасывает неверные IP, CIDR и несколько записей в одной строке' {
        foreach ($good in @('192.0.2.1/32','0.0.0.0/0','::1','2001:db8::/48')) {
            Assert-NetFixListLine 'ipset-exclude-user.txt' $good
        }
        foreach ($bad in @('300.1.1.1','1.2.3','192.0.2.1/33','2001:db8::/129','::/0/0','01.1.1.1',':::/3','127.1')) {
            { Assert-NetFixListLine 'ipset-exclude-user.txt' $bad } | Should Throw
        }
        Assert-NetFixListLine 'list-general-user.txt' '^example.org # точное совпадение'
        { Assert-NetFixListLine 'list-general-user.txt' "# комментарий`nother.org" } | Should Throw
    }

    It 'сохраняет старый файл при блокировке, в том числе в путях с пробелами и кириллицей' {
        $sb = New-NetFixTestSandbox
        try {
            $dir = Join-Path $sb.WorkDir 'Набор [1] & !'
            $file = Join-Path $dir 'файл тест.txt'
            Write-Atomic $file 'первый'
            Write-Atomic $file 'второй'
            [IO.File]::ReadAllText($file + '.prev') | Should Be 'первый'
            $handle = [IO.File]::Open($file, 'Open', 'Read', 'None')
            try { { Write-Atomic $file 'третий' } | Should Throw } finally { $handle.Dispose() }
            [IO.File]::ReadAllText($file) | Should Be 'второй'
            [IO.Directory]::GetFiles($dir,'*.tmp').Length | Should Be 0
            foreach ($bad in @('..\x','bin\.\a','bin\NUL.txt','bin\COM1','bin\x:stream','a\\b','file.','a \b')) {
                { Assert-NetFixRelativePath $bad } | Should Throw
            }
        } finally { $sb.Dispose() }
    }

    It 'не принимает старый или посторонний драйвер за собственный' {
        $sb = New-NetFixTestSandbox
        try {
            $ctx = New-TestNetFixContext $sb
            $id = [guid]::NewGuid().ToString('N')
            $ctx.State = [pscustomobject]@{ Id=$id; Phase='Active'; Previous=$null; PendingRunId='' }
            $path = Join-Path $ctx.EngineRoot "runs\$id\bin\WinDivert64.sys"
            Test-OwnedWinDivertPath $path -Context $ctx | Should Be $true
            foreach ($suffix in @('old\bin\WinDivert64.sys',"$id\other\WinDivert64.sys","$id\bin\driver.sys")) {
                Test-OwnedWinDivertPath (Join-Path $ctx.EngineRoot "runs\$suffix") -Context $ctx | Should Be $false
            }
        } finally { $sb.Dispose() }
    }

    It 'возвращает оба списка и шаблон при сбое запуска, сохраняет комментарии и отвергает устаревшие правки' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $sr = $ctx.ServiceRunner
            $ex = Join-Path $ctx.RunDir 'lists\list-exclude-user.txt'
            $ahl = Get-AutoHostlistPath -Context $ctx
            $tpl = Join-Path $ctx.RunDir 'bin\ACTIVE_DISCORD_UDP.bin'
            [IO.File]::WriteAllText($ahl, "# оставить`r`nexample.org`r`n", [Text.UTF8Encoding]::new($true))
            $hashes = @(Get-FileSha256 $ex; Get-FileSha256 $ahl; Get-FileSha256 $tpl)
            { Add-DomainToUserList '..\active.args' 'example.org' -Context $ctx } | Should Throw
            $sr.Faults.FailStartCount = 1
            { Remove-DomainFromAutoHostlist 'example.org' -AddToExclude -RestartServiceIfActive -Context $ctx } | Should Throw
            $sr.Faults.FailStartCount | Should Be 0
            (Get-FileSha256 $ex) | Should Be $hashes[0]
            (Get-FileSha256 $ahl) | Should Be $hashes[1]
            Verify-Own -Context $ctx
            $sr.Faults.FailStartCount = 1
            { Set-DiscordUdpTemplate -TemplateKey 'bin\quic_initial_rutube_ru.bin' -NoConfirm -Context $ctx } | Should Throw
            $sr.Faults.FailStartCount | Should Be 0
            (Get-FileSha256 $tpl) | Should Be $hashes[2]
            Verify-Own -Context $ctx
            Remove-DomainFromAutoHostlist 'example.org' -AddToExclude -Context $ctx
            [IO.File]::ReadAllText($ahl) | Should Match '# оставить'
            { Save-UserList 'list-exclude-user.txt' @('other.org') -ExpectedHash $hashes[0] -Context $ctx } | Should Throw
            $sr.Faults.FailOnStop = $true
            Add-DomainToUserList 'list-exclude-user.txt' 'example.org' -RestartServiceIfActive -Context $ctx | Should Be $false
            Add-DomainToUserList 'list-custom-user.txt' 'unreferenced.example.org' -RestartServiceIfActive -Context $ctx | Should Be $true
            [IO.File]::ReadAllText($ex) | Should Match 'example.org'
            $sr._services[$ctx.ServiceName].Image = 'foreign'
            { Save-UserList 'list-exclude-user.txt' @('other.org') -RestartServiceIfActive -Context $ctx } | Should Throw
            [IO.File]::ReadAllText($ex) | Should Match 'example.org'
            (Get-NetFixStatus $ctx).InstallStatus | Should Be 'Incomplete'
        } finally { $sb.Dispose() }
    }

    It 'не теряет удалённые строки, комментарии, BOM и снимок при переносе списков' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $name = 'lists\list-general-user.txt'
            $old = Join-Path $ctx.RunDir $name
            [IO.File]::WriteAllText($old, "# мой список`r`n^example.org # текст`r`n", [Text.UTF8Encoding]::new($true))
            $dest = Join-Path $sb.WorkDir 'копия'
            Copy-DirectoryExact -SourceDir (Join-Path $ctx.BaseDir 'payload') -DestDir $dest
            Copy-NetFixUserFiles $ctx.RunDir $dest
            (Get-FileSha256 (Join-Path $dest $name)) | Should Be (Get-FileSha256 $old)
            (Get-FileSha256 (Join-Path $dest 'before.json')) | Should Be (Get-FileSha256 (Join-Path $ctx.RunDir 'before.json'))
            [IO.File]::WriteAllText($old, "broken/url")
            { Copy-NetFixUserFiles $ctx.RunDir $dest } | Should Throw
        } finally { $sb.Dispose() }
    }

    It 'откатывает профиль, автообучение и версию при отказе финальной записи журнала' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $old = $ctx.State.Id
            $originalSave = (Get-Command Save-State).ScriptBlock
            $failure = @{ Armed = $false }
            function Save-State {
                param($Context)
                if ($failure.Armed -and $Context.State.Phase -eq 'Active') {
                    $failure.Armed = $false
                    throw 'Тестовый отказ записи'
                }
                & $originalSave -Context $Context
            }
            foreach ($op in @('profile','learning','update')) {
                $failure.Armed = $true
                switch ($op) {
                    'profile'  { { Switch-Profile -Name General -AutoAccept -Context $ctx } | Should Throw }
                    'learning' { { Set-AutoHostlist -Enabled $true -Context $ctx } | Should Throw }
                    'update'   { { Apply-NetFixUpdate -Context $ctx } | Should Throw }
                }
                $failure.Armed | Should Be $false
                $ctx.State.Phase | Should Be 'Active'
                $ctx.State.Id | Should Be $old
                $ctx.State.Profile | Should Be 'ALT2'
                $ctx.State.AutoHostlist | Should Be $false
                [void](Read-State $ctx)
                $ctx.State.Id | Should Be $old
                $ctx.State.Profile | Should Be 'ALT2'
                $ctx.State.AutoHostlist | Should Be $false
                Verify-Own -ExpectedMode auto -Context $ctx
                Assert-ActiveNetFixFiles $ctx 'ALT2' $false
            }
        } finally { $sb.Dispose() }
    }

    It 'сбрасывает кэш, проверяет идентификаторы снимков и сохраняет ручной запуск' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2' -AutoHostlist $true
            Set-SvcMode -Name $ctx.ServiceName -Mode demand -Context $ctx
            Switch-Profile -Name 'VPN-Safe' -AutoAccept -Context $ctx
            $ctx.State.AutoHostlist | Should Be $false
            Verify-Own -ExpectedMode demand -Context $ctx
            $ctx.State.PendingRunId = '..\foreign'
            Save-State $ctx
            { Read-State $ctx } | Should Throw
            [IO.File]::Delete($ctx.StatePath)
            $status = Get-NetFixStatus $ctx
            $status.InstallStatus | Should Be 'Incomplete'
            $status.Policies.Count | Should Be 0
            $ctx.RunDir | Should BeNullOrEmpty
            $ctx.LogFile | Should BeNullOrEmpty
        } finally { $sb.Dispose() }
    }
}

Describe 'Остановка службы и повторная установка' {
    It 'после отказа StopService оставляет прежний процесс, режим запуска и активное состояние без повторной остановки' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $sr = $ctx.ServiceRunner
            $id = $ctx.State.Id
            $before = $sr.GetService($ctx.ServiceName)
            $candidate = Import-ZapretCandidate -Context $ctx -SourcePath (Join-Path $sb.PackDir 'payload') -SourceKind Folder
            $sr.Faults.FailOnStop = $true
            foreach ($op in @('profile','trial','learning','update','engine')) {
                $sr.Calls.Clear()
                $errorText = ''
                try {
                    switch ($op) {
                        'profile'  { Switch-Profile -Name 'General' -AutoAccept -Context $ctx }
                        'trial'    { Invoke-TrialProfileSwitch -Context $ctx -TargetProfile 'General' -HoldForUserDecision }
                        'learning' { Set-AutoHostlist -Enabled $true -Context $ctx }
                        'update'   { Apply-NetFixUpdate -Context $ctx }
                        'engine'   { Switch-ZapretEngineWithTest $ctx $candidate -SkipDiagnostics }
                    }
                } catch { $errorText = $_.Exception.Message }
                $errorText | Should Match 'Mock StopService failure'
                @($sr.Calls | Where-Object Op -eq 'StopService').Count | Should Be 1
                @($sr.Calls | Where-Object Op -eq 'StartService').Count | Should Be 0
                [void](Read-State $ctx)
                $ctx.State.Phase | Should Be 'Active'
                $ctx.State.Profile | Should Be 'ALT2'
                $ctx.State.Id | Should Be $id
                $ctx.State.Pending | Should BeNullOrEmpty
                $sr.GetService($ctx.ServiceName).ProcessId | Should Be $before.ProcessId
                $sr.GetService($ctx.ServiceName).Image | Should Be $before.Image
                Verify-Own -Context $ctx -ExpectedMode auto
                @(Get-ChildItem -LiteralPath (Join-Path $ctx.EngineRoot 'runs') -Directory).Count | Should Be 1
            }
            $sr.Faults.FailOnStop = $false
            $sr.Faults.FailOnSetMode = $true
            { Switch-Profile -Name 'General' -AutoAccept -Context $ctx } | Should Throw
            [void](Read-State $ctx)
            $ctx.State.Phase | Should Be 'Active'
            $sr.Faults.FailOnSetMode = $false
            $sr._services[$ctx.ServiceName].DependentCount = 1
            $hash = Get-FileSha256 $ctx.StatePath
            { Switch-Profile -Name 'General' -AutoAccept -Context $ctx } | Should Throw
            { Set-AutoHostlist -Enabled $true -Context $ctx } | Should Throw
            (Get-FileSha256 $ctx.StatePath) | Should Be $hash
            $sr.GetService($ctx.ServiceName).ProcessId | Should Be $before.ProcessId
        } finally { $sb.Dispose() }
    }

    It 'не повторяет остановку, если за время ошибки процесс службы сменился' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $sr = $ctx.ServiceRunner
            $sr.Calls.Clear()
            $sr | Add-Member -MemberType ScriptMethod -Name StopService -Force -Value {
                param($Name)
                $this._Record('StopService', @{ Name = $Name })
                $this._services[$Name].ProcessId++
                throw 'Служба перезапущена извне'
            }
            $errorText = ''
            try { Switch-Profile -Name 'General' -AutoAccept -Context $ctx } catch { $errorText = $_.Exception.Message }
            $errorText | Should Match 'Повторная остановка отменена'
            @($sr.Calls | Where-Object Op -eq 'StopService').Count | Should Be 1
            @($sr.Calls | Where-Object Op -eq 'StartService').Count | Should Be 0
            [void](Read-State $ctx)
            $ctx.State.Phase | Should Be 'Switching'
            $ctx.State.PreviousMode | Should Be 'auto'
            $ctx.State.Profile | Should Be 'ALT2'
            Assert-ActiveNetFixFiles $ctx 'ALT2' $false
        } finally { $sb.Dispose() }
    }

    It 'восстанавливает запуск при сбое повторной установки и сохраняет историю, ручной режим и прежнюю длинную команду до успеха' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            Switch-Profile -Name 'General' -AutoAccept -Context $ctx
            Set-SvcMode -Name $ctx.ServiceName -Mode demand -Context $ctx
            $sr = $ctx.ServiceRunner
            $id = $ctx.State.Id
            $argsFile = Get-ActiveArgsPath $ctx
            [IO.File]::WriteAllText($argsFile, 'obsolete')
            $sr.Faults.FailStartCount = 1
            { Install-NetFix -Context $ctx -AutoConfirm } | Should Throw
            $sr.Faults.FailStartCount | Should Be 0
            [void](Read-State $ctx)
            $ctx.State.Phase | Should Be 'Active'
            $ctx.State.Id | Should Be $id
            Assert-ActiveNetFixFiles $ctx 'General' $false
            Verify-Own -Context $ctx -ExpectedMode demand
            $legacy = Get-LegacyOwnImage -Context $ctx
            $sr.SetImagePath($ctx.ServiceName, $legacy)
            $sr.Faults.FailStartCount = 1
            { Install-NetFix -Context $ctx -AutoConfirm } | Should Throw
            $sr.Faults.FailStartCount | Should Be 0
            $sr.GetService($ctx.ServiceName).Image | Should Be $legacy
            Verify-Own -Context $ctx -ExpectedMode demand
            Install-NetFix -Context $ctx -AutoConfirm
            $sr.GetService($ctx.ServiceName).Image | Should Be (Get-OwnImage $ctx)
            $sr.Calls.Clear()
            Install-NetFix -Context $ctx -AutoConfirm
            @($sr.Calls | Where-Object Op -eq 'StopService').Count | Should Be 0
            [void](Read-State $ctx)
            $ctx.State.PreviousProfile | Should Be 'ALT2'
            $ctx.State.Profile | Should Be 'General'
            $ctx.State.Id | Should Be $id
            Verify-Own -Context $ctx -ExpectedMode demand
        } finally { $sb.Dispose() }
    }
}

Describe 'Проверка локальных файлов, копии восстановления и временных каталогов' {
    It 'отличает недоступный диспетчер служб от отсутствия установки и не кэширует ошибку' {
        $sb = New-NetFixTestSandbox
        try {
            $ctx = New-TestNetFixContext $sb
            (Get-NetFixStatus $ctx).ServiceStatus | Should Be 'Absent'
            $original = $ctx.ServiceRunner
            $ctx.ServiceRunner = New-MockServiceRunner
            $ctx.ServiceRunner | Add-Member -MemberType ScriptMethod -Name GetService -Force -Value {
                throw 'Доступ к диспетчеру служб запрещён'
            }
            $status = Get-NetFixStatus $ctx
            $status.InstallStatus | Should Be 'Incomplete'
            $status.ServiceStatus | Should Be 'Unknown'
            $status.Error | Should Match 'запрещён'
            $ctx.ServiceRunner = $original
            $status = Get-NetFixStatus $ctx
            $status.InstallStatus | Should Be 'NotInstalled'
            $status.ServiceStatus | Should Be 'Absent'
            $status.Error | Should BeNullOrEmpty
        } finally { $sb.Dispose() }
    }

    It 'при блокировке журнала предупреждает один раз и продолжает дозапись без повторного BOM' {
        $sb = New-NetFixTestSandbox
        try {
            $ctx = New-TestNetFixContext $sb
            $ctx.LogFile = Join-Path $sb.WorkDir 'журнал.log'
            $messages = [Collections.Generic.List[string]]::new()
            $ctx.LogSink = { param($Line) $messages.Add($Line) }.GetNewClosure()
            Write-NetFixLog 'начало' $ctx
            $stream = [IO.File]::Open($ctx.LogFile, 'Open', 'ReadWrite', 'None')
            try {
                Write-NetFixLog 'раз' $ctx
                Write-NetFixLog 'два' $ctx
            } finally { $stream.Dispose() }
            @($messages | Where-Object { $_ -like '*Не удалось записать журнал*' }).Count | Should Be 1
            $messages.Count | Should Be 4
            Write-NetFixLog 'конец' $ctx
            $ctx.LogWarningPath | Should BeNullOrEmpty
            [IO.File]::ReadAllText($ctx.LogFile) | Should Be "начало`r`nконец`r`n"
            [BitConverter]::ToString([IO.File]::ReadAllBytes($ctx.LogFile), 0, 3) | Should Be 'EF-BB-BF'
        } finally { $sb.Dispose() }
    }

    It 'отменяет частичную синхронизацию при заблокированном файле восстановления' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts -CopyLaunchers
        try {
            $ctx = New-TestNetFixContext $sb
            $first = Join-Path $ctx.InstallDir 'START.bat'
            $locked = Join-Path $ctx.InstallDir 'INSTALL.bat'
            [IO.File]::WriteAllText($first, 'old')
            [IO.File]::WriteAllText($locked, 'protected')
            $stream = [IO.File]::Open($locked, 'Open', 'Read', 'Read')
            try { { Sync-RescueFiles $ctx } | Should Throw } finally { $stream.Dispose() }
            [IO.File]::ReadAllText($first) | Should Be 'old'
            [IO.File]::ReadAllText($locked) | Should Be 'protected'
            (Join-Path $ctx.InstallDir 'GUI.bat') | Should Not Exist
            (Sync-RescueFiles $ctx) | Should Be (Get-NetFixShellFiles).Count
            (Sync-RescueFiles $ctx) | Should Be 0
        } finally { $sb.Dispose() }
    }

    It 'не обходит манифест через .git, отбрасывает лишние и повторные пути' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts -CopyLaunchers
        try {
            $ctx = New-TestNetFixContext $sb
            [void][IO.Directory]::CreateDirectory((Join-Path $sb.PackDir '.git'))
            Test-Source $ctx
            $sums = Join-Path $sb.PackDir 'SHA256SUMS.txt'
            $original = [IO.File]::ReadAllLines($sums)
            [IO.File]::WriteAllLines($sums, [string[]]$original[1..($original.Count - 1)])
            { Test-Source $ctx } | Should Throw
            [IO.File]::WriteAllLines($sums, [string[]]($original + $original[0]))
            { Test-Source $ctx } | Should Throw
            [IO.File]::WriteAllLines($sums, $original)
            [IO.File]::AppendAllText((Join-Path $sb.PackDir 'GUI.bat'), 'changed')
            { Test-Source $ctx } | Should Throw
        } finally { $sb.Dispose() }
    }

    It 'оставляет неизвестный снимок, резервную копию и чужие временные файлы' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $id = [guid]::NewGuid().ToString('N')
            $backup = Join-Path $ctx.EngineRoot "runs\$id"
            Copy-DirectoryExact -SourceDir $ctx.RunDir -DestDir $backup
            $ctx.State | Add-Member -NotePropertyName CompatBackupId -NotePropertyValue $id -Force
            $other = Join-Path $ctx.EngineRoot ('runs\' + [guid]::NewGuid().ToString('N'))
            [void][IO.Directory]::CreateDirectory((Join-Path $other 'bin'))
            [IO.File]::WriteAllText((Join-Path $other 'bin\winws2.exe'), 'foreign')
            [IO.File]::WriteAllText((Join-Path $other 'before.json'), '{}')
            Remove-InactiveRuns -Context $ctx -Silent
            $backup | Should Exist
            $other | Should Exist
            Clear-NetFixUpdateStaging -Context $ctx -StageDir $other -ZipPath (Join-Path $backup 'before.json')
            $other | Should Exist
            (Join-Path $backup 'before.json') | Should Exist
            $ctx.State.Phase = 'Updating'
            $ctx.State.PendingRunId = $id
            Save-State $ctx
            { Read-State $ctx } | Should Throw
            $backup | Should Exist
        } finally { $sb.Dispose() }
    }
}
