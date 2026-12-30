#requires -Version 5.1

$repoRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'TestHelpers.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Core.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Diagnostics.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Updater.ps1')

Describe 'Рекомендации по подключению' {
    It 'выбирает основной маршрут по суммарной метрике и не угадывает при равенстве разных интерфейсов' {
        $a = [pscustomobject]@{InterfaceIndex=11; RouteMetric=5; InterfaceMetric=15}
        $b = [pscustomobject]@{InterfaceIndex=12; RouteMetric=10; InterfaceMetric=5}
        Get-NetFixPrimaryInterface @($a,$b) | Should Be 12
        $b.InterfaceMetric = 10
        Get-NetFixPrimaryInterface @($a,$b) | Should BeNullOrEmpty
        Get-NetFixPrimaryInterface @($a,$a) | Should Be 11
        $b.InterfaceMetric = $null
        Get-NetFixPrimaryInterface @($a,$b) | Should BeNullOrEmpty
        Get-NetFixPrimaryInterface @() | Should BeNullOrEmpty
    }

    It 'отличает основной кабель от локальной сети при активном Wi-Fi и учитывает SkipAsSource' {
        $data = @{Main=32; Skip=$false}
        Mock Get-NetIPAddress { [pscustomobject]@{ InterfaceIndex=31; AddressState='Preferred'; IPAddress='192.168.11.20'; SkipAsSource=$data.Skip } }
        Mock Get-NetAdapter { [pscustomobject]@{InterfaceIndex=31; InterfaceType=6; Status='Up'} }
        Mock Get-NetRoute { [pscustomobject]@{InterfaceIndex=$data.Main; RouteMetric=10; InterfaceMetric=10} }
        Test-NetFixDiscordLanAvailable | Should Be $true
        Test-NetFixDiscordLanAvailable -PrimaryRoute | Should Be $false
        $data.Main=31
        Test-NetFixDiscordLanAvailable -PrimaryRoute | Should Be $true
        $data.Skip=$true
        Test-NetFixDiscordLanAvailable -PrimaryRoute | Should Be $false
    }

    It 'подбирает профиль для первой установки, сохраняет совместимый выбор и не переключает службу' {
        $available = @('VPN-Safe','Discord-LAN','ALT2')
        $data = @{Wired=$true; Mode='PROXY'}
        function Get-NetFixConnectionMode {return $data.Mode}
        function Test-NetFixDiscordLanAvailable {return $data.Wired}
        foreach ($mode in @('PROXY','NO_KNOWN_TUN','CONFLICT','UNKNOWN','TUN','TUN+PROXY')) {
            $data.Mode=$mode
            foreach ($wired in @($true,$false)) {
                $data.Wired=$wired
                $choice=Get-NetFixProfileRecommendation -Available $available
                $expected=if ($wired -and $mode -in @('PROXY','NO_KNOWN_TUN')) {'Discord-LAN'} else {'VPN-Safe'}
                $choice.Name | Should Be $expected
                $choice.Reason | Should Not BeNullOrEmpty
                Get-NetFixUpdateProfile 'VPN-Safe' $available | Should Be 'VPN-Safe'
                Get-NetFixUpdateProfile 'Removed' $available | Should Be $expected
            }
        }
        (Get-NetFixProfileRecommendation -Available @('ALT2') -Mode UNKNOWN).Name | Should BeNullOrEmpty
    }
}

Describe 'Личные списки в веб-профилях' {
    It 'добавляет только фиксированные пути к HTTPS по явному выбору и сохраняет исходные ограничения' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            foreach ($name in @('VPN-Safe','Discord-LAN')) {
                $plain=Get-ProfileArgs -Name $name -Context $ctx
                $opt=Get-ProfileArgs -Name $name -Context $ctx -WebLists $true
                $plain | Should Not Match 'list-(general|custom)-user'
                $add=' --hostlist="lists/list-general-user.txt" --hostlist="lists/list-custom-user.txt"'
                $opt.Replace($add,'') | Should Be $plain
                $opt.Contains('--hostlist="lists/managed-web.txt"'+$add) | Should Be $true
                $opt | Should Not Match 'hostlist-auto'
                $opt | Should Match 'list-exclude-user'
            }
            (Get-ProfileArgs -Name ALT2 -Context $ctx -WebLists $true) | Should Be (Get-ProfileArgs -Name ALT2 -Context $ctx)
            (Get-ProfileArgs -Name VPN-Safe -Context $ctx -WebLists $true) | Should Not Match 'filter-udp|wf-udp|wf-tcp-in'
        } finally { $sb.Dispose() }
    }

    It 'отменяет до остановки, откатывает после пробы и при сбое запуска, сохраняет режим после обновления' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -TargetProfile Discord-LAN -AutoConfirm
            $id=$ctx.State.Id
            $before=Get-FileSha256 (Get-ActiveArgsPath $ctx)
            $ctx.InteractivePrompter={ $false }
            $ctx.ServiceRunner.Faults.FailOnStop=$true
            Set-NetFixWebListMode -Enabled $true -Context $ctx -WhatIf
            Set-NetFixWebListMode -Enabled $true -Context $ctx
            $ctx.ServiceRunner.Faults.FailOnStop=$false
            (Get-NetFixWebListsEnabled $ctx.State) | Should Be $false
            $ctx.InteractivePrompter={param($kind,$message) $kind -eq 'Ask' -and $message.StartsWith('Подключить') }
            Set-NetFixWebListMode -Enabled $true -Context $ctx
            (Get-NetFixWebListsEnabled (Read-State $ctx)) | Should Be $false
            Get-FileSha256 (Get-ActiveArgsPath $ctx) | Should Be $before
            $ctx.InteractivePrompter={ $true }
            $ctx.ServiceRunner.Faults.FailStartCount=1
            { Set-NetFixWebListMode -Enabled $true -Context $ctx } | Should Throw
            (Get-NetFixWebListsEnabled (Read-State $ctx)) | Should Be $false
            Verify-Own -Context $ctx -ExpectedMode auto
            Get-FileSha256 (Get-ActiveArgsPath $ctx) | Should Be $before
            Set-NetFixWebListMode -Enabled $true -Context $ctx
            (Read-State $ctx).Id | Should Be $id
            (Get-NetFixWebListsEnabled $ctx.State) | Should Be $true
            Assert-ActiveNetFixFiles $ctx 'Discord-LAN' $false
            foreach ($file in @('list-general-user.txt','list-custom-user.txt')) {
                Test-NetFixListInUse $file $ctx | Should Be $true
                $ctx.ServiceRunner.Faults.FailStartCount=1
                $hash=Get-FileSha256 (Join-Path $ctx.RunDir "lists\$file")
                { Save-UserList $file @('test.example.org') -RestartServiceIfActive -Context $ctx } | Should Throw
                Get-FileSha256 (Join-Path $ctx.RunDir "lists\$file") | Should Be $hash
                Verify-Own -Context $ctx -ExpectedMode auto
                Add-DomainToUserList $file 'test.example.org' -RestartServiceIfActive -Context $ctx | Should Be $true
            }
            Switch-Profile -Name VPN-Safe -Context $ctx -AutoAccept
            Assert-ActiveNetFixFiles $ctx 'VPN-Safe' $false
            Apply-NetFixUpdate -Context $ctx
            (Get-NetFixWebListsEnabled (Read-State $ctx)) | Should Be $true
            (Get-Content -Raw -LiteralPath (Get-ActiveArgsPath $ctx)) | Should Match 'list-custom-user'
            Assert-ActiveNetFixFiles $ctx 'VPN-Safe' $false
            Set-NetFixWebListMode -Enabled $false -Context $ctx
            (Get-NetFixWebListsEnabled (Read-State $ctx)) | Should Be $false
            $ctx.State.PreviousProfile | Should Be 'VPN-Safe'
            Test-NetFixListInUse 'list-custom-user.txt' $ctx | Should Be $false
            (@(Read-UserList 'list-custom-user.txt' -Context $ctx) -contains 'test.example.org') | Should Be $true
        } finally { $sb.Dispose() }
    }

    It 'отклоняет повреждённый список до остановки и возвращает аргументы при ошибке фиксации' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -TargetProfile VPN-Safe -AutoConfirm
            $ctx.InteractivePrompter = { $true }
            $list = Join-Path $ctx.RunDir 'lists\list-custom-user.txt'
            $bytes = [IO.File]::ReadAllBytes($list)
            $stamp = Get-NetFixInstallStamp $ctx
            [IO.File]::WriteAllText($list, 'https://bad.example.org/path')
            { Set-NetFixWebListMode -Enabled $true -Context $ctx } | Should Throw 'list-custom-user.txt'
            [IO.File]::WriteAllBytes($list,$bytes)
            Get-NetFixInstallStamp $ctx | Should Be $stamp
            $save = (Get-Command Save-State).ScriptBlock
            $fault = @{ Armed=$false }
            function Save-State {
                param($Context)
                if ($fault.Armed -and $Context.State.Phase -eq 'Active') {
                    $fault.Armed = $false
                    throw 'Тестовый сбой записи'
                }
                & $save -Context $Context
            }
            foreach ($value in @($true,$false)) {
                $before = Get-FileSha256 (Get-ActiveArgsPath $ctx)
                $fault.Armed = $true
                { Set-NetFixWebListMode -Enabled $value -Context $ctx } | Should Throw 'Тестовый сбой записи'
                $fault.Armed | Should Be $false
                (Get-NetFixWebListsEnabled (Read-State $ctx)) | Should Be (-not $value)
                Get-FileSha256 (Get-ActiveArgsPath $ctx) | Should Be $before
                Assert-ActiveNetFixFiles $ctx 'VPN-Safe' $false
                Verify-Own -Context $ctx -ExpectedMode auto
                Set-NetFixWebListMode -Enabled $value -Context $ctx
                (Get-NetFixWebListsEnabled (Read-State $ctx)) | Should Be $value
            }
        } finally { $sb.Dispose() }
    }

    It 'восстанавливает включённые списки из ZIP и возвращает старую семантику при импорте копии без флага' {
        $sb=New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx=New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -TargetProfile VPN-Safe -AutoConfirm
            $ctx.InteractivePrompter={ $true }
            $old=Join-Path $sb.WorkDir 'старые настройки.zip'
            $new=Join-Path $sb.WorkDir 'новые настройки.zip'
            Export-NetFixBackup $old $ctx
            Set-NetFixWebListMode -Enabled $true -Context $ctx
            Export-NetFixBackup $new $ctx
            (Read-NetFixSettingsBackup $old $ctx).WebLists | Should Be $false
            (Read-NetFixSettingsBackup $new $ctx).WebLists | Should Be $true
            Import-NetFixBackup $old $ctx | Should Be $true
            (Read-State $ctx).WebLists | Should Be $false
            Assert-ActiveNetFixFiles $ctx 'VPN-Safe' $false
            Import-NetFixBackup $new $ctx | Should Be $true
            (Read-State $ctx).WebLists | Should Be $true
            Assert-ActiveNetFixFiles $ctx 'VPN-Safe' $false
            $ctx.State.WebLists='False'
            Save-State $ctx
            {Read-State $ctx} | Should Throw
        } finally { $sb.Dispose() }
    }
}

Describe 'Окно подбора и личных списков' {
    It 'выделяет рекомендацию без переключения службы и не применяет списки без согласия' {
        $result = Invoke-InStaThread -TimeoutMs 75000 -Parameters @{RepoRoot=$repoRoot} -ScriptBlock {
            param($RepoRoot)
            $ErrorActionPreference='Stop'
            . (Join-Path $RepoRoot 'tests\TestHelpers.ps1')
            foreach ($module in @('Core','Diagnostics','Updater','Gui')) { . (Join-Path $RepoRoot "scripts\NetFix.$module.ps1") }
            $sb=New-NetFixTestSandbox -RepoRoot $RepoRoot -CopyPayload -CopyScripts
            $win=$null
            try {
                $ctx=New-TestNetFixContext $sb
                Install-NetFix -Context $ctx -TargetProfile Discord-LAN -AutoConfirm
                $win=New-NetFixGuiWindow -Context $ctx
                $c=$win.Tag
                Show-GuiLayout $c $false
                $c.Controls.MainTabs.SelectedIndex=2
                function Invoke-ExperienceButton([string]$Name) {
                    $button=$c.Controls[$Name]
                    if (-not $button.IsEnabled) { throw "$Name disabled" }
                    $button.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
                    $limit=[DateTime]::UtcNow.AddSeconds(22)
                    while ($c.IsBusy -and [DateTime]::UtcNow -lt $limit) {
                        [void]$win.Dispatcher.Invoke([Windows.Threading.DispatcherPriority]::Background,[action]{})
                        Start-Sleep -Milliseconds 40
                    }
                    if ($c.IsBusy) { throw "Timeout $Name" }
                }
                $stamp=Get-NetFixInstallStamp $ctx
                Invoke-ExperienceButton RecommendProfileButton
                $selected=$c.Controls.ProfilesListBox.SelectedItem.Name
                $unchanged=($stamp -ceq (Get-NetFixInstallStamp $ctx))
                $c.Controls.AddToGeneralDomainTextBox.Text='https://invalid/'
                Invoke-ExperienceButton AddToGeneralButton
                $bad=$c.Controls.AddSiteFeedbackText.Text
                $c.Controls.AddToGeneralDomainTextBox.Text='mytest.example.org'
                Invoke-ExperienceButton AddToGeneralButton
                $hint=$c.Controls.AddSiteFeedbackText.Text
                $ctx.InteractivePrompter={ $true }
                Invoke-ExperienceButton WebListsButton
                $enabled=Get-NetFixWebListsEnabled (Read-State $ctx)
                $label=$c.Controls.WebListsButton.Content
                $ctx.InteractivePrompter={ $false }
                Invoke-ExperienceButton WebListsButton
                $kept=Get-NetFixWebListsEnabled (Read-State $ctx)
                $draftText='mydraft.example.org'
                $c.Controls.UserListSelectorCombo.SelectedIndex=0
                $c.Controls.UserListEditorTextBox.Text=$draftText
                Invoke-ExperienceButton WebListsButton
                $warning=$c.Controls.AddSiteFeedbackText.Text
                $draft=$c.Controls.UserListEditorTextBox.Text
                $c.Controls.UserListEditorTextBox.Text=$c.EditorOriginal
                Save-GuiListDraft $c
                Verify-Own -Context $ctx -ExpectedMode auto
                return [pscustomobject]@{Selected=$selected; Unchanged=$unchanged; Profile=$ctx.State.Profile; Enabled=$enabled; Kept=$kept
                    Label=$label; Bad=$bad; Hint=$hint; Warning=$warning; Draft=$draft}
            } catch {throw "$($_.Exception.Message) $($_.ScriptStackTrace)"} finally {
                if ($win) { $win.Tag.Cleanup(); $win.Close() }
                $sb.Dispose()
            }
        }
        $result.Selected | Should Be 'VPN-Safe'
        $result.Unchanged | Should Be $true
        $result.Profile | Should Be 'Discord-LAN'
        $result.Enabled | Should Be $true
        $result.Kept | Should Be $true
        $result.Label | Should Match 'Отключить'
        $result.Bad | Should Match 'один домен'
        $result.Hint | Should Match 'подключите личные списки'
        $result.Warning | Should Match 'черновик'
        $result.Draft | Should Be 'mydraft.example.org'
    }

    It 'поясняет приоритет исключений, не затирает их и отличает точное совпадение' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -TargetProfile VPN-Safe -AutoConfirm
            $ctx.InteractivePrompter={ $true }
            Set-NetFixWebListMode -Enabled $true -Context $ctx
            [void](Save-UserList 'list-exclude-user.txt' @('private.example.org','^one.test.org # правило') -RestartServiceIfActive -Context $ctx)
            $before=Get-FileSha256 (Join-Path $ctx.RunDir 'lists\list-exclude-user.txt')
            $r=Add-NetFixGeneralSite 'www.private.example.org' $ctx
            $r.Added | Should Be $true
            $r.Warning | Should Be $true
            $r.Message | Should Match 'list-exclude-user.txt'
            (Add-NetFixGeneralSite 'one.test.org' $ctx).Warning | Should Be $true
            (Add-NetFixGeneralSite 'two.one.test.org' $ctx).Warning | Should Be $false
            (Add-NetFixGeneralSite 'two.one.test.org' $ctx).Added | Should Be $false
            Get-FileSha256 (Join-Path $ctx.RunDir 'lists\list-exclude-user.txt') | Should Be $before
        } finally { $sb.Dispose() }
    }
}
