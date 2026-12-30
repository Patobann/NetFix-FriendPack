#requires -Version 5.1
Set-StrictMode -Version Latest

function Get-NetFixForbiddenPatterns {
    $z = 'C:' + '\\zapret-pack'
    $h = 'D:' + '\\HarnessData'
    return @($z, $h)
}

function Test-FileEncodingAndAst {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [ValidateSet('PS1', 'BAT', 'UTF8NoBom')][string]$Kind = 'PS1',
        [switch]$RequireCyrillic,
        [switch]$CheckSafetyRules
    )

    $errors = [Collections.Generic.List[string]]::new()
    if (-not [IO.File]::Exists($Path)) {
        $errors.Add("File not found: $Path")
        return [pscustomobject]@{ Ok = $false; Path = $Path; Errors = $errors.ToArray() }
    }

    $bytes = [IO.File]::ReadAllBytes($Path)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)

    if ($Kind -eq 'PS1' -and -not $hasBom) {
        $errors.Add("Missing UTF-8 BOM in PS1 file: $Path")
    } elseif ($Kind -in @('BAT', 'UTF8NoBom') -and $hasBom) {
        $errors.Add("Unexpected UTF-8 BOM in $Kind file: $Path")
    }

    $offset = if ($hasBom) { 3 } else { 0 }
    $strictUtf8 = [Text.UTF8Encoding]::new($false, $true)
    $text = ''
    try {
        $text = $strictUtf8.GetString($bytes, $offset, $bytes.Length - $offset)
    } catch {
        $errors.Add("Invalid UTF-8 byte sequence in $Path : $($_.Exception.Message)")
        return [pscustomobject]@{ Ok = $false; Path = $Path; Errors = $errors.ToArray() }
    }

    if ($text.IndexOf([char]0xFFFD) -ge 0) {
        $errors.Add("Replacement character U+FFFD detected in $Path")
    }

    # Check strict CRLF line endings
    if ($text -match '(?<!\r)\n' -or $text -match '\r(?!\n)') {
        $errors.Add("Non-CRLF line ending detected in $Path")
    }

    if ($RequireCyrillic -and $text -notmatch '[\u0400-\u04FF]') {
        $errors.Add("Expected Cyrillic text not found in $Path")
    }

    if ($Kind -eq 'PS1') {
        $tokens = $null
        $parseErrors = $null
        [void][Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$parseErrors)
        if ($parseErrors -and $parseErrors.Count -gt 0) {
            foreach ($pe in $parseErrors) {
                $errors.Add("AST error at line $($pe.Extent.StartLineNumber): $($pe.Message)")
            }
        }
    }

    if ($CheckSafetyRules) {
        $inlineCsRx = ('Add' + '-Type\b[^\r\n]*-Type' + 'Definition')
        if ($text -match $inlineCsRx) {
            $errors.Add("Forbidden inline C# detected in $Path")
        }
        $hlRx = ('Http' + 'Listener')
        if ($text -match $hlRx) {
            $errors.Add("Forbidden $hlRx reference detected in $Path")
        }
        foreach ($forb in (Get-NetFixForbiddenPatterns)) {
            $rx = [regex]::Escape($forb)
            if ($text -imatch $rx) {
                $errors.Add("Forbidden path reference ($forb) detected in $Path")
            }
        }
    }

    return [pscustomobject]@{
        Ok     = ($errors.Count -eq 0)
        Path   = $Path
        Errors = $errors.ToArray()
    }
}

function Assert-FileEncodingAndAst {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [ValidateSet('PS1', 'BAT', 'UTF8NoBom')][string]$Kind = 'PS1',
        [switch]$RequireCyrillic,
        [switch]$CheckSafetyRules
    )
    $res = Test-FileEncodingAndAst -Path $Path -Kind $Kind -RequireCyrillic:$RequireCyrillic -CheckSafetyRules:$CheckSafetyRules
    if (-not $res.Ok) {
        throw ("Encoding/AST check failed for $Path : " + ($res.Errors -join '; '))
    }
    return $res
}

function Test-BatLauncherContract {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [switch]$RequireTitleVersion,
        [switch]$RequireHeaderVersion,
        [switch]$RequireChcp65001
    )
    $encCheck = Test-FileEncodingAndAst -Path $Path -Kind 'BAT'
    $errors = [Collections.Generic.List[string]]::new()
    foreach ($e in $encCheck.Errors) { $errors.Add($e) }

    if ([IO.File]::Exists($Path)) {
        $text = [IO.File]::ReadAllText($Path, [Text.UTF8Encoding]::new($false))
        if ($text -match '(?i)-WindowStyle\s+Hidden') {
            $errors.Add("Forbidden '-WindowStyle Hidden' found in $Path")
        }
        if ($text -notmatch '(?m)^:missing\r?$') {
            $errors.Add("Missing ':missing' extraction guard label in $Path")
        }
        if ($text -notmatch 'Please extract the entire ZIP into a normal folder first\.') {
            $errors.Add("Missing standard extraction guard message in $Path")
        }
        if ($RequireTitleVersion -and $text -notmatch '(?m)^title NetFix FriendPack \d+(?:\.\d+){1,2} - .+\r?$') {
            $errors.Add("Missing build-release compatible title line in $Path")
        }
        if ($RequireHeaderVersion -and $text -notmatch '(?m)^echo NetFix FriendPack \d+(?:\.\d+){1,2} / .+\r?$') {
            $errors.Add("Missing build-release compatible echo header line in $Path")
        }
        if ($RequireChcp65001 -and $text -notmatch '(?im)^chcp 65001\b') {
            $errors.Add("Missing 'chcp 65001' in $Path")
        }
    }

    return [pscustomobject]@{
        Ok     = ($errors.Count -eq 0)
        Path   = $Path
        Errors = $errors.ToArray()
    }
}

function Copy-DirectoryExact {
    param(
        [Parameter(Mandatory = $true)][string]$SourceDir,
        [Parameter(Mandatory = $true)][string]$DestDir
    )
    $srcFull = [IO.Path]::GetFullPath($SourceDir).TrimEnd('\') + '\'
    [void][IO.Directory]::CreateDirectory($DestDir)
    foreach ($f in [IO.Directory]::EnumerateFiles($SourceDir, '*', [IO.SearchOption]::AllDirectories)) {
        $rel = $f.Substring($srcFull.Length)
        $dst = Join-Path $DestDir $rel
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
        [IO.File]::Copy($f, $dst, $true)
    }
}

function New-NetFixTestSandbox {
    param(
        [string]$RepoRoot = '',
        [switch]$CopyPayload,
        [switch]$CopyScripts,
        [switch]$CopyLaunchers
    )
    if (-not $RepoRoot) {
        $RepoRoot = Split-Path -Parent $PSScriptRoot
    }

    $id = [guid]::NewGuid().ToString('N')
    $root = Join-Path ([IO.Path]::GetTempPath()) ("netfix-test-$id")
    $packDir = Join-Path $root 'pack'
    $installDir = Join-Path $root 'install'
    $engineRoot = Join-Path $root 'engine'
    $workDir = Join-Path $root 'work'

    foreach ($d in @($root, $packDir, $installDir, $engineRoot, $workDir)) {
        [void][IO.Directory]::CreateDirectory($d)
    }

    if ($CopyPayload) {
        $srcPayload = Join-Path $RepoRoot 'payload'
        if ([IO.Directory]::Exists($srcPayload)) {
            Copy-DirectoryExact -SourceDir $srcPayload -DestDir (Join-Path $packDir 'payload')
        }
    }
    if ($CopyScripts) {
        $srcScripts = Join-Path $RepoRoot 'scripts'
        if ([IO.Directory]::Exists($srcScripts)) {
            Copy-DirectoryExact -SourceDir $srcScripts -DestDir (Join-Path $packDir 'scripts')
        }
    }
    if ($CopyLaunchers) {
        foreach ($f in @('START.bat', 'GUI.bat', 'INSTALL.bat', 'CHECK.bat', 'OPTIONS.bat', 'UPDATE.bat', 'UNDO.bat', 'README.txt', 'PILOT-RU.md', 'LICENSE.txt', 'UPDATE-REPO.txt', 'SHA256SUMS.txt')) {
            $src = Join-Path $RepoRoot $f
            if ([IO.File]::Exists($src)) {
                [IO.File]::Copy($src, (Join-Path $packDir $f), $true)
            }
        }
    }

    $sb = [pscustomobject]@{
        Root       = $root
        PackDir    = $packDir
        InstallDir = $installDir
        EngineRoot = $engineRoot
        WorkDir    = $workDir
        RepoRoot   = $RepoRoot
    }
    $sb | Add-Member -MemberType ScriptMethod -Name 'Dispose' -Value {
        if ($this.Root -and [IO.Directory]::Exists($this.Root)) {
            Remove-Item -LiteralPath $this.Root -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    return $sb
}

function Remove-NetFixTestSandbox {
    param([psobject]$Sandbox)
    if ($null -eq $Sandbox) { return }
    if ($Sandbox.Root -and [IO.Directory]::Exists($Sandbox.Root)) {
        Remove-Item -LiteralPath $Sandbox.Root -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function New-TestZipFromDirectory {
    param(
        [Parameter(Mandatory = $true)][string]$SourceDir,
        [Parameter(Mandatory = $true)][string]$ZipPath,
        [switch]$IncludeBaseDirectory
    )
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $parent = [IO.Path]::GetDirectoryName($ZipPath)
    if ($parent) { [void][IO.Directory]::CreateDirectory($parent) }
    if ([IO.File]::Exists($ZipPath)) { [IO.File]::Delete($ZipPath) }
    [IO.Compression.ZipFile]::CreateFromDirectory(
        $SourceDir,
        $ZipPath,
        [IO.Compression.CompressionLevel]::Optimal,
        [bool]$IncludeBaseDirectory
    )
    return $ZipPath
}

function New-MockServiceRunner {
    param(
        [string]$PersistPath = ''
    )
    $obj = [pscustomobject]@{
        PersistPath = $PersistPath
        _services   = @{}
        _winDivert  = $null
        _conflicts  = @()
        _nextPid    = 41000
        Calls       = [Collections.Generic.List[psobject]]::new()
        Faults      = @{
            FailOnCreate        = $false
            FailOnDelete        = $false
            FailOnStart         = $false
            FailStartCount      = 0
            FailStartMessage    = 'Mock service start failed'
            FailOnStop          = $false
            FailOnSetMode       = $false
            FailOnSetImage      = $false
            FailOnResetWinDivert = $false
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name '_Persist' -Value {
        if (-not $this.PersistPath) { return }
        $dir = [IO.Path]::GetDirectoryName($this.PersistPath)
        if ($dir) { [void][IO.Directory]::CreateDirectory($dir) }
        $snap = [ordered]@{
            Services  = $this._services
            WinDivert = $this._winDivert
        }
        [IO.File]::WriteAllText($this.PersistPath, ($snap | ConvertTo-Json -Depth 6), [Text.UTF8Encoding]::new($false))
    }

    $obj | Add-Member -MemberType ScriptMethod -Name '_Record' -Value {
        param([string]$Op, [hashtable]$ArgsMap)
        $this.Calls.Add([pscustomobject]@{
            Op        = $Op
            Args      = $ArgsMap
            Timestamp = [DateTime]::UtcNow.ToString('o')
        })
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'SeedService' -Value {
        param(
            [string]$Name,
            [string]$Mode = 'auto',
            [string]$Image = '',
            [string]$Status = 'Running',
            [int]$DependentCount = 0,
            [int]$ProcessId = 0
        )
        if ($Status -eq 'Running' -and $ProcessId -le 0) {
            $ProcessId = $this._nextPid
            $this._nextPid++
        }
        $this._services[$Name] = [pscustomobject]@{
            Mode           = $Mode
            Image          = $Image
            Status         = $Status
            DependentCount = $DependentCount
            ProcessId      = $ProcessId
        }
        $this._Persist()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'GetService' -Value {
        param([string]$Name)
        $this._Record('GetService', @{ Name = $Name })
        if (-not $this._services.ContainsKey($Name)) { return $null }
        $s = $this._services[$Name]
        return [pscustomobject]@{
            Mode           = [string]$s.Mode
            Image          = [string]$s.Image
            Status         = [string]$s.Status
            DependentCount = [int]$s.DependentCount
            ProcessId      = [int]$s.ProcessId
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'CreateService' -Value {
        param([string]$Name, [string]$DisplayName, [string]$BinaryPath, [string]$StartupMode)
        $this._Record('CreateService', @{ Name = $Name; DisplayName = $DisplayName; BinaryPath = $BinaryPath; StartupMode = $StartupMode })
        if ($this.Faults.FailOnCreate) { throw "Mock CreateService failure for $Name" }
        if ($this._services.ContainsKey($Name)) { throw "Service $Name already exists" }
        $mode = switch ($StartupMode) {
            'Automatic' { 'auto' }
            'Manual'    { 'demand' }
            'Disabled'  { 'disabled' }
            default     { $StartupMode }
        }
        $this._services[$Name] = [pscustomobject]@{
            Mode           = $mode
            Image          = $BinaryPath
            Status         = 'Stopped'
            DependentCount = 0
            ProcessId      = 0
        }
        $this._Persist()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'DeleteService' -Value {
        param([string]$Name)
        $this._Record('DeleteService', @{ Name = $Name })
        if ($this.Faults.FailOnDelete) { throw "Mock DeleteService failure for $Name" }
        [void]$this._services.Remove($Name)
        $this._Persist()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'StartService' -Value {
        param([string]$Name)
        $this._Record('StartService', @{ Name = $Name })
        if ($this.Faults.FailStartCount -gt 0) {
            $this.Faults.FailStartCount--
            throw $this.Faults.FailStartMessage
        }
        if ($this.Faults.FailOnStart) { throw $this.Faults.FailStartMessage }
        if (-not $this._services.ContainsKey($Name)) { throw "Service $Name does not exist" }
        $s = $this._services[$Name]
        if ($s.Mode -eq 'disabled') { throw "Service $Name is disabled" }
        $s.Status = 'Running'
        if ($s.ProcessId -le 0) {
            $s.ProcessId = $this._nextPid
            $this._nextPid++
        }
        $this._Persist()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'StopService' -Value {
        param([string]$Name)
        $this._Record('StopService', @{ Name = $Name })
        if ($this.Faults.FailOnStop) { throw "Mock StopService failure for $Name" }
        if (-not $this._services.ContainsKey($Name)) { return }
        $s = $this._services[$Name]
        if ($s.DependentCount -gt 0) { throw "Service $Name has dependent services" }
        $s.Status = 'Stopped'
        $s.ProcessId = 0
        $this._Persist()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'SetStartMode' -Value {
        param([string]$Name, [string]$Mode)
        $this._Record('SetStartMode', @{ Name = $Name; Mode = $Mode })
        if ($this.Faults.FailOnSetMode) { throw "Mock SetStartMode failure for $Name" }
        if (-not $this._services.ContainsKey($Name)) { throw "Service $Name does not exist" }
        $this._services[$Name].Mode = $Mode
        $this._Persist()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'SetImagePath' -Value {
        param([string]$Name, [string]$BinaryPath)
        $this._Record('SetImagePath', @{ Name = $Name; BinaryPath = $BinaryPath })
        if ($this.Faults.FailOnSetImage) { throw "Mock SetImagePath failure for $Name" }
        if (-not $this._services.ContainsKey($Name)) { throw "Service $Name does not exist" }
        $this._services[$Name].Image = $BinaryPath
        $this._Persist()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'GetWinDivertInfo' -Value {
        $this._Record('GetWinDivertInfo', @{})
        return $this._winDivert
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'ResetOwnedWinDivert' -Value {
        param([string]$EngineRoot, $State)
        $this._Record('ResetOwnedWinDivert', @{ EngineRoot = $EngineRoot })
        if ($this.Faults.FailOnResetWinDivert) { throw 'Mock ResetOwnedWinDivert failure' }
        $this._winDivert = $null
        $this._Persist()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'GetConflictingProcesses' -Value {
        param([int[]]$ExceptPids)
        $this._Record('GetConflictingProcesses', @{ ExceptPids = $ExceptPids })
        if (-not $ExceptPids) { $ExceptPids = @() }
        return @($this._conflicts | Where-Object { $_.Id -notin $ExceptPids })
    }

    return $obj
}

function New-MockPolicyStore {
    param(
        [bool]$DomainJoined = $false,
        [int[]]$ChromeVersions = @(131),
        [int[]]$FirefoxVersions = @(133)
    )
    $obj = [pscustomobject]@{
        DomainJoined    = $DomainJoined
        ForeignPolicies = @{ Chrome = $false; Firefox = $false }
        BrowserVersions = @{ Chrome = $ChromeVersions; Firefox = $FirefoxVersions }
        _values         = @{ Chrome = @{}; Firefox = @{} }
        Calls           = [Collections.Generic.List[psobject]]::new()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'IsDomainJoined' -Value {
        return [bool]$this.DomainJoined
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'HasAnyForeignPolicy' -Value {
        param([string]$Browser)
        return [bool]($this.ForeignPolicies.ContainsKey($Browser) -and $this.ForeignPolicies[$Browser])
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'GetInstalledBrowserVersions' -Value {
        param([string]$Browser)
        if ($this.BrowserVersions.ContainsKey($Browser)) {
            return [int[]]@($this.BrowserVersions[$Browser])
        }
        return [int[]]@()
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'ReadValue' -Value {
        param([string]$Browser, [string]$Name)
        $this.Calls.Add([pscustomobject]@{ Op = 'ReadValue'; Browser = $Browser; Name = $Name })
        if ($this._values.ContainsKey($Browser) -and $this._values[$Browser].ContainsKey($Name)) {
            $v = $this._values[$Browser][$Name]
            return [pscustomobject]@{ Kind = [string]$v.Kind; Value = $v.Value }
        }
        return $null
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'WriteValue' -Value {
        param([string]$Browser, [string]$Name, [string]$Kind, $Value)
        $this.Calls.Add([pscustomobject]@{ Op = 'WriteValue'; Browser = $Browser; Name = $Name; Kind = $Kind; Value = $Value })
        if (-not $this._values.ContainsKey($Browser)) { $this._values[$Browser] = @{} }
        $this._values[$Browser][$Name] = [pscustomobject]@{ Kind = $Kind; Value = $Value }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'DeleteValue' -Value {
        param([string]$Browser, [string]$Name)
        $this.Calls.Add([pscustomobject]@{ Op = 'DeleteValue'; Browser = $Browser; Name = $Name })
        if ($this._values.ContainsKey($Browser) -and $this._values[$Browser].ContainsKey($Name)) {
            [void]$this._values[$Browser].Remove($Name)
        }
    }

    $obj | Add-Member -MemberType ScriptMethod -Name 'DeleteKeyIfEmpty' -Value {
        param([string]$Browser)
        $this.Calls.Add([pscustomobject]@{ Op = 'DeleteKeyIfEmpty'; Browser = $Browser })
    }

    return $obj
}

function New-MockProxyProvider {
    param(
        [bool]$ProxyEnable = $true,
        [string]$ProxyServer = 'http://127.0.0.1:12334',
        [string]$ProxyOverride = '',
        [string]$EnvHttpProxy = '',
        [string]$EnvHttpsProxy = ''
    )
    $disp = if ($ProxyEnable -and $ProxyServer) { "ProxyEnable=1 ($ProxyServer)" } else { 'ProxyEnable=0 (прямое подключение)' }
    $obj = [pscustomobject]@{
        State = [pscustomobject]@{
            ProxyEnable   = $ProxyEnable
            ProxyServer   = $ProxyServer
            ProxyOverride = $ProxyOverride
            EnvHttpProxy  = $EnvHttpProxy
            EnvHttpsProxy = $EnvHttpsProxy
            DisplayText   = $disp
        }
    }
    $obj | Add-Member -MemberType ScriptMethod -Name 'GetActiveProxy' -Value {
        return $this.State
    }
    return $obj
}

function New-MockDryRunRunner {
    param(
        [bool]$ShouldFail = $false,
        [int]$FailExitCode = 1,
        [string]$StdErr = 'Mock dry-run validation failed',
        [scriptblock]$Validator = $null
    )
    $obj = [pscustomobject]@{
        ShouldFail   = $ShouldFail
        FailExitCode = $FailExitCode
        StdErr       = $StdErr
        Validator    = $Validator
        Calls        = [Collections.Generic.List[psobject]]::new()
    }
    $obj | Add-Member -MemberType ScriptMethod -Name 'TestArgs' -Value {
        param([string]$Winws2Exe, [string]$ArgsFilePath, [string]$WorkingDir)
        $argsText = if ($ArgsFilePath -and [IO.File]::Exists($ArgsFilePath)) {
            [IO.File]::ReadAllText($ArgsFilePath, [Text.UTF8Encoding]::new($false))
        } else { '' }

        $this.Calls.Add([pscustomobject]@{
            Winws2Exe    = $Winws2Exe
            ArgsFilePath = $ArgsFilePath
            WorkingDir   = $WorkingDir
            ArgsText     = $argsText
        })

        if ($this.ShouldFail) {
            return [pscustomobject]@{ ExitCode = [int]$this.FailExitCode; StdOut = ''; StdErr = [string]$this.StdErr }
        }
        if (-not $Winws2Exe -or -not [IO.File]::Exists($Winws2Exe)) {
            return [pscustomobject]@{ ExitCode = 2; StdOut = ''; StdErr = "winws2.exe missing: $Winws2Exe" }
        }
        if (-not $ArgsFilePath -or -not [IO.File]::Exists($ArgsFilePath) -or [string]::IsNullOrWhiteSpace($argsText)) {
            return [pscustomobject]@{ ExitCode = 3; StdOut = ''; StdErr = "Args file missing or empty: $ArgsFilePath" }
        }
        if ($argsText -notmatch '--chdir="[^"]+"') {
            return [pscustomobject]@{ ExitCode = 4; StdOut = ''; StdErr = 'Missing --chdir in args' }
        }
        if ($this.Validator) {
            $vRes = & $this.Validator $Winws2Exe $ArgsFilePath $WorkingDir $argsText
            if ($null -ne $vRes) { return $vRes }
        }
        return [pscustomobject]@{ ExitCode = 0; StdOut = 'dry-run ok'; StdErr = '' }
    }
    return $obj
}

function New-MockEndpointConfig {
    param(
        [string]$GitHubApiBase = 'https://api.github.com',
        [string]$GitHubCodeloadBase = 'https://codeload.github.com',
        [string]$GitHubWebBase = 'https://github.com',
        [string]$FlowsealRepo = 'Flowseal/zapret-discord-youtube',
        [bool]$AllowTestLoopbackHttp = $true,
        [bool]$StrictGitHubHosts = $false,
        [bool]$ForbidReleaseAssetsForNetFixUpdate = $true,
        [scriptblock]$OnRequest = $null
    )
    return [pscustomobject]@{
        GitHubApiBase                     = $GitHubApiBase
        GitHubCodeloadBase                = $GitHubCodeloadBase
        GitHubWebBase                     = $GitHubWebBase
        FlowsealRepo                      = $FlowsealRepo
        AllowTestLoopbackHttp             = $AllowTestLoopbackHttp
        StrictGitHubHosts                 = $StrictGitHubHosts
        ForbidReleaseAssetsForNetFixUpdate = $ForbidReleaseAssetsForNetFixUpdate
        OnRequest                         = $OnRequest
    }
}

function New-TestNetFixContext {
    param(
        [Parameter(Mandatory = $true)][psobject]$Sandbox,
        [psobject]$ServiceRunner = $null,
        [psobject]$PolicyStore = $null,
        [psobject]$ProxyProvider = $null,
        [psobject]$DryRunRunner = $null,
        [psobject]$EndpointConfig = $null,
        [string]$ServiceName = 'NetFixFriendPack2',
        [string]$LegacyServiceName = 'zapret'
    )
    if (-not $ServiceRunner) { $ServiceRunner = New-MockServiceRunner -PersistPath (Join-Path $Sandbox.InstallDir 'mock-services.json') }
    if (-not $PolicyStore) { $PolicyStore = New-MockPolicyStore }
    if (-not $ProxyProvider) { $ProxyProvider = New-MockProxyProvider }
    if (-not $DryRunRunner) { $DryRunRunner = New-MockDryRunRunner }
    if (-not $EndpointConfig) { $EndpointConfig = New-MockEndpointConfig }

    if (Get-Command New-NetFixContext -ErrorAction SilentlyContinue) {
        return (New-NetFixContext `
            -BaseDir $Sandbox.PackDir `
            -InstallDir $Sandbox.InstallDir `
            -EngineRoot $Sandbox.EngineRoot `
            -ServiceName $ServiceName `
            -LegacyServiceName $LegacyServiceName `
            -IsSandbox:$true `
            -ServiceRunner $ServiceRunner `
            -PolicyStore $PolicyStore `
            -ProxyProvider $ProxyProvider `
            -DryRunRunner $DryRunRunner `
            -EndpointConfig $EndpointConfig)
    }

    return [pscustomobject]@{
        BaseDir           = $Sandbox.PackDir
        InstallDir        = $Sandbox.InstallDir
        EngineRoot        = $Sandbox.EngineRoot
        ServiceName       = $ServiceName
        LegacyServiceName = $LegacyServiceName
        IsSandbox         = $true
        ServiceRunner     = $ServiceRunner
        PolicyStore       = $PolicyStore
        ProxyProvider     = $ProxyProvider
        DryRunRunner      = $DryRunRunner
        EndpointConfig    = $EndpointConfig
    }
}

function New-ValidDnsReplyBytes {
    param(
        [Parameter(Mandatory = $true)][byte[]]$QueryBytes,
        [string]$IpV4 = '93.184.216.34'
    )
    if ($QueryBytes.Length -lt 17) { throw 'Invalid DNS query packet length' }
    $ipBytes = ([Net.IPAddress]::Parse($IpV4)).GetAddressBytes()
    if ($ipBytes.Length -ne 4) { throw "Expected IPv4 address, got $IpV4" }

    # Walk QNAME starting at byte 12 to find end of question section (QTYPE + QCLASS = 4 bytes)
    $pos = 12
    while ($pos -lt $QueryBytes.Length -and $QueryBytes[$pos] -ne 0) {
        $len = [int]$QueryBytes[$pos]
        $pos += ($len + 1)
    }
    $qEnd = $pos + 5 # null byte + QTYPE(2) + QCLASS(2)
    if ($qEnd -gt $QueryBytes.Length) { throw 'Malformed QNAME in DNS query' }

    $ms = [IO.MemoryStream]::new()
    try {
        # Header (12 bytes): ID(2), Flags(0x81,0x80), QD=1, AN=1, NS=0, AR=0
        $ms.WriteByte($QueryBytes[0])
        $ms.WriteByte($QueryBytes[1])
        $ms.WriteByte(0x81)
        $ms.WriteByte(0x80)
        $ms.WriteByte(0x00); $ms.WriteByte(0x01)
        $ms.WriteByte(0x00); $ms.WriteByte(0x01)
        $ms.WriteByte(0x00); $ms.WriteByte(0x00)
        $ms.WriteByte(0x00); $ms.WriteByte(0x00)
        # Question section verbatim
        $ms.Write($QueryBytes, 12, $qEnd - 12)
        # Answer RR: Pointer to offset 12 (0xC0 0x0C), TYPE A (1), CLASS IN (1), TTL 60, RDLENGTH 4, IP
        $ans = [byte[]]@(
            0xC0, 0x0C,
            0x00, 0x01,
            0x00, 0x01,
            0x00, 0x00, 0x00, 0x3C,
            0x00, 0x04,
            $ipBytes[0], $ipBytes[1], $ipBytes[2], $ipBytes[3]
        )
        $ms.Write($ans, 0, $ans.Length)
        return $ms.ToArray()
    } finally {
        $ms.Dispose()
    }
}

function New-StunBindingSuccessBytes {
    param(
        [Parameter(Mandatory = $true)][byte[]]$RequestBytes
    )
    if ($RequestBytes.Length -lt 20) { throw 'STUN request shorter than 20 bytes' }
    $resp = New-Object byte[] 20
    $resp[0] = 0x01
    $resp[1] = 0x01 # Binding Success Response
    $resp[2] = 0x00
    $resp[3] = 0x00 # Payload length 0
    $resp[4] = 0x21
    $resp[5] = 0x12
    $resp[6] = 0xA4
    $resp[7] = 0x42 # Magic cookie 0x2112A442
    [Array]::Copy($RequestBytes, 8, $resp, 8, 12)
    return $resp
}

function Start-MockTcpHttpServer {
    param(
        [hashtable]$Routes = @{},
        [scriptblock]$Handler = $null
    )

    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    $hits = [Collections.Concurrent.ConcurrentQueue[psobject]]::new()
    $stop = [Threading.ManualResetEventSlim]::new($false)
    $rs = [RunspaceFactory]::CreateRunspace()
    $rs.Open()
    $ps = [PowerShell]::Create()
    $ps.Runspace = $rs

    $serverLoop = {
        param($listener, $hits, $stop, $routes, $handlerText)

        $buildDnsReply = {
            param([byte[]]$qBytes, [string]$ipStr)
            if ($null -eq $qBytes -or $qBytes.Length -lt 17) { return $null }
            $ipBytes = ([Net.IPAddress]::Parse($ipStr)).GetAddressBytes()
            $pos = 12
            while ($pos -lt $qBytes.Length -and $qBytes[$pos] -ne 0) {
                $pos += ([int]$qBytes[$pos] + 1)
            }
            $qEnd = $pos + 5
            if ($qEnd -gt $qBytes.Length) { return $null }
            $ms = [IO.MemoryStream]::new()
            try {
                $ms.WriteByte($qBytes[0]); $ms.WriteByte($qBytes[1])
                $ms.WriteByte(0x81); $ms.WriteByte(0x80)
                $ms.WriteByte(0x00); $ms.WriteByte(0x01)
                $ms.WriteByte(0x00); $ms.WriteByte(0x01)
                $ms.WriteByte(0x00); $ms.WriteByte(0x00)
                $ms.WriteByte(0x00); $ms.WriteByte(0x00)
                $ms.Write($qBytes, 12, $qEnd - 12)
                $ans = [byte[]]@(0xC0, 0x0C, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x3C, 0x00, 0x04, $ipBytes[0], $ipBytes[1], $ipBytes[2], $ipBytes[3])
                $ms.Write($ans, 0, $ans.Length)
                return $ms.ToArray()
            } finally { $ms.Dispose() }
        }

        $customHandler = if ($handlerText) { [scriptblock]::Create($handlerText) } else { $null }

        while (-not $stop.IsSet) {
            if (-not $listener.Pending()) {
                Start-Sleep -Milliseconds 10
                continue
            }
            $client = $null
            try {
                $client = $listener.AcceptTcpClient()
                $client.ReceiveTimeout = 5000
                $client.SendTimeout = 5000
                $stream = $client.GetStream()

                # Read raw HTTP request headers up to \r\n\r\n
                $headerBuf = [Collections.Generic.List[byte]]::new()
                $tmp = New-Object byte[] 1
                while ($headerBuf.Count -lt 65536) {
                    $r = $stream.Read($tmp, 0, 1)
                    if ($r -le 0) { break }
                    $b = $tmp[0]
                    $headerBuf.Add($b)
                    $c = $headerBuf.Count
                    if ($c -ge 4 -and $headerBuf[$c - 4] -eq 13 -and $headerBuf[$c - 3] -eq 10 -and $headerBuf[$c - 2] -eq 13 -and $headerBuf[$c - 1] -eq 10) {
                        break
                    }
                }
                if ($headerBuf.Count -eq 0) { continue }
                $headerText = [Text.Encoding]::ASCII.GetString($headerBuf.ToArray())
                $lines = $headerText -split "`r`n"
                $reqLine = $lines[0]
                $parts = $reqLine -split ' ', 3
                $method = if ($parts.Count -ge 1) { $parts[0].ToUpperInvariant() } else { 'GET' }
                $rawTarget = if ($parts.Count -ge 2) { $parts[1] } else { '/' }
                $hdrMap = @{}
                $contentLength = 0
                for ($i = 1; $i -lt $lines.Count; $i++) {
                    $ln = $lines[$i]
                    if (-not $ln) { continue }
                    $idx = $ln.IndexOf(':')
                    if ($idx -gt 0) {
                        $k = $ln.Substring(0, $idx).Trim()
                        $v = $ln.Substring($idx + 1).Trim()
                        $hdrMap[$k.ToLowerInvariant()] = $v
                        if ($k -ieq 'Content-Length') {
                            [void][int]::TryParse($v, [ref]$contentLength)
                        }
                    }
                }
                $reqBody = New-Object byte[] 0
                if ($contentLength -gt 0 -and $contentLength -le 1048576) {
                    $reqBody = New-Object byte[] $contentLength
                    $readTotal = 0
                    while ($readTotal -lt $contentLength) {
                        $n = $stream.Read($reqBody, $readTotal, $contentLength - $readTotal)
                        if ($n -le 0) { break }
                        $readTotal += $n
                    }
                }

                $pathOnly = $rawTarget
                $queryStr = ''
                $qIdx = $rawTarget.IndexOf('?')
                if ($qIdx -ge 0) {
                    $pathOnly = $rawTarget.Substring(0, $qIdx)
                    $queryStr = $rawTarget.Substring($qIdx + 1)
                }

                $reqObj = [pscustomobject]@{
                    Method       = $method
                    RawTarget    = $rawTarget
                    Path         = $pathOnly
                    Query        = $queryStr
                    Host         = if ($hdrMap.ContainsKey('host')) { $hdrMap['host'] } else { '' }
                    Headers      = $hdrMap
                    BodyBytes    = $reqBody
                    TimestampUtc = [DateTime]::UtcNow.ToString('o')
                }
                $hits.Enqueue($reqObj)

                # Resolve route
                $spec = $null
                if ($customHandler) {
                    $spec = & $customHandler $reqObj
                }
                if (-not $spec -and $routes) {
                    foreach ($key in @("$method $rawTarget", "$method $pathOnly", $rawTarget, $pathOnly, '*')) {
                        if ($routes.ContainsKey($key)) {
                            $spec = $routes[$key]
                            break
                        }
                    }
                }
                if (-not $spec) {
                    $spec = @{ StatusCode = 404; StatusText = 'Not Found'; ContentType = 'text/plain; charset=utf-8'; BodyText = "Not found: $rawTarget" }
                }

                $mode = if ($spec.ContainsKey('Mode') -and $spec['Mode']) { [string]$spec['Mode'] } else { 'Normal' }
                $statusCode = if ($spec.ContainsKey('StatusCode')) { [int]$spec['StatusCode'] } else { 200 }
                $statusText = if ($spec.ContainsKey('StatusText') -and $spec['StatusText']) { [string]$spec['StatusText'] } else {
                    switch ($statusCode) { 200 { 'OK' } 301 { 'Moved Permanently' } 302 { 'Found' } 403 { 'Forbidden' } 404 { 'Not Found' } 500 { 'Internal Server Error' } default { 'Status' } }
                }
                $contentType = if ($spec.ContainsKey('ContentType') -and $spec['ContentType']) { [string]$spec['ContentType'] } else { 'application/octet-stream' }
                $extraHeaders = if ($spec.ContainsKey('Headers') -and $spec['Headers']) { $spec['Headers'] } else { @{} }

                if ($mode -eq 'Doh') {
                    $dnsQueryBytes = $null
                    if ($method -eq 'POST' -and $reqBody.Length -ge 17) {
                        $dnsQueryBytes = $reqBody
                    } elseif ($queryStr -match '(?:^|&)dns=([^&]+)') {
                        $b64 = $Matches[1].Replace('-', '+').Replace('_', '/')
                        switch ($b64.Length % 4) { 2 { $b64 += '==' } 3 { $b64 += '=' } }
                        $dnsQueryBytes = [Convert]::FromBase64String($b64)
                    }
                    $ipStr = if ($spec.ContainsKey('AnswerIp') -and $spec['AnswerIp']) { [string]$spec['AnswerIp'] } else { '93.184.216.34' }
                    $replyBytes = & $buildDnsReply $dnsQueryBytes $ipStr
                    if ($null -eq $replyBytes) {
                        $statusCode = 400; $statusText = 'Bad Request'; $contentType = 'text/plain'
                        $replyBytes = [Text.Encoding]::ASCII.GetBytes('Bad DNS query')
                    } else {
                        $statusCode = 200; $statusText = 'OK'; $contentType = 'application/dns-message'
                    }
                    $hdrSb = [Text.StringBuilder]::new()
                    [void]$hdrSb.Append("HTTP/1.1 $statusCode $statusText`r`nContent-Type: $contentType`r`nContent-Length: $($replyBytes.Length)`r`nConnection: close`r`n`r`n")
                    $hb = [Text.Encoding]::ASCII.GetBytes($hdrSb.ToString())
                    $stream.Write($hb, 0, $hb.Length)
                    $stream.Write($replyBytes, 0, $replyBytes.Length)
                    $stream.Flush()
                } elseif ($mode -eq 'StallAfter16KB' -or $mode -eq 'RstAfter16KB') {
                    $totalLen = if ($spec.ContainsKey('TotalBytes')) { [int]$spec['TotalBytes'] } else { 40960 }
                    $prefixLen = if ($spec.ContainsKey('PrefixBytes')) { [int]$spec['PrefixBytes'] } else { 16384 }
                    $hdr = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: application/octet-stream`r`nContent-Length: $totalLen`r`nConnection: close`r`n`r`n")
                    $chunk = New-Object byte[] $prefixLen
                    for ($k = 0; $k -lt $prefixLen; $k++) { $chunk[$k] = 0x41 }
                    $stream.Write($hdr, 0, $hdr.Length)
                    $stream.Write($chunk, 0, $chunk.Length)
                    $stream.Flush()
                    if ($mode -eq 'RstAfter16KB') {
                        Start-Sleep -Milliseconds 30
                        $client.Client.LingerState = [Net.Sockets.LingerOption]::new($true, 0)
                        $client.Close()
                        $client = $null
                    } else {
                        $stallMs = if ($spec.ContainsKey('StallMs')) { [int]$spec['StallMs'] } else { 12000 }
                        $waited = 0
                        while (-not $stop.IsSet -and $waited -lt $stallMs) {
                            Start-Sleep -Milliseconds 50
                            $waited += 50
                        }
                    }
                } else {
                    $bodyBytes = New-Object byte[] 0
                    if ($mode -eq 'Large40KB') {
                        $sz = if ($spec.ContainsKey('TotalBytes')) { [int]$spec['TotalBytes'] } else { 40960 }
                        $bodyBytes = New-Object byte[] $sz
                        for ($k = 0; $k -lt $sz; $k++) { $bodyBytes[$k] = 0x42 }
                    } elseif ($spec.ContainsKey('BodyBytes') -and $null -ne $spec['BodyBytes']) {
                        $bodyBytes = [byte[]]$spec['BodyBytes']
                    } elseif ($spec.ContainsKey('BodyText') -and $null -ne $spec['BodyText']) {
                        $bodyBytes = [Text.Encoding]::UTF8.GetBytes([string]$spec['BodyText'])
                    }

                    $hdrSb = [Text.StringBuilder]::new()
                    [void]$hdrSb.Append("HTTP/1.1 $statusCode $statusText`r`n")
                    [void]$hdrSb.Append("Content-Type: $contentType`r`n")
                    [void]$hdrSb.Append("Content-Length: $($bodyBytes.Length)`r`n")
                    foreach ($hk in $extraHeaders.Keys) {
                        [void]$hdrSb.Append("$hk`: $($extraHeaders[$hk])`r`n")
                    }
                    [void]$hdrSb.Append("Connection: close`r`n`r`n")
                    $hb = [Text.Encoding]::ASCII.GetBytes($hdrSb.ToString())
                    $stream.Write($hb, 0, $hb.Length)
                    if ($bodyBytes.Length -gt 0) {
                        $stream.Write($bodyBytes, 0, $bodyBytes.Length)
                    }
                    $stream.Flush()
                }
            } catch {
                # Ignore transient socket close during shutdown or RST
            } finally {
                if ($client) { try { $client.Close() } catch {} }
            }
        }
    }

    $handlerText = if ($Handler) { $Handler.ToString() } else { '' }
    $null = $ps.AddScript($serverLoop).AddArgument($listener).AddArgument($hits).AddArgument($stop).AddArgument($Routes).AddArgument($handlerText)
    $ar = $ps.BeginInvoke()

    $srv = [pscustomobject]@{
        Port      = $port
        BaseUrl   = "http://127.0.0.1:$port"
        _listener = $listener
        _hits     = $hits
        _stop     = $stop
        _ps       = $ps
        _rs       = $rs
        _ar       = $ar
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'GetHits' -Value {
        return @($this._hits.ToArray())
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'HitCount' -Value {
        return [int]$this._hits.Count
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'ClearHits' -Value {
        $item = $null
        while ($this._hits.TryDequeue([ref]$item)) {}
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'Stop' -Value {
        if ($this._stop) { $this._stop.Set() }
        if ($this._listener) { try { $this._listener.Stop() } catch {} }
        if ($this._ar) { try { $null = $this._ar.AsyncWaitHandle.WaitOne(2000) } catch {} }
        if ($this._ps) { try { $this._ps.Dispose() } catch {} }
        if ($this._rs) { try { $this._rs.Close(); $this._rs.Dispose() } catch {} }
        if ($this._stop) { try { $this._stop.Dispose() } catch {} }
        $this._listener = $null; $this._ps = $null; $this._rs = $null; $this._stop = $null; $this._ar = $null
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'Dispose' -Value { $this.Stop() }
    return $srv
}

function Start-MockTrapProxy {
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $port = $listener.LocalEndpoint.Port
    $hits = [Collections.Concurrent.ConcurrentQueue[psobject]]::new()
    $stop = [Threading.ManualResetEventSlim]::new($false)
    $rs = [RunspaceFactory]::CreateRunspace()
    $rs.Open()
    $ps = [PowerShell]::Create()
    $ps.Runspace = $rs

    $loop = {
        param($listener, $hits, $stop)
        while (-not $stop.IsSet) {
            if (-not $listener.Pending()) {
                Start-Sleep -Milliseconds 10
                continue
            }
            $client = $null
            try {
                $client = $listener.AcceptTcpClient()
                $client.ReceiveTimeout = 3000
                $stream = $client.GetStream()
                $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::ASCII, $false, 4096, $true)
                $reqLine = $reader.ReadLine()
                if (-not $reqLine) { continue }
                $hdrs = @{}
                while ($true) {
                    $ln = $reader.ReadLine()
                    if ([string]::IsNullOrEmpty($ln)) { break }
                    $idx = $ln.IndexOf(':')
                    if ($idx -gt 0) {
                        $hdrs[$ln.Substring(0, $idx).Trim().ToLowerInvariant()] = $ln.Substring($idx + 1).Trim()
                    }
                }
                $parts = $reqLine -split ' ', 3
                $hits.Enqueue([pscustomobject]@{
                    RequestLine  = $reqLine
                    Method       = if ($parts.Count -ge 1) { $parts[0] } else { '' }
                    Target       = if ($parts.Count -ge 2) { $parts[1] } else { '' }
                    Host         = if ($hdrs.ContainsKey('host')) { $hdrs['host'] } else { '' }
                    TimestampUtc = [DateTime]::UtcNow.ToString('o')
                })
                if ($parts.Count -ge 1 -and $parts[0] -ieq 'CONNECT') {
                    $resp = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 502 Bad Gateway`r`nContent-Length: 14`r`nConnection: close`r`n`r`nTRAP_PROXY_HIT")
                } else {
                    $resp = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 200 OK`r`nContent-Type: text/plain`r`nContent-Length: 14`r`nConnection: close`r`n`r`nTRAP_PROXY_HIT")
                }
                $stream.Write($resp, 0, $resp.Length)
                $stream.Flush()
            } catch {
            } finally {
                if ($client) { try { $client.Close() } catch {} }
            }
        }
    }
    $null = $ps.AddScript($loop).AddArgument($listener).AddArgument($hits).AddArgument($stop)
    $ar = $ps.BeginInvoke()

    $proxy = [pscustomobject]@{
        Port      = $port
        ProxyUri  = "http://127.0.0.1:$port"
        _listener = $listener
        _hits     = $hits
        _stop     = $stop
        _ps       = $ps
        _rs       = $rs
        _ar       = $ar
    }
    $proxy | Add-Member -MemberType ScriptMethod -Name 'GetHits' -Value { return @($this._hits.ToArray()) }
    $proxy | Add-Member -MemberType ScriptMethod -Name 'HitCount' -Value { return [int]$this._hits.Count }
    $proxy | Add-Member -MemberType ScriptMethod -Name 'ClearHits' -Value {
        $item = $null
        while ($this._hits.TryDequeue([ref]$item)) {}
    }
    $proxy | Add-Member -MemberType ScriptMethod -Name 'Stop' -Value {
        if ($this._stop) { $this._stop.Set() }
        if ($this._listener) { try { $this._listener.Stop() } catch {} }
        if ($this._ar) { try { $null = $this._ar.AsyncWaitHandle.WaitOne(2000) } catch {} }
        if ($this._ps) { try { $this._ps.Dispose() } catch {} }
        if ($this._rs) { try { $this._rs.Close(); $this._rs.Dispose() } catch {} }
        if ($this._stop) { try { $this._stop.Dispose() } catch {} }
        $this._listener = $null; $this._ps = $null; $this._rs = $null; $this._stop = $null; $this._ar = $null
    }
    $proxy | Add-Member -MemberType ScriptMethod -Name 'Dispose' -Value { $this.Stop() }
    return $proxy
}

# Вымышленный релиз всегда новее тестируемого пакета, в том числе в день смены версии.
function Get-TestUpgradeVersion {
    param([Parameter(Mandatory=$true)][version]$Installed)
    return [version]::new($Installed.Major, $Installed.Minor, ($Installed.Build + 1)).ToString()
}

function Start-MockGitHubServerSuite {
    param(
        [string]$Repo = 'Patobann/NetFix-FriendPack',
        [string]$Tag = 'v2.2.0',
        [string]$ZipPath = '',
        [string]$SumsText = '',
        [string]$ReleaseNotes = 'Test Release',
        [bool]$Draft = $false,
        [bool]$Prerelease = $false,
        [string]$FlowsealRepo = 'Flowseal/zapret-discord-youtube',
        [string]$FlowsealTag = '1.9.5',
        [string]$FlowsealZipPath = '',
        [string]$FlowsealAssetDigest = ''
    )

    $zipBytes = if ($ZipPath -and [IO.File]::Exists($ZipPath)) { [IO.File]::ReadAllBytes($ZipPath) } else { [byte[]]@(0x50, 0x4B, 0x05, 0x06, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) }
    $sumsBytes = [Text.UTF8Encoding]::new($false).GetBytes($SumsText)
    $sumsB64 = [Convert]::ToBase64String($sumsBytes)

    $trapSrv = Start-MockTcpHttpServer -Routes @{
        '*' = @{ StatusCode = 403; ContentType = 'text/plain'; BodyText = 'TRAP_RELEASE_ASSETS_FORBIDDEN' }
    }

    $verClean = $Tag.TrimStart('v')
    $assetName = "NetFix-FriendPack-$verClean.zip"
    $apiRoutes = @{}
    $latestPayload = ([ordered]@{
        tag_name   = $Tag
        name       = "NetFix FriendPack $Tag"
        body       = $ReleaseNotes
        draft      = $Draft
        prerelease = $Prerelease
        assets     = @(
            @{
                name                 = $assetName
                browser_download_url = "$($trapSrv.BaseUrl)/$Repo/releases/download/$Tag/$assetName"
                size                 = $zipBytes.Length
            }
        )
    } | ConvertTo-Json -Depth 6)

    # Только тестовый сервер. У вымышленного содержимого нет подписи настоящего издателя.
    $mockHash = Get-NetFixBytesHash $sumsBytes
    $apiRoutes["GET /repos/$Repo/commits/$Tag"] = @{ StatusCode = 200; BodyText = ('b' * 40) }
    $apiRoutes["GET /repos/$Repo/attestations/sha256:$($mockHash)?per_page=5"] = @{
        StatusCode = 200; ContentType = 'application/json'
        BodyText = (@{ attestations = @(@{ bundle = @{ fixtureHash = $mockHash } }) } | ConvertTo-Json -Depth 6)
    }
    $apiRoutes["GET /repos/$Repo/releases/latest"] = @{ StatusCode = 200; ContentType = 'application/json'; BodyText = $latestPayload }
    $apiRoutes["GET /repos/$Repo/releases/tags/$Tag"] = @{ StatusCode = 200; ContentType = 'application/json'; BodyText = $latestPayload }
    $apiRoutes["GET /repos/$Repo/contents/SHA256SUMS.txt?ref=$Tag"] = @{
        StatusCode  = 200
        ContentType = 'application/json'
        BodyText    = ([ordered]@{ name = 'SHA256SUMS.txt'; encoding = 'base64'; content = $sumsB64 } | ConvertTo-Json -Depth 4)
    }

    $fsZipBytes = if ($FlowsealZipPath -and [IO.File]::Exists($FlowsealZipPath)) { [IO.File]::ReadAllBytes($FlowsealZipPath) } else { [byte[]]@(0x50, 0x4B, 0x05, 0x06, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0) }
    $fsAssetName = "zapret-discord-youtube-$FlowsealTag.zip"
    $fsAssetObj = [ordered]@{
        name                 = $fsAssetName
        browser_download_url = "$($trapSrv.BaseUrl)/$FlowsealRepo/releases/download/$FlowsealTag/$fsAssetName"
        size                 = $fsZipBytes.Length
    }
    if ($FlowsealAssetDigest) { $fsAssetObj['digest'] = $FlowsealAssetDigest }
    $fsPayload = ([ordered]@{
        tag_name   = $FlowsealTag
        name       = "zapret-discord-youtube $FlowsealTag"
        draft      = $false
        prerelease = $false
        immutable  = $true
        assets     = @($fsAssetObj)
    } | ConvertTo-Json -Depth 6)
    $apiRoutes["GET /repos/$FlowsealRepo/releases/latest"] = @{ StatusCode = 200; ContentType = 'application/json'; BodyText = $fsPayload }

    $apiSrv = Start-MockTcpHttpServer -Routes $apiRoutes

    $codeloadRoutes = @{}
    $codeloadRoutes["GET /$Repo/zip/refs/tags/$Tag"] = @{ StatusCode = 200; ContentType = 'application/zip'; BodyBytes = $zipBytes }
    $codeloadRoutes["GET /$FlowsealRepo/zip/refs/tags/$FlowsealTag"] = @{ StatusCode = 200; ContentType = 'application/zip'; BodyBytes = $fsZipBytes }
    $codeloadSrv = Start-MockTcpHttpServer -Routes $codeloadRoutes

    $webRoutes = @{}
    $webRoutes["GET /$Repo/releases/latest"] = @{ StatusCode = 302; Headers = @{ Location = "/$Repo/releases/tag/$Tag" }; BodyText = '' }
    $webSrv = Start-MockTcpHttpServer -Routes $webRoutes
    $webRoutes["GET /$Repo/releases/latest"].Headers.Location = "$($webSrv.BaseUrl)/$Repo/releases/tag/$Tag"

    $epCfg = New-MockEndpointConfig `
        -GitHubApiBase $apiSrv.BaseUrl `
        -GitHubCodeloadBase $codeloadSrv.BaseUrl `
        -GitHubWebBase $webSrv.BaseUrl `
        -FlowsealRepo $FlowsealRepo `
        -AllowTestLoopbackHttp $true `
        -StrictGitHubHosts $false `
        -ForbidReleaseAssetsForNetFixUpdate $true

    $suite = [pscustomobject]@{
        Api               = $apiSrv
        Codeload          = $codeloadSrv
        Web               = $webSrv
        ReleaseAssetsTrap = $trapSrv
        EndpointConfig    = $epCfg
    }
    $suite | Add-Member -MemberType ScriptMethod -Name 'Stop' -Value {
        if ($this.Api) { $this.Api.Stop() }
        if ($this.Codeload) { $this.Codeload.Stop() }
        if ($this.Web) { $this.Web.Stop() }
        if ($this.ReleaseAssetsTrap) { $this.ReleaseAssetsTrap.Stop() }
    }
    $suite | Add-Member -MemberType ScriptMethod -Name 'Dispose' -Value { $this.Stop() }
    return $suite
}

function Start-MockDnsUdpServer {
    param(
        [ValidateSet('Success', 'Timeout', 'Malformed', 'Bogon')][string]$Mode = 'Success',
        [string]$AnswerIp = '93.184.216.34'
    )

    $ep = [Net.IPEndPoint]::new([Net.IPAddress]::Loopback, 0)
    $udp = [Net.Sockets.UdpClient]::new($ep)
    $udp.Client.ReceiveTimeout = 100
    $port = $udp.Client.LocalEndPoint.Port
    $hits = [Collections.Concurrent.ConcurrentQueue[psobject]]::new()
    $stop = [Threading.ManualResetEventSlim]::new($false)
    $rs = [RunspaceFactory]::CreateRunspace()
    $rs.Open()
    $ps = [PowerShell]::Create()
    $ps.Runspace = $rs

    $loop = {
        param($udp, $hits, $stop, $mode, $answerIp)
        $ipBytes = ([Net.IPAddress]::Parse($answerIp)).GetAddressBytes()
        if ($mode -eq 'Bogon') { $ipBytes = [byte[]]@(127, 0, 0, 1) }

        while (-not $stop.IsSet) {
            $remote = [Net.IPEndPoint]::new([Net.IPAddress]::Any, 0)
            $pkt = $null
            try {
                # Не прерываем ожидание исключением при простое между проверками.
                if (-not $udp.Client.Poll(50000, [Net.Sockets.SelectMode]::SelectRead)) { continue }
                $pkt = $udp.Receive([ref]$remote)
            } catch [Net.Sockets.SocketException] {
                if ($_.Exception.SocketErrorCode -eq [Net.Sockets.SocketError]::TimedOut) { continue }
                break
            } catch {
                break
            }
            if ($null -eq $pkt) { continue }
            $hits.Enqueue([pscustomobject]@{
                RemoteEndPoint = $remote.ToString()
                Length         = $pkt.Length
                Bytes          = $pkt
                TimestampUtc   = [DateTime]::UtcNow.ToString('o')
            })
            if ($mode -eq 'Timeout') { continue }
            if ($mode -eq 'Malformed') {
                $bad = [byte[]]@(1, 2, 3, 4)
                $null = $udp.Send($bad, $bad.Length, $remote)
                continue
            }
            if ($pkt.Length -ge 17) {
                $pos = 12
                while ($pos -lt $pkt.Length -and $pkt[$pos] -ne 0) { $pos += ([int]$pkt[$pos] + 1) }
                $qEnd = $pos + 5
                if ($qEnd -le $pkt.Length) {
                    $ms = [IO.MemoryStream]::new()
                    try {
                        $ms.WriteByte($pkt[0]); $ms.WriteByte($pkt[1])
                        $ms.WriteByte(0x81); $ms.WriteByte(0x80)
                        $ms.WriteByte(0x00); $ms.WriteByte(0x01)
                        $ms.WriteByte(0x00); $ms.WriteByte(0x01)
                        $ms.WriteByte(0x00); $ms.WriteByte(0x00)
                        $ms.WriteByte(0x00); $ms.WriteByte(0x00)
                        $ms.Write($pkt, 12, $qEnd - 12)
                        $ans = [byte[]]@(0xC0, 0x0C, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x00, 0x3C, 0x00, 0x04, $ipBytes[0], $ipBytes[1], $ipBytes[2], $ipBytes[3])
                        $ms.Write($ans, 0, $ans.Length)
                        $reply = $ms.ToArray()
                        $null = $udp.Send($reply, $reply.Length, $remote)
                    } finally { $ms.Dispose() }
                }
            }
        }
    }
    $null = $ps.AddScript($loop).AddArgument($udp).AddArgument($hits).AddArgument($stop).AddArgument($Mode).AddArgument($AnswerIp)
    $ar = $ps.BeginInvoke()

    $srv = [pscustomobject]@{
        Host     = '127.0.0.1'
        Port     = $port
        EndPoint = "127.0.0.1:$port"
        _udp     = $udp
        _hits    = $hits
        _stop    = $stop
        _ps      = $ps
        _rs      = $rs
        _ar      = $ar
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'GetHits' -Value { return @($this._hits.ToArray()) }
    $srv | Add-Member -MemberType ScriptMethod -Name 'HitCount' -Value { return [int]$this._hits.Count }
    $srv | Add-Member -MemberType ScriptMethod -Name 'Stop' -Value {
        if ($this._stop) { $this._stop.Set() }
        if ($this._udp) { try { $this._udp.Close() } catch {} }
        if ($this._ar) { try { $null = $this._ar.AsyncWaitHandle.WaitOne(2000) } catch {} }
        if ($this._ps) { try { $this._ps.Dispose() } catch {} }
        if ($this._rs) { try { $this._rs.Close(); $this._rs.Dispose() } catch {} }
        if ($this._stop) { try { $this._stop.Dispose() } catch {} }
        $this._udp = $null; $this._ps = $null; $this._rs = $null; $this._stop = $null; $this._ar = $null
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'Dispose' -Value { $this.Stop() }
    return $srv
}

function Start-MockStunServer {
    param(
        [ValidateSet('Success', 'Timeout', 'BadTxId')][string]$Mode = 'Success'
    )

    $ep = [Net.IPEndPoint]::new([Net.IPAddress]::Loopback, 0)
    $udp = [Net.Sockets.UdpClient]::new($ep)
    $udp.Client.ReceiveTimeout = 100
    $port = $udp.Client.LocalEndPoint.Port
    $hits = [Collections.Concurrent.ConcurrentQueue[psobject]]::new()
    $stop = [Threading.ManualResetEventSlim]::new($false)
    $rs = [RunspaceFactory]::CreateRunspace()
    $rs.Open()
    $ps = [PowerShell]::Create()
    $ps.Runspace = $rs

    $loop = {
        param($udp, $hits, $stop, $mode)
        while (-not $stop.IsSet) {
            $remote = [Net.IPEndPoint]::new([Net.IPAddress]::Any, 0)
            $pkt = $null
            try {
                # Не прерываем ожидание исключением при простое между проверками.
                if (-not $udp.Client.Poll(50000, [Net.Sockets.SelectMode]::SelectRead)) { continue }
                $pkt = $udp.Receive([ref]$remote)
            } catch [Net.Sockets.SocketException] {
                if ($_.Exception.SocketErrorCode -eq [Net.Sockets.SocketError]::TimedOut) { continue }
                break
            } catch {
                break
            }
            if ($null -eq $pkt) { continue }
            $isBindingReq = ($pkt.Length -ge 20 -and $pkt[0] -eq 0x00 -and $pkt[1] -eq 0x01 -and $pkt[4] -eq 0x21 -and $pkt[5] -eq 0x12 -and $pkt[6] -eq 0xA4 -and $pkt[7] -eq 0x42)
            $hits.Enqueue([pscustomobject]@{
                RemoteEndPoint = $remote.ToString()
                Length         = $pkt.Length
                IsBindingReq   = $isBindingReq
                Bytes          = $pkt
                TimestampUtc   = [DateTime]::UtcNow.ToString('o')
            })
            if ($mode -eq 'Timeout' -or -not $isBindingReq) { continue }

            $resp = New-Object byte[] 20
            $resp[0] = 0x01; $resp[1] = 0x01
            $resp[2] = 0x00; $resp[3] = 0x00
            $resp[4] = 0x21; $resp[5] = 0x12; $resp[6] = 0xA4; $resp[7] = 0x42
            [Array]::Copy($pkt, 8, $resp, 8, 12)
            if ($mode -eq 'BadTxId') {
                $resp[8] = [byte]($resp[8] -bxor 0xFF)
            }
            $null = $udp.Send($resp, $resp.Length, $remote)
        }
    }
    $null = $ps.AddScript($loop).AddArgument($udp).AddArgument($hits).AddArgument($stop).AddArgument($Mode)
    $ar = $ps.BeginInvoke()

    $srv = [pscustomobject]@{
        Host     = '127.0.0.1'
        Port     = $port
        EndPoint = "127.0.0.1:$port"
        _udp     = $udp
        _hits    = $hits
        _stop    = $stop
        _ps      = $ps
        _rs      = $rs
        _ar      = $ar
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'GetHits' -Value { return @($this._hits.ToArray()) }
    $srv | Add-Member -MemberType ScriptMethod -Name 'HitCount' -Value { return [int]$this._hits.Count }
    $srv | Add-Member -MemberType ScriptMethod -Name 'Stop' -Value {
        if ($this._stop) { $this._stop.Set() }
        if ($this._udp) { try { $this._udp.Close() } catch {} }
        if ($this._ar) { try { $null = $this._ar.AsyncWaitHandle.WaitOne(2000) } catch {} }
        if ($this._ps) { try { $this._ps.Dispose() } catch {} }
        if ($this._rs) { try { $this._rs.Close(); $this._rs.Dispose() } catch {} }
        if ($this._stop) { try { $this._stop.Dispose() } catch {} }
        $this._udp = $null; $this._ps = $null; $this._rs = $null; $this._stop = $null; $this._ar = $null
    }
    $srv | Add-Member -MemberType ScriptMethod -Name 'Dispose' -Value { $this.Stop() }
    return $srv
}

function Invoke-InStaThread {
    param(
        [Parameter(Mandatory = $true)][scriptblock]$ScriptBlock,
        [hashtable]$Parameters = @{},
        [int]$TimeoutMs = 30000
    )

    $rs = [RunspaceFactory]::CreateRunspace()
    $rs.ApartmentState = [Threading.ApartmentState]::STA
    $rs.ThreadOptions = [Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $rs.Open()
    $ps = $null
    try {
        $ps = [PowerShell]::Create()
        $ps.Runspace = $rs
        $null = $ps.AddScript($ScriptBlock.ToString())
        if ($Parameters -and $Parameters.Count -gt 0) {
            $null = $ps.AddParameters($Parameters)
        }
        $ar = $ps.BeginInvoke()
        if (-not $ar.AsyncWaitHandle.WaitOne($TimeoutMs)) {
            try { $ps.Stop() } catch {}
            throw "STA thread execution timed out after $TimeoutMs ms"
        }
        $result = $ps.EndInvoke($ar)
        if ($ps.HadErrors -and $ps.Streams.Error.Count -gt 0) {
            $firstErr = $ps.Streams.Error[0]
            if ($firstErr.Exception) { throw $firstErr.Exception }
            throw ($firstErr.ToString())
        }
        return $result
    } finally {
        if ($ps) { try { $ps.Dispose() } catch {} }
        if ($rs) { try { $rs.Close(); $rs.Dispose() } catch {} }
    }
}
