#requires -Version 5.1
# Только одноразовый runner. Не трогаем установленную службу, ярлыки и папки разработчика.
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -cne 'true' -or $env:NETFIX_TEST_HOST -cne 'github-hosted' -or -not [Environment]::Is64BitProcess) {
    throw 'Для этого теста требуется чистая 64-разрядная виртуальная машина GitHub Actions.'
}
$root = Split-Path -Parent $PSScriptRoot
$dist = Join-Path $root 'dist'
$meta = Get-Content -LiteralPath (Join-Path $dist 'release.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$setup = Join-Path $dist 'NetFix-Setup.exe'
$app = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\NetFix FriendPack'
$links = @('Programs','DesktopDirectory') | ForEach-Object { Join-Path ([Environment]::GetFolderPath($_)) 'NetFix FriendPack.lnk' }
$uninstall = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\NetFix.FriendPack.Panel_is1'
$service = 'HKLM:\SYSTEM\CurrentControlSet\Services\NetFixFriendPack2'
$stateFolder = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'NetFix FriendPack 2'
$entry = Join-Path $app 'scripts\NetFix.ps1'
$psExe = Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
$flags = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-'
$policy = Get-ExecutionPolicy -List | Out-String

function Invoke-SetupStep([string]$Path, [string]$Step, [switch]$ExpectRefusal) {
    $log = Join-Path $env:RUNNER_TEMP "netfix-$Step.log"
    $params = $flags + ' /LOG="' + $log + '"'
    if ($Path -eq $setup) { $params += ' /TASKS=desktopicon' }
    $p = Start-Process -FilePath $Path -ArgumentList $params -WorkingDirectory $dist -WindowStyle Hidden -PassThru
    try {
        if (-not $p.WaitForExit(90000)) { throw "Timeout $Step" }
        $code = $p.ExitCode
        if (($ExpectRefusal -and $code -ne 7) -or (-not $ExpectRefusal -and $code -ne 0)) {
            if (Test-Path -LiteralPath $log) { Get-Content -LiteralPath $log -Tail 25 | Write-Output }
            throw "Unexpected exit code $code ($Step)"
        }
    } finally { $p.Dispose() }
    if ((Test-Path -LiteralPath $service) -or (Test-Path -LiteralPath $stateFolder) -or
        (Get-ExecutionPolicy -List | Out-String) -cne $policy) { throw "Unexpected system change ($Step)" }
}

function Assert-PanelContent {
    if ((Get-ItemProperty -LiteralPath $uninstall).DisplayVersion -cne $meta.version) { throw 'Installed version mismatch' }
    $shell = New-Object -ComObject WScript.Shell
    foreach ($path in $links) {
        if (-not [IO.File]::Exists($path)) { throw "Missing $path" }
        $link = $shell.CreateShortcut($path)
        $expected = '-NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File "' + $entry + '" -Action Gui'
        if ($link.Arguments -cne $expected -or $link.TargetPath -ine $psExe -or $link.WorkingDirectory -ine $app -or
            ($link.IconLocation -split ',')[0] -ine (Join-Path $app 'NetFix.ico')) {
            throw "Invalid link $path => $($link.TargetPath) $($link.Arguments) ($($link.WorkingDirectory), $($link.IconLocation))"
        }
    }
    $sums = Join-Path $app 'SHA256SUMS.txt'
    if ((Get-FileHash -LiteralPath $sums).Hash -ine $meta.sums_sha256) { throw 'Installed manifest mismatch' }
    foreach ($line in [IO.File]::ReadAllLines($sums)) {
        if ($line -cnotmatch '^([a-f0-9]{64})  (.+)$') { throw 'Invalid manifest' }
        $file = Join-Path $app $Matches[2]
        if ((Get-FileHash -LiteralPath $file).Hash -ine $Matches[1]) { throw "Installed file mismatch $file" }
    }
    & $psExe -NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File $entry -Action Verify -Offline
    if ($LASTEXITCODE) { throw 'Installed Verify failed' }
}

if ($meta.setup -cne 'NetFix-Setup.exe' -or (Get-FileHash -LiteralPath $setup).Hash -ine $meta.setup_sha256 -or
    (Get-Item -LiteralPath $setup).Length -ne $meta.setup_bytes) { throw 'Installer mismatch' }
foreach ($path in @($app,$uninstall,$service,$stateFolder) + $links) {
    if (Test-Path -LiteralPath $path) { throw "Not a clean runner: $path" }
}
# Даже если путь уже занят чужой папкой, ни один файл в ней не должен меняться.
[void][IO.Directory]::CreateDirectory($app)
$marker = Join-Path $app 'personal.txt'
[IO.File]::WriteAllText($marker, 'preserve')
Invoke-SetupStep $setup 'occupied' -ExpectRefusal
if ([IO.File]::ReadAllText($marker) -cne 'preserve') { throw 'Existing file changed' }
[IO.File]::Delete($marker)
[IO.Directory]::Delete($app, $false)
Invoke-SetupStep $setup 'install'
Assert-PanelContent
Invoke-SetupStep $setup 'reinstall'
Assert-PanelContent

# Более новая панель не должна быть заменена даже при тихом запуске старого установщика.
$original = [IO.File]::ReadAllBytes($entry)
try {
    $newer = [IO.File]::ReadAllText($entry).Replace("`$script:AppVersion='$($meta.version)'","`$script:AppVersion='9999.0.0'")
    if ($newer -notmatch "AppVersion='9999\.0\.0'") { throw 'Missing version' }
    [IO.File]::WriteAllText($entry, $newer, [Text.UTF8Encoding]::new($true))
    Invoke-SetupStep $setup 'downgrade' -ExpectRefusal
    if ([IO.File]::ReadAllText($entry) -cne $newer) { throw 'Newer panel overwritten' }
} finally { [IO.File]::WriteAllBytes($entry, $original) }

Invoke-SetupStep (Join-Path $app 'unins000.exe') 'uninstall'
# После выхода unins000.exe его копия из TEMP ещё удаляет файлы деинсталлятора.
$until = [DateTime]::UtcNow.AddSeconds(15)
while ([IO.Directory]::Exists($app) -and [DateTime]::UtcNow -lt $until) { Start-Sleep -Milliseconds 200 }
foreach ($path in @($app,$uninstall) + $links) {
    if (Test-Path -LiteralPath $path) { throw "Not uninstalled: $path" }
}
Write-Output '[OK] NetFix panel installed, verified, reinstalled and removed. Downgrade refused. No service changes.'

# Сам winws2 требует повышенный токен даже при --dry-run. Запускаем только на одноразовой ВМ.
# Службы, политики и настройки сети остаются подменёнными в тестовом контексте.
. (Join-Path $PSScriptRoot 'TestHelpers.ps1')
foreach ($module in 'Core','Diagnostics','Updater') { . (Join-Path $root "scripts\NetFix.$module.ps1") }
if (-not (Test-NetFixIsElevated)) { throw 'Expected an elevated GitHub-hosted Windows runner' }
$box = New-NetFixTestSandbox -RepoRoot $root -CopyPayload -CopyScripts
try {
    $ctx = New-TestNetFixContext -Sandbox $box
    if (-not $ctx.IsSandbox) { throw 'Expected isolated service runner' }
    Install-NetFix -Context $ctx -TargetProfile 'VPN-Safe' -AutoConfirm
    $ctx.DryRunRunner = New-ProductionDryRunRunner
    foreach ($name in 'Discord-LAN','VPN-Safe') {
        foreach ($enabled in $false,$true) {
            Test-Profile -Name $name -WebLists $enabled -Context $ctx
            if (@(Get-ChildItem -LiteralPath $ctx.RunDir -Filter 'probe-*.args').Count) { throw 'Left a probe file' }
        }
    }
} finally { $box.Dispose() }
if ((Test-Path -LiteralPath $service) -or (Test-Path -LiteralPath $stateFolder)) { throw 'Real service changed' }
Write-Output '[OK] Both profiles passed winws2 dry-run with and without personal lists.'
