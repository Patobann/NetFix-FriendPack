#requires -Version 5.1
$repoRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'TestHelpers.ps1')
. (Join-Path $repoRoot 'scripts\NetFix.Core.ps1')

Describe 'Старые копии движка' {
    It 'отклоняет чужие файлы, старый выбор и копии, нужные службе, драйверу и восстановлению' {
        $sb = New-NetFixTestSandbox -RepoRoot $repoRoot -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2' | Out-Null
            $id = [guid]::NewGuid().ToString('N')
            $old = Join-Path $ctx.EngineRoot "runs\$id"
            Copy-DirectoryExact -SourceDir $ctx.RunDir -DestDir $old
            $found = @(Get-NetFixInactiveRun $ctx)
            $found.Count | Should Be 1
            $found[0].Id | Should Be $id
            ($found[0].Bytes -gt 0) | Should Be $true
            $stamp = $found[0].Stamp
            { Remove-InactiveRuns -Context $ctx -OnlyId '' -Silent } | Should Throw
            { Remove-InactiveRuns -Context $ctx -OnlyId '..' -ExpectedStamp $stamp -Silent } | Should Throw
            { Remove-InactiveRuns -Context $ctx -OnlyId $ctx.State.Id -ExpectedStamp $stamp -Silent } | Should Throw

            $ctx.ServiceRunner._winDivert = [pscustomobject]@{ FilePath=(Join-Path $old 'bin\WinDivert64.sys') }
            @(Get-NetFixInactiveRun $ctx).Count | Should Be 0
            $ctx.ServiceRunner._winDivert = $null
            $ctx.ServiceRunner._services[$ctx.ServiceName].Image = Get-RunOwnImage $old
            { Remove-InactiveRuns -Context $ctx -OnlyId $id -ExpectedStamp $stamp -Silent } | Should Throw
            $ctx.ServiceRunner._services[$ctx.ServiceName].Image = Get-RunOwnImage $ctx.RunDir

            $prev = $ctx.StatePath + '.prev'
            $saved = [IO.File]::ReadAllBytes($prev)
            $prior = $ctx.State.PSObject.Copy()
            $prior.Id = $id
            [IO.File]::WriteAllText($prev, ($prior | ConvertTo-Json -Depth 10))
            @(Get-NetFixInactiveRun $ctx).Count | Should Be 0
            [IO.File]::WriteAllBytes($prev, $saved)

            [IO.File]::AppendAllText((Join-Path $old 'lists\list-custom-user.txt'), 'changed.test')
            @(Get-NetFixInactiveRun $ctx).Count | Should Be 1
            { Remove-InactiveRuns -Context $ctx -OnlyId $id -ExpectedStamp $stamp -Silent } | Should Throw
            [IO.File]::WriteAllText((Join-Path $old 'keep.txt'), 'private')
            @(Get-NetFixInactiveRun $ctx).Count | Should Be 0
            Remove-InactiveRuns -Context $ctx -Silent
            (Join-Path $old 'keep.txt') | Should Exist
            Verify-Own -Context $ctx
        } finally { $sb.Dispose() }
    }

    It 'удаляет через окно только выбранную неактивную копию и снимает выбор' {
        $result = Invoke-InStaThread -TimeoutMs 60000 -Parameters @{ Root=$repoRoot } -ScriptBlock {
            param($Root)
            $ErrorActionPreference = 'Stop'
            . (Join-Path $Root 'tests\TestHelpers.ps1')
            foreach ($m in 'Core','Diagnostics','Updater','Gui') { . (Join-Path $Root "scripts\NetFix.$m.ps1") }
            $sb = New-NetFixTestSandbox -RepoRoot $Root -CopyPayload -CopyScripts
            $win = $null
            try {
                $ctx = New-TestNetFixContext $sb
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'VPN-Safe' | Out-Null
                $ids = @([guid]::NewGuid().ToString('N'), [guid]::NewGuid().ToString('N'))
                foreach ($id in $ids) {
                    Copy-DirectoryExact -SourceDir $ctx.RunDir -DestDir (Join-Path $ctx.EngineRoot "runs\$id")
                }
                $win = New-NetFixGuiWindow -Context $ctx
                $c = $win.Tag
                function Invoke-ArchiveButton {
                    param([string]$Name)
                    if (-not $c.Controls[$Name].IsEnabled) { throw "$Name disabled. $($c.Controls.ArchiveStatusText.Text)" }
                    $c.Controls[$Name].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
                    $end = [DateTime]::UtcNow.AddSeconds(20)
                    while ($c.IsBusy -and [DateTime]::UtcNow -lt $end) {
                        [void]$win.Dispatcher.Invoke([Windows.Threading.DispatcherPriority]::Background,[action]{})
                        Start-Sleep -Milliseconds 40
                    }
                    if ($c.IsBusy) { throw 'Превышено время ожидания обработки копий' }
                }
                Invoke-ArchiveButton ListArchivesButton
                $list = $c.Controls.ArchiveSelector
                $count = $list.Items.Count
                $initial = $c.Controls.RemoveArchiveButton.IsEnabled
                $list.SelectedIndex = 1
                $selected = $list.SelectedItem.Id
                Invoke-ArchiveButton RemoveArchiveButton
                Verify-Own -Context $ctx | Out-Null
                $remaining = @(Get-NetFixInactiveRun $ctx)
                return [pscustomobject]@{Template=$c.Controls.ApplyDiscordTemplateButton.Content; Listed=$count; Initial=$initial; Left=$remaining.Count
                    Correct=($remaining[0].Id -in $ids -and $remaining[0].Id -ne $selected)
                    Cleared=($list.SelectedIndex -eq -1 -and -not $c.Controls.RemoveArchiveButton.IsEnabled)}
            } catch { throw "$($_.Exception.Message) $($_.ScriptStackTrace)" } finally {
                if ($win) { $win.Tag.Cleanup(); $win.Close() }
                $sb.Dispose()
            }
        }
        $result.Template | Should Match 'других профилей'
        $result.Listed | Should Be 2
        $result.Initial | Should Be $false
        $result.Left | Should Be 1
        $result.Correct | Should Be $true
        $result.Cleared | Should Be $true
    }
}

Describe 'Вид окна, статус службы и локальная история' {
    It 'запоминает тему и режим, возвращается из трея и не опрашивает службу во время операции' {
        $result = Invoke-InStaThread -TimeoutMs 60000 -Parameters @{ Root=$repoRoot } -ScriptBlock {
            param($Root)
            $ErrorActionPreference = 'Stop'
            . (Join-Path $Root 'tests\TestHelpers.ps1')
            foreach ($m in 'Core','Diagnostics','Updater','Gui') { . (Join-Path $Root "scripts\NetFix.$m.ps1") }
            $sb = New-NetFixTestSandbox -RepoRoot $Root -CopyPayload -CopyScripts
            $win = $null
            try {
                $ctx = New-TestNetFixContext $sb
                Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2' | Out-Null
                $win = New-NetFixGuiWindow -Context $ctx
                $c = $win.Tag
                $win.ShowActivated = $false
                $win.ShowInTaskbar = $false
                $win.WindowStartupLocation = 'Manual'
                $win.Left = -16000
                $win.Top = -16000
                $win.Show()
                $win.UpdateLayout()
                $tpl = $c.Controls.ApplyDiscordTemplateButton.Content
                $tabs = $c.Controls.MainTabs
                $tabs.SelectedIndex = 2
                foreach ($key in @('ModeButton','ThemeButton','TrayButton')) {
                    $c.Controls[$key].RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Primitives.ButtonBase]::ClickEvent))
                }
                $hidden = ($c.Tray -and -not $win.IsVisible)
                $c.Tray.ContextMenuStrip.Items[0].PerformClick()
                $reopened = $win.IsVisible
                $simple = ($tabs.SelectedIndex -eq 0 -and $tabs.Items[2].Visibility -eq 'Collapsed')
                $ctx.ServiceRunner.StopService($ctx.ServiceName)
                Set-GuiBusyState $c $true
                Test-GuiLiveStatus $c
                $busy = $c.LastStatus.ServiceStatus
                Set-GuiBusyState $c $false
                Test-GuiLiveStatus $c
                $stopped = $c.LastStatus.ServiceStatus
                $hint = $c.Controls.SimpleAdvice.Text
                $ctx.ServiceRunner._services[$ctx.ServiceName].Status = 'StartPending'
                Test-GuiLiveStatus $c
                $changing = ($c.LastStatus.InstallStatus -eq 'Changing' -and -not $c.Controls.StartServiceButton.IsEnabled)
                $ctx.ServiceRunner._services[$ctx.ServiceName].Status = 'Paused'
                Test-GuiLiveStatus $c
                $paused = $c.LastStatus.InstallStatus -eq 'Paused'
                $win.Close()
                $clean = ($c.Closed -and -not $c.Tray -and -not $c.Timer.IsEnabled)
                $win = New-NetFixGuiWindow -Context $ctx
                $remembered = $win.Tag.Dark -and $win.Tag.Simple
                $win.Tag.RecoveryToken = 'test'
                Set-GuiBusyState $win.Tag $false
                return [pscustomobject]@{Clean=$clean; Hidden=$hidden; Reopened=$reopened; Busy=$busy; Stopped=$stopped
                    Template=$tpl; Hint=$hint; Simple=$simple; Remembered=$remembered; Changing=$changing; Paused=$paused
                    Recovery=(-not $win.Tag.Simple -and -not $win.Tag.Controls.TrayButton.IsEnabled)}
            } catch { throw "$($_.Exception.Message) $($_.ScriptStackTrace)" } finally {
                if ($win) { $win.Tag.Cleanup(); $win.Close() }
                $sb.Dispose()
            }
        }
        $result.Template | Should Match 'перезапуском'
        $result.Simple | Should Be $true
        $result.Hidden | Should Be $true
        $result.Reopened | Should Be $true
        $result.Busy | Should Be 'Running'
        $result.Stopped | Should Be 'Stopped'
        $result.Changing | Should Be $true
        $result.Paused | Should Be $true
        $result.Hint | Should Match 'Запустить службу'
        $result.Clean | Should Be $true
        $result.Remembered | Should Be $true
        $result.Recovery | Should Be $true
    }

    It 'хранит только с согласия, шифрует 20 последних замеров и не восстанавливает удалённое из другого окна' {
        $result = Invoke-InStaThread -TimeoutMs 60000 -Parameters @{Root=$repoRoot} -ScriptBlock {
            param($Root)
            $ErrorActionPreference = 'Stop'
            . (Join-Path $Root 'tests\TestHelpers.ps1')
            foreach ($m in 'Core','Diagnostics','Updater','Gui') { . (Join-Path $Root "scripts\NetFix.$m.ps1") }
            $sb = New-NetFixTestSandbox -RepoRoot $Root -CopyPayload -CopyScripts
            $win = $null
            $second = $null
            try {
                $ctx = New-TestNetFixContext $sb
                $win = New-NetFixGuiWindow -Context $ctx
                $c = $win.Tag
                $file = Join-Path (Get-GuiUserFolder $ctx) 'history-v1.bin'
                for ($i=1; $i -le 21; $i++) {
                    $row = [pscustomobject]@{Target='example.test';Category='HTTPS';Ok=$true;LatencyMs=0;Note='secret1';ResponseIp='secret2'}
                    $bad = [pscustomobject]@{Target='other.test';Category='HTTPS';Ok=$false;LatencyMs=$null}
                    $s = [pscustomobject]@{RunId="R$i"; Profile='ALT2';TimestampUtc=([DateTime]::UtcNow.AddMinutes($i).ToString('o'))
                        ProxyStatus='secret3'; Results=@($row,$bad)}
                    Add-DiagSnapshot $ctx $s
                    if ($i -eq 1) {
                        Refresh-GuiSnapshots $c -Latest
                        $off = -not [IO.File]::Exists($file)
                        Sync-GuiHistory $c Enable
                    }
                }
                Refresh-GuiSnapshots $c -Latest
                $data = [IO.File]::ReadAllBytes($file)
                $encrypted = [Text.Encoding]::UTF8.GetString($data) -notmatch 'example\.test'
                $plain = [Text.Encoding]::UTF8.GetString([Security.Cryptography.ProtectedData]::Unprotect($data, $null, 'CurrentUser'))
                $ctx2 = New-TestNetFixContext $sb
                $second = New-NetFixGuiWindow -Context $ctx2
                $c2 = $second.Tag
                $hist = $ctx2.DiagnosticsHistory
                $out = [pscustomobject]@{Off=$off; Encrypted=$encrypted; Filtered=($plain -notmatch 'secret')
                    Kept=$hist.Count; First=$hist[0].RunId; Last=$c2.LastComparison.SnapshotB.RunId
                    Zero=($null -ne $hist[0].Results[0].LatencyMs -and $hist[0].Results[0].LatencyMs -eq 0)
                    Missing=($null -eq $hist[0].Results[1].LatencyMs)
                    Shown=($c2.Controls.DiagnosticsResultsGrid.Items.Count -eq 2)
                    Cleared=$false; Safe=$false}
                Sync-GuiHistory $c Clear
                Sync-GuiHistory $c2 Save
                $out.Cleared = (-not $ctx.DiagnosticsHistory.Count -and -not $c2.HistoryId -and -not [IO.File]::Exists($file))
                [IO.File]::WriteAllText($file, 'invalid')
                Sync-GuiHistory $c Open
                $out.Safe = (-not $c.HistoryId -and -not $ctx.DiagnosticsHistory.Count -and
                    $c.Controls.HistoryStatusText.Text -match 'недоступна' -and [IO.File]::ReadAllText($file) -eq 'invalid')
                return $out
            } catch { throw "$($_.Exception.Message) $($_.ScriptStackTrace)" } finally {
                if ($win) { $win.Tag.Cleanup(); $win.Close() }
                if ($second) { $second.Tag.Cleanup(); $second.Close() }
                $sb.Dispose()
            }
        }
        $result.Off | Should Be $true
        $result.Encrypted | Should Be $true
        $result.Filtered | Should Be $true
        $result.Kept | Should Be 20
        $result.First | Should Be 'R2'
        $result.Last | Should Be 'R21'
        $result.Zero | Should Be $true
        $result.Missing | Should Be $true
        $result.Shown | Should Be $true
        $result.Cleared | Should Be $true
        $result.Safe | Should Be $true
    }
}

Describe 'Обзор на экранах с масштабированием' {
    It 'оставляет установку в видимой области и сохраняет доступ к содержимому на маленьком экране' {
        $checks = Invoke-InStaThread -TimeoutMs 60000 -Parameters @{ Root=$repoRoot } -ScriptBlock {
            param($Root)
            $ErrorActionPreference = 'Stop'
            . (Join-Path $Root 'tests\TestHelpers.ps1')
            foreach ($m in 'Core','Diagnostics','Updater','Gui') { . (Join-Path $Root "scripts\NetFix.$m.ps1") }
            $sb = New-NetFixTestSandbox -RepoRoot $Root -CopyPayload -CopyScripts
            $win = $null
            try {
                $win = New-NetFixGuiWindow -Context (New-TestNetFixContext -Sandbox $sb)
                $c = $win.Tag
                $c.Controls.ElevateButton.Visibility = 'Visible'
                $c.Controls.PrivilegeBadgeText.Text = 'Пользователь'
                $panel = $win.Content
                $view = $c.Controls.MainTabs.Items[0].Content
                $button = $c.Controls.InstallButton
                $count = 0
                foreach ($simple in @($true,$false)) {
                    Show-GuiLayout $c $simple
                    # Клиентская область в единицах WPF с учётом рамки и панели задач при 100, 150 и 200%.
                    foreach ($size in @(@(1164,740),@(1264,640),@(944,460),@(894,432),@(752,352),@(667,303))) {
                        $width,$height = $size
                        $panel.Measure([Windows.Size]::new($width,$height))
                        $panel.Arrange([Windows.Rect]::new(0,0,$width,$height))
                        $panel.UpdateLayout()
                        $point = [Windows.Point]::new($button.ActualWidth,$button.ActualHeight)
                        $tabEdge = $button.TranslatePoint($point, $view)
                        $edge = $button.TranslatePoint($point, $panel)
                        if ($button.ActualWidth -lt 100 -or $button.ActualHeight -lt 20 -or
                            $tabEdge.Y -gt $view.ActualHeight -or $tabEdge.X -gt $view.ActualWidth -or
                            $edge.X -gt $panel.ViewportWidth -or $edge.Y -gt $panel.ExtentHeight -or
                            ($height -ge 352 -and $edge.Y -gt $panel.ViewportHeight)) {
                            throw "Кнопка установки обрезана при $width × $height. Простой режим $simple."
                        }
                        $count++
                    }
                }
                return $count
            } finally {
                if ($win) { $win.Tag.Cleanup(); $win.Close() }
                $sb.Dispose()
            }
        }
        $checks | Should Be 12
    }
}
