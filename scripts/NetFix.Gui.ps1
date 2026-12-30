#requires -Version 5.1

$script:GuiModuleDir = $PSScriptRoot

function Get-GuiProp {
    param($Obj, [string]$Name, $Default = $null)
    if ($null -eq $Obj) { return $Default }
    if ($Obj -is [System.Collections.IDictionary]) {
        if ($Obj.Contains($Name)) { return $Obj[$Name] }
        return $Default
    }
    $p = $Obj.PSObject.Properties[$Name]
    if ($null -ne $p) { return $p.Value }
    return $Default
}

function Ensure-GuiDependencies {
    $corePath = Join-Path $script:GuiModuleDir 'NetFix.Core.ps1'
    $diagPath = Join-Path $script:GuiModuleDir 'NetFix.Diagnostics.ps1'
    $updPath = Join-Path $script:GuiModuleDir 'NetFix.Updater.ps1'
    if (-not (Get-Command Resolve-NetFixContext -ErrorAction SilentlyContinue) -and [IO.File]::Exists($corePath)) {
        . $corePath
    }
    if (-not (Get-Command Invoke-BatchDiagnostics -ErrorAction SilentlyContinue) -and [IO.File]::Exists($diagPath)) {
        . $diagPath
    }
    if (-not (Get-Command Invoke-NoVpnNetFixUpdate -ErrorAction SilentlyContinue) -and [IO.File]::Exists($updPath)) {
        . $updPath
    }
}

function Append-GuiLogLine {
    param(
        [Parameter(Mandatory = $true)]$Ctrl,
        [string]$Line
    )
    if ([string]::IsNullOrWhiteSpace($Line)) { return }
    $Ctrl.LogLines.Add($Line)
    $trimmed = $Ctrl.LogLines.Count -gt 3000
    if ($trimmed) {
        $Ctrl.LogLines.RemoveRange(0, 500)
    }
    $tb = $Ctrl.Controls['LogTextBox']
    if ($null -ne $tb) {
        if ($trimmed) { $tb.Text = ($Ctrl.LogLines -join [Environment]::NewLine) + [Environment]::NewLine }
        else { $tb.AppendText($Line + [Environment]::NewLine) }
        $tb.ScrollToEnd()
    }
}

function Set-GuiBusyState {
    param(
        [Parameter(Mandatory = $true)]$Ctrl,
        [bool]$Busy,
        [string]$StatusText = '',
        [bool]$AllowCancel = $true
    )
    $Ctrl.IsBusy = $Busy
    $mutatingNames = @(
        'RefreshStatusButton', 'InstallButton', 'StartServiceButton', 'StopServiceButton', 'RepairButton', 'UndoButton',
        'QuickCheckButton', 'RunBatchDiagButton', 'BackupButton', 'ImportSettingsButton',
        'ListArchivesButton', 'ArchiveSelector', 'RemoveArchiveButton',
        'TrialSwitchButton', 'QuickSwitchButton', 'RecommendProfileButton', 'WebListsButton', 'AutoHostlistToggleButton', 'ClearAutoHostlistButton',
        'MoveToExcludeButton', 'AddToGeneralButton', 'SaveUserListButton', 'ApplyDiscordTemplateButton',
        'CheckDohResolversButton', 'ApplyChromeDohButton', 'ApplyFirefoxDohButton',
        'UndoChromeDohButton', 'UndoFirefoxDohButton', 'UndoAllDohButton',
        'CheckNetFixUpdateButton', 'UpdateNetFixButton', 'DownloadFlowsealButton',
        'DropInNetFixReleaseButton', 'DropInFlowsealReleaseButton', 'BrowseZapretFolderButton',
        'BrowseZapretZipButton', 'TestAndSwitchZapretButton', 'ElevateButton', 'UserListSelectorCombo', 'UserListEditorTextBox', 'ProfilesListBox', 'ReloadListButton', 'AddToGeneralDomainTextBox'
    )
    $pendingProfile = [bool]$Ctrl.PendingTrialProfile
    $pendingZapret = [bool]$Ctrl.PendingZapretTrial
    $lockMutations = ($Busy -or $pendingProfile -or $pendingZapret)

    foreach ($name in $mutatingNames) {
        $btn = $Ctrl.Controls[$name]
        if ($null -ne $btn) {
            if ($name -eq 'RefreshStatusButton') {
                $btn.IsEnabled = (-not $Busy)
            } else {
                $btn.IsEnabled = (-not $lockMutations)
            }
        }
    }

    $st = $Ctrl.LastStatus
    if ($st -and -not $lockMutations) {
        $active = ($st.Phase -eq 'Active' -and -not $st.Error -and $st.InstallStatus -notin @('Changing','Paused'))
        $running = $active -and $st.ServiceStatus -eq 'Running'
        $Ctrl.Controls['StartServiceButton'].IsEnabled = ($active -and $st.ServiceStatus -eq 'Stopped')
        $Ctrl.Controls['StopServiceButton'].IsEnabled = $running
        $Ctrl.Controls['BackupButton'].IsEnabled = $active
        $Ctrl.Controls['ListArchivesButton'].IsEnabled = $active
        $Ctrl.Controls['ArchiveSelector'].IsEnabled = $active
        $Ctrl.Controls['RemoveArchiveButton'].IsEnabled = ($active -and $null -ne $Ctrl.Controls['ArchiveSelector'].SelectedItem)
        $Ctrl.Controls['ImportSettingsButton'].IsEnabled = $running
        $Ctrl.Controls['RecommendProfileButton'].IsEnabled = [bool]$Ctrl.Controls['RecommendProfileButton'].Tag
        $Ctrl.Controls['WebListsButton'].IsEnabled = ($running -and $st.Profile -in @('VPN-Safe','Discord-LAN'))
        # Не просим ввести домен до повышения прав. После UAC откроется та же вкладка.
        $canAddSite = $Ctrl.Context.IsSandbox -or $st.IsElevated
        $Ctrl.Controls['AddToGeneralDomainTextBox'].IsEnabled = ($active -and $canAddSite)
        $Ctrl.Controls['AddToGeneralDomainTextBox'].Visibility = if ($active -and -not $canAddSite) { 'Collapsed' } else { 'Visible' }
        $Ctrl.Controls['AddToGeneralButton'].Content = if ($active -and -not $canAddSite) { 'Добавить сайт…' } else { 'В общий список' }
        $Ctrl.Controls['UndoButton'].IsEnabled = ($st.Phase -notin @('NotInstalled','Restored') -and $st.InstallStatus -ne 'Changing')
        $Ctrl.Controls['RepairButton'].IsEnabled = $st.Phase -notin @('NotInstalled','Restored')
        foreach ($name in @('TrialSwitchButton','QuickSwitchButton','ApplyDiscordTemplateButton','AutoHostlistToggleButton')) {
            $Ctrl.Controls[$name].IsEnabled = $running
        }
        foreach ($name in @('MoveToExcludeButton','AddToGeneralButton','ClearAutoHostlistButton','ApplyChromeDohButton','ApplyFirefoxDohButton',
            'UndoChromeDohButton','UndoFirefoxDohButton','UndoAllDohButton')) { $Ctrl.Controls[$name].IsEnabled = $active }
        $Ctrl.Controls['SaveUserListButton'].IsEnabled = ($active -and -not $Ctrl.Controls['UserListEditorTextBox'].IsReadOnly)
        if ($st.Profile -in @('VPN-Safe','Discord-LAN')) { $Ctrl.Controls['AutoHostlistToggleButton'].IsEnabled = $false }
    }
    if ($Ctrl.Context.Offline) {
        foreach ($name in @('RunBatchDiagButton','TrialSwitchButton','CheckDohResolversButton','ApplyChromeDohButton','ApplyFirefoxDohButton',
            'CheckNetFixUpdateButton','UpdateNetFixButton','DownloadFlowsealButton','DropInNetFixReleaseButton','DropInFlowsealReleaseButton','TestAndSwitchZapretButton')) {
            $Ctrl.Controls[$name].IsEnabled = $false
        }
    }

    foreach ($name in @('SnapshotASelector','SnapshotBSelector','KeepHistoryCheckBox','ClearHistoryButton')) { $Ctrl.Controls[$name].IsEnabled = -not $Busy }
    Show-GuiSelectedComparison $Ctrl

    $Ctrl.Controls['TrayButton'].IsEnabled = (-not $Busy -and -not $Ctrl.RecoveryToken)
    $Ctrl.Controls['ModeButton'].IsEnabled = (-not $lockMutations -and -not $Ctrl.RecoveryToken)
    if ($Ctrl.Simple -and ($Ctrl.RecoveryToken -or $pendingProfile -or $pendingZapret)) { Show-GuiLayout $Ctrl $false }
    $Ctrl.Controls['RecoverNowButton'].IsEnabled = (-not $Busy -and [bool]$Ctrl.RecoveryToken)
    if ($Ctrl.RecoveryToken -or ($st -and ($st.Error -or $st.InstallStatus -in @('Changing','Paused')))) {
        $Ctrl.Controls['RepairButton'].IsEnabled = $false
        $Ctrl.Controls['InstallButton'].IsEnabled = $false
    }
    $confirmProfBtn = $Ctrl.Controls['ConfirmTrialProfileButton']
    $rollbackProfBtn = $Ctrl.Controls['RollbackTrialProfileButton']
    if ($null -ne $confirmProfBtn) { $confirmProfBtn.IsEnabled = (-not $Busy -and $pendingProfile) }
    if ($null -ne $rollbackProfBtn) { $rollbackProfBtn.IsEnabled = (-not $Busy -and $pendingProfile) }

    $confirmZapBtn = $Ctrl.Controls['ConfirmZapretButton']
    $rollbackZapBtn = $Ctrl.Controls['RollbackZapretButton']
    if ($null -ne $confirmZapBtn) { $confirmZapBtn.IsEnabled = (-not $Busy -and $pendingZapret) }
    if ($null -ne $rollbackZapBtn) { $rollbackZapBtn.IsEnabled = (-not $Busy -and $pendingZapret) }

    $hdrCancel = $Ctrl.Controls['HeaderCancelButton']
    $diagCancel = $Ctrl.Controls['CancelDiagButton']
    if ($null -ne $hdrCancel) {
        $hdrCancel.Visibility = if ($Busy -and $AllowCancel) { 'Visible' } else { 'Collapsed' }
        $hdrCancel.IsEnabled = ($Busy -and $AllowCancel)
    }
    if ($null -ne $diagCancel) { $diagCancel.IsEnabled = ($Busy -and $AllowCancel) }

    $pb = $Ctrl.Controls['OperationProgressBar']
    if ($null -ne $pb) {
        $pb.Visibility = if ($Busy) { 'Visible' } else { 'Hidden' }
        $pb.IsIndeterminate = $Busy
        if (-not $Busy) { $pb.Value = 0 }
    }
    $st = $Ctrl.Controls['OperationStatusText']
    if ($null -ne $st) {
        if ($StatusText) {
            $st.Text = $StatusText
        } elseif (-not $Busy) {
            if ($pendingZapret) {
                $st.Text = 'Проверьте связь и выберите, оставить ли новый zapret'
            } elseif ($pendingProfile) {
                $st.Text = 'Проверьте связь и выберите, оставить ли новый профиль'
            } else {
                $st.Text = 'Готово'
            }
        }
    }
}

function Test-GuiElevationOrPrompt {
    param([Parameter(Mandatory = $true)]$Ctrl)
    $ctx = $Ctrl.Context
    if ([bool](Get-GuiProp $ctx 'IsSandbox' $false)) {
        return $true
    }
    if (Test-NetFixIsElevated) {
        return $true
    }
    $res = [Windows.MessageBox]::Show(
        $Ctrl.Window,
        "Для этого действия нужны права администратора. Перезапустить NetFix?`r`n`r`nЕсли согласны, подтвердите запрос Windows и повторите действие в новом окне.",
        'Требуются права администратора',
        [Windows.MessageBoxButton]::YesNo,
        [Windows.MessageBoxImage]::Question
    )
    if ($res -eq [Windows.MessageBoxResult]::Yes) {
        Invoke-GuiRestartElevated -Ctrl $Ctrl
    }
    return $false
}

function Invoke-GuiRestartElevated {
    param([Parameter(Mandatory = $true)]$Ctrl)
    $ctx = $Ctrl.Context
    if ([bool](Get-GuiProp $ctx 'IsSandbox' $false)) {
        Append-GuiLogLine -Ctrl $Ctrl -Line '[INFO] Песочница: перезапуск UAC не требуется.'
        return
    }
    $psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
    $entryScript = Join-Path $script:GuiModuleDir 'NetFix.ps1'
    $argsStr = '-NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "' + $entryScript + '" -Action Gui'
    if ($ctx.Offline) { $argsStr += ' -Offline' }
    if ($Ctrl.Controls['MainTabs'].SelectedIndex -eq 2) { $argsStr += ' -OpenProfiles' }
    try {
        [void](Start-Process -FilePath $psExe -ArgumentList $argsStr -Verb RunAs -PassThru)
        $Ctrl.Window.Close()
    } catch {
        [Windows.MessageBox]::Show(
            $Ctrl.Window,
            "Не удалось выполнить повышение прав: $($_.Exception.Message)",
            'UAC отменён',
            [Windows.MessageBoxButton]::OK,
            [Windows.MessageBoxImage]::Warning
        ) | Out-Null
    }
}

function Start-GuiBackgroundTask {
    param(
        [Parameter(Mandatory = $true)]$Ctrl,
        [Parameter(Mandatory = $true)][string]$TaskName,
        [Parameter(Mandatory = $true)][string]$BusyMessage,
        [Parameter(Mandatory = $true)][scriptblock]$WorkScript,
        [hashtable]$Arguments = @{},
        [scriptblock]$OnComplete = $null,
        [scriptblock]$OnError = $null,
        [bool]$AllowCancel = $true
    )

    if ($Ctrl.IsBusy -or $null -ne $Ctrl.ActiveWorker) {
        [Windows.MessageBox]::Show($Ctrl.Window, 'Дождитесь завершения текущей операции.', 'Операция выполняется', [Windows.MessageBoxButton]::OK, [Windows.MessageBoxImage]::Information) | Out-Null
        return
    }

    $cts = [Threading.CancellationTokenSource]::new()
    $rs = $null
    $ps = $null
    try {
        $rs = [RunspaceFactory]::CreateRunspace()
        $rs.ApartmentState = [Threading.ApartmentState]::STA
        $rs.Open()
        $ps = [PowerShell]::Create()
        $ps.Runspace = $rs

        $runnerWrapper = {
            param($ctx, $scriptDir, $logQueue, $eventQueue, $token, $taskName, $workCode, $argMap)
            $ErrorActionPreference = 'Stop'
            $origSink = $ctx.LogSink
            $origPrompt = $ctx.InteractivePrompter
            $gate = $null
            try {
                . (Join-Path $scriptDir 'NetFix.Core.ps1')
                . (Join-Path $scriptDir 'NetFix.Diagnostics.ps1')
                . (Join-Path $scriptDir 'NetFix.Updater.ps1')
                [void](Set-NetFixContext $ctx)
                if (-not $ctx.IsSandbox) { $ctx.InteractivePrompter = New-NetFixDialogPrompter }
                $localQueue = $logQueue
                $ctx.LogSink = {
                    param($line)
                    $localQueue.Enqueue([string]$line)
                }.GetNewClosure()

                $onProgress = {
                    param($progObj)
                    $eventQueue.Enqueue([pscustomobject]@{
                        Type = 'Progress'
                        Task = $taskName
                        Data = $progObj
                    })
                }.GetNewClosure()

                $token.ThrowIfCancellationRequested()
                # При запросе UAC блокировку берёт сам установщик после подтверждения Windows.
                $elevateInstall = $taskName -eq 'Install' -and -not $ctx.IsSandbox -and -not (Test-NetFixIsElevated)
                if (-not $elevateInstall -and $taskName -notin @('BatchDiag','QuickCheck','CheckDoh','CheckUpdate','FlowsealDl')) {
                    if (-not $ctx.IsSandbox) {
                        Test-System
                        if ($taskName -eq 'Install') { Test-Extracted -Context $ctx; Assert-PlainPath $ctx.BaseDir }
                    }
                    $gate = Enter-NetFixConfiguration -Context $ctx
                    if ($taskName -notin @('Install','Repair','Undo','ApplyNetFixUpdate','Backup','ListArchives')) {
                        Assert-ScriptMatchesInstalledVersion -ActionLabel 'GUI' -Context $ctx
                    }
                    $noInstall = (-not $ctx.State -or $ctx.State.Phase -eq 'Restored')
                    $stageOnly = $noInstall -and $taskName -in @('ApplyNetFixUpdate','ZapretDropIn')
                    if (-not $stageOnly -and $taskName -notin @('Backup','ListArchives') -and -not $ctx.IsSandbox -and -not (Test-NetFixIsElevated)) {
                        throw 'Для этого действия запустите GUI от имени администратора.'
                    }
                    if ($ctx.State -and $ctx.State.Phase -notin @('Active','Restored') -and
                        $taskName -notin @('Undo','Repair','ConfirmProfile','RollbackProfile','ConfirmZapret','RollbackZapret')) {
                        throw 'Сначала завершите предыдущую операцию или выполните восстановление.'
                    }
                    if ($taskName -eq 'ApplyNetFixUpdate' -and -not $ctx.IsSandbox) {
                        # Применение запускает отдельный процесс. Он сам получает блокировку и заново читает журнал.
                        Exit-NetFixConfiguration $gate
                        $gate = $null
                    }
                }
                if ($elevateInstall) {
                    $res = Invoke-NetFixElevatedInstall -Context $ctx -TargetProfile $argMap.TargetProfile
                } else {
                    $workSb = [scriptblock]::Create($workCode)
                    $res = & $workSb $ctx $argMap $token $onProgress
                }
                $eventQueue.Enqueue([pscustomobject]@{
                    Type   = 'Completed'
                    Task   = $taskName
                    Result = $res
                })
            } catch [OperationCanceledException] {
                $eventQueue.Enqueue([pscustomobject]@{
                    Type    = 'Cancelled'
                    Task    = $taskName
                    Message = $_.Exception.Message
                })
            } catch {
                $msg = if ($_.Exception) { $_.Exception.Message } else { $_.ToString() }
                $eventQueue.Enqueue([pscustomobject]@{
                    Type    = 'Error'
                    Task    = $taskName
                    Message = $msg
                })
            } finally {
                $ctx.InteractivePrompter = $origPrompt
                $ctx.LogSink = $origSink
                if ($gate) { Exit-NetFixConfiguration $gate }
            }
        }

        $Arguments['ExpectedTrialId'] = $Ctrl.ProfileTrialId
        $Arguments['ExpectedRunId'] = $Ctrl.EngineTrialId
        $null = $ps.AddScript($runnerWrapper.ToString()).
            AddArgument($Ctrl.Context).
            AddArgument($script:GuiModuleDir).
            AddArgument($Ctrl.LogQueue).
            AddArgument($Ctrl.EventQueue).
            AddArgument($cts.Token).
            AddArgument($TaskName).
            AddArgument($WorkScript.ToString()).
            AddArgument($Arguments)

        $ar = $ps.BeginInvoke()
    } catch {
        Close-GuiWorker -Worker ([pscustomobject]@{ Ps=$ps; Rs=$rs; Cts=$cts })
        Append-GuiLogLine $Ctrl "[FAIL] Ошибка запуска: $($_.Exception.Message)"
        Set-GuiBusyState $Ctrl $false 'Ошибка запуска. Подробности в журнале.'
        return
    }
    $Ctrl.ActiveWorker = [pscustomobject]@{
        TaskName   = $TaskName
        AllowCancel = $AllowCancel
        Ps         = $ps
        Rs         = $rs
        Ar         = $ar
        Cts        = $cts
        OnComplete = $OnComplete
        OnError    = $OnError
    }
    Set-GuiBusyState -Ctrl $Ctrl -Busy $true -StatusText $BusyMessage -AllowCancel $AllowCancel
}

function Close-GuiWorker {
    param([Parameter(Mandatory = $true)]$Worker)
    # Отказ одного объекта не должен мешать освобождению остальных.
    if ($Worker.Rs) {
        try { $Worker.Rs.Close() } catch { Write-Verbose 'Не удалось закрыть фоновый сеанс NetFix.' }
    }
    foreach ($name in @('Ps','Rs','Cts')) {
        if ($Worker.$name) {
            try { $Worker.$name.Dispose() } catch { Write-Verbose "Не удалось освободить ресурс фоновой задачи ($name)." }
        }
    }
}

function Stop-GuiActiveWorker {
    param(
        [Parameter(Mandatory = $true)]$Ctrl,
        [bool]$Wait = $false
    )
    $w = $Ctrl.ActiveWorker
    if ($null -eq $w) { return }
    try { if ($w.Cts) { $w.Cts.Cancel() } } catch { Write-Verbose 'Запрос отмены фоновой задачи не принят.' }
    if ($Wait -and $w.Ar) {
        try { $null = $w.Ar.AsyncWaitHandle.WaitOne(1500) } catch { Write-Verbose 'Не удалось дождаться завершения фоновой задачи.' }
    }
    try { if ($w.Ps) { $w.Ps.Stop() } } catch { Write-Verbose 'Не удалось остановить фоновую команду.' }
    Close-GuiWorker -Worker $w
    $Ctrl.ActiveWorker = $null
}

function Get-GuiUserFolder {
    param($Context)
    $base = if ($Context.IsSandbox) { $Context.InstallDir } else { [Environment]::GetFolderPath('LocalApplicationData') }
    if (-not $base) { throw 'Папка текущего пользователя недоступна.' }
    $dir = Join-Path $base 'NetFix FriendPack 2'
    Assert-PlainPath $dir
    return $dir
}

function ConvertTo-GuiHistoryItem {
    param($Snapshot)
    # Сохраняем поля для сопоставления. Адрес прокси, IP ответа и произвольные сообщения об ошибках не нужны.
    $rows = @(foreach ($r in $Snapshot.Results) {
        [pscustomobject]@{
            Category=[string]$r.Category; Transport=[string](Get-GuiProp $r 'Transport' '')
            Target=[string]$r.Target; Label=[string](Get-GuiProp $r 'Label' $r.Target)
            Browser=[string](Get-GuiProp $r 'Browser' ''); Domain=[string](Get-GuiProp $r 'Domain' '')
            RequestKey=[string](Get-GuiProp $r 'RequestKey' ''); Ok=[bool]$r.Ok
            Status=if ($r.Ok) { 'OK' } else { 'FAIL' }
            LatencyMs=Get-DiagLatency $r; BytesRead=[int](Get-GuiProp $r 'BytesRead' 0)
        }
    })
    $passed = @($rows | Where-Object { $_.Ok }).Count
    $times = @($rows | Where-Object { $_.Ok -and $null -ne $_.LatencyMs })
    return [pscustomobject]@{
        RunId=[string]$Snapshot.RunId; Profile=[string]$Snapshot.Profile
        Timestamp=[string](Get-GuiProp $Snapshot 'Timestamp' '')
        TimestampUtc=[string](Get-GuiProp $Snapshot 'TimestampUtc' '')
        EngineVersion=[string](Get-GuiProp $Snapshot 'EngineVersion' '')
        ProxyStatus='Сохранённый замер'; Results=$rows
        Summary=[pscustomobject]@{PassedCount=$passed; TotalCount=$rows.Count; FailedCount=($rows.Count-$passed)
            AvgLatencyMs=if ($times.Count) { [int][Math]::Round(($times | Measure-Object LatencyMs -Average).Average) } else { $null }}
    }
}

function Read-GuiHistory {
    param([string]$Path)
    Assert-PlainPath $Path
    if (-not [IO.File]::Exists($Path)) { return }
    if ((Get-Item -LiteralPath $Path).Length -gt 2MB) { throw 'Слишком большой файл истории.' }
    Add-Type -AssemblyName System.Security
    $raw = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($Path), $null, 'CurrentUser')
    $doc = [Text.UTF8Encoding]::new($false,$true).GetString($raw) | ConvertFrom-Json -ErrorAction Stop
    if ($doc.Format -cne 'NetFix-History-1' -or $doc.Id -cnotmatch '^[0-9a-f]{32}\z' -or
        $doc.Items -isnot [array] -or $doc.Items.Count -gt 20) { throw 'Неизвестный формат истории.' }
    $seen = @{}
    foreach ($item in $doc.Items) {
        if ($item.RunId -isnot [string] -or $item.RunId -cnotmatch '^[a-zA-Z0-9_-]{1,32}\z' -or $seen.ContainsKey($item.RunId) -or
            $item.Results -isnot [array] -or $item.Results.Count -gt 128) { throw 'Повреждённый замер.' }
        $seen[$item.RunId] = $true
    }
    $doc.Items = @($doc.Items | ForEach-Object { ConvertTo-GuiHistoryItem $_ })
    return $doc
}

function Sync-GuiHistory {
    param($Ctrl, [ValidateSet('Open','Enable','Save','Disable','Clear')][string]$Action)
    $ctx = $Ctrl.Context
    if ($Action -eq 'Save' -and -not $Ctrl.HistoryId) { return }
    $gate = $null
    $held = $false
    try {
        $path = Join-Path (Get-GuiUserFolder $ctx) 'history-v1.bin'
        Assert-PlainPath $path
        $key = Get-NetFixBytesHash ([Text.Encoding]::UTF8.GetBytes($path.ToLowerInvariant()))
        $gate = [Threading.Mutex]::new($false, "Local\NetFixHistory_$key")
        try { $held = $gate.WaitOne(250) } catch [Threading.AbandonedMutexException] { $held = $true }
        if (-not $held) { throw 'История занята.' }
        if ($Action -in @('Disable','Clear')) {
            if ([IO.File]::Exists($path)) { [IO.File]::Delete($path) }
            $Ctrl.HistoryId = ''
            if ($Action -eq 'Clear') {
                $ctx.DiagnosticsHistory.Clear()
                $Ctrl.Controls['DiagnosticsResultsGrid'].ItemsSource = $null
                $Ctrl.Controls['DiagnosticsSummaryText'].Text = 'История очищена.'
                $Ctrl.Controls['ZapretComparisonGrid'].ItemsSource = $null
                Refresh-GuiSnapshots $Ctrl
            }
            $Ctrl.Controls['HistoryStatusText'].Text = 'Только в этом окне'
            return
        }
        $doc = Read-GuiHistory $path
        if ($Action -eq 'Open') {
            if ($doc) {
                $Ctrl.HistoryId = $doc.Id
                $present = @{}
                foreach ($item in $ctx.DiagnosticsHistory) { $present[$item.RunId] = $true }
                foreach ($item in $doc.Items) {
                    if (-not $present.ContainsKey($item.RunId)) { Add-DiagSnapshot $ctx $item }
                }
                if ($doc.Items.Count) { Show-GuiDiagnosticSnapshot $Ctrl $doc.Items[-1] -FromHistory }
            }
        } else {
            if ($Action -eq 'Save' -and (-not $doc -or $doc.Id -cne $Ctrl.HistoryId)) {
                # Не воскрешаем удалённые в другом окне замеры.
                $Ctrl.HistoryId = ''
                $Ctrl.Controls['HistoryStatusText'].Text = 'Сохранение отключено в другом окне'
                return
            }
            if (-not $doc) { $doc = [pscustomobject]@{ Format='NetFix-History-1'; Id=[guid]::NewGuid().ToString('N'); Items=@() } }
            $known = @{}
            foreach ($item in $doc.Items) { $known[$item.RunId] = $true }
            foreach ($item in $ctx.DiagnosticsHistory) {
                if ($known.ContainsKey($item.RunId)) { continue }
                if ($item.Results.Count -gt 128) { throw 'Слишком много результатов в замере.' }
                $doc.Items += (ConvertTo-GuiHistoryItem $item)
            }
            $doc.Items = @($doc.Items | Sort-Object TimestampUtc | Select-Object -Last 20)
            $bytes = [Text.Encoding]::UTF8.GetBytes(($doc | ConvertTo-Json -Depth 7 -Compress))
            if ($bytes.Length -gt 1MB) { throw 'История слишком велика.' }
            Add-Type -AssemblyName System.Security
            $protected = [Security.Cryptography.ProtectedData]::Protect($bytes, $null, 'CurrentUser')
            Write-NetFixBytes $path $protected
            $Ctrl.HistoryId = $doc.Id
        }
        $Ctrl.Controls['HistoryStatusText'].Text = if ($Ctrl.HistoryId) { 'Сохраняются последние 20' } else { 'Только в этом окне' }
    } catch {
        $Ctrl.Controls['HistoryStatusText'].Text = 'История недоступна. Подробности в журнале.'
        Append-GuiLogLine $Ctrl '[WARN] Не удалось открыть, изменить или очистить локальную историю. Другие функции доступны. Проверьте права на папку или очистите повреждённую историю.'
    } finally {
        if ($held) { $gate.ReleaseMutex() }
        if ($gate) { $gate.Dispose() }
        $Ctrl.Controls['KeepHistoryCheckBox'].IsChecked = [bool]$Ctrl.HistoryId
    }
}

function Show-GuiDiagnosticSnapshot {
    param($Ctrl, $Snapshot, [switch]$FromHistory)
    if (-not $Snapshot) { return }
    $Ctrl.Controls['DiagnosticsResultsGrid'].ItemsSource = @(Get-GuiProp $Snapshot 'Results' @())
    $sum = Get-GuiProp $Snapshot 'Summary' $null
    if ($sum) {
        $Ctrl.Controls['DiagnosticsSummaryText'].Text = "Снимок [$($Snapshot.RunId)] ($($Snapshot.Profile)) • успешно $($sum.PassedCount) из $($sum.TotalCount) • ср. задержка $(Format-DiagTime $sum.AvgLatencyMs) • $($Snapshot.ProxyStatus)"
    }
    if (-not $FromHistory) { Refresh-GuiSnapshots -Ctrl $Ctrl -Latest }
}

function Refresh-GuiSnapshots {
    param([Parameter(Mandatory = $true)]$Ctrl, [switch]$Latest)
    $ctx = $Ctrl.Context
    $hist = @(Get-GuiProp $ctx 'DiagnosticsHistory' @())

    $selA = $Ctrl.Controls['SnapshotASelector']
    $selB = $Ctrl.Controls['SnapshotBSelector']
    if ($null -eq $selA -or $null -eq $selB) { return }

    $prevAId = if ($selA.SelectedItem) { [string](Get-GuiProp $selA.SelectedItem 'RunId' '') } else { '' }
    $prevBId = if ($selB.SelectedItem) { [string](Get-GuiProp $selB.SelectedItem 'RunId' '') } else { '' }

    $items = [Collections.Generic.List[psobject]]::new()
    for ($i = 0; $i -lt $hist.Count; $i++) {
        $s = $hist[$i]
        $rid = [string](Get-GuiProp $s 'RunId' ($i + 1))
        $prof = [string](Get-GuiProp $s 'Profile' '')
        $ver = [string](Get-GuiProp $s 'EngineVersion' '')
        $ts = [string](Get-GuiProp $s 'Timestamp' '')
        $sum = Get-GuiProp $s 'Summary' $null
        $passed = if ($sum) { [int](Get-GuiProp $sum 'PassedCount' 0) } else { 0 }
        $total = if ($sum) { [int](Get-GuiProp $sum 'TotalCount' 0) } else { 0 }
        $disp = "#$($i + 1) [$rid] $prof (v$ver) — $passed/$total OK — $ts"
        $items.Add([pscustomobject]@{
            RunId       = $rid
            DisplayText = $disp
            Snapshot    = $s
        })
    }

    $arr = $items.ToArray()
    if ($Latest) { Sync-GuiHistory $Ctrl 'Save' }
    # Смена ItemsSource поочерёдно сбрасывает оба SelectedItem.
    $Ctrl.RefreshingSnapshots = $true
    try {
        $selA.ItemsSource = $arr
        $selB.ItemsSource = $arr
        $idxA = -1; $idxB = -1
        if (-not $Latest) {
            for ($i = 0; $i -lt $arr.Count; $i++) {
                if ($prevAId -and $arr[$i].RunId -eq $prevAId) { $idxA = $i }
                if ($prevBId -and $arr[$i].RunId -eq $prevBId) { $idxB = $i }
            }
        }
        if ($idxA -lt 0 -or $idxB -lt 0) {
            $idxA = if ($arr.Count -ge 2) { $arr.Count - 2 } elseif ($arr.Count) { 0 } else { -1 }
            $idxB = if ($arr.Count -ge 2) { $arr.Count - 1 } else { -1 }
        }
        $selA.SelectedIndex = $idxA
        $selB.SelectedIndex = $idxB
    } finally { $Ctrl.RefreshingSnapshots = $false }
    Show-GuiSelectedComparison $Ctrl
}

function Show-GuiSelectedComparison {
    param($Ctrl)
    if ($Ctrl.RefreshingSnapshots) { return }
    $a = $Ctrl.Controls['SnapshotASelector'].SelectedItem
    $b = $Ctrl.Controls['SnapshotBSelector'].SelectedItem
    $valid = $a -and $b -and $a.RunId -ne $b.RunId
    foreach ($name in @('CompareSnapshotsButton','ExportTxtButton','ExportCsvButton','ExportJsonButton','CopySummaryButton','ShareSummaryButton')) {
        $Ctrl.Controls[$name].IsEnabled = ($valid -and -not $Ctrl.IsBusy)
    }
    if ($valid) {
        Show-GuiComparison $Ctrl (Compare-DiagnosticsRuns -SnapshotA $a.Snapshot -SnapshotB $b.Snapshot)
    } else {
        $Ctrl.LastComparison = $null
        $Ctrl.Controls['ComparisonGrid'].ItemsSource = $null
        $Ctrl.Controls['ComparisonSummaryText'].Text = 'Для сравнения и экспорта выберите два разных замера.'
    }
}

function Show-GuiComparison {
    param(
        [Parameter(Mandatory = $true)]$Ctrl,
        [Parameter(Mandatory = $true)]$Comparison,
        [string]$GridName = 'ComparisonGrid',
        [string]$SummaryName = 'ComparisonSummaryText'
    )
    if ($GridName -eq 'ComparisonGrid') { $Ctrl.LastComparison = $Comparison }
    $grid = $Ctrl.Controls[$GridName]
    if ($null -ne $grid) {
        $grid.ItemsSource = @(Get-GuiProp $Comparison 'Items' @())
    }
    $sumTb = $Ctrl.Controls[$SummaryName]
    $sum = Get-GuiProp $Comparison 'Summary' $null
    if ($null -ne $sumTb -and $null -ne $sum) {
        $sumTb.Text = "Сравнение: всего $($sum.Total) | Восстановление: $($sum.RecoveredCount) | Улучшение: $($sum.ImprovedCount) | Без изменений: $($sum.UnchangedCount) | Ухудшение: $($sum.DegradedCount) | Отказы: $($sum.FailedCount) | Без пары: $($sum.UnpairedCount)"
    }
}

function Save-GuiListDraft {
    param($Ctrl)
    $name = $Ctrl.EditorFile
    if (-not $name) { return }
    $editor = $Ctrl.Controls['UserListEditorTextBox']
    if ($editor.IsReadOnly) { return }
    if ($editor.Text -cne $Ctrl.EditorOriginal) {
        $Ctrl.ListDrafts[$name] = @{ Text=$editor.Text; Original=$Ctrl.EditorOriginal; Hash=$Ctrl.EditorHash }
    } else { $Ctrl.ListDrafts.Remove($name) }
}

function Refresh-GuiUserListEditor {
    param([Parameter(Mandatory = $true)]$Ctrl)
    $combo = $Ctrl.Controls['UserListSelectorCombo']
    $ed = $Ctrl.Controls['UserListEditorTextBox']
    $saveBtn = $Ctrl.Controls['SaveUserListButton']
    $warnTb = $Ctrl.Controls['ListOverlapWarningText']
    if ($null -eq $combo -or $null -eq $ed) { return }
    $sel = $combo.SelectedItem
    if ($null -eq $sel) { return }
    $fileName = [string](Get-GuiProp $sel 'FileName' '')
    $isReadOnly = [bool](Get-GuiProp $sel 'ReadOnly' $false)
    if (-not $fileName) { return }

    Save-GuiListDraft $Ctrl
    $Ctrl.EditorFile = ''
    $saveBtn.IsEnabled = $false
    $ed.IsReadOnly = $true
    $active = $Ctrl.Context.State -and $Ctrl.Context.State.Phase -eq 'Active' -and $Ctrl.Context.RunDir
    $hash = ''
    try {
        $used = -not $active -or $isReadOnly -or (Test-NetFixListInUse $fileName $Ctrl.Context)
        if ($active -and -not $isReadOnly) {
            $path = Join-Path $Ctrl.Context.RunDir "lists\$fileName"
            Assert-PlainPath $path
            $hash = Get-FileSha256 $path
        }
        $lines = @(Read-UserList -ListFileName $fileName -IncludeComments -Context $Ctrl.Context)
        $text = $lines -join [Environment]::NewLine
    } catch {
        if ($Ctrl.ListDrafts.ContainsKey($fileName)) { $ed.Text = $Ctrl.ListDrafts[$fileName].Text } else { $ed.Text = '' }
        $warnTb.Text = "Не удалось прочитать $($fileName). $($_.Exception.Message)"
        return
    }
    $Ctrl.EditorFile = $fileName
    $Ctrl.EditorHash = $hash
    $Ctrl.EditorOriginal = $text
    $warnTb.Text = ''
    if ($Ctrl.ListDrafts.ContainsKey($fileName)) {
        $draft = $Ctrl.ListDrafts[$fileName]
        $ed.Text = $draft.Text
        $Ctrl.EditorOriginal = $draft.Original
        $Ctrl.EditorHash = $draft.Hash
        $warnTb.Text = 'Черновик не сохранён.'
        if ($draft.Hash -ne $hash) {
            $warnTb.Text = 'Файл на диске изменился. Скопируйте черновик и нажмите «Перечитать».'
            return
        }
    } else {
        $ed.Text = $text
        if ($isReadOnly) { $warnTb.Text = "Системный список $fileName открыт только для чтения." }
        elseif (-not $active) { $warnTb.Text = 'Редактирование доступно после установки.' }
        elseif (-not $used) { $warnTb.Text = "Профиль $($Ctrl.Context.State.Profile) не использует этот список. Изменения можно сохранить для других профилей." }
    }
    $canEdit = $Ctrl.Context.IsSandbox -or $Ctrl.LastStatus.IsElevated
    $ed.IsReadOnly = $isReadOnly -or -not $active -or -not $canEdit
    if ($active -and -not $isReadOnly -and -not $canEdit) {
        $warnTb.Text = ($warnTb.Text + ' Для редактирования нажмите «Повысить права».').Trim()
    }
    $saveBtn.IsEnabled = (-not $ed.IsReadOnly -and -not $Ctrl.IsBusy -and -not $Ctrl.PendingTrialProfile -and -not $Ctrl.PendingZapretTrial)
}

function Refresh-GuiStatus {
    param([Parameter(Mandatory = $true)]$Ctrl)
    $ctx = $Ctrl.Context
    $ahlDomains = @()
    $st = Get-NetFixStatus -Context $ctx -AutoHostlistDomains ([ref]$ahlDomains)
    $Ctrl.LastStatus = $st
    $plan = if ($st.InstallStatus -eq 'PendingOperation') { Get-NetFixRecoveryPlan $ctx.State }
    $Ctrl.RecoveryToken = if ($plan) { $plan.Token } else { '' }
    $Ctrl.Controls['RecoveryPanel'].Visibility = if ($plan) { 'Visible' } else { 'Collapsed' }
    $Ctrl.Controls['RecoveryMessage'].Text = if ($plan) { $plan.Message } else { '' }
    $Ctrl.ProfileTrialId = if ($st.Phase -eq 'Switching') { [string](Get-GuiProp $ctx.State 'TrialId' '') } else { '' }
    $Ctrl.EngineTrialId = if ($st.Phase -eq 'Updating' -and (Get-GuiProp $ctx.State 'EngineRollback' $null)) { [string]$ctx.State.PendingRunId } else { '' }
    $Ctrl.PendingTrialProfile = [bool]$Ctrl.ProfileTrialId
    $Ctrl.PendingZapretTrial = [bool]$Ctrl.EngineTrialId
    if ($st.Error) { Append-GuiLogLine $Ctrl "[FAIL] $($st.Error)" }
    if ($Ctrl.PendingTrialProfile) { $Ctrl.Controls['TrialStatusText'].Text = "Пробный профиль $($ctx.State.Pending). Подтвердите его или вернитесь к $($ctx.State.Profile)." }
    if ($Ctrl.PendingZapretTrial) { $Ctrl.Controls['ZapretTrialStatusText'].Text = "Пробный движок с профилем $($ctx.State.Pending). Подтвердите его или выполните откат." }

    $verTb = $Ctrl.Controls['AppVersionText']
    if ($null -ne $verTb) {
        $verTb.Text = "v$($st.AppVersion)"
        if ($st.InstalledVersion -and $st.InstalledVersion -ne $st.AppVersion) { $verTb.Text += " • установлена $($st.InstalledVersion)" }
    }

    $privTb = $Ctrl.Controls['PrivilegeBadgeText']
    $privBorder = $Ctrl.Controls['PrivilegeBadgeBorder']
    $elevBtn = $Ctrl.Controls['ElevateButton']
    if ($null -ne $privTb) {
        if ($st.IsElevated) {
            $privTb.Text = 'Администратор'
            if ($null -ne $privBorder) { $privBorder.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'GoodTintBrush'); $privBorder.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'GoodLineBrush') }
            $privTb.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'GoodBrush')
        } else {
            $privTb.Text = 'Пользователь'
            if ($null -ne $privBorder) { $privBorder.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'CautionTintBrush'); $privBorder.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'CautionLineBrush') }
            $privTb.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'CautionBrush')
        }
    }
    if ($null -ne $elevBtn) {
        $canElev = (-not $st.IsElevated -and -not [bool](Get-GuiProp $ctx 'IsSandbox' $false))
        $elevBtn.Visibility = if ($canElev) { [Windows.Visibility]::Visible } else { [Windows.Visibility]::Collapsed }
    }

    $proxyBanner = if (Get-Command Get-NetFixProxyBanner -ErrorAction SilentlyContinue) {
        Get-NetFixProxyBanner -Context $ctx -ProxyInfo $st.ProxyStatus
    } elseif ($st.ProxyStatus -and $st.ProxyStatus.DisplayText) {
        [string]$st.ProxyStatus.DisplayText
    } else {
        'NetFix проверяет сайты напрямую, без прокси.'
    }
    $mode = 'UNKNOWN'
    if (-not $ctx.IsSandbox) {
        $mode = Get-NetFixConnectionMode
        $routeHint = switch ($mode) {
            'CONFLICT' { 'Обнаружено несколько сетевых туннелей. Проверьте подключения VPN. ' }
            'UNKNOWN' { 'Не удалось определить маршрут. ' }
            'TUN' { 'Обнаружен сетевой туннель. ' }
            'TUN+PROXY' { 'Обнаружен сетевой туннель. ' }
            default { '' }
        }
        $proxyBanner = $routeHint + $proxyBanner
    }
    $proxyBannerTb = $Ctrl.Controls['ProxyStatusBannerText']
    if ($null -ne $proxyBannerTb) { $proxyBannerTb.Text = $proxyBanner }
    $ovProxy = $Ctrl.Controls['OverviewProxyText']
    if ($null -ne $ovProxy) { $ovProxy.Text = $proxyBanner }

    $statusTextRu = switch ($st.InstallStatus) {
        'Running'          { 'Служба работает' }
        'Stopped'          { 'Служба остановлена' }
        'NotInstalled'     { 'Не установлен' }
        'PendingOperation' { if ($Ctrl.PendingTrialProfile -or $Ctrl.PendingZapretTrial) { "Проба $($ctx.State.Pending)" } else { "Незавершённая операция ($($st.Phase))" } }
        'Changing'         { "Служба меняет состояние ($($st.ServiceStatus))" }
        'Paused'           { 'Служба приостановлена' }
        'Incomplete'       { if ($st.ServiceStatus -eq 'Unknown') { 'Состояние службы недоступно' } else { 'Установка требует проверки' } }
        default            { "Требует внимания ($($st.InstallStatus))" }
    }
    $Ctrl.Controls['SimpleTitle'].Text = $statusTextRu
    $Ctrl.Controls['SimpleAdvice'].Text = switch ($st.InstallStatus) {
        'Running'      {
            if ($st.InstalledVersion -and [version]$st.InstalledVersion -lt [version]$st.AppVersion -and
                [IO.Directory]::Exists((Join-Path $ctx.BaseDir 'payload'))) {
                "Сейчас работает версия $($st.InstalledVersion). Чтобы установить $($st.AppVersion) из этой папки, нажмите «Установить / Обновить службу»."
            } else { "Активный профиль — $($st.Profile). Откройте нужный сайт или приложение. Если связи нет, запустите быструю проверку и сравните результаты на вкладке диагностики." }
        }
        'Changing'     { 'Дождитесь окончания операции. Статус обновится автоматически.' }
        'Paused'       { 'Служба приостановлена. Проверьте её состояние в оснастке служб Windows.' }
        'Stopped'      { 'Нажмите «Запустить службу», затем проверьте связь в приложении. Если служба снова остановится, откройте журнал.' }
        'NotInstalled' { 'Нажмите «Установить / Обновить службу». Подтвердите запрос Windows и дождитесь вопроса «Всё работает?».' }
        default        { 'Обновите статус и проверьте журнал. Откройте «Все функции», чтобы увидеть подробности и варианты восстановления.' }
    }
    $statusBadge = $Ctrl.Controls['StatusBadgeText']
    $statusBorder = $Ctrl.Controls['StatusBadgeBorder']
    if ($null -ne $statusBadge) {
        $profInfo = if ($st.Profile -and $st.Phase -eq 'Active') { " • $($st.Profile)" } else { '' }
        $statusBadge.Text = "$statusTextRu$profInfo"
        if ($null -ne $statusBorder) {
            switch ($st.InstallStatus) {
                'Running' { $statusBorder.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'GoodTintBrush'); $statusBorder.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'GoodLineBrush'); $statusBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'GoodBrush') }
                'Stopped' { $statusBorder.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'CautionTintBrush'); $statusBorder.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'CautionLineBrush'); $statusBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'CautionBrush') }
                'NotInstalled' { $statusBorder.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'RuleBrush'); $statusBorder.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'StrokeBrush'); $statusBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'QuietBrush') }
                default { $statusBorder.SetResourceReference([Windows.Controls.Border]::BackgroundProperty, 'FaultTintBrush'); $statusBorder.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty, 'FaultLineBrush'); $statusBadge.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'FaultBrush') }
            }
        }
    }

    $ovSvc = $Ctrl.Controls['OverviewServiceStatusText']
    if ($null -ne $ovSvc) {
        $modeLabel = if ($st.ServiceMode) { " (режим: $($st.ServiceMode))" } else { '' }
        $ovSvc.Text = "$statusTextRu$modeLabel"
    }
    $ovProf = $Ctrl.Controls['OverviewProfileText']
    if ($null -ne $ovProf) {
        $prevTxt = if ($st.PreviousProfile -and $st.PreviousProfile -ne $st.Profile) { " (предыдущий: $($st.PreviousProfile))" } else { '' }
        $ovProf.Text = if ($st.Profile) { "$($st.Profile)$prevTxt" } elseif ($st.Error) { 'Не определён' } else { 'Не выбран (нет установки)' }
        if ($Ctrl.PendingTrialProfile -or $Ctrl.PendingZapretTrial) { $ovProf.Text = "Проба $($ctx.State.Pending), сохранён $($st.Profile)" }
    }
    $domainCount = if ($null -eq $st.AutoHostlistCount) { 'нет данных' } else { [string]$st.AutoHostlistCount }
    $ovAhl = $Ctrl.Controls['OverviewAutoHostlistText']
    if ($null -ne $ovAhl) {
        $ovAhl.Text = if ($st.AutoHostlist) { "ВКЛ (доменов: $domainCount)" } else { "ВЫКЛ (доменов: $domainCount)" }
    }
    $templateInUse = $null
    if ($st.Phase -eq 'Active' -and -not $st.Error) {
        try { $templateInUse = Test-NetFixDiscordTemplateInUse $ctx } catch { $templateInUse = $null }
    }
    $savedTemplate = if ($st.DiscordUdpLabel) { $st.DiscordUdpLabel } else { 'Не определён' }
    $Ctrl.Controls['OverviewDiscordText'].Text = if ($templateInUse -eq $false) { "Не используется в профиле $($st.Profile)" } else { $savedTemplate }
    $ovDoh = $Ctrl.Controls['OverviewDohText']
    $polText = 'Не настроен'
    if (@($st.Policies).Count -gt 0) {
        $polText = (@($st.Policies | ForEach-Object {
            $m = if ((Get-GuiProp $_ 'Mode' 'secure') -eq 'automatic') { 'мягкий' } else { 'строгий' }
            "$($_.Browser): $m ($($_.Resolver))"
        })) -join '; '
    }
    if ($null -ne $ovDoh) { $ovDoh.Text = $polText }
    $bpTb = $Ctrl.Controls['BrowserPoliciesText']
    if ($null -ne $bpTb) { $bpTb.Text = "Текущие политики NetFix: $polText" }

    $ovWd = $Ctrl.Controls['OverviewWinDivertText']
    if ($null -ne $ovWd) {
        if ($st.WinDivertUnavailable) {
            $ovWd.Text = 'Не удалось проверить состояние драйвера'
        } elseif ($st.WinDivert) {
            $ovWd.Text = "$($st.WinDivert.Status) ($($st.WinDivert.FilePath))"
        } else {
            $ovWd.Text = 'Не загружен'
        }
    }
    $ovRun = $Ctrl.Controls['OverviewRunDirText']
    if ($null -ne $ovRun) {
        $ovRun.Text = if ($st.RunDir) { $st.RunDir } else { 'Каталог выполнения не создан' }
    }

    $tcpTsOn = $false
    try { $tcpTsOn = Test-TcpTimestampsEnabled } catch { Write-Verbose 'Состояние TCP Timestamps недоступно.' }
    $tcpWarn = $Ctrl.Controls['TcpTimestampsWarningText']
    if ($null -ne $tcpWarn) {
        if ($tcpTsOn) {
            $tcpWarn.Text = 'RFC 1323 TCP Timestamps включены (поддерживаются профили с tcp_ts, например Hybrid).'
            $tcpWarn.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'GoodBrush')
        } else {
            $tcpWarn.Text = 'TCP Timestamps не подтверждены. Профили [tcp_ts] могут не работать. Попробуйте ALT2 или General.'
            $tcpWarn.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, 'CautionBrush')
        }
    }

    # Профили текущего движка могут отличаться от комплекта в архиве.
    $profListBox = $Ctrl.Controls['ProfilesListBox']
    if ($null -ne $profListBox) {
        $prevSelName = if ($profListBox.SelectedItem) { [string](Get-GuiProp $profListBox.SelectedItem 'Name' '') } else { '' }
        $availProfiles = @(Get-AvailableProfiles -Context $ctx -RunDir $ctx.RunDir)
        $suggestion = Get-NetFixProfileRecommendation -Available $availProfiles -Mode $mode -Sandbox:$ctx.IsSandbox
        $recommendButton = $Ctrl.Controls['RecommendProfileButton']
        $wasSuggested = ($prevSelName -and $prevSelName -eq $recommendButton.Tag)
        $recommendButton.Tag = $suggestion.Name
        $recommendButton.Content = if ($suggestion.Name) { "Выбрать $($suggestion.Name)" } else { 'Нет рекомендации' }
        $Ctrl.Controls['RecommendationText'].Text = $suggestion.Reason
        if ($st.InstallStatus -eq 'NotInstalled' -and $suggestion.Name) {
            $Ctrl.Controls['SimpleAdvice'].Text = "Для первого запуска рекомендуем $($suggestion.Name). Нажмите «Установить / Обновить службу». Другой профиль можно выбрать в разделе «Профили и списки»."
        }
        $profItems = [Collections.Generic.List[psobject]]::new()
        foreach ($pName in $availProfiles) {
            $usesTs = $false
            try {
                $pTxt = Get-ProfileText -Name $pName -Context $ctx
                if ($pTxt -match 'tcp_ts=') { $usesTs = $true }
            } catch { Write-Verbose "Не удалось проверить параметры профиля $pName." }
            $isAct = ($st.Phase -eq 'Active' -and $st.Profile -and $pName -eq $st.Profile)
            $tags = [Collections.Generic.List[string]]::new()
            if ($isAct) { $tags.Add('активен') }
            if ($usesTs) { $tags.Add('tcp_ts') }
            $suffix = if ($tags.Count -gt 0) { ' [' + ($tags -join ', ') + ']' } else { '' }
            $profItems.Add([pscustomobject]@{
                Name        = $pName
                IsActive    = $isAct
                UsesTcpTs   = $usesTs
                DisplayText = switch ($pName) {
                    'VPN-Safe'    { "VPN-Safe $suffix · веб, без UDP и автообучения" }
                    'Discord-LAN' { "Discord-LAN $suffix · Ethernet 192.168.x.x, без автообучения" }
                    default       { "$pName$suffix" }
                }
            })
        }
        $profArr = $profItems.ToArray()
        $Ctrl.Controls['ProfilesTitle'].Text = "Профили ($($profArr.Count))"
        $profListBox.ItemsSource = $profArr
        $targetSel = if ($prevSelName -and -not ($wasSuggested -and $st.InstallStatus -eq 'NotInstalled')) { $prevSelName }
                     elseif ($st.Profile -and $st.InstallStatus -ne 'NotInstalled') { $st.Profile }
                     else { $suggestion.Name }
        $selIdx = 0
        for ($i = 0; $i -lt $profArr.Count; $i++) {
            if ($targetSel -and $profArr[$i].Name -eq $targetSel) { $selIdx = $i; break }
        }
        if ($profArr.Count -gt 0) {
            $profListBox.SelectedIndex = $selIdx
            $profListBox.ScrollIntoView($profListBox.SelectedItem)
        }
    }

    $webProfile = $st.Profile -in @('VPN-Safe','Discord-LAN') -and $st.Phase -eq 'Active'
    $webOn = Get-NetFixWebListsEnabled $ctx.State
    $listsButton = $Ctrl.Controls['WebListsButton']
    $listsButton.Visibility = if ($webProfile) { 'Visible' } else { 'Collapsed' }
    $listsButton.Content = if ($webOn) { 'Отключить списки' } else { 'Подключить мои списки' }
    $Ctrl.Controls['WebListsText'].Text = if ($webProfile -and $webOn) {
        'Общий и дополнительный списки подключены для HTTPS. Исключения сохраняют приоритет.'
    } elseif ($webProfile) {
        'Оба списка сохранены, но пока не используются. Подключение включит все их адреса для HTTPS в VPN-Safe и Discord-LAN.'
    } elseif ($st.Phase -eq 'Active') {
        'Действие списков зависит от выбранного профиля. Добавляйте по одному домену без адреса страницы.'
    } else { 'После установки можно добавлять сайты и редактировать личные списки.' }

    # Autohostlist view
    $ahlSt = $Ctrl.Controls['AutoHostlistStatusText']
    $ahlBtn = $Ctrl.Controls['AutoHostlistToggleButton']
    if ($null -ne $ahlSt) {
        $ahlSt.Text = if ($st.AutoHostlist) { "Автопоиск ТСПУ: ВКЛ (доменов: $domainCount)" } else { "Автопоиск ТСПУ: ВЫКЛ (доменов: $domainCount)" }
        if ($st.Profile -in @('VPN-Safe','Discord-LAN')) { $ahlSt.Text = "$($st.Profile) • автообучение выключено" }
    }
    if ($null -ne $ahlBtn) {
        $ahlBtn.Content = if ($st.AutoHostlist) { 'Выключить автообучение' } else { 'Включить автообучение' }
    }
    $ahlLb = $Ctrl.Controls['AutoHostlistListBox']
    if ($null -ne $ahlLb) {
        $ahlLb.ItemsSource = $ahlDomains
    }

    # Discord UDP templates (13 templates)
    $discCombo = $Ctrl.Controls['DiscordTemplatesCombo']
    $discActiveTb = $Ctrl.Controls['ActiveDiscordTemplateText']
    if ($null -ne $discCombo) {
        $templates = @(Get-DiscordUdpTemplates -Context $ctx)
        $discCombo.ItemsSource = $templates
        $activeTpl = $st.DiscordUdpTemplate
        $selIdx = 0
        if ($activeTpl) {
            for ($i = 0; $i -lt $templates.Count; $i++) {
                if ($templates[$i].Key -eq $activeTpl.Key) { $selIdx = $i; break }
            }
        }
        if ($templates.Count -gt 0) { $discCombo.SelectedIndex = $selIdx }
    }
    if ($null -ne $discActiveTb) {
        $button = $Ctrl.Controls['ApplyDiscordTemplateButton']
        if ($templateInUse) {
            $discActiveTb.Text = "Текущий шаблон — $savedTemplate. Смена шаблона перезапускает службу."
            $button.Content = 'Применить с перезапуском'
        } elseif ($templateInUse -eq $false) {
            $discActiveTb.Text = "Сохранённый шаблон — $savedTemplate. Профиль $($st.Profile) его не использует."
            $button.Content = 'Сохранить для других профилей'
        } else {
            $discActiveTb.Text = 'Шаблон можно проверить после запуска службы.'
            $button.Content = 'Применить шаблон Discord UDP'
        }
    }

    Refresh-GuiUserListEditor -Ctrl $Ctrl
    Refresh-GuiSnapshots -Ctrl $Ctrl
    if (-not $Ctrl.IsBusy) {
        $message = [string]$Ctrl.Controls['OperationStatusText'].Text
        if ($message -like 'Ошибка состояния.*' -or $message -notmatch '^(Ошибка|Операция отменена)') { $message = '' }
        if ($st.Error) { $message = "Ошибка состояния. $($st.Error)" }
        elseif ($ctx.Offline) { $message = 'Автономный режим. Сетевые проверки и загрузки выключены.' }
        Set-GuiBusyState -Ctrl $Ctrl -Busy $false -StatusText $message
    }
}

function Invoke-GuiActionRepair {
    param([Parameter(Mandatory = $true)]$Ctrl)
    if (-not (Test-GuiElevationOrPrompt -Ctrl $Ctrl)) { return }
    $expected = $Ctrl.RecoveryToken
    if ($expected -and -not $Ctrl.Context.IsSandbox) {
        $message = $Ctrl.Controls['RecoveryMessage'].Text + ' Выполнить восстановление сейчас?'
        if ([Windows.MessageBox]::Show($Ctrl.Window, $message, 'Восстановление NetFix', 'YesNo', 'Warning', 'No') -ne 'Yes') { return }
    }
    Start-GuiBackgroundTask -Ctrl $Ctrl -TaskName 'Repair' -BusyMessage 'Проверка состояния NetFix...' -AllowCancel:$false -Arguments @{ Token=$expected } -WorkScript {
        param($ctx, $argMap)
        if ($argMap.Token) {
            Invoke-NetFixRecovery -Context $ctx -ExpectedToken $argMap.Token
            return 'Восстановление завершено. Проверьте состояние на вкладке обзора.'
        }
        $st = $ctx.State
        if (-not $st) { return 'Состояние state.json отсутствует.' }
        if ($st.Phase -eq 'Active') {
            Assert-ScriptMatchesInstalledVersion 'Проверка' $ctx
            Verify-Own -Context $ctx
            Assert-ActiveNetFixFiles $ctx $ctx.State.Profile (Get-StateAutoHostlist $ctx.State)
            return 'Служба и целостность проверены — повреждений не обнаружено.'
        }
        throw 'Состояние изменилось. Обновите статус перед восстановлением.'
    } -OnComplete {
        param($ctrl, $res)
        $ctrl.PendingTrialProfile = $false
        $ctrl.PendingZapretTrial = $false
        Refresh-GuiStatus -Ctrl $ctrl
        Set-GuiBusyState -Ctrl $ctrl -Busy $false
        if ($res) { Append-GuiLogLine -Ctrl $ctrl -Line "[OK] $res" }
    }
}

function Show-GuiLayout {
    param($Ctrl, [bool]$Simple)
    if ($Ctrl.RecoveryToken -or $Ctrl.PendingTrialProfile -or $Ctrl.PendingZapretTrial) { $Simple = $false }
    $tabs = $Ctrl.Controls['MainTabs']
    if ($Simple -and $tabs.SelectedIndex -in @(2,3,4)) { $tabs.SelectedIndex = 0 }
    $visibility = if ($Simple) { 'Collapsed' } else { 'Visible' }
    foreach ($idx in @(2,3,4)) { $tabs.Items[$idx].Visibility = $visibility }
    foreach ($name in @('TechnicalPanel','BackupPanel','ArchivePanel','RepairButton','UndoButton','AdvancedProbePanel','AdvancedProbeNote')) {
        $Ctrl.Controls[$name].Visibility = $visibility
    }
    $Ctrl.Controls['SimpleHint'].Visibility = if ($Simple) { 'Visible' } else { 'Collapsed' }
    $Ctrl.Controls['ModeButton'].Content = if ($Simple) { 'Все функции' } else { 'Простой режим' }
    $Ctrl.Simple = $Simple
}

function Save-GuiPreference {
    param($Ctrl)
    try {
        $path = Join-Path (Get-GuiUserFolder $Ctrl.Context) 'view.json'
        $json = @{ Dark=$Ctrl.Dark; Simple=$Ctrl.Simple } | ConvertTo-Json -Compress
        Write-NetFixBytes $path ([Text.Encoding]::UTF8.GetBytes($json))
    } catch { Append-GuiLogLine $Ctrl '[WARN] Не удалось сохранить тему и режим окна. Выбор действует до закрытия.' }
}

function Initialize-GuiPreference {
    param($Ctrl)
    $dark = $false
    $simple = $false
    try {
        $path = Join-Path (Get-GuiUserFolder $Ctrl.Context) 'view.json'
        Assert-PlainPath $path
        if ([IO.File]::Exists($path) -and (Get-Item -LiteralPath $path).Length -lt 1KB) {
            $prefs = [IO.File]::ReadAllText($path) | ConvertFrom-Json -ErrorAction Stop
            if ($prefs.Dark -is [bool] -and $prefs.Simple -is [bool]) {
                $dark = $prefs.Dark
                $simple = $prefs.Simple
            }
        }
    } catch { Append-GuiLogLine $Ctrl '[WARN] Не удалось прочитать параметры окна. Выбран стандартный вид.' }
    Show-GuiTheme $Ctrl $dark
    Show-GuiLayout $Ctrl $simple
}

function Show-GuiFromTray {
    param($Ctrl)
    if ($Ctrl.Closed) { return }
    $Ctrl.Window.Show()
    $Ctrl.Window.WindowState = $Ctrl.WindowState
    if (-not $Ctrl.Context.IsSandbox) { [void]$Ctrl.Window.Activate() }
    if ($Ctrl.Tray) { $Ctrl.Tray.Visible = $false }
}

function Hide-GuiToTray {
    param($Ctrl)
    if ($Ctrl.IsBusy -or $Ctrl.RecoveryToken -or $Ctrl.Closed) { return }
    try {
        if (-not $Ctrl.Tray) {
            $icon = [Windows.Forms.NotifyIcon]::new()
            $Ctrl.Tray = $icon
            $icon.Tag = $Ctrl
            $icon.Icon = [Drawing.SystemIcons]::Application
            $icon.Add_MouseClick({
                param($trayIcon, $click)
                if ($click.Button -eq 'Left') { Show-GuiFromTray $trayIcon.Tag }
            })
            $menu = [Windows.Forms.ContextMenuStrip]::new()
            $icon.ContextMenuStrip = $menu
            $open = $menu.Items.Add('Открыть NetFix')
            $open.Tag = $Ctrl
            $open.Add_Click({ Show-GuiFromTray $this.Tag })
            $exitItem = $menu.Items.Add('Выйти из NetFix')
            $exitItem.Tag = $Ctrl
            $exitItem.Add_Click({ Show-GuiFromTray $this.Tag; $this.Tag.Window.Close() })
        }
        $Ctrl.WindowState = $Ctrl.Window.WindowState
        $Ctrl.Tray.Text = ('NetFix • ' + $Ctrl.Controls['StatusBadgeText'].Text) -replace '^(.{60}).{4,}$', '$1…'
        if (-not $Ctrl.Context.IsSandbox) { $Ctrl.Tray.Visible = $true }
        $Ctrl.Window.Hide()
    } catch {
        if (-not $Ctrl.Window.IsVisible) { $Ctrl.Window.Show() }
        $Ctrl.Controls['OperationStatusText'].Text = 'Не удалось свернуть окно в область уведомлений.'
        Append-GuiLogLine $Ctrl "[WARN] $($_.Exception.Message)"
    }
}

function Get-GuiServiceStamp {
    param($Context)
    # Не запускаем WMI, сетевые пробы или чтение всех профилей по таймеру.
    if ($Context.IsSandbox) {
        $svc = Read-Svc -Name $Context.ServiceName -Context $Context
        $state = if ($svc) { $svc.Status } else { 'Absent' }
    } else {
        $svc = Get-Service -Name $Context.ServiceName -ErrorAction SilentlyContinue
        try {
            $state = if ($svc) { [string]$svc.Status }
                elseif (Test-Path -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\' + $Context.ServiceName)) { 'Unknown' }
                else { 'Absent' }
        } finally { if ($svc) { $svc.Dispose() } }
    }
    $modified = [IO.File]::GetLastWriteTimeUtc($Context.StatePath).Ticks
    return "$state/$modified"
}

function Test-GuiLiveStatus {
    param($Ctrl)
    if ($Ctrl.IsBusy -or $Ctrl.Closed -or $Ctrl.CheckingStatus) { return }
    $Ctrl.CheckingStatus = $true
    try {
        $stamp = Get-GuiServiceStamp $Ctrl.Context
        if ($stamp -cne $Ctrl.ServiceStamp) {
            $Ctrl.ServiceStamp = $stamp
            Refresh-GuiStatus $Ctrl
            if ($Ctrl.Tray -and $Ctrl.Tray.Visible) {
                $Ctrl.Tray.Text = ('NetFix • ' + $Ctrl.Controls['StatusBadgeText'].Text) -replace '^(.{60}).{4,}$', '$1…'
                if ($Ctrl.RecoveryToken) { Show-GuiFromTray $Ctrl }
            }
        }
        $Ctrl.Controls['LiveText'].Text = if ($Ctrl.LastStatus.Error -or $stamp.StartsWith('Unknown/')) { 'Статус не подтверждён' }
            else { 'Служба проверена в ' + (Get-Date -Format 'HH:mm:ss') }
    } catch {
        $Ctrl.ServiceStamp = ''
        $Ctrl.Controls['LiveText'].Text = 'Статус не подтверждён'
    } finally { $Ctrl.CheckingStatus = $false }
}

function Show-GuiTheme {
    param($Ctrl, [bool]$Dark)
    $palette = [ordered]@{
        CanvasBrush = @('#F1F5FA','#101723')
        CardBrush = @('#FFFFFF','#182333')
        InkBrush = @('#13263B','#F2F6FB')
        MutedBrush = @('#41566E','#C0D0E2')
        SoftBrush = @('#52677B','#A9BDD2')
        QuietBrush = @('#33475B','#D2DDEB')
        RuleBrush = @('#DEE6EF','#2F4055')
        StrokeBrush = @('#C5D2E0','#475D76')
        InsetBrush = @('#F6F9FC','#1E2C40')
        TrackBrush = @('#849AB0','#6C849E')
        TintBrush = @('#E9F1FF','#142F50')
        TintBorderBrush = @('#C5D8F3','#31567F')
        LinkBrush = @('#174DB4','#99C8FF')
        InfoBrush = @('#164683','#A4D1FF')
        DeepInfoBrush = @('#183D73','#BDDEFF')
        GoodTintBrush = @('#DCF6EB','#123F36')
        GoodBrush = @('#075B43','#93F0CF')
        GoodLineBrush = @('#8BDCC0','#236654')
        GoodRowBrush = @('#E8F8F1','#163C34')
        CautionTintBrush = @('#FFF0CC','#4A381B')
        CautionBrush = @('#864400','#FFDA96')
        CautionLineBrush = @('#F0C269','#795A2C')
        WarningBrush = @('#974B06','#FFD18A')
        FaultTintBrush = @('#FFE4E4','#512832')
        FaultBrush = @('#9A2633','#FFB4BB')
        FaultLineBrush = @('#F1A5AD','#884650')
        FaultRowBrush = @('#FFF0F1','#49252D')
    }
    foreach ($key in $palette.Keys) {
        $brush = [Windows.Media.SolidColorBrush]::new([Windows.Media.ColorConverter]::ConvertFromString($palette[$key][[int]$Dark]))
        $brush.Freeze()
        $Ctrl.Window.Resources[$key] = $brush
    }
    $Ctrl.Dark = $Dark
    $Ctrl.Controls['ThemeButton'].Content = if ($Dark) { 'Светлая тема' } else { 'Тёмная тема' }
}

function New-NetFixGuiWindow {
    [CmdletBinding()]
    param([psobject]$Context = $null)

    Ensure-GuiDependencies
    $ctx = Resolve-NetFixContext $Context

    Add-Type -AssemblyName PresentationFramework
    Add-Type -AssemblyName PresentationCore
    Add-Type -AssemblyName WindowsBase
    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing

    $xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="NetFix FriendPack — Панель управления, диагностики и обновлений"
        Width="1180" Height="780" MinWidth="1000" MinHeight="680"
        WindowStartupLocation="CenterScreen"
        Background="{DynamicResource CanvasBrush}" Foreground="{DynamicResource InkBrush}"
        FontFamily="Segoe UI" FontSize="13"
        UseLayoutRounding="True" SnapsToDevicePixels="True"
        TextOptions.TextFormattingMode="Display">
    <Window.Resources>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
        </Style>
        <Style TargetType="TextBox">
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
            <Setter Property="CaretBrush" Value="{DynamicResource InkBrush}"/>
            <Setter Property="Background" Value="{DynamicResource CardBrush}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource StrokeBrush}"/>
        </Style>
        <Style TargetType="ComboBox">
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
            <Setter Property="Background" Value="{DynamicResource InsetBrush}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource StrokeBrush}"/>
            <Setter Property="MinHeight" Value="28"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <Border x:Name="Frame" Background="{TemplateBinding Background}" CornerRadius="4" BorderThickness="1" BorderBrush="{TemplateBinding BorderBrush}">
                                <DockPanel Margin="7,3">
                                    <Path DockPanel.Dock="Right" Data="M 0,0 L 4,4 8,0" Stroke="{TemplateBinding Foreground}" StrokeThickness="1.5" VerticalAlignment="Center" Margin="6,0,2,0"/>
                                    <ContentPresenter VerticalAlignment="Center" Content="{TemplateBinding SelectionBoxItem}" ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}" ContentTemplateSelector="{TemplateBinding ItemTemplateSelector}" ClipToBounds="True"/>
                                </DockPanel>
                            </Border>
                            <ToggleButton Focusable="False" ClickMode="Press" IsChecked="{Binding IsDropDownOpen, RelativeSource={RelativeSource TemplatedParent}, Mode=TwoWay}">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton"><Border Background="Transparent"/></ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <Popup x:Name="PART_Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False">
                                <Border Background="{DynamicResource CardBrush}" BorderBrush="{DynamicResource StrokeBrush}" BorderThickness="1" MinWidth="{TemplateBinding ActualWidth}" MaxHeight="{TemplateBinding MaxDropDownHeight}">
                                    <ScrollViewer CanContentScroll="True" VerticalScrollBarVisibility="Auto"><ItemsPresenter KeyboardNavigation.DirectionalNavigation="Contained"/></ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsKeyboardFocusWithin" Value="True"><Setter TargetName="Frame" Property="BorderBrush" Value="{DynamicResource LinkBrush}"/></Trigger>
                            <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Frame" Property="BorderBrush" Value="{DynamicResource LinkBrush}"/></Trigger>
                            <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Frame" Property="Opacity" Value="0.55"/></Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
            <Setter Property="Padding" Value="8,5"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="Row" Background="{DynamicResource CardBrush}" Padding="{TemplateBinding Padding}"><ContentPresenter/></Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsSelected" Value="True"><Setter TargetName="Row" Property="Background" Value="{DynamicResource TintBrush}"/></Trigger>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="Row" Property="Background" Value="#2158CB"/>
                                <Setter Property="Foreground" Value="White"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="ListBox">
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
            <Setter Property="Background" Value="{DynamicResource CardBrush}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource StrokeBrush}"/>
        </Style>
        <Style TargetType="ListBoxItem">
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
            <Setter Property="Padding" Value="7,4"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ListBoxItem">
                        <Border x:Name="Row" Background="Transparent" Padding="{TemplateBinding Padding}">
                            <ContentPresenter VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Row" Property="Background" Value="{DynamicResource TintBrush}"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Row" Property="Background" Value="#2158CB"/>
                                <Setter Property="Foreground" Value="White"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="DataGridColumnHeader">
            <Setter Property="Background" Value="{DynamicResource InsetBrush}"/>
            <Setter Property="Foreground" Value="{DynamicResource MutedBrush}"/>
            <Setter Property="Padding" Value="6,5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
        </Style>
        <Style TargetType="TabItem">
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
            <Setter Property="Background" Value="{DynamicResource InsetBrush}"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TabItem">
                        <Border x:Name="Tab" CornerRadius="5" Margin="2,2,2,5" Padding="12,6" Background="{TemplateBinding Background}">
                            <TextBlock x:Name="Caption" Text="{TemplateBinding Header}" Foreground="{DynamicResource QuietBrush}" HorizontalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Tab" Property="Background" Value="{DynamicResource TintBrush}"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Tab" Property="Background" Value="#2158CB"/>
                                <Setter TargetName="Caption" Property="Foreground" Value="White"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="Button" x:Key="ModernButton">
            <Setter Property="Background" Value="{DynamicResource CardBrush}"/>
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource StrokeBrush}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Padding" Value="12,6"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="Bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                                BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.88"/>
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#4779CA"/>
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="Bd" Property="BorderBrush" Value="#4779CA"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.74"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="Bd" Property="Opacity" Value="0.48"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="Button" x:Key="PrimaryButton" BasedOn="{StaticResource ModernButton}">
            <Setter Property="Background" Value="#2158CB"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderBrush" Value="#204CA9"/>
        </Style>
        <Style TargetType="Button" x:Key="SuccessButton" BasedOn="{StaticResource ModernButton}">
            <Setter Property="Background" Value="#067459"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderBrush" Value="#15803D"/>
        </Style>
        <Style TargetType="Button" x:Key="DangerButton" BasedOn="{StaticResource ModernButton}">
            <Setter Property="Background" Value="#BD3042"/>
            <Setter Property="Foreground" Value="White"/>
            <Setter Property="BorderBrush" Value="#B91C1C"/>
        </Style>
        <Style TargetType="Border" x:Key="CardStyle">
            <Setter Property="Background" Value="{DynamicResource CardBrush}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource RuleBrush}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="8"/>
            <Setter Property="Padding" Value="14"/>
            <Setter Property="Margin" Value="0,0,0,10"/>
        </Style>
        <Style TargetType="DataGrid">
            <Setter Property="Foreground" Value="{DynamicResource InkBrush}"/>
            <Setter Property="MinRowHeight" Value="24"/>
            <Setter Property="Background" Value="{DynamicResource CardBrush}"/>
            <Setter Property="BorderBrush" Value="{DynamicResource StrokeBrush}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="RowBackground" Value="{DynamicResource CardBrush}"/>
            <Setter Property="AlternatingRowBackground" Value="{DynamicResource InsetBrush}"/>
            <Setter Property="GridLinesVisibility" Value="Horizontal"/>
            <Setter Property="HorizontalGridLinesBrush" Value="{DynamicResource RuleBrush}"/>
            <Setter Property="HeadersVisibility" Value="Column"/>
            <Setter Property="RowHeaderWidth" Value="0"/>
            <Setter Property="AutoGenerateColumns" Value="False"/>
            <Setter Property="IsReadOnly" Value="True"/>
            <Setter Property="CanUserSortColumns" Value="True"/>
            <Setter Property="SelectionMode" Value="Single"/>
        </Style>
    </Window.Resources>

    <!-- При крупном масштабе шапка и вкладки могут занять всю высоту окна. -->
    <ScrollViewer Margin="10,6" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto">
    <Grid MinWidth="600" MinHeight="400"
          Width="{Binding ViewportWidth, RelativeSource={RelativeSource AncestorType=ScrollViewer}}"
          Height="{Binding ViewportHeight, RelativeSource={RelativeSource AncestorType=ScrollViewer}}">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <!-- Header -->
        <Border Grid.Row="0" Background="{DynamicResource CardBrush}" BorderBrush="{DynamicResource RuleBrush}" BorderThickness="1" CornerRadius="8" Padding="14,6" Margin="0,0,0,8">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="1.1*" MaxWidth="488"/>
                </Grid.ColumnDefinitions>
                <StackPanel Grid.Column="0" Orientation="Vertical">
                    <WrapPanel VerticalAlignment="Center">
                        <StackPanel Orientation="Horizontal">
                            <StackPanel.Style>
                                <Style TargetType="StackPanel">
                                    <Style.Triggers>
                                        <DataTrigger Binding="{Binding ComputedVerticalScrollBarVisibility, RelativeSource={RelativeSource AncestorType=ScrollViewer}}" Value="Visible">
                                            <Setter Property="Visibility" Value="Collapsed"/>
                                        </DataTrigger>
                                    </Style.Triggers>
                                </Style>
                            </StackPanel.Style>
                            <Border Background="#2158CB" CornerRadius="7" Width="30" Height="30" Margin="0,0,9,0">
                                <Path Data="M 0,13 L 0,2 14,14 14,3 M 0,13 L 3,13 M 11,3 L 14,3" HorizontalAlignment="Center" VerticalAlignment="Center" Stroke="White" StrokeThickness="2.6" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
                            </Border>
                            <TextBlock VerticalAlignment="Center" Text="NetFix FriendPack" FontSize="20" FontWeight="Bold" Foreground="{DynamicResource InkBrush}"/>
                        </StackPanel>
                        <Border Background="{DynamicResource TintBrush}" BorderBrush="{DynamicResource TintBorderBrush}" BorderThickness="1" CornerRadius="5" Padding="7,2" Margin="10,0,0,0" VerticalAlignment="Center">
                            <TextBlock x:Name="AppVersionText" Text="NetFix FriendPack" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource LinkBrush}"/>
                        </Border>
                        <Border x:Name="StatusBadgeBorder" Background="{DynamicResource RuleBrush}" BorderBrush="{DynamicResource StrokeBrush}" BorderThickness="1" CornerRadius="5" Padding="8,2" Margin="8,0,0,0" VerticalAlignment="Center">
                            <TextBlock x:Name="StatusBadgeText" Text="Загрузка..." FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource QuietBrush}"/>
                        </Border>
                    </WrapPanel>
                    <TextBlock x:Name="LiveText" TextTrimming="CharacterEllipsis" ToolTip="{Binding Text, RelativeSource={RelativeSource Self}}" Text="Контроль состояния службы" Foreground="{DynamicResource SoftBrush}" FontSize="12" Margin="40,2,0,0"/>
                </StackPanel>
                <WrapPanel Grid.Column="1" HorizontalAlignment="Right" VerticalAlignment="Center">
                    <Button x:Name="ModeButton" Style="{StaticResource ModernButton}" Padding="9,5" Margin="0,2,6,2"/>
                    <Button x:Name="ThemeButton" Style="{StaticResource ModernButton}" Padding="9,5" Margin="0,2,6,2"/>
                    <Button x:Name="TrayButton" Content="В трей" ToolTip="Нажмите на значок NetFix в области уведомлений, чтобы вернуть окно" Style="{StaticResource ModernButton}" Padding="9,5" Margin="0,2,6,2"/>
                    <Border x:Name="PrivilegeBadgeBorder" Background="{DynamicResource CautionTintBrush}" BorderBrush="{DynamicResource CautionLineBrush}" BorderThickness="1" CornerRadius="5" Padding="9,4" Margin="0,0,8,0" VerticalAlignment="Center">
                        <TextBlock x:Name="PrivilegeBadgeText" Text="Пользователь" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource CautionBrush}"/>
                    </Border>
                    <Button x:Name="ElevateButton" Content="Повысить права" ToolTip="Перезапустить от имени администратора" Style="{StaticResource ModernButton}" Padding="9,5" Margin="0,2"/>
                </WrapPanel>
            </Grid>
        </Border>

        <!-- Proxy Status Banner -->
        <Border Grid.Row="1" Background="{DynamicResource TintBrush}" BorderBrush="{DynamicResource TintBorderBrush}" BorderThickness="1" CornerRadius="6" Padding="10,6" Margin="0,0,0,8">
            <DockPanel>
                <TextBlock DockPanel.Dock="Left" Text="Проверка сети   " FontWeight="SemiBold" Foreground="{DynamicResource InfoBrush}"/>
                <TextBlock TextWrapping="Wrap" x:Name="ProxyStatusBannerText" Text="Определение системного прокси..." Foreground="{DynamicResource DeepInfoBrush}"/>
            </DockPanel>
        </Border>

        <!-- 6 Main Tabs -->
        <TabControl Foreground="{DynamicResource InkBrush}" x:Name="MainTabs" Grid.Row="2" Background="{DynamicResource CardBrush}" BorderBrush="{DynamicResource StrokeBrush}" Padding="10">
            <!-- Tab 1: Обзор и служба -->
            <TabItem Header="Обзор и служба">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel Margin="4">
                        <Border x:Name="RecoveryPanel" Visibility="Collapsed" Background="{DynamicResource CautionTintBrush}" BorderBrush="{DynamicResource CautionLineBrush}" BorderThickness="1" CornerRadius="6" Padding="12" Margin="0,0,0,10">
                            <DockPanel>
                                <Button x:Name="RecoverNowButton" DockPanel.Dock="Right" Content="Восстановить" Style="{StaticResource ModernButton}" Margin="14,0,0,0"/>
                                <TextBlock x:Name="RecoveryMessage" TextWrapping="Wrap" Foreground="{DynamicResource CautionBrush}" VerticalAlignment="Center"/>
                            </DockPanel>
                        </Border>
                        <Border Style="{StaticResource CardStyle}">
                            <StackPanel>
                                <WrapPanel>
                                    <Button x:Name="InstallButton" Content="Установить / Обновить службу" Style="{StaticResource PrimaryButton}" Margin="0,0,8,8"/>
                                    <Button x:Name="RefreshStatusButton" Content="Обновить статус" Style="{StaticResource ModernButton}" Margin="0,0,8,8"/>
                                    <Button x:Name="StartServiceButton" Content="Запустить службу" Style="{StaticResource SuccessButton}" Margin="0,0,8,8"/>
                                    <Button x:Name="StopServiceButton" Content="Остановить службу" Style="{StaticResource ModernButton}" Margin="0,0,8,8"/>
                                    <Button x:Name="RepairButton" Content="Проверить целостность" Style="{StaticResource ModernButton}" Margin="0,0,8,8"/>
                                    <Button x:Name="UndoButton" Content="Удалить и откатить (UNDO)" Style="{StaticResource DangerButton}" Margin="0,0,8,8"/>
                                </WrapPanel>
                                <TextBlock Text="Проверить подключение и посмотреть профили можно без прав администратора. NetFix не меняет внешний IP-адрес."
                                           Foreground="{DynamicResource SoftBrush}" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0"/>
                            </StackPanel>
                        </Border>
                        <Border x:Name="SimpleHint" Style="{StaticResource CardStyle}" Background="{DynamicResource TintBrush}" BorderBrush="{DynamicResource TintBorderBrush}" Padding="18,16">
                            <StackPanel>
                                <TextBlock x:Name="SimpleTitle" FontSize="18" FontWeight="SemiBold" Foreground="{DynamicResource DeepInfoBrush}"/>
                                <TextBlock x:Name="SimpleAdvice" Margin="0,5,0,8" TextWrapping="Wrap" FontSize="14"/>
                                <TextBlock Text="Чтобы сменить профиль, найти обновления или удалить NetFix, нажмите «Все функции»." Foreground="{DynamicResource MutedBrush}" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Border>
                        <Border Style="{StaticResource CardStyle}">
                            <DockPanel>
                                <Button x:Name="QuickCheckButton" DockPanel.Dock="Left" Content="Быстрая проверка" Style="{StaticResource PrimaryButton}" Margin="0,0,14,0" VerticalAlignment="Center"/>
                                <TextBlock x:Name="QuickCheckText" Text="Покажет состояние NetFix и проверит доступ к example.com, Discord, YouTube и Steam." TextWrapping="Wrap" VerticalAlignment="Center"/>
                            </DockPanel>
                        </Border>
                        <Border x:Name="TechnicalPanel" Style="{StaticResource CardStyle}">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="190"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Grid.RowDefinitions>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                    <RowDefinition Height="Auto"/>
                                </Grid.RowDefinitions>
                                <TextBlock Grid.Row="0" Grid.Column="0" Text="Состояние службы:" FontWeight="SemiBold" Foreground="{DynamicResource MutedBrush}" Margin="0,3"/>
                                <TextBlock x:Name="OverviewServiceStatusText" Grid.Row="0" Grid.Column="1" Text="—" Margin="0,3"/>

                                <TextBlock Grid.Row="1" Grid.Column="0" Text="Активный профиль:" FontWeight="SemiBold" Foreground="{DynamicResource MutedBrush}" Margin="0,3"/>
                                <TextBlock x:Name="OverviewProfileText" Grid.Row="1" Grid.Column="1" Text="—" Margin="0,3"/>

                                <TextBlock Grid.Row="2" Grid.Column="0" Text="Автопоиск ТСПУ:" FontWeight="SemiBold" Foreground="{DynamicResource MutedBrush}" Margin="0,3"/>
                                <TextBlock x:Name="OverviewAutoHostlistText" Grid.Row="2" Grid.Column="1" Text="—" Margin="0,3"/>

                                <TextBlock Grid.Row="3" Grid.Column="0" Text="Шаблон Discord UDP:" FontWeight="SemiBold" Foreground="{DynamicResource MutedBrush}" Margin="0,3"/>
                                <TextBlock x:Name="OverviewDiscordText" Grid.Row="3" Grid.Column="1" Text="—" Margin="0,3"/>

                                <TextBlock Grid.Row="4" Grid.Column="0" Text="DNS браузеров (DoH):" FontWeight="SemiBold" Foreground="{DynamicResource MutedBrush}" Margin="0,3"/>
                                <TextBlock x:Name="OverviewDohText" Grid.Row="4" Grid.Column="1" Text="—" TextWrapping="Wrap" Margin="0,3"/>

                                <TextBlock Grid.Row="5" Grid.Column="0" Text="Драйвер WinDivert:" FontWeight="SemiBold" Foreground="{DynamicResource MutedBrush}" Margin="0,3"/>
                                <TextBlock x:Name="OverviewWinDivertText" Grid.Row="5" Grid.Column="1" Text="—" TextWrapping="Wrap" Margin="0,3"/>

                                <TextBlock Grid.Row="6" Grid.Column="0" Text="Системный прокси:" FontWeight="SemiBold" Foreground="{DynamicResource MutedBrush}" Margin="0,3"/>
                                <TextBlock x:Name="OverviewProxyText" Grid.Row="6" Grid.Column="1" Text="—" TextWrapping="Wrap" Margin="0,3"/>

                                <TextBlock Grid.Row="7" Grid.Column="0" Text="Каталог выполнения:" FontWeight="SemiBold" Foreground="{DynamicResource MutedBrush}" Margin="0,3"/>
                                <TextBlock x:Name="OverviewRunDirText" Grid.Row="7" Grid.Column="1" Text="—" TextWrapping="Wrap" Margin="0,3"/>
                            </Grid>
                        </Border>

                        <Border x:Name="BackupPanel" Style="{StaticResource CardStyle}">
                            <StackPanel>
                                <TextBlock Text="Резервная копия настроек" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,8"/>
                                <WrapPanel>
                                    <Button x:Name="BackupButton" Content="Сохранить копию…" Style="{StaticResource ModernButton}" Margin="0,0,8,6"/>
                                    <Button x:Name="ImportSettingsButton" Content="Восстановить из ZIP…" Style="{StaticResource ModernButton}" Margin="0,0,8,6"/>
                                </WrapPanel>
                                <TextBlock x:Name="SettingsFeedbackText" Text="Личный ZIP содержит списки, профиль, шаблон Discord и параметры автообучения и обновлений. Не пересылайте его." TextWrapping="Wrap" Foreground="{DynamicResource MutedBrush}"/>
                            </StackPanel>
                        </Border>
                        <Border x:Name="ArchivePanel" Style="{StaticResource CardStyle}">
                            <StackPanel>
                                <TextBlock Text="Старые копии движка" FontSize="15" FontWeight="SemiBold" Margin="0,0,0,8"/>
                                <WrapPanel>
                                    <Button x:Name="ListArchivesButton" Content="Обновить список" Style="{StaticResource ModernButton}" Margin="0,0,8,6"/>
                                    <ComboBox x:Name="ArchiveSelector" DisplayMemberPath="Display" Width="475" Margin="0,0,8,6" VerticalContentAlignment="Center" AutomationProperties.Name="Старая копия движка"/>
                                    <Button x:Name="RemoveArchiveButton" Content="Удалить выбранную…" Style="{StaticResource DangerButton}" Margin="0,0,8,6"/>
                                </WrapPanel>
                                <TextBlock x:Name="ArchiveStatusText" Text="Текущая установка и копии для восстановления защищены. Список обновляется по запросу." Foreground="{DynamicResource MutedBrush}" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Border>
                    </StackPanel>
                </ScrollViewer>
            </TabItem>

            <!-- Tab 2: Диагностика и сравнение -->
            <TabItem Header="Диагностика и сравнение">
                <ScrollViewer Margin="4" VerticalScrollBarVisibility="Auto">
                <Grid Height="{Binding ViewportHeight, RelativeSource={RelativeSource AncestorType=ScrollViewer}}" MinHeight="450">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>

                    <Border Grid.Row="0" Style="{StaticResource CardStyle}" Padding="12,9">
                        <StackPanel>
                            <WrapPanel x:Name="AdvancedProbePanel" Margin="0,0,0,4">
                                <StackPanel Margin="0,0,12,4">
                                    <TextBlock Text="Домен для DNS-проверки:" FontSize="11" Foreground="{DynamicResource MutedBrush}"/>
                                    <TextBox x:Name="CustomDomainTextBox" Text="www.youtube.com" Width="170" Padding="6,4"/>
                                </StackPanel>
                                <StackPanel Margin="0,0,12,4">
                                    <TextBlock Text="Свой DoH URL (необязательно):" FontSize="11" Foreground="{DynamicResource MutedBrush}"/>
                                    <TextBox x:Name="CustomDohTextBox" Text="" Width="190" Padding="6,4"/>
                                </StackPanel>
                                <StackPanel Margin="0,0,12,4">
                                    <TextBlock Text="ID предмета Steam Workshop:" FontSize="11" Foreground="{DynamicResource MutedBrush}"/>
                                    <TextBox x:Name="WorkshopIdTextBox" Text="" Width="150" Padding="6,4"/>
                                </StackPanel>
                                <CheckBox x:Name="IncludeSystemDnsCheckBox" Content="Проверить системный DNS" IsChecked="True" VerticalAlignment="Bottom" Margin="0,0,12,8"/>
                                <Button x:Name="RunBatchDiagButton" Content="Проверить всё" Style="{StaticResource PrimaryButton}" VerticalAlignment="Bottom" Margin="0,0,8,4"/>
                                <Button x:Name="CancelDiagButton" Content="Отмена" Style="{StaticResource DangerButton}" IsEnabled="False" VerticalAlignment="Bottom" Margin="0,0,0,4"/>
                            </WrapPanel>
                            <TextBlock x:Name="AdvancedProbeNote" Text="Проверка обращается к сайтам и DNS-серверам напрямую, без прокси. Часть DNS-запросов не зашифрована. Видео и звонки проверьте в самом приложении."
                                       Foreground="{DynamicResource MutedBrush}" FontSize="12" TextWrapping="Wrap"/>
                            <TextBlock x:Name="DiagnosticsSummaryText" Text="Для первого замера нажмите «Быстрая проверка» на вкладке обзора."
                                       Foreground="{DynamicResource MutedBrush}" FontSize="12" TextWrapping="Wrap"/>
                        </StackPanel>
                    </Border>

                    <DataGrid x:Name="DiagnosticsResultsGrid" Grid.Row="1" Margin="0,0,0,8">
                        <DataGrid.RowStyle>
                            <Style TargetType="DataGridRow">
                                <Style.Triggers>
                                    <DataTrigger Binding="{Binding Status}" Value="OK">
                                        <Setter Property="Background" Value="{DynamicResource GoodRowBrush}"/>
                                    </DataTrigger>
                                    <DataTrigger Binding="{Binding Status}" Value="FAIL">
                                        <Setter Property="Background" Value="{DynamicResource FaultRowBrush}"/>
                                    </DataTrigger>
                                </Style.Triggers>
                            </Style>
                        </DataGrid.RowStyle>
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Ресурс" Binding="{Binding Label}" Width="190"/>
                            <DataGridTextColumn Header="Категория" Binding="{Binding Category}" Width="95"/>
                            <DataGridTextColumn Header="Протокол" Binding="{Binding Transport}" Width="82"/>
                            <DataGridTextColumn Header="Статус" Binding="{Binding Status}" Width="65"/>
                            <DataGridTextColumn Header="Код" Binding="{Binding HttpCode}" Width="55"/>
                            <DataGridTextColumn Header="Задержка, мс" Binding="{Binding LatencyMs, TargetNullValue=—}" Width="106"/>
                            <DataGridTextColumn Header="Байт" Binding="{Binding BytesRead}" Width="70"/>
                            <DataGridTextColumn Header="IP" Binding="{Binding ResolvedIp}" Width="115"/>
                            <DataGridTextColumn Header="Детали" Binding="{Binding Note}" Width="*"/>
                        </DataGrid.Columns>
                    </DataGrid>

                    <Border Grid.Row="2" Background="{DynamicResource InsetBrush}" BorderBrush="{DynamicResource RuleBrush}" BorderThickness="1" CornerRadius="6" Padding="8" Margin="0,0,0,8">
                        <StackPanel>
                            <WrapPanel Margin="0,0,0,4">
                                <TextBlock Text="Снимок A:" VerticalAlignment="Center" Margin="0,0,6,0" FontWeight="SemiBold"/>
                                <ComboBox x:Name="SnapshotASelector" DisplayMemberPath="DisplayText" Width="260" Margin="0,0,10,0"/>
                                <TextBlock Text="Снимок B:" VerticalAlignment="Center" Margin="0,0,6,0" FontWeight="SemiBold"/>
                                <ComboBox x:Name="SnapshotBSelector" DisplayMemberPath="DisplayText" Width="260" Margin="0,0,10,0"/>
                                <Button x:Name="CompareSnapshotsButton" Content="Сравнить" Style="{StaticResource PrimaryButton}" Margin="0,0,8,0"/>
                                <Button x:Name="ExportTxtButton" Content="Экспорт .txt" Style="{StaticResource ModernButton}" Margin="0,0,6,0"/>
                                <Button x:Name="ExportCsvButton" Content="Экспорт .csv" Style="{StaticResource ModernButton}" Margin="0,0,6,0"/>
                                <Button x:Name="ExportJsonButton" Content="Экспорт .json" Style="{StaticResource ModernButton}" Margin="0,0,6,0"/>
                                <Button x:Name="CopySummaryButton" Content="Копировать" Style="{StaticResource ModernButton}" Margin="0,0,6,0"/>
                                <Button x:Name="ShareSummaryButton" Content="Сводка без адресов" ToolTip="Скопировать только количество проверок и их результаты" Style="{StaticResource ModernButton}"/>
                            </WrapPanel>
                            <WrapPanel Margin="0,3,0,4">
                                <CheckBox x:Name="KeepHistoryCheckBox" Content="Запоминать замеры на этом ПК" VerticalAlignment="Center" ToolTip="Будут сохранены домены и результаты последних 20 замеров. Снятие флажка удалит файл истории."/>
                                <Button x:Name="ClearHistoryButton" Content="Очистить историю" Style="{StaticResource ModernButton}" Padding="8,3" Margin="12,0"/>
                                <TextBlock x:Name="HistoryStatusText" Foreground="{DynamicResource MutedBrush}" VerticalAlignment="Center"/>
                            </WrapPanel>
                            <TextBlock x:Name="ComparisonSummaryText" TextWrapping="Wrap" Text="Снимки сохраняются автоматически после каждого замера в рамках сеанса." Foreground="{DynamicResource MutedBrush}" FontSize="12"/>
                        </StackPanel>
                    </Border>

                    <DataGrid x:Name="ComparisonGrid" Grid.Row="3">
                        <DataGrid.RowStyle>
                            <Style TargetType="DataGridRow">
                                <Style.Triggers>
                                    <DataTrigger Binding="{Binding Verdict}" Value="Восстановление">
                                        <Setter Property="Background" Value="{DynamicResource GoodTintBrush}"/>
                                    </DataTrigger>
                                    <DataTrigger Binding="{Binding Verdict}" Value="Улучшение">
                                        <Setter Property="Background" Value="{DynamicResource GoodTintBrush}"/>
                                    </DataTrigger>
                                    <DataTrigger Binding="{Binding Verdict}" Value="Ухудшение">
                                        <Setter Property="Background" Value="{DynamicResource CautionTintBrush}"/>
                                    </DataTrigger>
                                    <DataTrigger Binding="{Binding Verdict}" Value="Отказ">
                                        <Setter Property="Background" Value="{DynamicResource FaultTintBrush}"/>
                                    </DataTrigger>
                                </Style.Triggers>
                            </Style>
                        </DataGrid.RowStyle>
                        <DataGrid.Columns>
                            <DataGridTextColumn Header="Ресурс" Binding="{Binding Label}" Width="180"/>
                            <DataGridTextColumn Header="Категория" Binding="{Binding Category}" Width="90"/>
                            <DataGridTextColumn Header="Протокол" Binding="{Binding Transport}" Width="82"/>
                            <DataGridTextColumn Header="До" Binding="{Binding BeforeStatus}" Width="60"/>
                            <DataGridTextColumn Header="После" Binding="{Binding AfterStatus}" Width="60"/>
                            <DataGridTextColumn Header="До, мс" Binding="{Binding BeforeMs, TargetNullValue=—}" Width="70"/>
                            <DataGridTextColumn Header="После, мс" Binding="{Binding AfterMs, TargetNullValue=—}" Width="75"/>
                            <DataGridTextColumn Header="Δ мс" Binding="{Binding DeltaMs, TargetNullValue=—}" Width="70"/>
                            <DataGridTextColumn Header="До, Б" Binding="{Binding BeforeBytes}" Width="70"/>
                            <DataGridTextColumn Header="После, Б" Binding="{Binding AfterBytes}" Width="75"/>
                            <DataGridTextColumn Header="Вердикт" Binding="{Binding Verdict}" Width="*"/>
                        </DataGrid.Columns>
                    </DataGrid>
                </Grid>
                </ScrollViewer>
            </TabItem>

            <!-- Tab 3: Профили и списки -->
            <TabItem Header="Профили и списки">
                <Grid Margin="4">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="370"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>

                    <!-- Left: Profiles & Trial Switch -->
                    <ScrollViewer Margin="0,0,10,0" VerticalScrollBarVisibility="Auto">
                    <Border Margin="0" Height="{Binding ViewportHeight, RelativeSource={RelativeSource AncestorType=ScrollViewer}}">
                        <Border.Style>
                            <Style TargetType="Border" BasedOn="{StaticResource CardStyle}">
                                <Setter Property="MinHeight" Value="518"/>
                                <Style.Triggers>
                                    <DataTrigger Binding="{Binding IsExpanded, ElementName=ProfileDetails}" Value="True">
                                        <Setter Property="MinHeight" Value="610"/>
                                    </DataTrigger>
                                </Style.Triggers>
                            </Style>
                        </Border.Style>
                        <Grid>
                            <Grid.RowDefinitions>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="*"/>
                                <RowDefinition Height="Auto"/>
                                <RowDefinition Height="Auto"/>
                            </Grid.RowDefinitions>
                            <StackPanel Grid.Row="0">
                                <DockPanel LastChildFill="True" Margin="0,0,0,5">
                                    <Button x:Name="RecommendProfileButton" DockPanel.Dock="Right" Style="{StaticResource ModernButton}"
                                            ToolTip="Выделить рекомендованный профиль в списке. Подключение пока не изменится."/>
                                    <TextBlock x:Name="ProfilesTitle" Text="Профили" FontWeight="SemiBold" FontSize="14" VerticalAlignment="Center"/>
                                </DockPanel>
                                <TextBlock x:Name="RecommendationText" TextWrapping="Wrap" Foreground="{DynamicResource QuietBrush}" Margin="0,0,0,6"/>
                            </StackPanel>
                            <TextBlock x:Name="TcpTimestampsWarningText" Grid.Row="1" Text="" FontSize="11" TextWrapping="Wrap" Margin="0,0,0,6"/>
                            <ListBox x:Name="ProfilesListBox" Grid.Row="2" DisplayMemberPath="DisplayText" Margin="0,0,0,8"/>

                            <StackPanel Grid.Row="3" Margin="0,0,0,8">
                                <TextBlock Text="Цель пробного замера (До / После):" FontSize="11" Foreground="{DynamicResource MutedBrush}"/>
                                <ComboBox x:Name="TrialGoalCombo" Margin="0,2,0,4"/>
                                <TextBox x:Name="TrialCustomUriTextBox" Text="https://www.youtube.com/" Padding="5,3" Margin="0,0,0,6"/>
                                <WrapPanel>
                                    <Button x:Name="TrialSwitchButton" Content="Пробное переключение" Style="{StaticResource PrimaryButton}" Margin="0,0,6,6"/>
                                    <Button x:Name="QuickSwitchButton" Content="Сразу" ToolTip="Переключить профиль без пробного замера" Style="{StaticResource ModernButton}" Margin="0,0,0,6"/>
                                </WrapPanel>
                                <WrapPanel>
                                    <Button x:Name="ConfirmTrialProfileButton" Content="Оставить профиль" Style="{StaticResource SuccessButton}" IsEnabled="False" Margin="0,0,6,4"/>
                                    <Button x:Name="RollbackTrialProfileButton" Content="Откатить" Style="{StaticResource DangerButton}" IsEnabled="False" Margin="0,0,0,4"/>
                                </WrapPanel>
                                <ScrollViewer MaxHeight="62" VerticalScrollBarVisibility="Auto">
                                    <TextBlock x:Name="TrialStatusText" Text="" FontSize="12" TextWrapping="Wrap" Foreground="{DynamicResource QuietBrush}"/>
                                </ScrollViewer>
                            </StackPanel>

                            <Expander x:Name="ProfileDetails" Grid.Row="4" Header="Параметры профиля" Foreground="{DynamicResource MutedBrush}">
                                <TextBox x:Name="ProfileDetailsTextBox" Height="72" IsReadOnly="True" TextWrapping="Wrap"
                                     VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="11" Background="{DynamicResource InsetBrush}"/>
                            </Expander>
                        </Grid>
                    </Border>

                    </ScrollViewer>

                    <!-- Right: Autohostlist, User Lists & Discord UDP -->
                    <ScrollViewer Grid.Column="1" VerticalScrollBarVisibility="Auto">
                        <StackPanel>
                            <Border Style="{StaticResource CardStyle}">
                                <StackPanel>
                                    <WrapPanel>
                                        <TextBlock Text="Мои сайты" FontWeight="SemiBold" FontSize="14" VerticalAlignment="Center" Margin="0,0,12,6"/>
                                        <Button x:Name="WebListsButton" Style="{StaticResource ModernButton}" Margin="0,0,0,6"/>
                                    </WrapPanel>
                                    <TextBlock x:Name="WebListsText" TextWrapping="Wrap" Foreground="{DynamicResource QuietBrush}" Margin="0,0,0,8"/>
                                    <DockPanel x:Name="AddSiteRow">
                                        <Button x:Name="AddToGeneralButton" Content="В общий список" DockPanel.Dock="Right" Style="{StaticResource PrimaryButton}" Margin="6,0,0,0"/>
                                        <TextBox x:Name="AddToGeneralDomainTextBox" Padding="5,4" ToolTip="Например, example.org. Без https:// и пути."/>
                                    </DockPanel>
                                    <TextBlock x:Name="AddSiteFeedbackText" TextWrapping="Wrap" Foreground="{DynamicResource QuietBrush}" Margin="0,4,0,0"/>
                                </StackPanel>
                            </Border>
                            <Border Style="{StaticResource CardStyle}">
                                <StackPanel>
                            <TextBlock Text="Редактор списков доменов и IP" FontWeight="SemiBold" FontSize="14" Margin="0,0,0,6"/>
                            <ComboBox x:Name="UserListSelectorCombo" DisplayMemberPath="Label" HorizontalAlignment="Stretch"/>
                            <WrapPanel Margin="0,6,0,6">
                                <Button x:Name="SaveUserListButton" Content="Сохранить список" Style="{StaticResource PrimaryButton}" Margin="0,0,6,0"/>
                                <Button x:Name="ReloadListButton" Content="Перечитать" Style="{StaticResource ModernButton}"/>
                            </WrapPanel>
                                    <TextBlock x:Name="ListOverlapWarningText" Text="" FontSize="11" Foreground="{DynamicResource WarningBrush}" TextWrapping="Wrap" Margin="0,0,0,4"/>
                                    <TextBox x:Name="UserListEditorTextBox" Height="115" AcceptsReturn="True" VerticalScrollBarVisibility="Auto"
                                             FontFamily="Consolas" FontSize="12"/>
                                </StackPanel>
                            </Border>
                            <Border Style="{StaticResource CardStyle}">
                                <StackPanel>
                                    <WrapPanel>
                                        <TextBlock x:Name="AutoHostlistStatusText" Text="Автообучение" FontWeight="SemiBold" FontSize="14" VerticalAlignment="Center" TextWrapping="Wrap" Margin="0,0,12,6"/>
                                        <Button x:Name="AutoHostlistToggleButton" Content="Автообучение" Style="{StaticResource ModernButton}" Margin="0,0,0,6"/>
                                    </WrapPanel>
                                    <ListBox x:Name="AutoHostlistListBox" Height="95" Margin="0,0,0,8"/>
                                    <WrapPanel>
                                        <Button x:Name="ClearAutoHostlistButton" Content="Очистить автосписок" Style="{StaticResource ModernButton}" Margin="0,0,8,4"/>
                                        <Button x:Name="MoveToExcludeButton" Content="Выбранный → в исключения" Style="{StaticResource ModernButton}" Margin="0,0,8,4"/>
                                    </WrapPanel>
                                </StackPanel>
                            </Border>


                            <Border Style="{StaticResource CardStyle}">
                                <StackPanel>
                                    <TextBlock Text="Шаблон голоса Discord UDP" FontWeight="SemiBold" FontSize="14" Margin="0,0,0,6"/>
                                    <WrapPanel>
                                        <ComboBox x:Name="DiscordTemplatesCombo" DisplayMemberPath="Label" Width="280" Margin="0,0,8,4"/>
                                        <Button x:Name="ApplyDiscordTemplateButton" Content="Применить шаблон Discord UDP" Style="{StaticResource PrimaryButton}" Margin="0,0,10,4"/>
                                        <TextBlock x:Name="ActiveDiscordTemplateText" Text="Активный шаблон: —" VerticalAlignment="Center" Foreground="{DynamicResource MutedBrush}"/>
                                    </WrapPanel>
                                </StackPanel>
                            </Border>
                        </StackPanel>
                    </ScrollViewer>
                </Grid>
            </TabItem>

            <!-- Tab 4: DNS браузеров (DoH) -->
            <TabItem Header="DNS браузеров (DoH)">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel Margin="4">
                        <Border Style="{StaticResource CardStyle}">
                            <StackPanel>
                                <DockPanel Margin="0,0,0,8">
                                    <TextBlock Text="Проверка доступности DoH-резолверов (напрямую мимо прокси)" FontWeight="SemiBold" FontSize="15" VerticalAlignment="Center"/>
                                    <Button x:Name="CheckDohResolversButton" Content="Проверить DoH-серверы" Style="{StaticResource PrimaryButton}" HorizontalAlignment="Right"/>
                                </DockPanel>
                                <DataGrid x:Name="DohAvailabilityGrid" Height="170">
                                    <DataGrid.Columns>
                                        <DataGridTextColumn Header="Резолвер" Binding="{Binding Label}" Width="190"/>
                                        <DataGridTextColumn Header="Протокол" Binding="{Binding Transport}" Width="82"/>
                                        <DataGridTextColumn Header="Статус" Binding="{Binding Status}" Width="65"/>
                                        <DataGridTextColumn Header="Задержка, мс" Binding="{Binding LatencyMs, TargetNullValue=—}" Width="106"/>
                                        <DataGridTextColumn Header="IP" Binding="{Binding ResolvedIp}" Width="120"/>
                                        <DataGridTextColumn Header="Примечание" Binding="{Binding Note}" Width="*"/>
                                    </DataGrid.Columns>
                                </DataGrid>
                            </StackPanel>
                        </Border>

                        <Border Style="{StaticResource CardStyle}">
                            <StackPanel>
                                <TextBlock Text="Настройка политик защищённого DNS для Google Chrome (83+) и Mozilla Firefox (124+)" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
                                <TextBlock x:Name="BrowserPoliciesText" Text="Текущие политики NetFix: —" Foreground="{DynamicResource QuietBrush}" TextWrapping="Wrap" Margin="0,0,0,10"/>
                                <WrapPanel Margin="0,0,0,10">
                                    <StackPanel Margin="0,0,14,4">
                                        <TextBlock Text="Провайдер DoH:" FontSize="11" Foreground="{DynamicResource MutedBrush}"/>
                                        <ComboBox x:Name="DohResolverCombo" DisplayMemberPath="Label" Width="280"/>
                                    </StackPanel>
                                    <StackPanel Margin="0,0,14,4">
                                        <TextBlock Text="Режим применения:" FontSize="11" Foreground="{DynamicResource MutedBrush}"/>
                                        <ComboBox x:Name="DohModeCombo" DisplayMemberPath="Label" Width="280"/>
                                    </StackPanel>
                                </WrapPanel>
                                <WrapPanel>
                                    <Button x:Name="ApplyChromeDohButton" Content="Применить для Chrome" Style="{StaticResource PrimaryButton}" Margin="0,0,8,6"/>
                                    <Button x:Name="ApplyFirefoxDohButton" Content="Применить для Firefox" Style="{StaticResource PrimaryButton}" Margin="0,0,8,6"/>
                                    <Button x:Name="UndoChromeDohButton" Content="Отменить Chrome" Style="{StaticResource ModernButton}" Margin="0,0,8,6"/>
                                    <Button x:Name="UndoFirefoxDohButton" Content="Отменить Firefox" Style="{StaticResource ModernButton}" Margin="0,0,8,6"/>
                                    <Button x:Name="UndoAllDohButton" Content="Отключить все DoH-политики NetFix" Style="{StaticResource DangerButton}" Margin="0,0,0,6"/>
                                </WrapPanel>
                                <TextBlock Text="Политика записывается только для неуправляемых домашних ПК без существующих политик браузера. После изменения полностью перезапустите браузер (проверка: chrome://policy или about:policies)."
                                           Foreground="{DynamicResource SoftBrush}" FontSize="12" TextWrapping="Wrap" Margin="0,4,0,0"/>
                            </StackPanel>
                        </Border>
                    </StackPanel>
                </ScrollViewer>
            </TabItem>

            <!-- Tab 5: Обновление и Zapret -->
            <TabItem Header="Обновление и Zapret">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel Margin="4">
                        <Border Style="{StaticResource CardStyle}">
                            <StackPanel>
                                <TextBlock Text="Обновление NetFix FriendPack с GitHub" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
                                <WrapPanel Margin="0,0,0,6">
                                    <Button x:Name="CheckNetFixUpdateButton" Content="Проверить обновление" Style="{StaticResource ModernButton}" Margin="0,0,8,4"/>
                                    <Button x:Name="UpdateNetFixButton" Content="Обновить NetFix…" Style="{StaticResource PrimaryButton}" Margin="0,0,8,4"/>
                                </WrapPanel>
                                <TextBlock x:Name="NetFixUpdateStatusText" Text="Перед установкой NetFix проверит подлинность обновления. Если проверка не пройдёт, служба продолжит работать." Foreground="{DynamicResource MutedBrush}" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Border>

                        <Border Style="{StaticResource CardStyle}">
                            <StackPanel>
                                <TextBlock Text="Загрузка оригинального релиза Flowseal (Flowseal/zapret-discord-youtube)" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
                                <WrapPanel Margin="0,0,0,6">
                                    <Button x:Name="DownloadFlowsealButton" Content="Скачать свежий Flowseal (codeload)" Style="{StaticResource ModernButton}" Margin="0,0,12,4"/>
                                    <CheckBox x:Name="AllowFlowsealAssetCheckBox" Content="Разрешить release-asset (если codeload без бинарников и есть VPN)" VerticalAlignment="Center"/>
                                </WrapPanel>
                                <TextBlock x:Name="FlowsealStatusText" Text="Готово к проверке последнего релиза Flowseal." Foreground="{DynamicResource MutedBrush}" TextWrapping="Wrap"/>
                            </StackPanel>
                        </Border>

                        <Border Style="{StaticResource CardStyle}">
                            <StackPanel>
                                <TextBlock Text="Пробный запуск другого движка zapret с возможностью отката" FontWeight="SemiBold" FontSize="15" Margin="0,0,0,8"/>
                                <TextBlock Text="Способ 1 — скачать и проверить из релиза по кнопке:" FontSize="12" Foreground="{DynamicResource MutedBrush}" Margin="0,0,0,4"/>
                                <WrapPanel Margin="0,0,0,10">
                                    <Button x:Name="DropInNetFixReleaseButton" Content="Из релиза NetFix…" Style="{StaticResource PrimaryButton}" Margin="0,0,8,4"/>
                                    <Button x:Name="DropInFlowsealReleaseButton" Content="Из релиза Flowseal…" Style="{StaticResource ModernButton}" Margin="0,0,0,4"/>
                                </WrapPanel>
                                <TextBlock Text="Способ 2 — выбрать локальную папку (или bin\) или .zip архив:" FontSize="12" Foreground="{DynamicResource MutedBrush}" Margin="0,0,0,4"/>
                                <DockPanel Margin="0,0,0,8">
                                    <Button x:Name="BrowseZapretFolderButton" Content="Выбрать папку..." Style="{StaticResource ModernButton}" DockPanel.Dock="Right" Margin="6,0,0,0"/>
                                    <Button x:Name="BrowseZapretZipButton" Content="Выбрать .zip..." Style="{StaticResource ModernButton}" DockPanel.Dock="Right" Margin="6,0,0,0"/>
                                    <TextBox x:Name="ZapretPathTextBox" Padding="6,4"/>
                                </DockPanel>
                                <WrapPanel Margin="0,0,0,8">
                                    <Button x:Name="TestAndSwitchZapretButton" Content="Проверить и запустить пробный тест" Style="{StaticResource PrimaryButton}" Margin="0,0,8,4"/>
                                    <Button x:Name="ConfirmZapretButton" Content="Оставить новый zapret" Style="{StaticResource SuccessButton}" IsEnabled="False" Margin="0,0,8,4"/>
                                    <Button x:Name="RollbackZapretButton" Content="Откатить" Style="{StaticResource DangerButton}" IsEnabled="False" Margin="0,0,0,4"/>
                                </WrapPanel>
                                <TextBlock x:Name="ZapretTrialStatusText" Text="Проверка включает валидацию подписи WinDivert64.sys, dry-run winws2.exe и пакетный замер До / После." Foreground="{DynamicResource MutedBrush}" TextWrapping="Wrap" Margin="0,0,0,8"/>
                                <DataGrid x:Name="ZapretComparisonGrid" Height="180">
                                    <DataGrid.RowStyle>
                                        <Style TargetType="DataGridRow">
                                            <Style.Triggers>
                                                <DataTrigger Binding="{Binding Verdict}" Value="Восстановление">
                                                    <Setter Property="Background" Value="{DynamicResource GoodTintBrush}"/>
                                                </DataTrigger>
                                                <DataTrigger Binding="{Binding Verdict}" Value="Улучшение">
                                                    <Setter Property="Background" Value="{DynamicResource GoodTintBrush}"/>
                                                </DataTrigger>
                                                <DataTrigger Binding="{Binding Verdict}" Value="Ухудшение">
                                                    <Setter Property="Background" Value="{DynamicResource CautionTintBrush}"/>
                                                </DataTrigger>
                                                <DataTrigger Binding="{Binding Verdict}" Value="Отказ">
                                                    <Setter Property="Background" Value="{DynamicResource FaultTintBrush}"/>
                                                </DataTrigger>
                                            </Style.Triggers>
                                        </Style>
                                    </DataGrid.RowStyle>
                                    <DataGrid.Columns>
                                        <DataGridTextColumn Header="Ресурс" Binding="{Binding Label}" Width="180"/>
                                        <DataGridTextColumn Header="До" Binding="{Binding BeforeStatus}" Width="60"/>
                                        <DataGridTextColumn Header="После" Binding="{Binding AfterStatus}" Width="60"/>
                                        <DataGridTextColumn Header="До, мс" Binding="{Binding BeforeMs, TargetNullValue=—}" Width="70"/>
                                        <DataGridTextColumn Header="После, мс" Binding="{Binding AfterMs, TargetNullValue=—}" Width="75"/>
                                        <DataGridTextColumn Header="Δ мс" Binding="{Binding DeltaMs, TargetNullValue=—}" Width="70"/>
                                        <DataGridTextColumn Header="Вердикт" Binding="{Binding Verdict}" Width="*"/>
                                    </DataGrid.Columns>
                                </DataGrid>
                            </StackPanel>
                        </Border>
                    </StackPanel>
                </ScrollViewer>
            </TabItem>

            <!-- Tab 6: Журнал -->
            <TabItem Header="Журнал">
                <Grid Margin="4">
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>
                    <WrapPanel Grid.Row="0" Margin="0,0,0,8">
                        <Button x:Name="ClearLogButton" Content="Очистить" Style="{StaticResource ModernButton}" Margin="0,0,8,0"/>
                        <Button x:Name="CopyLogButton" Content="Копировать журнал" Style="{StaticResource ModernButton}" Margin="0,0,8,0"/>
                        <Button x:Name="SaveLogButton" Content="Сохранить в файл..." Style="{StaticResource ModernButton}"/>
                    </WrapPanel>
                    <TextBox x:Name="LogTextBox" Grid.Row="1" IsReadOnly="True" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Auto"
                             TextWrapping="NoWrap" FontFamily="Consolas" FontSize="12" Background="#0C1522" Foreground="#E2EBF6" Padding="8"/>
                </Grid>
            </TabItem>
        </TabControl>

        <!-- Footer Status & Operation Lock Bar -->
        <Border Grid.Row="3" Background="{DynamicResource CardBrush}" BorderBrush="{DynamicResource RuleBrush}" BorderThickness="1" CornerRadius="6" Padding="10,6" Margin="0,8,0,0">
            <Grid>
                <Grid.ColumnDefinitions>
                    <ColumnDefinition Width="*"/>
                    <ColumnDefinition Width="180"/>
                    <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <TextBlock TextTrimming="CharacterEllipsis" ToolTip="{Binding Text, RelativeSource={RelativeSource Self}}" x:Name="OperationStatusText" Grid.Column="0" Text="Готово" VerticalAlignment="Center" Foreground="{DynamicResource QuietBrush}"/>
                <ProgressBar x:Name="OperationProgressBar" Grid.Column="1" Background="{DynamicResource RuleBrush}" BorderThickness="0" Height="6" Margin="10,0" Minimum="0" Maximum="100" Value="0" VerticalAlignment="Center"/>
                <Button x:Name="HeaderCancelButton" Grid.Column="2" Content="Отмена" Style="{StaticResource DangerButton}" Padding="10,4" IsEnabled="False"/>
            </Grid>
        </Border>
    </Grid>
    </ScrollViewer>
</Window>
'@

    $reader = [Xml.XmlReader]::Create([IO.StringReader]::new($xaml))
    try {
        $window = [Windows.Markup.XamlReader]::Load($reader)
    } finally {
        $reader.Dispose()
    }

    $controlNames = @(
        'ListArchivesButton', 'RemoveArchiveButton', 'ArchiveSelector', 'ArchiveStatusText', 'SimpleTitle', 'SimpleAdvice',
        'ThemeButton', 'ModeButton', 'TrayButton', 'LiveText', 'TechnicalPanel', 'SimpleHint', 'BackupPanel', 'ArchivePanel', 'AdvancedProbePanel', 'AdvancedProbeNote',
        'MainTabs', 'AppVersionText', 'StatusBadgeBorder', 'StatusBadgeText',
        'PrivilegeBadgeBorder', 'PrivilegeBadgeText', 'ElevateButton', 'ProxyStatusBannerText',
        'QuickCheckButton', 'QuickCheckText', 'BackupButton', 'ImportSettingsButton', 'SettingsFeedbackText',
        'RecoveryPanel', 'RecoveryMessage', 'RecoverNowButton',
        'OverviewServiceStatusText', 'OverviewProfileText', 'OverviewAutoHostlistText',
        'OverviewDiscordText', 'OverviewDohText', 'OverviewWinDivertText', 'OverviewProxyText', 'OverviewRunDirText',
        'RefreshStatusButton', 'InstallButton', 'StartServiceButton', 'StopServiceButton', 'RepairButton', 'UndoButton',
        'CustomDomainTextBox', 'CustomDohTextBox', 'WorkshopIdTextBox', 'IncludeSystemDnsCheckBox',
        'RunBatchDiagButton', 'CancelDiagButton', 'DiagnosticsSummaryText', 'DiagnosticsResultsGrid',
        'KeepHistoryCheckBox', 'ClearHistoryButton', 'HistoryStatusText',
        'SnapshotASelector', 'SnapshotBSelector', 'CompareSnapshotsButton', 'ComparisonSummaryText', 'ComparisonGrid',
        'ExportTxtButton', 'ExportCsvButton', 'ExportJsonButton', 'CopySummaryButton', 'ShareSummaryButton',
        'ProfilesTitle', 'ProfilesListBox', 'TcpTimestampsWarningText', 'ProfileDetailsTextBox',
        'RecommendationText', 'RecommendProfileButton', 'WebListsButton', 'WebListsText', 'AddSiteRow', 'AddSiteFeedbackText',
        'TrialGoalCombo', 'TrialCustomUriTextBox', 'TrialSwitchButton', 'QuickSwitchButton',
        'ConfirmTrialProfileButton', 'RollbackTrialProfileButton', 'TrialStatusText',
        'AutoHostlistStatusText', 'AutoHostlistToggleButton', 'AutoHostlistListBox',
        'ClearAutoHostlistButton', 'MoveToExcludeButton', 'AddToGeneralDomainTextBox', 'AddToGeneralButton',
        'UserListSelectorCombo', 'UserListEditorTextBox', 'SaveUserListButton', 'ReloadListButton', 'ListOverlapWarningText',
        'DiscordTemplatesCombo', 'ActiveDiscordTemplateText', 'ApplyDiscordTemplateButton',
        'CheckDohResolversButton', 'DohAvailabilityGrid', 'BrowserPoliciesText',
        'DohResolverCombo', 'DohModeCombo', 'ApplyChromeDohButton', 'ApplyFirefoxDohButton',
        'UndoChromeDohButton', 'UndoFirefoxDohButton', 'UndoAllDohButton',
        'CheckNetFixUpdateButton', 'UpdateNetFixButton', 'NetFixUpdateStatusText',
        'DownloadFlowsealButton', 'AllowFlowsealAssetCheckBox', 'FlowsealStatusText',
        'DropInNetFixReleaseButton', 'DropInFlowsealReleaseButton', 'ZapretPathTextBox',
        'BrowseZapretFolderButton', 'BrowseZapretZipButton', 'TestAndSwitchZapretButton',
        'ConfirmZapretButton', 'RollbackZapretButton', 'ZapretTrialStatusText', 'ZapretComparisonGrid',
        'LogTextBox', 'ClearLogButton', 'CopyLogButton', 'SaveLogButton',
        'OperationStatusText', 'OperationProgressBar', 'HeaderCancelButton'
    )

    $controls = @{}
    foreach ($cn in $controlNames) {
        $controls[$cn] = $window.FindName($cn)
    }

    $ctrl = [pscustomobject]@{
        Window              = $window
        Context             = $ctx
        Controls            = $controls
        IsBusy              = $false
        PendingTrialProfile = $false
        PendingZapretTrial  = $false
        ProfileTrialId      = ''
        EngineTrialId       = ''
        Handlers            = @{}
        ListDrafts          = @{}
        EditorFile          = ''
        EditorOriginal      = ''
        EditorHash          = ''
        Simple              = $false
        Dark                = $false
        Closed              = $false
        Tray                = $null
        WindowState         = 'Normal'
        ServiceStamp        = ''
        CheckingStatus      = $false
        PollAt              = [DateTime]::UtcNow.AddSeconds(5)
        LastStatus          = $null
        RecoveryToken       = ''
        HistoryId           = ''
        LastComparison      = $null
        RefreshingSnapshots = $false
        ActiveWorker        = $null
        LogQueue            = [Collections.Concurrent.ConcurrentQueue[string]]::new()
        EventQueue          = [Collections.Concurrent.ConcurrentQueue[psobject]]::new()
        LogLines            = [Collections.Generic.List[string]]::new()
        Timer               = $null
        OriginalLogSink     = $ctx.LogSink
    }

    $ctrl | Add-Member -MemberType ScriptMethod -Name 'RefreshStatus' -Value {
        Refresh-GuiStatus -Ctrl $this
    }
    $ctrl | Add-Member -MemberType ScriptMethod -Name 'Cleanup' -Value {
        if ($this.Closed) { return }
        $this.Closed = $true
        if ($this.Tray) {
            try {
                $this.Tray.Visible = $false
                if ($this.Tray.ContextMenuStrip) { $this.Tray.ContextMenuStrip.Dispose() }
            } finally { $this.Tray.Dispose(); $this.Tray = $null }
        }
        if ($this.Timer) {
            try { $this.Timer.Stop() } catch { Write-Verbose 'Не удалось остановить таймер окна.' }
        }
        Stop-GuiActiveWorker -Ctrl $this -Wait:$true
        if ($this.Context) {
            $this.Context.LogSink = $this.OriginalLogSink
        }
    }

    # На экранах с масштабированием кнопки и строка состояния должны оставаться доступными.
    $area = [Windows.SystemParameters]::WorkArea
    if ($area.Width -gt 0 -and $area.Height -gt 0) {
        $window.MinWidth = [Math]::Min($window.MinWidth, $area.Width)
        $window.MinHeight = [Math]::Min($window.MinHeight, $area.Height)
        $window.Width = [Math]::Min($window.Width, $area.Width)
        $window.Height = [Math]::Min($window.Height, $area.Height)
    }
    $window.Tag = $ctrl
    Initialize-GuiPreference $ctrl

    # Initialize static combos
    $controls['TrialGoalCombo'].DisplayMemberPath = 'Label'
    $controls['TrialGoalCombo'].ItemsSource = @(
        [pscustomobject]@{ Label = 'YouTube (https://www.youtube.com/)'; Uri = 'https://www.youtube.com/' },
        [pscustomobject]@{ Label = 'Discord (https://discord.com/)'; Uri = 'https://discord.com/' },
        [pscustomobject]@{ Label = 'Steam Workshop (steamcommunity.com)'; Uri = 'https://steamcommunity.com/workshop/' },
        [pscustomobject]@{ Label = 'Spotify (https://open.spotify.com/)'; Uri = 'https://open.spotify.com/' },
        [pscustomobject]@{ Label = 'Свой URL (укажите ниже)'; Uri = '' }
    )
    $controls['TrialGoalCombo'].SelectedIndex = 0

    $controls['UserListSelectorCombo'].ItemsSource = @(
        [pscustomobject]@{ FileName = 'list-general-user.txt'; Label = 'Общий список сайтов · list-general-user.txt'; ReadOnly = $false },
        [pscustomobject]@{ FileName = 'list-custom-user.txt'; Label = 'Дополнительный список сайтов · list-custom-user.txt'; ReadOnly = $false },
        [pscustomobject]@{ FileName = 'list-exclude-user.txt'; Label = 'list-exclude-user.txt (свои исключения)'; ReadOnly = $false },
        [pscustomobject]@{ FileName = 'ipset-exclude-user.txt'; Label = 'ipset-exclude-user.txt (свои исключения IP)'; ReadOnly = $false },
        [pscustomobject]@{ FileName = 'list-general.txt'; Label = 'list-general.txt (системный — только чтение)'; ReadOnly = $true },
        [pscustomobject]@{ FileName = 'list-google.txt'; Label = 'list-google.txt (системный — только чтение)'; ReadOnly = $true },
        [pscustomobject]@{ FileName = 'list-exclude.txt'; Label = 'list-exclude.txt (системный — только чтение)'; ReadOnly = $true },
        [pscustomobject]@{ FileName = 'ipset-all.txt'; Label = 'ipset-all.txt (системный — только чтение)'; ReadOnly = $true },
        [pscustomobject]@{ FileName = 'ipset-exclude.txt'; Label = 'ipset-exclude.txt (системный — только чтение)'; ReadOnly = $true },
        [pscustomobject]@{ FileName = 'managed-web.txt'; Label = 'managed-web.txt (VPN-Safe и Discord-LAN, чтение)'; ReadOnly = $true },
        [pscustomobject]@{ FileName = 'managed-direct.txt'; Label = 'managed-direct.txt (VPN-Safe и Discord-LAN, чтение)'; ReadOnly = $true },
        [pscustomobject]@{ FileName = 'managed-direct-ip.txt'; Label = 'managed-direct-ip.txt (VPN-Safe и Discord-LAN, чтение)'; ReadOnly = $true }
    )
    $controls['UserListSelectorCombo'].SelectedIndex = 0

    $controls['DohResolverCombo'].ItemsSource = @(
        [pscustomobject]@{ Label = 'Авто (первый рабочий резолвер)'; Url = '' },
        [pscustomobject]@{ Label = 'Google (https://dns.google/dns-query)'; Url = 'https://dns.google/dns-query' },
        [pscustomobject]@{ Label = 'Cloudflare (https://cloudflare-dns.com/dns-query)'; Url = 'https://cloudflare-dns.com/dns-query' },
        [pscustomobject]@{ Label = 'Quad9 (https://dns.quad9.net/dns-query)'; Url = 'https://dns.quad9.net/dns-query' }
    )
    $controls['DohResolverCombo'].SelectedIndex = 0

    $controls['DohModeCombo'].ItemsSource = @(
        [pscustomobject]@{ Label = 'Мягкий (automatic — рекомендуется)'; Mode = 'automatic' },
        [pscustomobject]@{ Label = 'Строгий (secure — без отката)'; Mode = 'secure' }
    )
    $controls['DohModeCombo'].SelectedIndex = 0

    # DispatcherTimer polling worker queues on UI thread
    $timer = [Windows.Threading.DispatcherTimer]::new()
    $timer.Interval = [TimeSpan]::FromMilliseconds(80)
    $timer.Tag = $ctrl
    $timer.Add_Tick({
        $c = $this.Tag
        if ($null -eq $c) { return }
        if (-not $c.Context.IsSandbox -and [DateTime]::UtcNow -ge $c.PollAt) {
            $c.PollAt = [DateTime]::UtcNow.AddSeconds(5)
            Test-GuiLiveStatus $c
        }
        $line = $null
        while ($c.LogQueue.TryDequeue([ref]$line)) {
            Append-GuiLogLine -Ctrl $c -Line $line
        }
        $ev = $null
        while ($c.EventQueue.TryDequeue([ref]$ev)) {
            $evType = [string](Get-GuiProp $ev 'Type' '')
            if ($evType -eq 'Progress') {
                $d = Get-GuiProp $ev 'Data' $null
                $msg = [string](Get-GuiProp $d 'Message' '')
                if ($c.ActiveWorker -and $c.ActiveWorker.TaskName -eq 'ApplyNetFixUpdate' -and (Get-GuiProp $d 'Stage' '') -eq 'Apply') {
                    $c.ActiveWorker.AllowCancel = $false
                    $c.Controls['HeaderCancelButton'].IsEnabled = $false
                    $c.Controls['CancelDiagButton'].IsEnabled = $false
                }
                if ($msg) {
                    $stTb = $c.Controls['OperationStatusText']
                    if ($null -ne $stTb) { $stTb.Text = $msg }
                }
                continue
            }

            $worker = $c.ActiveWorker
            if ($worker) {
                try {
                    $null = $worker.Ps.EndInvoke($worker.Ar)
                } catch {
                    $evType = 'Error'
                    $ev = [pscustomobject]@{ Message = $_.Exception.Message }
                }
                Close-GuiWorker -Worker $worker
                $c.ActiveWorker = $null
            }

            if ($evType -eq 'Completed') {
                Set-GuiBusyState -Ctrl $c -Busy $false
                if ($worker -and $worker.OnComplete) {
                    try { & $worker.OnComplete $c (Get-GuiProp $ev 'Result' $null) } catch {
                        Append-GuiLogLine -Ctrl $c -Line "[FAIL] Ошибка обработки результата: $($_.Exception.Message)"
                    }
                }
                Refresh-GuiStatus -Ctrl $c
            } elseif ($evType -eq 'Cancelled') {
                if ($worker -and $worker.TaskName -eq 'QuickCheck') { $c.Controls['QuickCheckText'].Text = 'Проверка отменена.' }
                Set-GuiBusyState -Ctrl $c -Busy $false -StatusText 'Операция отменена пользователем'
                Append-GuiLogLine -Ctrl $c -Line '[WARN] Операция отменена пользователем.'
                Refresh-GuiStatus -Ctrl $c
            } elseif ($evType -eq 'Error') {
                $errMsg = [string](Get-GuiProp $ev 'Message' 'Неизвестная ошибка')
                Set-GuiBusyState -Ctrl $c -Busy $false -StatusText ("Ошибка: " + $errMsg)
                Append-GuiLogLine -Ctrl $c -Line "[FAIL] $errMsg"
                if ($worker -and $worker.OnError) {
                    try { & $worker.OnError $c $errMsg } catch {
                        Append-GuiLogLine $c '[WARN] Не удалось показать подробности ошибки. Проверьте журнал.'
                    }
                } else {
                    if (-not $c.Context.IsSandbox) {
                        [Windows.MessageBox]::Show($c.Window, $errMsg, 'Ошибка операции', [Windows.MessageBoxButton]::OK, [Windows.MessageBoxImage]::Error) | Out-Null
                    }
                }
                Refresh-GuiStatus -Ctrl $c
            }
        }
        $worker = $c.ActiveWorker
        if ($worker -and $worker.Ar.IsCompleted -and $c.EventQueue.IsEmpty) {
            $message = 'Фоновая операция завершилась без результата. Проверьте журнал.'
            if ($worker.Ps.Streams.Error.Count) { $message = [string]$worker.Ps.Streams.Error[0] }
            $c.EventQueue.Enqueue([pscustomobject]@{ Type='Error'; Task=$worker.TaskName; Message=$message })
        }
    })
    $ctrl.Timer = $timer
    $timer.Start()

    # Window lifecycle cleanup
    $window.Add_Closing({
        param($closingWindow, $closingEvent)
        $c = $closingWindow.Tag
        if (-not $c) { return }
        if ($c.IsBusy) {
            $closingEvent.Cancel = $true
            if ($c.ActiveWorker -and $c.ActiveWorker.AllowCancel) {
                $c.ActiveWorker.Cts.Cancel()
                $c.Controls['OperationStatusText'].Text = 'Дождитесь завершения отмены, затем закройте окно.'
            } else {
                $c.Controls['OperationStatusText'].Text = 'Изменения ещё выполняются. Дождитесь завершения.'
            }
            return
        }
        if ($c.PendingTrialProfile -or $c.PendingZapretTrial) {
            $answer = [Windows.MessageBox]::Show($closingWindow, 'Пробный запуск ещё не подтверждён. При выходе служба останется в ручном режиме. Для отката запустите OPTIONS.bat. Всё равно выйти?', 'Незавершённая проба', 'YesNo', 'Warning', 'No')
            if ($answer -ne 'Yes') { $closingEvent.Cancel = $true; return }
        }
        Save-GuiListDraft $c
        if ($c.ListDrafts.Count -and [Windows.MessageBox]::Show($closingWindow, 'Закрыть окно без сохранения правок списков?', 'Есть несохранённые изменения', 'YesNo', 'Warning', 'No') -ne 'Yes') {
            $closingEvent.Cancel = $true
            return
        }
        $c.Cleanup()
    })

    # Header buttons
    $controls['ModeButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Show-GuiLayout $c (-not $c.Simple)
        Save-GuiPreference $c
    })
    $controls['ThemeButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Show-GuiTheme $c (-not $c.Dark)
        Save-GuiPreference $c
    })
    $controls['TrayButton'].Add_Click({ Hide-GuiToTray ([Windows.Window]::GetWindow($this)).Tag })
    $controls['ElevateButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Invoke-GuiRestartElevated -Ctrl $c
    })
    $cancelHandler = {
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if ($c.ActiveWorker -and $c.ActiveWorker.Cts) {
            try { $c.ActiveWorker.Cts.Cancel() } catch {
                Append-GuiLogLine $c '[WARN] Не удалось передать запрос на отмену. Дождитесь окончания операции.'
                return
            }
            $stTb = $c.Controls['OperationStatusText']
            if ($null -ne $stTb) { $stTb.Text = 'Отмена операции...' }
        }
    }
    $controls['HeaderCancelButton'].Add_Click($cancelHandler)
    $controls['CancelDiagButton'].Add_Click($cancelHandler)

    # Tab 1: Service & Overview
    if ($ctx.Offline) { $controls['QuickCheckText'].Text = 'Автономная проверка службы и режима сети без внешних запросов.' }
    $controls['QuickCheckButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $c.Controls['QuickCheckText'].Text = 'Проверка началась. Предыдущий результат сброшен.'
        Start-GuiBackgroundTask $c 'QuickCheck' 'Проверка службы и сети...' -WorkScript {
            param($ctx, $argMap, $token, $onProgress)
            Invoke-NetFixQuickCheck $ctx $token $onProgress
        } -OnComplete {
            param($ctrl, $result)
            $ctrl.Controls['QuickCheckText'].Text = $result.Message
            Show-GuiDiagnosticSnapshot $ctrl $result.Snapshot
        } -OnError {
            param($ctrl, $message)
            $ctrl.Controls['QuickCheckText'].Text = "Проверка не завершена. $message"
        }
    })
    $controls['RefreshStatusButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Refresh-GuiStatus -Ctrl $c
        Append-GuiLogLine -Ctrl $c -Line '[INFO] Состояние обновлено.'
    })

    $controls['InstallButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $selItem = $c.Controls['ProfilesListBox'].SelectedItem
        $chosenProf = if ($c.Simple) { '' } elseif ($selItem) { [string]$selItem.Name } else { '' }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'Install' -BusyMessage 'Установка / обновление службы NetFix...' -AllowCancel:$false -Arguments @{ TargetProfile = $chosenProf } -WorkScript {
            param($ctx, $argMap)
            $tp = [string]$argMap['TargetProfile']
            Install-NetFix -Context $ctx -TargetProfile $tp
            if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { return 'Установка отменена или восстановлена исходная конфигурация.' }
            return "Установленная версия $($ctx.State.AppVersion). Профиль $($ctx.State.Profile)."
        } -OnComplete {
            param($ctrl, $res)
            Append-GuiLogLine -Ctrl $ctrl -Line "[INFO] $res"
        }
    })

    $controls['StartServiceButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'StartSvc' -BusyMessage 'Запуск службы NetFix...' -AllowCancel:$false -WorkScript {
            param($ctx)
            Start-NetFixService -Context $ctx
            return 'Служба NetFix запущена.'
        }
    })

    $controls['StopServiceButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'StopSvc' -BusyMessage 'Остановка службы NetFix...' -AllowCancel:$false -WorkScript {
            param($ctx)
            Stop-NetFixService -Context $ctx
            return 'Служба NetFix остановлена.'
        }
    })

    $settingsHandler = {
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $restore = $this.Name -eq 'ImportSettingsButton'
        Save-GuiListDraft $c
        $info = $c.Controls['SettingsFeedbackText']
        if ($c.ListDrafts.Count) {
            $info.Text = 'Сначала сохраните правки списков или сбросьте черновики кнопкой «Перечитать».'
            return
        }
        if ($restore -and -not (Test-GuiElevationOrPrompt $c)) { return }
        $dialog = $null
        try {
            if ($restore) {
                $dialog = [Windows.Forms.OpenFileDialog]::new()
                $dialog.Title = 'Выберите свою резервную копию NetFix'
            } else {
                $dialog = [Windows.Forms.SaveFileDialog]::new()
                $dialog.Title = 'Сохранить личные настройки в новый ZIP'
                $dialog.FileName = 'netfix-settings-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.zip'
            }
            $dialog.Filter = 'Настройки NetFix (*.zip)|*.zip'
            if ($dialog.ShowDialog() -ne [Windows.Forms.DialogResult]::OK) { return }
            $task = if ($restore) { 'ImportSettings' } else { 'Backup' }
            $info.Text = 'Проверка настроек…'
            Start-GuiBackgroundTask $c $task 'Работа с резервной копией…' -AllowCancel:$false -Arguments @{
                Restore=$restore; Path=$dialog.FileName; RunId=$c.Context.State.Id
            } -WorkScript {
                param($ctx, $argMap)
                if (-not $ctx.State -or $ctx.State.Id -cne $argMap.RunId) { throw 'Установка изменилась. Обновите статус.' }
                if ($argMap.Restore) {
                    if (Import-NetFixBackup $argMap.Path $ctx) { return 'Настройки восстановлены. Прежний снимок сохранён.' }
                    return 'Импорт отменён. Настройки не изменены.'
                }
                Export-NetFixBackup $argMap.Path $ctx
                return "Личная копия сохранена. Не пересылайте файл $($argMap.Path)"
            } -OnComplete {
                param($ctrl, $result)
                $ctrl.Controls['SettingsFeedbackText'].Text = [string]$result
            } -OnError {
                param($ctrl, $message)
                $ctrl.Controls['SettingsFeedbackText'].Text = "Операция не завершена. $message"
            }
        } catch { $info.Text = "Ошибка выбора копии. $($_.Exception.Message)" }
        finally { if ($dialog) { $dialog.Dispose() } }
    }
    $controls['BackupButton'].Add_Click($settingsHandler)
    $controls['ImportSettingsButton'].Add_Click($settingsHandler)

    $archiveHandler = {
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $list = $c.Controls['ArchiveSelector']
        $info = $c.Controls['ArchiveStatusText']
        $argsMap = @{}
        $task = 'ListArchives'
        if ($this.Name -eq 'RemoveArchiveButton') {
            $item = $list.SelectedItem
            if (-not $item -or -not (Test-GuiElevationOrPrompt $c)) { return }
            $ask = "Безвозвратно удалить эту старую копию, включая её списки и журнал?`r`n`r`n$($item.Display)"
            if (-not $c.Context.IsSandbox -and [Windows.MessageBox]::Show($c.Window, $ask, 'Удаление копии NetFix', 'YesNo', 'Warning', 'No') -ne 'Yes') { return }
            $task = 'DeleteArchive'
            $argsMap = @{ Id=$item.Id; Stamp=$item.Stamp }
        }
        $list.ItemsSource = $null
        $info.Text = 'Проверка старых копий…'
        Start-GuiBackgroundTask $c $task $info.Text -AllowCancel:$false -Arguments $argsMap -WorkScript {
            param($ctx, $argMap)
            if (-not $ctx.State -or $ctx.State.Phase -ne 'Active') { throw 'Проверьте состояние установки.' }
            if ($argMap.ContainsKey('Id')) {
                Remove-InactiveRuns -Context $ctx -OnlyId $argMap.Id -ExpectedStamp $argMap.Stamp -Silent
                return [pscustomobject]@{ Removed=$true; Items=@() }
            }
            return [pscustomobject]@{ Removed=$false; Items=@(Get-NetFixInactiveRun $ctx) }
        } -OnComplete {
            param($ctrl, $result)
            $ctrl.Controls['ArchiveSelector'].ItemsSource = $result.Items
            $ctrl.Controls['ArchiveStatusText'].Text = if ($result.Removed) { 'Выбранная копия удалена. Чтобы проверить остальные, обновите список.' }
                elseif ($result.Items.Count) { "Доступно копий для удаления — $($result.Items.Count). Выберите одну из списка." }
                else { 'Нет старых копий, которые можно безопасно удалить.' }
        } -OnError {
            param($ctrl, $message)
            $ctrl.Controls['ArchiveStatusText'].Text = "Очистка не завершена. $message"
        }
    }
    $controls['ListArchivesButton'].Add_Click($archiveHandler)
    $controls['RemoveArchiveButton'].Add_Click($archiveHandler)
    $controls['ArchiveSelector'].Add_SelectionChanged({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $c.Controls['RemoveArchiveButton'].IsEnabled = ($this.IsEnabled -and $null -ne $this.SelectedItem -and -not $c.IsBusy)
    })

    $controls['RecoverNowButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if ($c.RecoveryToken) { Invoke-GuiActionRepair -Ctrl $c }
    })
    $controls['RepairButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Invoke-GuiActionRepair -Ctrl $c
    })

    $controls['UndoButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        $ans = [Windows.MessageBox]::Show($c.Window, 'Удалить службу NetFixFriendPack2 и вернуть исходное состояние служб и политик DNS?', 'Подтверждение UNDO', [Windows.MessageBoxButton]::YesNo, [Windows.MessageBoxImage]::Warning)
        if ($ans -ne [Windows.MessageBoxResult]::Yes) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'Undo' -BusyMessage 'Выполнение отката (UNDO)...' -AllowCancel:$false -WorkScript {
            param($ctx)
            Restore-NetFix -Context $ctx
            return 'Откат UNDO завершён.'
        }
    })

    # Tab 2: Batch Diagnostics & Comparison
    $controls['RunBatchDiagButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $dom = [string]$c.Controls['CustomDomainTextBox'].Text
        if ([string]::IsNullOrWhiteSpace($dom)) { $dom = 'www.youtube.com' }
        $customDoh = [string]$c.Controls['CustomDohTextBox'].Text
        $wsId = [string]$c.Controls['WorkshopIdTextBox'].Text
        $incSys = [bool]$c.Controls['IncludeSystemDnsCheckBox'].IsChecked

        $dohList = [Collections.Generic.List[string]]::new()
        foreach ($r in @($c.Context.Resolvers)) { $dohList.Add([string]$r) }
        if (-not [string]::IsNullOrWhiteSpace($customDoh)) {
            $dohList.Add($customDoh.Trim())
        }

        Start-GuiBackgroundTask -Ctrl $c -TaskName 'BatchDiag' -BusyMessage 'Выполняется пакетная диагностика без прокси...' -AllowCancel:$true -Arguments @{
            CustomDomain     = $dom.Trim()
            DohUrls          = $dohList.ToArray()
            WorkshopId       = $wsId.Trim()
            IncludeSystemDns = $incSys
        } -WorkScript {
            param($ctx, $argMap, $token, $onProgress)
            return (Invoke-BatchDiagnostics `
                -Context $ctx `
                -CustomDomain $argMap['CustomDomain'] `
                -DohUrls $argMap['DohUrls'] `
                -WorkshopId $argMap['WorkshopId'] `
                -IncludeSystemDns:([bool]$argMap['IncludeSystemDns']) `
                -OnProgress $onProgress `
                -CancellationToken $token)
        } -OnComplete {
            param($ctrl, $snap)
            Show-GuiDiagnosticSnapshot $ctrl $snap
        }
    })

    foreach ($selector in @('SnapshotASelector','SnapshotBSelector')) {
        $controls[$selector].Add_SelectionChanged({
            Show-GuiSelectedComparison ([Windows.Window]::GetWindow($this)).Tag
        })
    }
    $controls['CompareSnapshotsButton'].Add_Click({
        Show-GuiSelectedComparison ([Windows.Window]::GetWindow($this)).Tag
    })

    $ctrl.Handlers.exportComparison = {
        param([string]$fmt, $c)
        if ($c.IsBusy) { return }
        Show-GuiSelectedComparison $c
        $cmp = $c.LastComparison
        if (-not $cmp) { return }
        $dlg = $null
        try {
            if ($fmt -in @('clipboard','summary')) {
                $kind = if ($fmt -eq 'summary') { 'summary' } else { 'txt' }
                [Windows.Clipboard]::SetText((Export-DiagnosticsComparison -Comparison $cmp -Format $kind))
                $note = if ($kind -eq 'summary') { 'Скопирована сводка без адресов.' } else { 'Скопировано сравнение с адресами.' }
                $c.Controls['OperationStatusText'].Text = $note
                Append-GuiLogLine $c "[OK] $note"
                return
            }
            $dlg = [System.Windows.Forms.SaveFileDialog]::new()
            $dlg.Filter = switch ($fmt) {
                'csv'  { 'CSV (*.csv)|*.csv' }
                'json' { 'JSON (*.json)|*.json' }
                default { 'Текст (*.txt)|*.txt' }
            }
            $dlg.FileName = "netfix-comparison.$fmt"
            if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
                [void](Export-DiagnosticsComparison -Comparison $cmp -Format $fmt -OutPath $dlg.FileName)
                Append-GuiLogLine $c "[OK] Сравнение сохранено: $($dlg.FileName)"
            }
        } catch {
            $c.Controls['OperationStatusText'].Text = "Ошибка экспорта. $($_.Exception.Message)"
            Append-GuiLogLine $c "[FAIL] $($c.Controls['OperationStatusText'].Text)"
        } finally { if ($dlg) { $dlg.Dispose() } }
    }
    $controls['ShareSummaryButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.exportComparison) 'summary' $c })
    $controls['ExportTxtButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.exportComparison) 'txt' $c })
    $controls['ExportCsvButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.exportComparison) 'csv' $c })
    $controls['ExportJsonButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.exportComparison) 'json' $c })
    $controls['CopySummaryButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.exportComparison) 'clipboard' $c })

    # Tab 3: Profiles, Trial Switch, Autohostlist, User Lists & Discord UDP
    $controls['RecommendProfileButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Refresh-GuiStatus $c
        $list = $c.Controls['ProfilesListBox']
        foreach ($item in $list.Items) {
            if ($item.Name -eq $this.Tag) {
                $list.SelectedItem = $item
                $list.ScrollIntoView($item)
                $c.Controls['TrialStatusText'].Text = if ($item.IsActive) { 'Рекомендованный профиль уже активен.' }
                    elseif ($c.LastStatus.InstallStatus -eq 'NotInstalled') { 'Для установки перейдите на вкладку «Обзор и служба».' }
                    else { 'Выделен рекомендованный профиль. Для проверки нажмите «Пробное переключение».' }
                break
            }
        }
    })
    $controls['ProfilesListBox'].Add_Loaded({
        if ($this.SelectedItem) { $this.ScrollIntoView($this.SelectedItem) }
    })
    $controls['ProfilesListBox'].Add_SelectionChanged({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $sel = $this.SelectedItem
        if ($null -eq $sel) { return }
        try {
            $c.Controls['ProfileDetailsTextBox'].Text = Get-ProfileText -Name $sel.Name -Context $c.Context
        } catch {
            $c.Controls['ProfileDetailsTextBox'].Text = "Не удалось прочитать профиль $($sel.Name): $($_.Exception.Message)"
        }
    })

    $controls['TrialGoalCombo'].Add_SelectionChanged({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $sel = $this.SelectedItem
        if ($null -ne $sel -and $sel.Uri) {
            $c.Controls['TrialCustomUriTextBox'].Text = $sel.Uri
        }
    })

    $controls['TrialSwitchButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        $sel = $c.Controls['ProfilesListBox'].SelectedItem
        if ($null -eq $sel) { return }
        $uriTxt = [string]$c.Controls['TrialCustomUriTextBox'].Text
        $targetUri = $null
        if (-not [string]::IsNullOrWhiteSpace($uriTxt)) {
            try { $targetUri = [uri]$uriTxt.Trim(); Assert-DiagUri $targetUri $c.Context } catch {
                [Windows.MessageBox]::Show($c.Window, 'Укажите HTTPS-адрес без логина и пароля.', 'Пробное переключение', [Windows.MessageBoxButton]::OK, [Windows.MessageBoxImage]::Warning) | Out-Null
                return
            }
        }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'TrialProfile' -BusyMessage "Пробное переключение на $($sel.Name)..." -AllowCancel:$true -Arguments @{
            TargetProfile = [string]$sel.Name
            TargetUri     = $targetUri
        } -WorkScript {
            param($ctx, $argMap, $token, $onProgress)
            return (Invoke-TrialProfileSwitch -Context $ctx -TargetProfile $argMap['TargetProfile'] -TargetUri $argMap['TargetUri'] -HoldForUserDecision -CancellationToken $token -OnProgress $onProgress)
        } -OnComplete {
            param($ctrl, $res)
            if ($null -eq $res) { return }
            $ctrl.Controls['TrialStatusText'].Text = [string](Get-GuiProp $res 'Reason' '')
            if ($res.Comparison) {
                Refresh-GuiSnapshots -Ctrl $ctrl -Latest
            }
            if ($res.Outcome -eq 'PendingDecision') {
                $ctrl.PendingTrialProfile = $true
                Set-GuiBusyState -Ctrl $ctrl -Busy $false
            } else {
                $ctrl.PendingTrialProfile = $false
                Set-GuiBusyState -Ctrl $ctrl -Busy $false
            }
        }
    })

    $controls['QuickSwitchButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        $sel = $c.Controls['ProfilesListBox'].SelectedItem
        if ($null -eq $sel) { return }
        if ([Windows.MessageBox]::Show($c.Window, "Применить профиль $($sel.Name) сразу, без сетевых замеров? Служба перезапустится.", 'Смена профиля', 'YesNo', 'Question', 'No') -ne 'Yes') { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'QuickSwitch' -BusyMessage "Переключение профиля на $($sel.Name)..." -AllowCancel:$false -Arguments @{
            TargetProfile = [string]$sel.Name
        } -WorkScript {
            param($ctx, $argMap)
            Switch-Profile -Name $argMap['TargetProfile'] -SkipTrial -ConfirmDecision $true -Context $ctx
            return "Профиль $($argMap['TargetProfile']) применён."
        } -OnComplete {
            param($ctrl, $res)
            $ctrl.Controls['TrialStatusText'].Text = [string]$res
        }
    })

    $controls['ConfirmTrialProfileButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'ConfirmProfile' -BusyMessage 'Сохранение пробного профиля...' -AllowCancel:$false -WorkScript {
            param($ctx, $argMap)
            return (Confirm-TrialProfileSwitch -Context $ctx -ExpectedTrialId $argMap.ExpectedTrialId)
        } -OnComplete {
            param($ctrl, $res)
            $ctrl.PendingTrialProfile = $false
            $ctrl.Controls['TrialStatusText'].Text = "Профиль $($res.Profile) подтверждён и сохранён."
            Set-GuiBusyState -Ctrl $ctrl -Busy $false
        }
    })

    $controls['RollbackTrialProfileButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'RollbackProfile' -BusyMessage 'Откат на предыдущий профиль...' -AllowCancel:$false -WorkScript {
            param($ctx, $argMap)
            return (Rollback-TrialProfileSwitch -Context $ctx -ExpectedTrialId $argMap.ExpectedTrialId -Reason 'Отклонено пользователем в GUI')
        } -OnComplete {
            param($ctrl, $res)
            $ctrl.PendingTrialProfile = $false
            $ctrl.Controls['TrialStatusText'].Text = "Выполнен откат на профиль $($res.Profile)."
            Set-GuiBusyState -Ctrl $ctrl -Busy $false
        }
    })

    $controls['AutoHostlistToggleButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        $target = -not [bool](Get-GuiProp $c.LastStatus 'AutoHostlist' $false)
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'ToggleAhl' -BusyMessage 'Переключение autohostlist...' -AllowCancel:$false -Arguments @{ Enabled = $target } -WorkScript {
            param($ctx, $argMap)
            Set-AutoHostlist -Enabled ([bool]$argMap['Enabled']) -Context $ctx
        }
    })

    $controls['ClearAutoHostlistButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        if ([Windows.MessageBox]::Show($c.Window, 'Очистить автосписок доменов?', 'Очистка списка', 'YesNo', 'Warning', 'No') -ne 'Yes') { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'ClearAhl' -BusyMessage 'Очистка autohostlist...' -AllowCancel:$false -WorkScript {
            param($ctx)
            Clear-AutoHostlist -RestartServiceIfActive -Context $ctx
        }
    })

    $controls['MoveToExcludeButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $dom = [string]$c.Controls['AutoHostlistListBox'].SelectedItem
        if (-not $dom) {
            [Windows.MessageBox]::Show($c.Window, 'Выберите домен в списке autohostlist.', 'Исключение', [Windows.MessageBoxButton]::OK, [Windows.MessageBoxImage]::Information) | Out-Null
            return
        }
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'MoveExclude' -BusyMessage "Исключение домена $dom..." -AllowCancel:$false -Arguments @{ Domain = $dom } -WorkScript {
            param($ctx, $argMap)
            Remove-DomainFromAutoHostlist -Domain $argMap['Domain'] -AddToExclude -RestartServiceIfActive -Context $ctx
        }
    })

    $controls['AddSiteRow'].Add_SizeChanged({
        # При крупном масштабе оставляем полную ширину для ввода домена.
        $button = $this.Children[0]
        if ($this.ActualWidth -lt 320) {
            [Windows.Controls.DockPanel]::SetDock($button, 'Bottom')
            $button.Margin = [Windows.Thickness]::new(0,6,0,0)
        } else {
            [Windows.Controls.DockPanel]::SetDock($button, 'Right')
            $button.Margin = [Windows.Thickness]::new(6,0,0,0)
        }
    })
    $controls['WebListsButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Save-GuiListDraft $c
        if ($c.ListDrafts.ContainsKey('list-general-user.txt') -or $c.ListDrafts.ContainsKey('list-custom-user.txt')) {
            $c.Controls['AddSiteFeedbackText'].Text = 'Сначала сохраните черновики личных списков или нажмите «Перечитать».'
            return
        }
        $enabled = -not (Get-NetFixWebListsEnabled $c.Context.State)
        $c.Controls['AddSiteFeedbackText'].Text = ''
        Start-GuiBackgroundTask $c 'WebLists' 'Проверка личных списков...' -AllowCancel:$false -Arguments @{ Enabled=$enabled } -WorkScript {
            param($ctx, $argMap)
            Set-NetFixWebListMode -Enabled $argMap.Enabled -Context $ctx
            if ((Get-NetFixWebListsEnabled $ctx.State) -ne $argMap.Enabled) { return 'Изменения отменены. Прежний режим сохранён.' }
            if ($argMap.Enabled) { return 'Списки подключены. Проверьте нужный сайт.' }
            return 'Списки отключены. Записи остались на месте.'
        } -OnComplete {
            param($ctrl,$message)
            $ctrl.Controls['AddSiteFeedbackText'].Text = [string]$message
        }
    })

    $controls['AddToGeneralButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        $rawDom = [string]$c.Controls['AddToGeneralDomainTextBox'].Text
        $feedback = $c.Controls['AddSiteFeedbackText']
        try { $domain = Test-NetFixHostName $rawDom } catch {
            $feedback.Text = 'Укажите один домен, например example.org, без https:// и пути.'
            return
        }
        Save-GuiListDraft $c
        if ($c.ListDrafts.ContainsKey('list-general-user.txt')) {
            $feedback.Text = 'Сначала сохраните черновик общего списка или нажмите «Перечитать».'
            return
        }
        $feedback.Text = ''
        Start-GuiBackgroundTask $c 'AddGeneral' 'Добавление сайта...' -AllowCancel:$false -Arguments @{ Domain=$domain } -WorkScript {
            param($ctx, $argMap)
            Add-NetFixGeneralSite -Domain $argMap.Domain -Context $ctx
        } -OnComplete {
            param($ctrl, $result)
            $ctrl.Controls['AddToGeneralDomainTextBox'].Text = ''
            $ctrl.Controls['AddSiteFeedbackText'].Text = $result.Message
            Append-GuiLogLine $ctrl ("[INFO] " + $result.Message)
        } -OnError {
            param($ctrl,$message)
            $ctrl.Controls['AddSiteFeedbackText'].Text = $message
        }
    })

    $controls['UserListSelectorCombo'].Add_SelectionChanged({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if ($null -ne $c) { Refresh-GuiUserListEditor -Ctrl $c }
    })

    $controls['ReloadListButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Save-GuiListDraft $c
        $name = $c.Controls['UserListSelectorCombo'].SelectedItem.FileName
        if ($c.ListDrafts.ContainsKey($name) -and [Windows.MessageBox]::Show($c.Window, 'Отбросить черновик этого списка и прочитать файл с диска?', 'Перечитать список', 'YesNo', 'Warning', 'No') -ne 'Yes') { return }
        $c.ListDrafts.Remove($name)
        $c.EditorFile = ''
        Refresh-GuiUserListEditor $c
    })

    $controls['SaveUserListButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $sel = $c.Controls['UserListSelectorCombo'].SelectedItem
        if ($null -eq $sel -or $sel.ReadOnly -or $c.Controls['UserListEditorTextBox'].IsReadOnly -or -not $c.EditorHash) { return }
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        $lines = @($c.Controls['UserListEditorTextBox'].Text -split '\r?\n')
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'SaveList' -BusyMessage "Сохранение $($sel.FileName)..." -AllowCancel:$false -Arguments @{
            FileName = [string]$sel.FileName
            Lines    = $lines
            ExpectedHash = $c.EditorHash
        } -WorkScript {
            param($ctx, $argMap)
            $cnt = Save-UserList -ListFileName $argMap['FileName'] -Lines $argMap['Lines'] -ExpectedHash $argMap.ExpectedHash -RestartServiceIfActive -Context $ctx
            return $cnt
        } -OnComplete {
            param($ctrl, $cnt)
            $ctrl.ListDrafts.Remove($ctrl.EditorFile)
            $ctrl.EditorFile = ''
            Append-GuiLogLine -Ctrl $ctrl -Line "[OK] Список сохранён (записей: $cnt)."
        }
    })

    $controls['ApplyDiscordTemplateButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $sel = $c.Controls['DiscordTemplatesCombo'].SelectedItem
        if ($null -eq $sel) { return }
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'DiscordTpl' -BusyMessage "Применение шаблона Discord UDP ($($sel.Label))..." -AllowCancel:$false -Arguments @{ Key = [string]$sel.Key } -WorkScript {
            param($ctx, $argMap)
            Set-DiscordUdpTemplate -TemplateKey $argMap['Key'] -NoConfirm -Context $ctx
        }
    })

    # Tab 4: Browser DoH
    $controls['CheckDohResolversButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'CheckDoh' -BusyMessage 'Проверка DoH-резолверов...' -AllowCancel:$true -WorkScript {
            param($ctx, $argMap, $token)
            return @(Test-DnsServerSet -Context $ctx -DohUrls $ctx.Resolvers -UdpServers @() -CancellationToken $token)
        } -OnComplete {
            param($ctrl, $res)
            $ctrl.Controls['DohAvailabilityGrid'].ItemsSource = @($res)
        }
    })

    $ctrl.Handlers.applyDohHandler = {
        param([string]$browser, $c)
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        $resSel = $c.Controls['DohResolverCombo'].SelectedItem
        $modeSel = $c.Controls['DohModeCombo'].SelectedItem
        $resUrl = if ($resSel) { [string]$resSel.Url } else { '' }
        $modeVal = if ($modeSel) { [string]$modeSel.Mode } else { 'automatic' }
        if ($modeVal -eq 'secure' -and [Windows.MessageBox]::Show($c.Window, "При недоступности DoH сайты в $browser могут перестать открываться. Включить строгий режим?", 'Защищённый DNS', 'YesNo', 'Warning', 'No') -ne 'Yes') { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName ("Doh_$browser") -BusyMessage "Применение DoH для $browser..." -AllowCancel:$false -Arguments @{
            Browser  = $browser
            Mode     = $modeVal
            Resolver = $resUrl
        } -WorkScript {
            param($ctx, $argMap)
            Set-NetFixBrowser -Browser $argMap['Browser'] -Mode $argMap['Mode'] -Resolver $argMap['Resolver'] -SkipConfirm -Context $ctx
        }
    }
    $controls['ApplyChromeDohButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.applyDohHandler) 'Chrome' $c })
    $controls['ApplyFirefoxDohButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.applyDohHandler) 'Firefox' $c })

    $ctrl.Handlers.undoDohHandler = {
        param([string]$only, $c)
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName ("UndoDoh_$only") -BusyMessage 'Отключение DoH-политик NetFix...' -AllowCancel:$false -Arguments @{ Only = $only } -WorkScript {
            param($ctx, $argMap)
            Undo-Policies -Only $argMap['Only'] -Context $ctx
            return 'Политики DoH отключены.'
        }
    }
    $controls['UndoChromeDohButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.undoDohHandler) 'Chrome' $c })
    $controls['UndoFirefoxDohButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.undoDohHandler) 'Firefox' $c })
    $controls['UndoAllDohButton'].Add_Click({ $c = ([Windows.Window]::GetWindow($this)).Tag; & ($c.Handlers.undoDohHandler) '' $c })

    # Tab 5: Updates & Zapret Drop-In
    $controls['CheckNetFixUpdateButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'CheckUpdate' -BusyMessage 'Проверка обновлений NetFix на GitHub…' -AllowCancel:$true -WorkScript {
            param($ctx, $argMap, $token, $onProgress)
            [void](Read-State -Context $ctx)
            return (Invoke-NoVpnNetFixUpdate -Context $ctx -CheckOnly -OnProgress $onProgress -CancellationToken $token)
        } -OnComplete {
            param($ctrl, $res)
            $tb = $ctrl.Controls['NetFixUpdateStatusText']
            $tb.Text = $res.Message
        }
    })

    $controls['UpdateNetFixButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $hasActive = ($null -ne $c.Context.State -and $c.Context.State.Phase -eq 'Active')
        if ($hasActive -and -not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'ApplyNetFixUpdate' -BusyMessage 'Загрузка и проверка обновления с codeload.github.com…' -AllowCancel:$true -WorkScript {
            param($ctx, $argMap, $token, $onProgress)
            $res = Invoke-NoVpnNetFixUpdate -Context $ctx -OnProgress $onProgress -CancellationToken $token
            if ($res.Mode -eq 'PendingApply' -and $res.PendingUpdateExec) {
                $rc = Invoke-PendingNetFixUpdate -Context $ctx -GuiPrompt -CancellationToken $token -OnProgress $onProgress
                if ($rc -eq 4) { return [pscustomobject]@{ Ok=$false; Mode='Cancelled'; UpToDate=$false; Message='Обновление отменено.' } }
            }
            return $res
        } -OnComplete {
            param($ctrl, $res)
            $tb = $ctrl.Controls['NetFixUpdateStatusText']
            if ($res.UpToDate) {
                $tb.Text = $res.Message
            } elseif ($res.Mode -eq 'StagedNoInstall') {
                $tb.Text = "Новая версия $($res.Version) проверена и распакована в $($res.ReadyDir)."
            } elseif ($res.Ok) {
                $tb.Text = "Установлена версия $($res.Version). Перезапустите GUI из обновлённой папки."
            } else {
                $tb.Text = [string](Get-GuiProp $res 'Message' 'Обновление завершено.')
            }
        }
    })

    $controls['DownloadFlowsealButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $allowFallback = [bool]$c.Controls['AllowFlowsealAssetCheckBox'].IsChecked
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'FlowsealDl' -BusyMessage 'Загрузка последнего релиза Flowseal...' -AllowCancel:$true -Arguments @{ AllowFallback = $allowFallback } -WorkScript {
            param($ctx, $argMap, $token, $onProgress)
            return (Get-FlowsealUpstreamRelease -Context $ctx -PreferCodeload:$true -AllowReleaseAssetFallback:([bool]$argMap['AllowFallback']) -OnProgress $onProgress -CancellationToken $token)
        } -OnComplete {
            param($ctrl, $res)
            $ctrl.Controls['FlowsealStatusText'].Text = "Загружен релиз Flowseal $($res.Tag) ($($res.Source)) -> $($res.CandidateDir)"
            $ctrl.Controls['ZapretPathTextBox'].Text = [string]$res.CandidateDir
        }
    })

    $controls['BrowseZapretFolderButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $dlg = [System.Windows.Forms.FolderBrowserDialog]::new()
        $dlg.Description = 'Выберите папку с zapret2 (с bin\winws2.exe или саму папку bin\)'
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $c.Controls['ZapretPathTextBox'].Text = $dlg.SelectedPath
        }
    })

    $controls['BrowseZapretZipButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $dlg = [System.Windows.Forms.OpenFileDialog]::new()
        $dlg.Filter = 'ZIP-архивы (*.zip)|*.zip|Все файлы (*.*)|*.*'
        $dlg.Title = 'Выберите ZIP-архив с zapret2 или NetFix'
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            $c.Controls['ZapretPathTextBox'].Text = $dlg.FileName
        }
    })

    $ctrl.Handlers.runZapretDropIn = {
        param([string]$kind, [string]$srcPath, $c)
        $hasActive = ($null -ne $c.Context.State -and $c.Context.State.Phase -eq 'Active')
        if ($hasActive -and -not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        $notice = 'Проверка запустит winws2.exe, библиотеки и Lua из выбранного источника с правами этого окна. Подпись WinDivert относится только к драйверу. Продолжить, если вы доверяете всему пакету?'
        if ($hasActive) { $notice += ' Будут запущены сетевые проверки до и после смены службы.' }
        if ([Windows.MessageBox]::Show($c.Window, $notice, 'Пробный запуск движка', 'YesNo', 'Warning', 'No') -ne 'Yes') { return }
        $allowFallback = [bool]$c.Controls['AllowFlowsealAssetCheckBox'].IsChecked
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'ZapretDropIn' -BusyMessage 'Импорт, проверка и сравнительное тестирование нового zapret...' -AllowCancel:$true -Arguments @{
            SourceKind    = $kind
            SourcePath    = $srcPath
            AllowFallback = $allowFallback
        } -WorkScript {
            param($ctx, $argMap, $token, $onProgress)
            $cand = Import-ZapretCandidate -Context $ctx -SourceKind $argMap['SourceKind'] -SourcePath $argMap['SourcePath'] -PreferCodeload:$true -AllowReleaseAssetFallback:([bool]$argMap['AllowFallback']) -OnProgress $onProgress -CancellationToken $token
            $sw = Switch-ZapretEngineWithTest -Context $ctx -Candidate $cand -OnProgress $onProgress -CancellationToken $token
            return $sw
        } -OnComplete {
            param($ctrl, $sw)
            if ($null -eq $sw) { return }
            if ($sw.Mode -eq 'ActiveTrial') {
                $ctrl.PendingZapretTrial = $true
                $ctrl.Controls['ZapretTrialStatusText'].Text = "Новый движок zapret запущен в пробном режиме (профиль $($sw.TargetProfile)). Проверьте результаты и выберите: Оставить или Откатить."
                if ($sw.Comparison) {
                    Show-GuiComparison -Ctrl $ctrl -Comparison $sw.Comparison -GridName 'ZapretComparisonGrid' -SummaryName 'ComparisonSummaryText'
                    Refresh-GuiSnapshots -Ctrl $ctrl -Latest
                }
                Set-GuiBusyState -Ctrl $ctrl -Busy $false
            } else {
                $ctrl.PendingZapretTrial = $false
                $ctrl.Controls['ZapretTrialStatusText'].Text = "Проверка пройдена. Копия в $($sw.StagedDir). INSTALL.bat ставит штатный движок. После установки выберите эту папку для пробы."
                Set-GuiBusyState -Ctrl $ctrl -Busy $false
            }
        }
    }

    $controls['DropInNetFixReleaseButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        & ($c.Handlers.runZapretDropIn) 'NetFixRelease' '' $c
    })
    $controls['DropInFlowsealReleaseButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        & ($c.Handlers.runZapretDropIn) 'FlowsealRelease' '' $c
    })
    $controls['TestAndSwitchZapretButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $p = [string]$c.Controls['ZapretPathTextBox'].Text
        if ([string]::IsNullOrWhiteSpace($p)) {
            [Windows.MessageBox]::Show($c.Window, 'Укажите локальную папку или .zip архив zapret.', 'Источник не выбран', [Windows.MessageBoxButton]::OK, [Windows.MessageBoxImage]::Information) | Out-Null
            return
        }
        & ($c.Handlers.runZapretDropIn) 'Auto' $p.Trim() $c
    })

    $controls['ConfirmZapretButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'ConfirmZapret' -BusyMessage 'Закрепление нового движка zapret...' -AllowCancel:$false -WorkScript {
            param($ctx, $argMap)
            return (Confirm-ZapretEngine -Context $ctx -ExpectedRunId $argMap.ExpectedRunId)
        } -OnComplete {
            param($ctrl, $res)
            $ctrl.PendingZapretTrial = $false
            $ctrl.Controls['ZapretTrialStatusText'].Text = "Новый движок zapret подтверждён ($($res.Profile))."
            Set-GuiBusyState -Ctrl $ctrl -Busy $false
        }
    })

    $controls['RollbackZapretButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if (-not (Test-GuiElevationOrPrompt -Ctrl $c)) { return }
        Start-GuiBackgroundTask -Ctrl $c -TaskName 'RollbackZapret' -BusyMessage 'Откат к прежнему движку zapret...' -AllowCancel:$false -WorkScript {
            param($ctx, $argMap)
            return (Restore-PreviousZapretEngine -Context $ctx -ExpectedRunId $argMap.ExpectedRunId)
        } -OnComplete {
            param($ctrl, $res)
            $ctrl.PendingZapretTrial = $false
            $ctrl.Controls['ZapretTrialStatusText'].Text = "Выполнен откат к прежнему движку zapret ($($res.Profile))."
            Set-GuiBusyState -Ctrl $ctrl -Busy $false
        }
    })

    # Tab 6: Log
    $controls['ClearLogButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $c.LogLines.Clear()
        $c.Controls['LogTextBox'].Clear()
    })
    $controls['CopyLogButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        [Windows.Clipboard]::SetText($c.Controls['LogTextBox'].Text)
    })
    $controls['SaveLogButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        $dlg = [System.Windows.Forms.SaveFileDialog]::new()
        $dlg.Filter = 'Журнал (*.log;*.txt)|*.log;*.txt'
        $dlg.FileName = 'netfix-gui.log'
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            [IO.File]::WriteAllText($dlg.FileName, $c.Controls['LogTextBox'].Text, [Text.UTF8Encoding]::new($true))
            Append-GuiLogLine -Ctrl $c -Line "[OK] Журнал сохранён: $($dlg.FileName)"
        }
    })

    $controls['KeepHistoryCheckBox'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if ($this.IsChecked) {
            Sync-GuiHistory $c 'Enable'
        } elseif ($c.Context.IsSandbox -or [Windows.MessageBox]::Show($c.Window, 'Удалить сохранённую историю с диска и оставить замеры только в этом окне?', 'Сохранение истории', 'YesNo', 'Question', 'No') -eq 'Yes') {
            Sync-GuiHistory $c 'Disable'
        } else { $this.IsChecked = $true }
    })
    $controls['ClearHistoryButton'].Add_Click({
        $c = ([Windows.Window]::GetWindow($this)).Tag
        if ($c.Context.IsSandbox -or [Windows.MessageBox]::Show($c.Window, 'Очистить историю замеров в окне и на диске и выключить её сохранение?', 'Очистка истории', 'YesNo', 'Warning', 'No') -eq 'Yes') {
            Sync-GuiHistory $c 'Clear'
        }
    })
    Sync-GuiHistory $ctrl 'Open'
    # Initial population
    Refresh-GuiStatus -Ctrl $ctrl
    try {
        $ctrl.ServiceStamp = Get-GuiServiceStamp $ctx
        if (-not $ctx.IsSandbox) { Test-GuiLiveStatus $ctrl }
    } catch { $ctrl.Controls['LiveText'].Text = 'Статус не подтверждён' }

    return $window
}

function Start-NetFixGui {
    [CmdletBinding()]
    param([psobject]$Context = $null, [switch]$OpenProfiles)

    if ([Threading.Thread]::CurrentThread.ApartmentState -ne [Threading.ApartmentState]::STA) {
        $psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $entryScript = Join-Path $script:GuiModuleDir 'NetFix.ps1'
        $arguments = '-NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "' + $entryScript + '" -Action Gui'
        if ($Context -and $Context.Offline) { $arguments += ' -Offline' }
        if ($OpenProfiles) { $arguments += ' -OpenProfiles' }
        $p = Start-Process -FilePath $psExe -ArgumentList $arguments -PassThru -Wait
        if ($p.ExitCode -ne 0) {
            throw "Графический интерфейс завершился с кодом $($p.ExitCode)."
        }
        return
    }

    # Inno Setup проверяет наличие именованного объекта. Окно в трее тоже держит его открытым.
    $panel = [Threading.Mutex]::new($false, 'Local\NetFixFriendPack2_Panel')
    $win = $null
    try {
        $win = New-NetFixGuiWindow -Context $Context
        if ($OpenProfiles) { Show-GuiLayout $win.Tag $false; $win.Tag.Controls['MainTabs'].SelectedIndex = 2 }
        # Hide завершает модальный ShowDialog. Жизненным циклом управляет только событие Closed.
        $frame = [Windows.Threading.DispatcherFrame]::new()
        $win.Add_Closed({ $frame.Continue = $false }.GetNewClosure())
        $win.Show()
        if ($frame.Continue) { [Windows.Threading.Dispatcher]::PushFrame($frame) }
    } finally {
        try {
            if ($win -and $win.Tag -and $win.Tag.PSObject.Methods['Cleanup']) {
                $win.Tag.Cleanup()
            }
        } finally { $panel.Dispose() }
    }
}

if ($MyInvocation.InvocationName -ne '.') {
    Ensure-GuiDependencies
    Start-NetFixGui
}
