#requires -Version 5.1

$repoRoot = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'TestHelpers.ps1')
foreach ($component in 'Core','Diagnostics','Updater','Gui') {
    . (Join-Path $repoRoot "scripts\NetFix.$component.ps1")
}

Describe 'Установленная версия и версия распакованной папки' {
    It 'сравнивает релиз со службой даже из новой папки, не обещает установку после удаления' {
        $suite = Start-MockGitHubServerSuite -Tag 'v2.2.1' -SumsText 'test'
        try {
            $ctx = [pscustomobject]@{
                IsSandbox = $true; BaseDir = $repoRoot; LogFile = $null; LogSink = $null; EndpointConfig = $suite.EndpointConfig; AppVersion = '2.2.1'
                State = [pscustomobject]@{ Phase = 'Active'; AppVersion = '2.2.0' }
            }
            $params = @{ Context = $ctx; Repo = 'Patobann/NetFix-FriendPack'; CheckOnly = $true }
            $result = Invoke-NoVpnNetFixUpdate @params
            $result.UpToDate | Should Be $false
            $result.CurrentVersion.ToString() | Should Be '2.2.0'
            $result.Message | Should Match '2\.2\.0'
            $result.Message | Should Match '2\.2\.1'
            $result.Message | Should Match 'Обновить службу'

            $ctx.AppVersion = '2.1.6'
            $ctx.State.AppVersion = '2.2.1'
            $result = Invoke-NoVpnNetFixUpdate @params
            $result.UpToDate | Should Be $true
            $result.CurrentVersion.ToString() | Should Be '2.2.1'
            $result.Message | Should Match 'Установлена'

            $ctx.AppVersion = '2.2.1'
            $ctx.State.AppVersion = '2.3.0'
            $ctx.State.Phase = 'Restored'
            foreach ($state in @($ctx.State, $null)) {
                $ctx.State = $state
                $result = Invoke-NoVpnNetFixUpdate @params
                $result.CurrentVersion.ToString() | Should Be '2.2.1'
                $result.Message | Should Match 'Служба не установлена'
                $result.Message | Should Not Match 'Установлена актуальная'
            }
        } finally { $suite.Stop() }
    }

    It 'не выдаёт версию папки за неизвестную версию старой установки' {
        $ctx = [pscustomobject]@{ AppVersion = '2.2.2'; State = [pscustomobject]@{ Phase = 'Active' } }
        (Get-UpdaterCurrentVersion $ctx).ToString() | Should Be '0.0.0'
        $info = [pscustomobject]@{ Version = '2.2.2' }
        (Get-NetFixUpdatePreview $info 'Patobann/NetFix-FriendPack' (Get-UpdaterCurrentVersion $ctx) $true) | Should Not Match '0\.0\.0'
    }
}

Describe 'Установка из окна после запроса прав' {
    It 'передаёт только профиль из комплекта, сохраняет автономный режим и не запускает UAC в песочнице' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext -Sandbox $sb
            $ctx.Offline = $true
            $line = Get-NetFixInstallCommandLine -Context $ctx -TargetProfile 'VPN-Safe'
            $line | Should Match '-Action Install -GuiPrompt -InstallStamp new -InstallProfile VPN-Safe -Offline$'
            $line | Should Not Match '-Action Gui'
            (Get-NetFixInstallCommandLine -Context $ctx -TargetProfile '') | Should Not Match '-InstallProfile'
            foreach ($bad in @('-Offline','ALT2" -Action Undo','Unknown','..\ALT2','ALT2 ')) {
                { Get-NetFixInstallCommandLine -Context $ctx -TargetProfile $bad } | Should Throw
            }
            { Invoke-NetFixElevatedInstall -Context $ctx } | Should Throw
        } finally { $sb.Dispose() }
    }

    It 'отменяет установку при отказе в UAC и освобождает дескриптор установщика при отмене' {
        $sb = New-NetFixTestSandbox
        try {
            # Пустая папка, имитация UAC и процесса. Служба и реальный установщик не нужны.
            $ctx = [pscustomobject]@{
                IsSandbox = $false; Offline = $true; BaseDir = $sb.WorkDir; StatePath = (Join-Path $sb.WorkDir 'missing.json')
            }
            Mock Test-Extracted {}
            Mock Start-Process { throw [ComponentModel.Win32Exception]::new(1223) }
            $reason = ''
            try { Invoke-NetFixElevatedInstall -Context $ctx }
            catch [OperationCanceledException] { $reason = $_.Exception.Message }
            $reason | Should Match 'Запрос Windows отменён'
            Assert-MockCalled Start-Process -Times 1 -Exactly -Scope It -ParameterFilter {
                $Verb -eq 'RunAs' -and $PassThru -and -not $Wait -and $WindowStyle -eq 'Hidden'
            }

            $child = [pscustomobject]@{ ExitCode = 4; Waited = $false; Disposed = $false }
            $child | Add-Member ScriptMethod WaitForExit { $this.Waited = $true }
            $child | Add-Member ScriptMethod Dispose { $this.Disposed = $true }
            Mock Start-Process { $child }
            $reason = ''
            try { Invoke-NetFixElevatedInstall -Context $ctx }
            catch [OperationCanceledException] { $reason = $_.Exception.Message }
            $reason | Should Match 'Установка отменена'
            $child.Waited | Should Be $true
            $child.Disposed | Should Be $true
        } finally { $sb.Dispose() }
    }

    It 'после подтверждения выполняет одну установку и отклоняет повторный запрос для старого состояния' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            . (Join-Path $repoRoot 'scripts\NetFix.ps1') -Action Install -GuiPrompt -InstallStamp new -InstallProfile 'ALT2'
            $ctx = New-TestNetFixContext -Sandbox $sb
            [void](Set-NetFixContext $ctx)
            $script:NetFixContext = $ctx
            $questions = [Collections.Generic.List[string]]::new()
            $ctx.InteractivePrompter = { param($kind,$message) $questions.Add($message); return ($kind -eq 'Ask') }.GetNewClosure()
            function Test-System {}
            function Test-Extracted {}
            function Test-NetFixIsElevated { return $true }
            Mock Start-Process { throw 'Повторного запуска быть не должно.' }
            (Invoke-NetFixEntry) | Should Be 0
            $ctx.State.Phase | Should Be 'Active'
            $ctx.State.Profile | Should Be 'ALT2'
            $questions.Count | Should Be 1
            $questions[0] | Should Match 'Всё работает\?'
            $stamp = Get-NetFixInstallStamp -Context $ctx
            $stamp | Should Match '^[a-f0-9]{64}$'
            { Invoke-NetFixEntry } | Should Throw
            (Get-NetFixInstallStamp -Context $ctx) | Should Be $stamp
            $questions.Count | Should Be 1
        } finally { $sb.Dispose() }
    }
}

# Публичный GitHub Actions bundle 88557687. Фиксированный пример позволяет запускать тесты без сети и gh.
function Get-ReleaseTestBundle {
    return ('{"mediaType":"application/vnd.dev.sigstore.bundle.v0.3+json","verificationMaterial":{"certificate":{"rawBytes":"MIIHNzCCBrygAwIBAgIUPmb8C7FyYsSpv5/EkHARo2qMYr0wCgYIKoZIzj0EAwMwNzEVMBMGA1UEChMMc2lnc3RvcmUuZGV2MR4wHAYDVQQDExVzaWdzdG9yZS1pbnRlcm1lZGlhdGUwHhcNMjYxMjI5MjAwNjM2WhcNMjYxMjI5MjAxNjM2WjAAMFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEaL4sbHqGiPu8Qf36HSWG+3vvfqI9NxqsjzZAcw3KULZRGQHCvru4zJZbwNZAM0Q2BmzgTsOFUIdA1udIsWvK4KOCBdswggXXMA4GA1UdDwEB/wQEAwIHgDATBgNVHSUEDDAKBggrBgEFBQcDAzAfBgNVHSMEGDAWgBTf0+nPViQRlvmo2OkoVaLGLhhkPzBqBgNVHREBAf8EYDBehlxodHRwczovL2dpdGh1Yi5jb20vUGF0b2Jhbm4vTmV0Rml4LUZyaWVuZFBhY2svLmdpdGh1Yi93b3JrZmxvd3MvcmVsZWFzZS55bWxAcmVmcy90YWdzL3YyLjIuMTA5BgorBgEEAYO/MAEBBCtodHRwczovL3Rva2VuLmFjdGlvbnMuZ2l0aHVidXNlcmNvbnRlbnQuY29tMBIGCisGAQQBg78wAQIEBHB1c2gwNgYKKwYBBAGDvzABAwQoMWVjNWQyOGU1YzQyNTQ4YjIyZDM4MGFiMjZkOTZjYjBhOWNlZjE0YjAuBgorBgEEAYO/MAEEBCBCdWlsZCBhbmQgUHVibGlzaCBOZXRGaXggUmVsZWFzZTAoBgorBgEEAYO/MAEFBBpQYXRvYmFubi9OZXRGaXgtRnJpZW5kUGFjazAeBgorBgEEAYO/MAEGBBByZWZzL3RhZ3MvdjIuMi4xMDsGCisGAQQBg78wAQgELQwraHR0cHM6Ly90b2tlbi5hY3Rpb25zLmdpdGh1YnVzZXJjb250ZW50LmNvbTBsBgorBgEEAYO/MAEJBF4MXGh0dHBzOi8vZ2l0aHViLmNvbS9QYXRvYmFubi9OZXRGaXgtRnJpZW5kUGFjay8uZ2l0aHViL3dvcmtmbG93cy9yZWxlYXNlLnltbEByZWZzL3RhZ3MvdjIuMi4xMDgGCisGAQQBg78wAQoEKgwoMWVjNWQyOGU1YzQyNTQ4YjIyZDM4MGFiMjZkOTZjYjBhOWNlZjE0YjAdBgorBgEEAYO/MAELBA8MDWdpdGh1Yi1ob3N0ZWQwPQYKKwYBBAGDvzABDAQvDC1odHRwczovL2dpdGh1Yi5jb20vUGF0b2Jhbm4vTmV0Rml4LUZyaWVuZFBhY2swOAYKKwYBBAGDvzABDQQqDCgxZWM1ZDI4ZTVjNDI1NDhiMjJkMzgwYWIyNmQ5NmNiMGE5Y2VmMTRiMCAGCisGAQQBg78wAQ4EEgwQcmVmcy90YWdzL3YyLjIuMTAaBgorBgEEAYO/MAEPBAwMCjE1MTA1NjM4NzYwKwYKKwYBBAGDvzABEAQdDBtodHRwczovL2dpdGh1Yi5jb20vUGF0b2Jhbm4wGQYKKwYBBAGDvzABEQQLDAkxMjE2MzU2MjgwbAYKKwYBBAGDvzABEgReDFxodHRwczovL2dpdGh1Yi5jb20vUGF0b2Jhbm4vTmV0Rml4LUZyaWVuZFBhY2svLmdpdGh1Yi93b3JrZmxvd3MvcmVsZWFzZS55bWxAcmVmcy90YWdzL3YyLjIuMTA4BgorBgEEAYO/MAETBCoMKDFlYzVkMjhlNWM0MjU0OGIyMmQzODBhYjI2ZDk2Y2IwYTljZWYxNGIwFAYKKwYBBAGDvzABFAQGDARwdXNoMGEGCisGAQQBg78wARUEUwxRaHR0cHM6Ly9naXRodWIuY29tL1BhdG9iYW5uL05ldEZpeC1GcmllbmRQYWNrL2FjdGlvbnMvcnVucy81MjYwMjQ3NzY4NS9hdHRlbXB0cy8xMBYGCisGAQQBg78wARYECAwGcHVibGljMFkGCisGAQQBg78wARgESwxJcmVwbzpQYXRvYmFubkAxMjE2MzU2MjgvTmV0Rml4LUZyaWVuZFBhY2tAMTUxMDU2Mzg3NjpyZWY6cmVmcy90YWdzL3YyLjIuMTCBigYKKwYBBAHWeQIEAgR8BHoAeAB2AN09MGrGxxEyYxkeHJlnNwKiSl643jyt/4eKcoAvKe6OAAABosNpcLkAAAQDAEcwRQIgG4dHIPASm/1fN9lS6YIBCVUi+FOVov49NW1F/uhhR48CIQCWrfMLv5cvkksWsqSh42WHFuuPrs4clbizMqrlwruUVjAKBggqhkjOPQQDAwNpADBmAjEApdVEdsFdcLnVdhuAsQ5Vk6q/wcCVOEYMyRxVMYWtTcZm1hXLEWYxEt9asMoT+18cAjEAiFd87Cxs/dNIv0zl7gBgl47IjPKi3/7IkNC1XL3nM2FIgetEIQ0Bqfl/JVvsY2Xw"},"tlogEntries":[{"logIndex":"4634657369","logId":{"keyId":"wNI9atQGlz+VWfO6LRygH4QUfY/8W4RFwiT5i5WRgB0="},"kindVersion":{"kind":"dsse","version":"0.0.1"},"integratedTime":"1798574797","inclusionPromise":{"signedEntryTimestamp":"MEUCIQCw//Eh7XfvigLVAtfsoFeJ/nPFUqCGg36ozw8nH61DfQIgNXbgp8QMrVMXMV9NZN/+qhHPTA/ZYCNEVDIKrz8wb6A="},"inclusionProof":{"logIndex":"287592583","rootHash":"2DkOy8OjQIb0LO27Aej0VU5Gre0sa5fh91pRoqpi9ik=","treeSize":"287592589","hashes":["JhUz9C35YJf0P5ilkFL41D8iNR/1/Fj+4SjKgu5sAT0=","UCpMj/H+NM0tEoayZcUKSF8Wb04cTLn1cafrZNJxXI4=","HOf7VoQXrJNJBNgyqV4IRbOn0Q76IDJlIqJ+/mNdQRc=","3gC7mcwnyRt15FrqClywzegLR/TFsvVp/U4X3oIJTcA=","PROmriyEvEB93AgPuGwp9NcDoCF2+jDglahXfMXlRh0=","/HKsf1zuJivZsKCQK2BjQeaUyg8pY7atwNBSuxfr60o=","xZ8ZWVbeZGEHbZs1/nm9R9qvyJMYkmrmkyPiWn8oQRc=","3UT+4b2W9ULhUUY6wdx0sxvrUJi29GSGGWwOVqLeWp8=","eNQfwN3zhsfhjg1ksAdwp3tDq6Gl0oCfXD7X9gQUlFs=","L3TfzZM+WRd+euxb44+6jMRgJgxXPoYjPenQTD0BtDk=","FOhRYO9Fu24fkGXepFm6RicvDSVOozQWZYW6aIvMZy0="],"checkpoint":{"envelope":"rekor.sigstore.dev - 4550998590437189948\n287592589\n2DkOy8OjQIb0LO27Aej0VU5Gre0sa5fh91pRoqpi9ik=\n\n— rekor.sigstore.dev wNI9ajBFAiBSBdFiSHK33dN0FCn3n3Z9ZMUnq1irclo7LbZyT0NthgIhAN+O/X2cGT6LeV6Iqhbiv7uIP/fkFpA4vwN7vc5OKmw1\n"}},"canonicalizedBody":"eyJhcGlWZXJzaW9uIjoiMC4wLjEiLCJraW5kIjoiZHNzZSIsInNwZWMiOnsiZW52ZWxvcGVIYXNoIjp7ImFsZ29yaXRobSI6InNoYTI1NiIsInZhbHVlIjoiNzhiYWJlNjBjY2RkMTQwZWY4ODY4NmI0MTA3NThmYWUxMGYzNjVjZjVhMGIxMDIyOGMyOGQ2NWE1ODUxMTM3ZCJ9LCJwYXlsb2FkSGFzaCI6eyJhbGdvcml0aG0iOiJzaGEyNTYiLCJ2YWx1ZSI6IjUxZTY2MGM5MGEyNmQ3YTJkOWNjZTNhYWU1YTMzNmI3MzEyOTU4ZTVjNWEyZDI4MDBjZGNmZGM5ZjFiODQ2NjIifSwic2lnbmF0dXJlcyI6W3sic2lnbmF0dXJlIjoiTUVZQ0lRREkya2IxbTVBU3lyT0haRWVQMHJva0JLaWJUdnNqZDNhbk43Y3JNVndUT1FJaEFNSVA4RWxrd0xIdXhuWWRVakpHaW5zN2x6aGErYnlpZGRFZmc5aXRpU25jIiwidmVyaWZpZXIiOiJMUzB0TFMxQ1JVZEpUaUJEUlZKVVNVWkpRMEZVUlMwdExTMHRDazFKU1VoT2VrTkRRbko1WjBGM1NVSkJaMGxWVUcxaU9FTTNSbmxaYzFOd2RqVXZSV3RJUVZKdk1uRk5XWEl3ZDBObldVbExiMXBKZW1vd1JVRjNUWGNLVG5wRlZrMUNUVWRCTVZWRlEyaE5UV015Ykc1ak0xSjJZMjFWZFZwSFZqSk5ValIzU0VGWlJGWlJVVVJGZUZaNllWZGtlbVJIT1hsYVV6RndZbTVTYkFwamJURnNXa2RzYUdSSFZYZElhR05PVFdwWmVFMXFTVFZOYWtGM1RtcE5NbGRvWTA1TmFsbDRUV3BKTlUxcVFYaE9hazB5VjJwQlFVMUdhM2RGZDFsSUNrdHZXa2w2YWpCRFFWRlpTVXR2V2tsNmFqQkVRVkZqUkZGblFVVmhURFJ6WWtoeFIybFFkVGhSWmpNMlNGTlhSeXN6ZG5abWNVazVUbmh4YzJwNldrRUtZM2N6UzFWTVdsSkhVVWhEZG5KMU5IcEtXbUozVGxwQlRUQlJNa0p0ZW1kVWMwOUdWVWxrUVRGMVpFbHpWM1pMTkV0UFEwSmtjM2RuWjFoWVRVRTBSd3BCTVZWa1JIZEZRaTkzVVVWQmQwbElaMFJCVkVKblRsWklVMVZGUkVSQlMwSm5aM0pDWjBWR1FsRmpSRUY2UVdaQ1owNVdTRk5OUlVkRVFWZG5RbFJtQ2pBcmJsQldhVkZTYkhadGJ6SlBhMjlXWVV4SFRHaG9hMUI2UW5GQ1owNVdTRkpGUWtGbU9FVlpSRUpsYUd4NGIyUklVbmRqZW05MlRESmtjR1JIYURFS1dXazFhbUl5TUhaVlIwWXdZakpLYUdKdE5IWlViVll3VW0xc05FeFZXbmxoVjFaMVdrWkNhRmt5YzNaTWJXUndaRWRvTVZscE9UTmlNMHB5V20xNGRncGtNMDEyWTIxV2MxcFhSbnBhVXpVMVlsZDRRV050Vm0xamVUa3dXVmRrZWt3eldYbE1ha2wxVFZSQk5VSm5iM0pDWjBWRlFWbFBMMDFCUlVKQ1EzUnZDbVJJVW5kamVtOTJURE5TZG1FeVZuVk1iVVpxWkVkc2RtSnVUWFZhTW13d1lVaFdhV1JZVG14amJVNTJZbTVTYkdKdVVYVlpNamwwVFVKSlIwTnBjMGNLUVZGUlFtYzNPSGRCVVVsRlFraENNV015WjNkT1oxbExTM2RaUWtKQlIwUjJla0ZDUVhkUmIwMVhWbXBPVjFGNVQwZFZNVmw2VVhsT1ZGRTBXV3BKZVFwYVJFMDBUVWRHYVUxcVdtdFBWRnBxV1dwQ2FFOVhUbXhhYWtVd1dXcEJkVUpuYjNKQ1owVkZRVmxQTDAxQlJVVkNRMEpEWkZkc2MxcERRbWhpYlZGbkNsVklWbWxpUjJ4NllVTkNUMXBZVWtkaFdHZG5WVzFXYzFwWFJucGFWRUZ2UW1kdmNrSm5SVVZCV1U4dlRVRkZSa0pDY0ZGWldGSjJXVzFHZFdKcE9VOEtXbGhTUjJGWVozUlNia3B3V2xjMWExVkhSbXBoZWtGbFFtZHZja0puUlVWQldVOHZUVUZGUjBKQ1FubGFWMXA2VEROU2FGb3pUWFprYWtsMVRXazBlQXBOUkhOSFEybHpSMEZSVVVKbk56aDNRVkZuUlV4UmQzSmhTRkl3WTBoTk5reDVPVEJpTW5Sc1ltazFhRmt6VW5CaU1qVjZURzFrY0dSSGFERlpibFo2Q2xwWVNtcGlNalV3V2xjMU1FeHRUblppVkVKelFtZHZja0puUlVWQldVOHZUVUZGU2tKR05FMVlSMmd3WkVoQ2VrOXBPSFphTW13d1lVaFdhVXh0VG5ZS1lsTTVVVmxZVW5aWmJVWjFZbWs1VDFwWVVrZGhXR2QwVW01S2NGcFhOV3RWUjBacVlYazRkVm95YkRCaFNGWnBURE5rZG1OdGRHMWlSemt6WTNrNWVRcGFWM2hzV1ZoT2JFeHViSFJpUlVKNVdsZGFla3d6VW1oYU0wMTJaR3BKZFUxcE5IaE5SR2RIUTJselIwRlJVVUpuTnpoM1FWRnZSVXRuZDI5TlYxWnFDazVYVVhsUFIxVXhXWHBSZVU1VVVUUlpha2w1V2tSTk5FMUhSbWxOYWxwclQxUmFhbGxxUW1oUFYwNXNXbXBGTUZscVFXUkNaMjl5UW1kRlJVRlpUeThLVFVGRlRFSkJPRTFFVjJSd1pFZG9NVmxwTVc5aU0wNHdXbGRSZDFCUldVdExkMWxDUWtGSFJIWjZRVUpFUVZGMlJFTXhiMlJJVW5kamVtOTJUREprY0Fwa1IyZ3hXV2sxYW1JeU1IWlZSMFl3WWpKS2FHSnROSFpVYlZZd1VtMXNORXhWV25saFYxWjFXa1pDYUZreWMzZFBRVmxMUzNkWlFrSkJSMFIyZWtGQ0NrUlJVWEZFUTJkNFdsZE5NVnBFU1RSYVZGWnFUa1JKTVU1RWFHbE5ha3ByVFhwbmQxbFhTWGxPYlZFMVRtMU9hVTFIUlRWWk1sWnRUVlJTYVUxRFFVY0tRMmx6UjBGUlVVSm5OemgzUVZFMFJVVm5kMUZqYlZadFkzazVNRmxYWkhwTU0xbDVUR3BKZFUxVVFXRkNaMjl5UW1kRlJVRlpUeTlOUVVWUVFrRjNUUXBEYWtVeFRWUkJNVTVxVFRST2VsbDNTM2RaUzB0M1dVSkNRVWRFZG5wQlFrVkJVV1JFUW5SdlpFaFNkMk42YjNaTU1tUndaRWRvTVZscE5XcGlNakIyQ2xWSFJqQmlNa3BvWW0wMGQwZFJXVXRMZDFsQ1FrRkhSSFo2UVVKRlVWRk1SRUZyZUUxcVJUSk5lbFV5VFdwbmQySkJXVXRMZDFsQ1FrRkhSSFo2UVVJS1JXZFNaVVJHZUc5a1NGSjNZM3B2ZGt3eVpIQmtSMmd4V1drMWFtSXlNSFpWUjBZd1lqSkthR0p0TkhaVWJWWXdVbTFzTkV4VldubGhWMVoxV2taQ2FBcFpNbk4yVEcxa2NHUkhhREZaYVRrellqTktjbHB0ZUhaa00wMTJZMjFXYzFwWFJucGFVelUxWWxkNFFXTnRWbTFqZVRrd1dWZGtla3d6V1hsTWFrbDFDazFVUVRSQ1oyOXlRbWRGUlVGWlR5OU5RVVZVUWtOdlRVdEVSbXhaZWxaclRXcG9iRTVYVFRCTmFsVXdUMGRKZVUxdFVYcFBSRUpvV1dwSk1scEVheklLV1RKSmQxbFViR3BhVjFsNFRrZEpkMFpCV1V0TGQxbENRa0ZIUkhaNlFVSkdRVkZIUkVGU2QyUllUbTlOUjBWSFEybHpSMEZSVVVKbk56aDNRVkpWUlFwVmQzaFNZVWhTTUdOSVRUWk1lVGx1WVZoU2IyUlhTWFZaTWpsMFRERkNhR1JIT1dsWlZ6VjFUREExYkdSRlduQmxRekZIWTIxc2JHSnRVbEZaVjA1eUNrd3lSbXBrUjJ4MlltNU5kbU51Vm5WamVUZ3hUV3BaZDAxcVVUTk9lbGswVGxNNWFHUklVbXhpV0VJd1kzazRlRTFDV1VkRGFYTkhRVkZSUW1jM09IY0tRVkpaUlVOQmQwZGpTRlpwWWtkc2FrMUdhMGREYVhOSFFWRlJRbWMzT0hkQlVtZEZVM2Q0U21OdFZuZGllbkJSV1ZoU2RsbHRSblZpYTBGNFRXcEZNZ3BOZWxVeVRXcG5kbFJ0VmpCU2JXdzBURlZhZVdGWFZuVmFSa0pvV1RKMFFVMVVWWGhOUkZVeVRYcG5NMDVxY0hsYVYxazJZMjFXYldONU9UQlpWMlI2Q2t3eldYbE1ha2wxVFZSRFFtbG5XVXRMZDFsQ1FrRklWMlZSU1VWQloxSTRRa2h2UVdWQlFqSkJUakE1VFVkeVIzaDRSWGxaZUd0bFNFcHNiazUzUzJrS1UydzJORE5xZVhRdk5HVkxZMjlCZGt0bE5rOUJRVUZDYjNOT2NHTk1hMEZCUVZGRVFVVmpkMUpSU1dkSE5HUklTVkJCVTIwdk1XWk9PV3hUTmxsSlFncERWbFZwSzBaUFZtOTJORGxPVnpGR0wzVm9hRkkwT0VOSlVVTlhjbVpOVEhZMVkzWnJhM05YYzNGVGFEUXlWMGhHZFhWUWNuTTBZMnhpYVhwTmNYSnNDbmR5ZFZWV2FrRkxRbWRuY1docmFrOVFVVkZFUVhkT2NFRkVRbTFCYWtWQmNHUldSV1J6Um1SalRHNVdaR2gxUVhOUk5WWnJObkV2ZDJORFZrOUZXVTBLZVZKNFZrMVpWM1JVWTFwdE1XaFlURVZYV1hoRmREbGhjMDF2VkNzeE9HTkJha1ZCYVVaa09EZERlSE12WkU1SmRqQjZiRGRuUW1kc05EZEphbEJMYVFvekx6ZEphMDVETVZoTU0yNU5Na1pKWjJWMFJVbFJNRUp4Wm13dlNsWjJjMWt5V0hjS0xTMHRMUzFGVGtRZ1EwVlNWRWxHU1VOQlZFVXRMUzB0TFFvPSJ9XX19"}],"timestampVerificationData":{}},"dsseEnvelope":{"payload":"eyJfdHlwZSI6Imh0dHBzOi8vaW4tdG90by5pby9TdGF0ZW1lbnQvdjEiLCJzdWJqZWN0IjpbeyJuYW1lIjoiTmV0Rml4LUZyaWVuZFBhY2stMi4yLjEuemlwIiwiZGlnZXN0Ijp7InNoYTI1NiI6IjhhMDI4YzMyMDA5ZTY2MzZiYzBkYjBlMzU0NWE5NTU5NGNiMTMyN2NiNjc2YWZmZTY1NGIyMTI1NGNlMDdlNjAifX0seyJuYW1lIjoiTmV0Rml4LUZyaWVuZFBhY2stMi4yLjEuemlwLnNoYTI1NiIsImRpZ2VzdCI6eyJzaGEyNTYiOiIxZmY0YTM0YTQ5OWUwYjU4ZTg4ZmMxMzI3ODdjYTA4MzA4OTgxYzMyNzA2MTViZDczNGFlMDc4MDNhNzBmMWI4In19LHsibmFtZSI6InJlbGVhc2UuanNvbiIsImRpZ2VzdCI6eyJzaGEyNTYiOiI3ODA2MTM3MTIzZTU3MmEwNjQzY2QxMGEzZWI0Yzg2MTU2MjI3MmEzZDMzYWJmOGNkYTJkZGNjZTY4ZWM3MjBhIn19LHsibmFtZSI6IlNIQTI1NlNVTVMudHh0IiwiZGlnZXN0Ijp7InNoYTI1NiI6ImM1NDFiYjdlMzEwNDI0NDQ3MjAxYjExNjc5MDY1ODM0OTM2MGZmOWQ2NGEzMDQ4MTUzNmE5NzI4Nzc1ZGQyYTEifX1dLCJwcmVkaWNhdGVUeXBlIjoiaHR0cHM6Ly9zbHNhLmRldi9wcm92ZW5hbmNlL3YxIiwicHJlZGljYXRlIjp7ImJ1aWxkRGVmaW5pdGlvbiI6eyJidWlsZFR5cGUiOiJodHRwczovL2FjdGlvbnMuZ2l0aHViLmlvL2J1aWxkdHlwZXMvd29ya2Zsb3cvdjEiLCJleHRlcm5hbFBhcmFtZXRlcnMiOnsid29ya2Zsb3ciOnsicmVmIjoicmVmcy90YWdzL3YyLjIuMSIsInJlcG9zaXRvcnkiOiJodHRwczovL2dpdGh1Yi5jb20vUGF0b2Jhbm4vTmV0Rml4LUZyaWVuZFBhY2siLCJwYXRoIjoiLmdpdGh1Yi93b3JrZmxvd3MvcmVsZWFzZS55bWwifX0sImludGVybmFsUGFyYW1ldGVycyI6eyJnaXRodWIiOnsiZXZlbnRfbmFtZSI6InB1c2giLCJyZXBvc2l0b3J5X2lkIjoiMTUxMDU2Mzg3NiIsInJlcG9zaXRvcnlfb3duZXJfaWQiOiIxMjE2MzU2MjgiLCJydW5uZXJfZW52aXJvbm1lbnQiOiJnaXRodWItaG9zdGVkIn19LCJyZXNvbHZlZERlcGVuZGVuY2llcyI6W3sidXJpIjoiZ2l0K2h0dHBzOi8vZ2l0aHViLmNvbS9QYXRvYmFubi9OZXRGaXgtRnJpZW5kUGFja0ByZWZzL3RhZ3MvdjIuMi4xIiwiZGlnZXN0Ijp7ImdpdENvbW1pdCI6IjFlYzVkMjhlNWM0MjU0OGIyMmQzODBhYjI2ZDk2Y2IwYTljZWYxNGIifX1dfSwicnVuRGV0YWlscyI6eyJidWlsZGVyIjp7ImlkIjoiaHR0cHM6Ly9naXRodWIuY29tL1BhdG9iYW5uL05ldEZpeC1GcmllbmRQYWNrLy5naXRodWIvd29ya2Zsb3dzL3JlbGVhc2UueW1sQHJlZnMvdGFncy92Mi4yLjEifSwibWV0YWRhdGEiOnsiaW52b2NhdGlvbklkIjoiaHR0cHM6Ly9naXRodWIuY29tL1BhdG9iYW5uL05ldEZpeC1GcmllbmRQYWNrL2FjdGlvbnMvcnVucy81MjYwMjQ3NzY4NS9hdHRlbXB0cy8xIn19fX0=","payloadType":"application/vnd.in-toto+json","signatures":[{"sig":"MEYCIQDI2kb1m5ASyrOHZEeP0rokBKibTvsjd3anN7crMVwTOQIhAMIP8ElkwLHuxnYdUjJGins7lzha+byiddEfg9itiSnc"}]}}' | ConvertFrom-Json)
}

Describe 'Подлинность обновления NetFix' {
    It 'подтверждает реальный выпуск по подписанному времени и отклоняет несовпадение источника или манифеста' {
        $params = @{
            Repo = 'Patobann/NetFix-FriendPack'; Tag = 'v2.2.1'
            Commit = '1ec5d28e5c42548b22d380ab26d96cb0a9cef14b'
            SumsSHA = 'c541bb7e310424447201b116790658349360ff9d64a30481536a9728775dd2a1'
            Bundle = Get-ReleaseTestBundle
        }
        Assert-NetFixReleaseSignature @params
        foreach ($field in @('Repo','Tag','Commit','SumsSHA')) {
            $other = $params.Clone()
            $other[$field] = switch ($field) {
                'Repo' { 'somebody/NetFix-FriendPack' }
                'Tag' { 'v2.2.0' }
                'Commit' { 'a' * 40 }
                'SumsSHA' { 'b' * 64 }
            }
            { Assert-NetFixReleaseSignature @other } | Should Throw
        }
    }

    It 'не принимает изменённые данные, сертификат, подпись, дату и доказательство из журнала' {
        $argsForTest = @{
            Repo = 'Patobann/NetFix-FriendPack'; Tag = 'v2.2.1'
            Commit = '1ec5d28e5c42548b22d380ab26d96cb0a9cef14b'
            SumsSHA = 'c541bb7e310424447201b116790658349360ff9d64a30481536a9728775dd2a1'
        }
        foreach ($tamper in 'certificate','payload','signature','time','proof','checkpoint','body','promise','duplicate','missing') {
            $b = Get-ReleaseTestBundle
            $entry = $b.verificationMaterial.tlogEntries[0]
            switch ($tamper) {
                'certificate' { $b.verificationMaterial.certificate.rawBytes = 'AAAA' }
                'payload' { $b.dsseEnvelope.payload = 'e30=' }
                'signature' { $b.dsseEnvelope.signatures[0].sig = 'AAAA' }
                'time' { $entry.integratedTime = '1700000000' }
                'proof' { $entry.inclusionProof.hashes[0] = $entry.inclusionProof.hashes[1] }
                'checkpoint' { $entry.inclusionProof.checkpoint.envelope = 'test' }
                'body' { $entry.canonicalizedBody = 'e30=' }
                'promise' { $entry.inclusionPromise.signedEntryTimestamp = 'AAAA' }
                'duplicate' { $b.dsseEnvelope.signatures += $b.dsseEnvelope.signatures[0] }
                'missing' { $b.verificationMaterial.tlogEntries = @() }
            }
            { Assert-NetFixReleaseSignature @argsForTest -Bundle $b } | Should Throw
        }
    }

    It 'останавливается до загрузки архива при отсутствии настоящей подписи, в том числе с Force' {
        $sb = New-NetFixTestSandbox -CopyScripts -CopyPayload
        $suite = $null
        try {
            $tag = 'v' + (Get-TestUpgradeVersion $script:NetFixDefaultAppVersion)
            $suite = Start-MockGitHubServerSuite -Tag $tag -SumsText 'invalid'
            $ctx = New-TestNetFixContext -Sandbox $sb -EndpointConfig $suite.EndpointConfig
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'VPN-Safe'
            $before = Get-FileSha256 $ctx.StatePath
            $service = (Assert-Owned -Context $ctx).ProcessId
            foreach ($force in @($true,$false)) {
                $failure = ''
                try { Invoke-NoVpnNetFixUpdate -Context $ctx -Repo 'Patobann/NetFix-FriendPack' -Force:$force -NoConfirm }
                catch { $failure = $_.Exception.Message }
                $failure | Should Match 'подпись NetFix'
            }
            $suite.Codeload.HitCount() | Should Be 0
            $suite.ReleaseAssetsTrap.HitCount() | Should Be 0
            (Get-FileSha256 $ctx.StatePath) | Should Be $before
            (Assert-Owned -Context $ctx).ProcessId | Should Be $service
            (Join-Path $sb.InstallDir 'updates') | Should Not Exist
        } finally {
            if ($suite) { $suite.Stop() }
            $sb.Dispose()
        }
    }

    It 'распаковывает подпись GitHub с перекрывающимися ссылками и ограничивает размер до выделения памяти' {
        foreach ($copy in @(@(1,2),@(14,2,0),@(15,2,0,0,0))) {
            ConvertFrom-NetFixAttestationBlock -Data ([byte[]](@(7,8,120,97,98) + $copy)) | Should Be 'xababab'
        }
        foreach ($bad in @(@(0),@(128),@(129,128,16),@(1,0),@(1,0,255),@(1,0,97,0,98),@(3,0,97),
            @(4,1,1),@(5,0,97,1,0),@(5,0,97,1,2),@(5,0,97,14,1),@(3,252,255,255,255,255))) {
            { ConvertFrom-NetFixAttestationBlock -Data ([byte[]]$bad) } | Should Throw
        }
        $json = Get-ReleaseTestBundle | ConvertTo-Json -Depth 20 -Compress
        $bytes = [Text.Encoding]::UTF8.GetBytes($json)
        $size = $bytes.Length
        $block = [byte[]](@((128 + ($size -band 127)),($size -shr 7),244,(($size - 1) -band 255),(($size - 1) -shr 8)) + $bytes)
        (ConvertFrom-NetFixAttestationBlock $block) | Should BeExactly $json
        $cts = [Threading.CancellationTokenSource]::new()
        try {
            $cts.Cancel()
            { ConvertFrom-NetFixAttestationBlock $block $cts.Token } | Should Throw
        } finally { $cts.Dispose() }
    }

    It 'принимает подпись по отдельной ссылке GitHub и скрывает временный ключ при ошибке' {
        $ctx = [pscustomobject]@{ IsSandbox = $true; EndpointConfig = Get-UpdaterDefaultEndpointConfig }
        $info = [pscustomobject]@{
            Repo = 'Patobann/NetFix-FriendPack'; Tag = 'v2.2.1'
            SumsSHA = 'c541bb7e310424447201b116790658349360ff9d64a30481536a9728775dd2a1'
        }
        $url = 'https://tmaproduction.blob.core.windows.net/attestations/1510563876/2026/12/29/88557687.json.sn?token=test-secret'
        $fixtureAttestationsJson = @{attestations = @(@{repository_id=1510563876; bundle_url=$url})} | ConvertTo-Json -Depth 4
        $fixtureSignedJson = Get-ReleaseTestBundle | ConvertTo-Json -Depth 20 -Compress
        Mock Invoke-GitHubDownload {
            if ($Url.AbsolutePath -like '*/commits/v2.2.1') { return @{StatusCode=200; Text='1ec5d28e5c42548b22d380ab26d96cb0a9cef14b'} }
            if ($Url.AbsolutePath -like '*/attestations/sha256:*') { return @{StatusCode=200; Text=$fixtureAttestationsJson} }
            if ($AttestationRepositoryId -eq '1510563876' -and $MaxRedirects -eq 0 -and $DirectOnly -and $ForNetFixUpdate) {
                return @{StatusCode=200; Text=$fixtureSignedJson}
            }
            throw 'Неожиданный запрос.'
        }
        Assert-NetFixUpdateOrigin -Context $ctx -Info $info
        Mock Invoke-GitHubDownload { throw "Сбой чтения $Url" } -ParameterFilter { $AttestationRepositoryId -eq '1510563876' }
        $reason = ''
        try { Assert-NetFixUpdateOrigin -Context $ctx -Info $info } catch { $reason = $_.Exception.Message }
        $reason | Should Match 'подпись с сервера GitHub'
        $reason | Should Not Match 'test-secret'
    }

    It 'разрешает временный адрес GitHub только для подписи одного репозитория без перенаправлений' {
        $url = 'https://tmaproduction.blob.core.windows.net/attestations/1510563876/2026/12/29/88557687.json.sn?token=test'
        $check = @{ AttestationRepositoryId = '1510563876'; ForNetFixUpdate = $true }
        Test-GitHubReleaseUri -Uri $url @check
        { Test-GitHubReleaseUri -Uri $url -ForNetFixUpdate } | Should Throw
        { Test-GitHubReleaseUri -Uri $url -AttestationRepositoryId '1510563876' } | Should Throw
        foreach ($other in @($url.Replace('https:','http:'), $url.Replace('1510563876','0'), $url.Replace('tmaproduction.','elsewhere.'),
            $url.Replace('https://','https://user@'), $url.Replace('.net/', '.net:444/'), $url.Replace('.json.sn','.exe'))) {
            { Test-GitHubReleaseUri -Uri $other @check } | Should Throw
        }
    }
}

Describe 'Доступность диагностики и очистка окна' {
    It 'различает недоступный и отсутствующий драйвер, не выдаёт ошибку прокси за прямое подключение' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext -Sandbox $sb
            (Get-NetFixStatus $ctx).WinDivertUnavailable | Should Be $false
            $ctx.ServiceRunner | Add-Member ScriptMethod GetWinDivertInfo { throw 'Отказано в доступе' } -Force
            $ctx.ProxyProvider | Add-Member ScriptMethod GetActiveProxy { throw 'secret.test' } -Force
            $status = Get-NetFixStatus $ctx
            $status.WinDivertUnavailable | Should Be $true
            $banner = Get-NetFixProxyBanner -Context $ctx -ProxyInfo $status.ProxyStatus
            $banner | Should Match 'Не удалось прочитать'
            $banner | Should Not Match 'secret.test'
            (Get-NetFixProxyBanner -Context $ctx) | Should Be $banner
        } finally { $sb.Dispose() }
    }

    It 'читает локальный список один раз и не включает его в статус' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext -Sandbox $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'ALT2'
            Mock Get-AutoHostlistDomains { 'private.test' }
            $domains = @()
            $status = Get-NetFixStatus -Context $ctx -AutoHostlistDomains ([ref]$domains)
            $status.AutoHostlistCount | Should Be 1
            $domains[0] | Should Be 'private.test'
            ($status | ConvertTo-Json -Depth 6) | Should Not Match 'private\.test'
            Assert-MockCalled Get-AutoHostlistDomains -Times 1 -Exactly -Scope It
        } finally { $sb.Dispose() }
    }

    It 'освобождает все объекты при сбое закрытия фонового сеанса' {
        $worker = [pscustomobject]@{}
        foreach ($name in @('Ps','Rs','Cts')) {
            $resource = [pscustomobject]@{ Disposed = $false }
            $resource | Add-Member ScriptMethod Dispose { $this.Disposed = $true }
            $worker | Add-Member NoteProperty $name $resource
        }
        $worker.Rs | Add-Member ScriptMethod Close { throw 'Сеанс уже остановлен' }
        Close-GuiWorker -Worker $worker
        foreach ($name in @('Ps','Rs','Cts')) { $worker.$name.Disposed | Should Be $true }
    }
}

Describe 'Согласованность службы и папки запуска' {
    It 'не подтверждает установленную версию по оставшемуся журналу без службы' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts
        try {
            $ctx = New-TestNetFixContext -Sandbox $sb
            Install-NetFix -Context $ctx -AutoConfirm -TargetProfile 'VPN-Safe'
            $ctx.ServiceRunner._services.Remove($ctx.ServiceName)
            $status = Get-NetFixStatus $ctx
            $status.InstallStatus | Should Be 'Incomplete'
            $status.InstalledVersion | Should Be ''
            $info = [pscustomobject]@{Version=[version]$ctx.AppVersion; UpToDate=$true}
            (Get-NetFixUpdateMessage $ctx $info) | Should Match 'Не удалось подтвердить установку'
        } finally { $sb.Dispose() }
    }

    It 'восстанавливает папку при блокировке второго файла и не заменяет более новую версию' {
        $sb = New-NetFixTestSandbox -CopyPayload -CopyScripts -CopyLaunchers
        try {
            $ctx = New-TestNetFixContext -Sandbox $sb
            $dst = Join-Path $sb.WorkDir 'Старая папка'
            Copy-DirectoryExact -SourceDir $sb.PackDir -DestDir $dst
            $manifest = Join-Path $dst 'SHA256SUMS.txt'
            $lines = [IO.File]::ReadAllText($manifest)
            $first = Join-Path $dst 'CHECK.bat'
            $lock = Join-Path $dst 'INSTALL.bat'
            foreach ($path in @($first,$lock)) {
                $before = Get-FileSha256 $path
                [IO.File]::AppendAllText($path, 'rem local test')
                $lines = $lines.Replace($before,(Get-FileSha256 $path))
            }
            [IO.File]::WriteAllText($manifest,$lines)
            $checkHash = Get-FileSha256 $first
            $oldManifest = Get-FileSha256 $manifest
            $stream = [IO.File]::Open($lock,'Open','Read','Read')
            try { Sync-PackFolder -TargetBase $dst -Context $ctx } finally { $stream.Dispose() }
            (Get-FileSha256 $first) | Should Be $checkHash
            (Get-FileSha256 $manifest) | Should Be $oldManifest

            $ver = $ctx.AppVersion
            $ctx.AppVersion = '1.0.0'
            Sync-PackFolder -TargetBase $dst -Context $ctx
            (Get-FileSha256 $first) | Should Be $checkHash
            (Get-FileSha256 $manifest) | Should Be $oldManifest
            $ctx.AppVersion = $ver
            Sync-PackFolder -TargetBase $dst -Context $ctx
            (Get-FileSha256 $first) | Should Be (Get-FileSha256 (Join-Path $sb.PackDir 'CHECK.bat'))
            (Get-FileSha256 $manifest) | Should Be (Get-FileSha256 (Join-Path $sb.PackDir 'SHA256SUMS.txt'))
        } finally { $sb.Dispose() }
    }
}
