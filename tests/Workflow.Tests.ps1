#requires -Version 5.1
$repoRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'TestHelpers.ps1')
foreach ($module in @('Core','Diagnostics','Updater')) {
    . (Join-Path $repoRoot "scripts\NetFix.$module.ps1")
}

Describe 'Согласованность замеров NetFix' {
    It 'отличает пропуск от нуля во всех форматах и в консоли' {
        $a = [pscustomobject]@{ Results = @(
            [pscustomobject]@{ Target='one'; Ok=$true; LatencyMs=0 },
            [pscustomobject]@{ Target='two'; Ok=$true; LatencyMs=55 },
            [pscustomobject]@{ Target='three'; Ok=$false; LatencyMs=-1 }
        ) }
        $b = [pscustomobject]@{ Results = @(
            [pscustomobject]@{ Target='one'; Ok=$true; LatencyMs=0 },
            [pscustomobject]@{ Target='three'; Ok=$false; LatencyMs=$null }
        ) }
        $cmp = Compare-DiagnosticsRuns $a $b
        $cmp.Items[0].DeltaMs | Should Be 0
        ($null -eq $cmp.Items[0].BeforeMs) | Should Be $false
        ($null -eq $cmp.Items[1].AfterMs) | Should Be $true
        ($null -eq $cmp.Items[2].BeforeMs) | Should Be $true
        $t = Export-DiagnosticsComparison $cmp txt
        $t | Should Match 'нет данных'
        $t | Should Not Match '-1 мс'
        $csv = @(Export-DiagnosticsComparison $cmp csv | ConvertFrom-Csv)
        $csv[0].DeltaMs | Should Be '0'
        $csv[1].AfterMs | Should Be ''
        $csv[2].DeltaMs | Should Be ''
        $j = Export-DiagnosticsComparison $cmp json | ConvertFrom-Json
        ($null -eq $j.Items[1].DeltaMs) | Should Be $true
        ($null -eq $j.SnapshotA.Results[2].LatencyMs) | Should Be $true
        $a.Results[2].LatencyMs | Should Be -1
        (Format-TrialTiming @{Target=-1;Control=0}) | Should Be 'цель нет данных, контроль 0 мс'
    }

    It 'не копирует в обезличенную сводку даже непредвиденные поля, адреса и тексты ошибок' {
        $secret = 'sample-private.example'
        $result = [pscustomobject]@{Target=$secret; Label=$secret; Unknown=$secret; Status=$secret; Note=$secret; Category='HTTPS'; Ok=$true}
        $a = [pscustomobject]@{ Profile=$secret; ProxyStatus=$secret; Results=@($result) }
        $b = $a.PSObject.Copy()
        $b.Results = @($result.PSObject.Copy())
        $b.Results[0].Ok = $false
        $out = Export-DiagnosticsComparison (Compare-DiagnosticsRuns $a $b) summary
        $out | Should Not Match 'sample-private'
        $out | Should Match 'HTTPS — 1 из 1'
        $out | Should Match 'Отказ — 1'
    }

    It 'синхронизирует таблицу и экспорт при трёх замерах, ручном выборе и обновлении окна' {
        $out = Invoke-InStaThread -TimeoutMs 60000 -Parameters @{ Root = $repoRoot } -ScriptBlock {
            param($Root)
            $ErrorActionPreference = 'Stop'
            . (Join-Path $Root 'tests\TestHelpers.ps1')
            foreach ($m in @('Core','Diagnostics','Updater','Gui')) { . (Join-Path $Root "scripts\NetFix.$m.ps1") }
            $sb = New-NetFixTestSandbox -RepoRoot $Root -CopyPayload -CopyScripts
            $win = $null
            try {
                $ctx = New-TestNetFixContext $sb
                $win = New-NetFixGuiWindow -Context $ctx
                $ctrl = $win.Tag
                $btn = $ctrl.Controls.ExportTxtButton
                $states = @()
                foreach ($id in @('A','B','C')) {
                    $row = [pscustomobject]@{Target='example.test';Category='HTTPS';Ok=$true;LatencyMs=100}
                    $snap = [pscustomobject]@{RunId=$id; Profile=$id; Results=@($row)}
                    Add-DiagSnapshot $ctx $snap
                    Refresh-GuiSnapshots $ctrl -Latest
                    $ctrl.RefreshStatus()
                    $states += "$($ctrl.Controls.SnapshotASelector.SelectedItem.RunId)$(Get-GuiProp $ctrl.Controls.SnapshotBSelector.SelectedItem 'RunId' '')/$($btn.IsEnabled)"
                }
                $ctrl.Controls.SnapshotASelector.SelectedIndex = 0
                $ctrl.RefreshStatus()
                $manual = $ctrl.LastComparison.SnapshotA.RunId + $ctrl.LastComparison.SnapshotB.RunId
                # Имитируем устаревший кэш и перехватываем данные до записи в буфер обмена.
                $ctrl.LastComparison = Compare-DiagnosticsRuns $ctx.DiagnosticsHistory[1] $ctx.DiagnosticsHistory[2]
                function Export-DiagnosticsComparison {
                    param($Comparison, $Format)
                    if ($Format -ne 'txt') { throw 'Формат изменился' }
                    throw ('probe-' + $Comparison.SnapshotA.RunId + $Comparison.SnapshotB.RunId)
                }
                & $ctrl.Handlers.exportComparison 'clipboard' $ctrl
                $actual = $ctrl.Controls.OperationStatusText.Text
                $ctrl.Controls.SnapshotBSelector.SelectedIndex = 0
                return [pscustomobject]@{Sequence=$states -join ','; Manual=$manual; Export=$actual;
                    Cleared=($null -eq $ctrl.LastComparison -and -not $btn.IsEnabled -and -not $ctrl.Controls.ComparisonGrid.ItemsSource)}
            } catch { throw "$($_.Exception.Message) $($_.ScriptStackTrace)" } finally {
                if ($win) { $win.Tag.Cleanup(); $win.Close() }
                $sb.Dispose()
            }
        }
        $out.Sequence | Should Be 'A/False,AB/True,BC/True'
        $out.Manual | Should Be 'AC'
        $out.Export | Should Match 'probe-AC'
        $out.Cleared | Should Be $true
    }
}

Describe 'Быстрая проверка и прерванные операции' {
    It 'не делает запросов в автономном режиме и отличает состояние службы от доступности сайтов' {
        $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload
        try {
            $ctx = New-TestNetFixContext $sb
            $calls = @{Count=0}
            Mock Invoke-BatchDiagnostics {
                $calls.Count++
                if ($Context.Offline -or $DohUrls.Count -or $UdpServers.Count -or $HttpsTargets.Count -ne 4 -or
                    -not ($IncludeSystemDns -and $SkipBrowserPolicies -and $SkipSteamWorkshop -and $SkipDiscordUdp)) { throw 'Неожиданные сетевые пробы' }
                [pscustomobject]@{ Results = @(
                    [pscustomobject]@{Category='DNS';Ok=$false},
                    [pscustomobject]@{Category='HTTPS';Ok=$true;Label='example.com'},
                    [pscustomobject]@{Category='HTTPS';Ok=$false;Label='discord.com'}
                ) }
            }
            $ctx.Offline = $true
            $res = Invoke-NetFixQuickCheck $ctx
            $res.Message | Should Match 'Автономный режим'
            $res.Snapshot | Should BeNullOrEmpty
            $calls.Count | Should Be 0
            $ctx.Offline = $false
            $res = Invoke-NetFixQuickCheck $ctx
            $res.Message | Should Match 'не установлен'
            $res.Message | Should Match 'DNS'
            $res.Message | Should Match 'discord.com'
            $calls.Count | Should Be 1
            $cts = [Threading.CancellationTokenSource]::new()
            try {
                $cts.Cancel()
                { Invoke-NetFixQuickCheck $ctx $cts.Token } | Should Throw
                $calls.Count | Should Be 1
            } finally { $cts.Dispose() }
        } finally { $sb.Dispose() }
    }

    It 'выбирает конкретное действие и не восстанавливает чужую пробу по старому согласию' {
        foreach ($ph in @('Installing','Prepared','TrialInstall','CommittingInstall','Restoring','Switching','Updating')) {
            (Get-NetFixRecoveryPlan ([pscustomobject]@{ Phase=$ph; Profile='General' })).Message | Should Not BeNullOrEmpty
        }
        Get-NetFixRecoveryPlan ([pscustomobject]@{ Phase='Active' }) | Should BeNullOrEmpty
        $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyScripts -CopyPayload
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            [void](Invoke-TrialProfileSwitch -Context $ctx -TargetProfile 'General' -HoldForUserDecision)
            $plan = Get-NetFixRecoveryPlan $ctx.State
            $plan.Message | Should Match 'ALT2'
            $ctx.State.TrialId = [guid]::NewGuid().ToString('N')
            Save-State $ctx
            $gate = Enter-NetFixConfiguration $ctx
            try {
                { Invoke-NetFixRecovery $ctx $plan.Token } | Should Throw
                $ctx.State.Phase | Should Be 'Switching'
                $updated = Get-NetFixRecoveryPlan $ctx.State
                [void](Read-State $ctx)
                Invoke-NetFixRecovery $ctx $updated.Token
                (Read-State $ctx).Phase | Should Be 'Active'
                $ctx.State.Profile | Should Be 'ALT2'
                Verify-Own -Context $ctx
                { Invoke-NetFixRecovery $ctx $updated.Token } | Should Throw
            } finally { Exit-NetFixConfiguration $gate }
        } finally { $sb.Dispose() }
    }
}

Describe 'Резервная копия настроек NetFix' {
    It 'возвращает профиль, списки с BOM и параметры, сохраняя исходный снимок и режим запуска' {
        $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2' -AutoHostlist $true
            $ctx.State | Add-Member AutoStage $true -Force
            Save-State $ctx
            $zip = Join-Path $sb.WorkDir 'копия [файл] 100%.zip'
            $user = 'lists\list-custom-user.txt'
            $path = Join-Path $ctx.RunDir $user
            [IO.File]::WriteAllText($path, "# моя запись`r`nexample.org`r`n", [Text.UTF8Encoding]::new($true))
            $hash = Get-FileSha256 $path
            Export-NetFixBackup $zip $ctx
            { Export-NetFixBackup $zip $ctx } | Should Throw
            $oldId = $ctx.State.Id
            $ctx.State.AutoStage = $false
            Save-State $ctx
            Switch-Profile -Name 'VPN-Safe' -AutoAccept -Context $ctx
            Set-SvcMode -Context $ctx -Name $ctx.ServiceName -Mode demand
            [IO.File]::WriteAllText($path, 'other.example.org')
            $ctx.InteractivePrompter = { $false }
            (Import-NetFixBackup $zip $ctx) | Should Be $false
            $ctx.State.Id | Should Be $oldId
            $ctx.InteractivePrompter = { $true }
            $ctx.ServiceRunner.Faults.FailStartCount = 1
            { Import-NetFixBackup $zip $ctx } | Should Throw
            $ctx.ServiceRunner.Faults.FailStartCount | Should Be 0
            (Read-State $ctx).Id | Should Be $oldId
            $ctx.State.Profile | Should Be 'VPN-Safe'
            Verify-Own -Context $ctx -ExpectedMode demand
            (Import-NetFixBackup $zip $ctx) | Should Be $true
            (Read-State $ctx).CompatBackupId | Should Be $oldId
            $ctx.State.Id | Should Not Be $oldId
            $ctx.State.AutoStage | Should Be $true
            $ctx.State.AutoHostlist | Should Be $true
            $ctx.State.Profile | Should Be 'ALT2'
            [IO.File]::ReadAllText($path) | Should Be 'other.example.org'
            (Get-FileSha256 (Join-Path $ctx.RunDir $user)) | Should Be $hash
            Assert-ActiveNetFixFiles $ctx 'ALT2' $true
            Verify-Own -Context $ctx -ExpectedMode demand
        } finally { $sb.Dispose() }
    }

    It 'отбрасывает повреждённые или лишние записи, выход за каталог и неподходящие списки до остановки' {
        $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $id = $ctx.State.Id
            $pidBefore = (Assert-Owned $ctx).ProcessId
            $ctx.InteractivePrompter = { throw 'Запрос не должен появляться' }
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            foreach ($fault in @('duplicate','escape','extra','hash','settings','invalid','large')) {
                $zip = Join-Path $sb.WorkDir "$fault.zip"
                Export-NetFixBackup $zip $ctx
                $z = [IO.Compression.ZipFile]::Open($zip,'Update')
                try {
                    $name = 'list-general-user.txt'
                    if ($fault -eq 'settings') { $name = 'settings.json' }
                    if ($fault -ne 'extra') { $z.GetEntry($name).Delete() }
                    $data = [Text.Encoding]::UTF8.GetBytes('new.example.org')
                    switch ($fault) {
                        'large' { $data = [byte[]]::new(2MB + 1) }
                        'duplicate' { $name = 'list-custom-user.txt' }
                        'escape' { $name = '../outside.txt' }
                        'extra' { $name = 'tool.exe' }
                        'settings' { $data = [Text.Encoding]::UTF8.GetBytes('{"Format":"unknown"}') }
                        'invalid' { $data = [byte[]]@(255,254,1) }
                    }
                    $e = $z.CreateEntry($name).Open()
                    try { $e.Write($data,0,$data.Length) } finally { $e.Dispose() }
                } finally { $z.Dispose() }
                { Read-NetFixSettingsBackup $zip $ctx } | Should Throw
                (Read-State $ctx).Id | Should Be $id
                (Assert-Owned $ctx).ProcessId | Should Be $pidBefore
            }
            { Assert-NetFixBackupList 'list-custom-user.txt' ([byte[]]@(255,254,1)) } | Should Throw
            { Assert-NetFixBackupList 'ipset-exclude-user.txt' ([Text.Encoding]::UTF8.GetBytes('192.0.2.1/55')) } | Should Throw
            (Join-Path $sb.WorkDir 'outside.txt') | Should Not Exist
        } finally { $sb.Dispose() }
    }
}

Describe 'Предварительный просмотр обновления' {
    It 'показывает новое содержимое до загрузки даже с индикатором прогресса и уважает отказ' {
        $sb = New-NetFixTestSandbox -RepoRoot $repoRoot
        try {
            $ctx = New-TestNetFixContext $sb
            $seen = @{ Prompt=''; Download=$false }
            $ctx.InteractivePrompter = { param($kind,$message) if ($kind -eq 'Ask') { $seen.Prompt = $message }; return $false }
            function Get-NetFixUpdateInfo {
                return [pscustomobject]@{ UpToDate=$false; Version=[version]'3.1.0'; Notes=('Изменения'+[char]0x202E+('x'*1200)) }
            }
            function Invoke-GitHubDownload { $seen.Download=$true; throw 'Лишняя загрузка' }
            $r = Invoke-NoVpnNetFixUpdate -Context $ctx -Repo 'test/repo' -OnProgress { param($item) $seen.Stage=$item.Stage }
            $seen.Stage | Should Be 'Check'
            $r.Mode | Should Be 'Cancelled'
            $r.Message | Should Match 'отменена'
            $seen.Download | Should Be $false
            $seen.Prompt | Should Match '3\.1\.0.*test/repo'
            $seen.Prompt | Should Match 'Изменения'
            $seen.Prompt | Should Not Match '\p{Cf}'
            ($seen.Prompt.Length -lt 800) | Should Be $true
            $seen.Prompt | Should Match 'без установки'
        } finally { $sb.Dispose() }
    }
}

Describe 'Миграция персональных исключений из пилота' {
    It 'переносит только дополнительные записи, сохраняя комментарии, BOM и старые исключения без дублей' {
        $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload
        try {
            $public = Join-Path $sb.PackDir 'payload'
            $old = Join-Path $sb.WorkDir 'old'
            [void][IO.Directory]::CreateDirectory((Join-Path $old 'lists'))
            $pairs = @{
                'lists\managed-direct.txt'=@('list-exclude-user.txt','known.example.org','new.example.org')
                'lists\managed-direct-ip.txt'=@('ipset-exclude-user.txt','192.0.2.100','192.0.2.101')
            }
            $hashes = @{}
            $files = @{}
            foreach ($rel in $pairs.Keys) {
                $name,$known,$new = $pairs[$rel]
                $path = Join-Path $old $rel
                $base = [IO.File]::ReadAllText((Join-Path $public $rel))
                [IO.File]::WriteAllText($path,"$base`r`n$known`r`n$new # примечание`r`n", [Text.UTF8Encoding]::new($true))
                $hashes[$rel] = Get-FileSha256 $path
                $files[$name] = [Text.Encoding]::UTF8.GetBytes("$([char]0xFEFF)# комментарий`r`n$known")
            }
            Merge-NetFixLegacyExclusionList $old $public $hashes $files
            Merge-NetFixLegacyExclusionList $old $public $hashes $files
            foreach ($rel in $pairs.Keys) {
                $name,$known,$new = $pairs[$rel]
                [Text.Encoding]::UTF8.GetString($files[$name]) | Should Be "$([char]0xFEFF)# комментарий`r`n$known`r`n$new`r`n"
            }
            [IO.File]::AppendAllText((Join-Path $old 'lists\managed-direct.txt'), 'unexpected.example.org')
            { Merge-NetFixLegacyExclusionList $old $public $hashes $files } | Should Throw
        } finally { $sb.Dispose() }
    }
}
