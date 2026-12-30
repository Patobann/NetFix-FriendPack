#requires -Version 5.1

$testsDir = $PSScriptRoot
$repoRoot = Split-Path -Parent $testsDir

if (-not (Get-Command New-NetFixTestSandbox -ErrorAction SilentlyContinue)) {
    . (Join-Path $testsDir 'TestHelpers.ps1')
}
. (Join-Path $repoRoot 'scripts\NetFix.Core.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Diagnostics.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Updater.ps1')

Describe 'Действия пользователя и конкуренция окон NetFix' {
    It 'обрабатывает нажатия в STA, бережёт черновики и освобождает окно после сбоя' {
        $res = Invoke-InStaThread -TimeoutMs 75000 -Parameters @{ RepoRoot = $repoRoot } -ScriptBlock {
            param($RepoRoot)
            $ErrorActionPreference = 'Stop'
            . (Join-Path $RepoRoot 'tests\TestHelpers.ps1')
            foreach ($module in @('Core','Diagnostics','Updater','Gui')) {
                . (Join-Path $RepoRoot "scripts\NetFix.$module.ps1")
            }

            function Wait-TestWindow {
                $clock = [Diagnostics.Stopwatch]::StartNew()
                while ($ctrl.IsBusy -and $clock.Elapsed.TotalSeconds -lt 15) {
                    [void]$win.Dispatcher.Invoke([Windows.Threading.DispatcherPriority]::Background, [action]{})
                    Start-Sleep -Milliseconds 40
                }
                if ($ctrl.IsBusy -or $ctrl.ActiveWorker) { throw 'Окно не освободилось после фоновой задачи.' }
            }
            function Invoke-TestClick([string]$Name) {
                $button = $ctrl.Controls[$Name]
                if (-not $button.IsEnabled) { throw "Кнопка отключена: $Name" }
                $button.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
                Wait-TestWindow
            }

            $sb = New-NetFixTestSandbox -RepoRoot $RepoRoot -CopyPayload -CopyScripts
            $win = $null
            try {
                $ctx = New-TestNetFixContext $sb
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2' | Out-Null
                $ctx.Offline = $true
                $win = New-NetFixGuiWindow -Context $ctx
                $ctrl = $win.Tag
                Invoke-TestClick 'RefreshStatusButton'
                Invoke-TestClick 'QuickCheckButton'
                $networkOff = -not $ctrl.Controls['CheckNetFixUpdateButton'].IsEnabled -and
                    $ctrl.Controls['QuickCheckText'].Text -match 'Автономный режим' -and -not $ctx.DiagnosticsHistory.Count
                $gate = Enter-NetFixConfiguration $ctx
                try {
                    Invoke-TestClick 'StopServiceButton'
                    $locked = ($ctrl.LastStatus.ServiceStatus -eq 'Running' -and
                        ($ctrl.LogLines -join ' ') -match 'уже выполняется операция')
                } finally { Exit-NetFixConfiguration $gate }
                Invoke-TestClick 'StopServiceButton'
                $stopped = $ctrl.LastStatus.ServiceStatus -eq 'Stopped'
                Invoke-TestClick 'StartServiceButton'
                $running = $ctrl.LastStatus.ServiceStatus -eq 'Running'

                $editor = $ctrl.Controls['UserListEditorTextBox']
                $path = Join-Path $ctx.RunDir ('lists\' + $ctrl.EditorFile)
                $editor.Text = "# тест`r`nexample.org"
                $ctrl.RefreshStatus()
                $kept = $editor.Text -match '# тест'
                Invoke-TestClick 'SaveUserListButton'
                $saved = [IO.File]::ReadAllText($path) -match '(?s)# тест.*example.org'
                Invoke-TestClick 'UndoChromeDohButton'
                $normalErrors = @($ctrl.LogLines | Where-Object { $_ -match '\[FAIL\]' -and $_ -notmatch 'уже выполняется операция' })

                $editor.Text = 'draft.example.org'
                [IO.File]::AppendAllText($path, "other.example.org`r`n")
                $ctrl.RefreshStatus()
                $conflict = ($editor.Text -eq 'draft.example.org' -and $editor.IsReadOnly -and
                    -not $ctrl.Controls['SaveUserListButton'].IsEnabled)

                $script:GuiModuleDir = Join-Path $sb.Root 'missing'
                Start-GuiBackgroundTask $ctrl 'CheckUpdate' 'Тест ошибки чтения модуля' { throw 'Не должно выполняться' }
                Wait-TestWindow
                return [pscustomobject]@{
                    Offline = $networkOff
                    Locked = $locked
                    Stopped = $stopped
                    Started = $running
                    Kept = $kept
                    Saved = $saved
                    Errors = $normalErrors -join ' '
                    Conflict = $conflict
                    InitError = ($ctrl.LogLines -join ' ') -match 'missing.*NetFix\.Core'
                }
            } finally {
                if ($win) {
                    $win.Tag.Cleanup()
                    $win.Tag.EditorFile = ''
                    $win.Tag.ListDrafts.Clear()
                    $win.Tag.PendingTrialProfile = $false
                    $win.Tag.PendingZapretTrial = $false
                    $win.Close()
                }
                $sb.Dispose()
            }
        }
        $res.Errors | Should Be ''
        $res.Offline | Should Be $true
        $res.Locked | Should Be $true
        $res.Stopped | Should Be $true
        $res.Started | Should Be $true
        $res.Kept | Should Be $true
        $res.Saved | Should Be $true
        $res.Conflict | Should Be $true
        $res.InitError | Should Be $true
    }
}

Describe 'Прерывание проб и перенос установки' {
    It 'отклоняет чужую службу, другой идентификатор пробы и изменённый active.args' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $trial = Invoke-TrialProfileSwitch -Context $ctx -TargetProfile 'General' -HoldForUserDecision
            $ctx.State.Phase | Should Be 'Switching'
            { Confirm-TrialProfileSwitch -Context $ctx -ExpectedTrialId 'stale' } | Should Throw
            { Rollback-TrialProfileSwitch -Context $ctx -ExpectedTrialId 'stale' } | Should Throw
            $service = $ctx.ServiceRunner._services[$ctx.ServiceName]
            $image = $service.Image
            $service.Image = 'foreign'
            { Confirm-TrialProfileSwitch -Context $ctx -ExpectedTrialId $trial.TrialId } | Should Throw
            $service.Image = $image
            [IO.File]::AppendAllText((Get-ActiveArgsPath $ctx), ' changed')
            { Confirm-TrialProfileSwitch -Context $ctx -ExpectedTrialId $trial.TrialId } | Should Throw
            $ctx.State.Phase | Should Be 'Switching'
            [void](Rollback-TrialProfileSwitch -Context $ctx -ExpectedTrialId $trial.TrialId)
            $ctx.State.Profile | Should Be 'ALT2'
            $ctx.State.Phase | Should Be 'Active'
            Verify-Own -Context $ctx -ExpectedMode auto
            Assert-ActiveNetFixFiles $ctx 'ALT2' $false
        } finally { $sb.Dispose() }
    }

    It 'откатывает пробный движок при дописывании списка и отмене после старта' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        $cts = [Threading.CancellationTokenSource]::new()
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $id = $ctx.State.Id
            $auto = Get-AutoHostlistPath -Context $ctx
            $cand = Import-ZapretCandidate -Context $ctx -SourcePath (Join-Path $sb.PackDir 'payload') -SourceKind Folder
            $writeDuringTrial = {
                param($step)
                if ($step.Stage -eq 'SwitchService') { [IO.File]::AppendAllText($auto, "late.example.org`r`n") }
            }.GetNewClosure()
            { Switch-ZapretEngineWithTest $ctx $cand -SkipDiagnostics -OnProgress $writeDuringTrial } | Should Throw
            [IO.File]::ReadAllText($auto) | Should Match 'late.example.org'
            [void](Read-State $ctx)
            $ctx.State.Phase | Should Be 'Active'
            $ctx.State.Id | Should Be $id
            Verify-Own -Context $ctx -ExpectedMode auto

            $cancelAfterStart = {
                param($step)
                if ($step.Stage -eq 'PendingConfirmation') { $cts.Cancel() }
            }.GetNewClosure()
            { Switch-ZapretEngineWithTest $ctx $cand -SkipDiagnostics -OnProgress $cancelAfterStart -CancellationToken $cts.Token } | Should Throw
            $cts.IsCancellationRequested | Should Be $true
            [void](Read-State $ctx)
            $ctx.State.Phase | Should Be 'Active'
            $ctx.State.Id | Should Be $id
            $ctx.State.PendingRunId | Should BeNullOrEmpty
            Verify-Own -Context $ctx -ExpectedMode auto
            @(Get-ChildItem -LiteralPath (Join-Path $ctx.EngineRoot 'runs') -Directory).Count | Should Be 1
        } finally { $cts.Dispose(); $sb.Dispose() }
    }

    It 'восстанавливает 2.1.3 без новых файлов и обновляет её с собственным манифестом снимка' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $oldId = $ctx.State.Id
            foreach ($rel in @('engine-manifest.json','profiles\Discord-LAN.conf','profiles\VPN-Safe.conf','lists\managed-direct.txt',
                'lists\managed-web.txt','lists\managed-direct-ip.txt')) {
                [IO.File]::Delete((Join-Path $ctx.RunDir $rel))
            }
            $ctx.State.AppVersion = '2.1.3'
            Save-State $ctx
            [void](Read-State $ctx)
            $ctx.ServiceRunner.Faults.FailStartCount = 1
            { Apply-NetFixUpdate -Context $ctx } | Should Throw
            $ctx.ServiceRunner.Faults.FailStartCount | Should Be 0
            [void](Read-State $ctx)
            $ctx.State.Id | Should Be $oldId
            $ctx.State.AppVersion | Should Be '2.1.3'
            Assert-ActiveNetFixFiles $ctx 'ALT2' $false
            Verify-Own -Context $ctx
            Apply-NetFixUpdate -Context $ctx
            $ctx.State.Id | Should Not Be $oldId
            $ctx.State.AppVersion | Should Be $ctx.AppVersion
            (Join-Path $ctx.RunDir 'engine-manifest.json') | Should Exist
            Test-Engine -Context $ctx
        } finally { $sb.Dispose() }
    }
}

Describe 'Обновление из консоли и дочерний процесс' {
    It 'без установки ограничивается скачиванием, возвращает код отмены, в -Offline не вызывает загрузку' {
        $sb = New-NetFixTestSandbox
        try {
            . (Join-Path $repoRoot 'scripts\NetFix.ps1') -Action Update
            $ctx = New-TestNetFixContext $sb
            [void](Set-NetFixContext $ctx)
            $script:NetFixContext = $ctx
            $calls = [Collections.Generic.List[bool]]::new()
            Mock Start-Process { throw 'Запрос UAC в этом сценарии не нужен.' } -ParameterFilter { $Verb -eq 'RunAs' }
            function Test-System {}
            function Test-NetFixIsElevated { return $false }
            function Invoke-NoVpnNetFixUpdate {
                param($Context, [switch]$StageOnly, [switch]$CheckOnly)
                $calls.Add([bool]$StageOnly)
                return [pscustomobject]@{ Ok=$false; Mode='Cancelled' }
            }
            $result = @(Invoke-NetFixEntry)
            $result.Count | Should Be 1
            $result[0] | Should Be 4
            $calls.Count | Should Be 1
            $calls[0] | Should Be $true
            $Offline = $true
            $ctx.Offline = $true
            { Invoke-NetFixEntry } | Should Throw
            $calls.Count | Should Be 1
            $Action = 'Undo'
            (Invoke-NetFixEntry) | Should Be 0
        } finally { $sb.Dispose() }
    }

}

Describe 'Применение проверенного пакета' {
    It 'проверяет идентификатор и код выхода, убирает подготовленные файлы даже при отмене' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            $root = Join-Path $ctx.InstallDir 'updates'
            foreach ($case in @('cancel','stale','exit4','falseSuccess')) {
                $stageDir = Join-Path $root ('staging-' + [guid]::NewGuid().ToString('N'))
                $packDir = Join-Path $stageDir '_pack\scripts'
                [void][IO.Directory]::CreateDirectory($packDir)
                $entry = Join-Path $packDir 'NetFix.ps1'
                $code = 'param([string]$Action,[switch]$GuiPrompt,[string]$SyncBase,' + "`r`n" +
                    '[string]$ExpectedRunId = "")' + "`r`n" +
                    'if ($Action -ne "ApplyUpdate" -or -not $GuiPrompt -or $ExpectedRunId -ne "' + $ctx.State.Id + '") { exit 9 }' + "`r`n"
                if ($case -eq 'falseSuccess') { $code += 'exit 0' } else { $code += 'exit 4' }
                [IO.File]::WriteAllText($entry, $code, [Text.UTF8Encoding]::new($true))
                $nextVersion = Get-TestUpgradeVersion $ctx.AppVersion
                $zip = Join-Path $root ("NetFix-FriendPack-$nextVersion-" + [guid]::NewGuid().ToString('N') + '.zip')
                [IO.File]::WriteAllBytes($zip, @())
                $ctx.PendingUpdateExec = [pscustomobject]@{
                    Script=$entry; ScriptHash=Get-FileSha256 $entry; StageDir=$stageDir; ZipPath=$zip
                    SyncBase=$ctx.BaseDir; ExpectedRunId=$ctx.State.Id; Version=[version]$nextVersion
                }
                if ($case -eq 'stale') { $ctx.PendingUpdateExec.ExpectedRunId = 'stale' }
                if ($case -eq 'exit4') {
                    (Invoke-PendingNetFixUpdate $ctx -GuiPrompt) | Should Be 4
                } else {
                    $token = [Threading.CancellationToken]::new($case -eq 'cancel')
                    { Invoke-PendingNetFixUpdate $ctx -GuiPrompt -CancellationToken $token } | Should Throw
                }
                $ctx.PendingUpdateExec | Should BeNullOrEmpty
                $stageDir | Should Not Exist
                $zip | Should Not Exist
                Verify-Own -Context $ctx
            }
        } finally { $sb.Dispose() }
    }
}

Describe 'Запуск из нестандартного пути' {
    It 'вызывает все шесть пунктов START.bat, не раскрывая переменные из имени папки' {
        $sb = New-NetFixTestSandbox
        try {
            $dir = Join-Path $sb.Root 'Тест [путь] ! %OS% 100% & (пакет) ^'
            [void][IO.Directory]::CreateDirectory((Join-Path $dir 'scripts'))
            [IO.File]::WriteAllText((Join-Path $dir 'scripts\NetFix.ps1'), '# stub')
            [IO.File]::Copy((Join-Path $repoRoot 'START.bat'), (Join-Path $dir 'START.bat'))
            $names = @('INSTALL','CHECK','OPTIONS','UNDO','UPDATE','GUI')
            foreach ($name in $names) {
                [IO.File]::WriteAllText((Join-Path $dir "$name.bat"), "@echo REACHED_$name`r`n@exit /b 0`r`n", [Text.Encoding]::ASCII)
            }
            $si = [Diagnostics.ProcessStartInfo]::new((Join-Path ([Environment]::SystemDirectory) 'cmd.exe'), '/D /V:OFF /C START.bat --cli')
            $si.WorkingDirectory = $dir
            $si.UseShellExecute = $false
            $si.CreateNoWindow = $true
            $si.RedirectStandardInput = $true
            $si.RedirectStandardOutput = $true
            for ($n = 0; $n -lt $names.Count; $n++) {
                $proc = [Diagnostics.Process]::Start($si)
                try {
                    $read = $proc.StandardOutput.ReadToEndAsync()
                    $proc.StandardInput.Write(([string]($n + 1)) + 'Q')
                    $proc.StandardInput.Close()
                    if (-not $proc.WaitForExit(6000)) { $proc.Kill(); throw 'Тайм-аут запуска меню.' }
                    $proc.ExitCode | Should Be 0
                    $read.Result | Should Match ('REACHED_' + $names[$n])
                } finally { $proc.Dispose() }
            }
        } finally { $sb.Dispose() }
    }
}
