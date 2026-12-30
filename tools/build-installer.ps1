#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$OutDir = '',
    [string]$CompilerPath = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not $OutDir) { $OutDir = Join-Path $root 'dist' }
$OutDir = (Resolve-Path -LiteralPath $OutDir).ProviderPath
. (Join-Path $root 'scripts\NetFix.Core.ps1')

# ISCC и все его модули берутся из проверенного переносного дистрибутива.
# Для локальной повторной сборки допустим тот же компилятор из доверенного каталога.
function Get-SetupCompiler([string]$Stage, [string]$Compiler) {
    if (-not $compiler) {
        $url = 'https://github.com/jrsoftware/issrc/releases/download/is-7_1_1/innosetup-7.1.1-x64.exe'
        $file = Join-Path $Stage 'innosetup-7.1.1-x64.exe'
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $file -TimeoutSec 120
        Test-NetFixFileHash $file '8a5a6711c3766a6e5fb74f280ba0e3551e719ce94538d901fdbd1f8f9920b3f0'
        $sig = Get-AuthenticodeSignature -LiteralPath $file
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.GetNameInfo('SimpleName',$false) -ne 'Pyrsys B.V.') {
            throw 'Не удалось подтвердить подпись дистрибутива Inno Setup.'
        }
        $folder = Join-Path $Stage 'compiler'
        $params = '/PORTABLE=1 /CURRENTUSER /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /DIR="' + $folder + '"'
        $p = Start-Process -FilePath $file -ArgumentList $params -WorkingDirectory $Stage -WindowStyle Hidden -PassThru
        try {
            if (-not $p.WaitForExit(120000)) { throw 'Превышено время подготовки Inno Setup.' }
            if ($p.ExitCode -ne 0) { throw "Не удалось подготовить Inno Setup. Код $($p.ExitCode)." }
        } finally { $p.Dispose() }
        $compiler = Join-Path $folder 'ISCC.exe'
    }
    $compiler = (Resolve-Path -LiteralPath $compiler).ProviderPath
    Test-NetFixFileHash $compiler 'e0f9f1dc32032650c6629f6dee41eb6d20ba140e4e3c07c25d8a24f9ba781644'
    return $compiler
}

function Expand-VerifiedNetFixRelease([string]$Folder, $Meta) {
    # Разрешаем только файлы поставки. Даже изменённый ZIP не может записать свой сценарий Inno Setup.
    $files = @{}
    foreach ($rel in (Get-NetFixShellFiles)) { $files[$rel.Replace('\','/')] = $true }
    foreach ($rel in $script:NetFixDefaultFiles.Keys) { $files['payload/' + $rel.Replace('\','/')] = $true }
    $files['SHA256SUMS.txt'] = $true
    $archive = Join-Path $OutDir $Meta.asset
    Test-NetFixFileHash $archive $Meta.sha256
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $prefix = 'NetFix-FriendPack-' + $Meta.version + '/'
        $total = 0L
        foreach ($entry in $zip.Entries) {
            if (-not $entry.FullName.StartsWith($prefix, [StringComparison]::Ordinal)) { throw 'Неожиданная папка ZIP.' }
            $name = $entry.FullName.Substring($prefix.Length)
            $total += $entry.Length
            if (-not $files.ContainsKey($name) -or $total -gt 64MB) { throw "Недопустимый состав ZIP. Файл $name." }
            $files.Remove($name)
            $dst = Join-Path $Folder $name
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$dst,$false)
        }
    } finally { $zip.Dispose() }
    if ($files.Count) { throw 'В архиве отсутствуют обязательные файлы.' }
    $sums = Join-Path $Folder 'SHA256SUMS.txt'
    Test-NetFixFileHash $sums $Meta.sums_sha256
    foreach ($line in [IO.File]::ReadAllLines($sums)) {
        if ($line -cnotmatch '^([a-f0-9]{64})  (.+)$') { throw 'Повреждён манифест ZIP.' }
        $name = $Matches[2].Replace('/','\')
        $expected = $Matches[1]
        Assert-NetFixRelativePath $name
        Test-NetFixFileHash (Join-Path $Folder $name) $expected
    }
}

# Значок панели в тех же цветах и с тем же знаком N, что и в окне приложения.
function New-NetFixSetupIcon {
    [CmdletBinding(SupportsShouldProcess=$true)]
    param([string]$Path)
    if (-not $PSCmdlet.ShouldProcess($Path, 'Создать значок панели')) { return }
    Add-Type -AssemblyName System.Drawing
    $sizes = @(16,24,32,48,64,128,256)
    $images = [Collections.Generic.List[byte[]]]::new()
    foreach ($side in $sizes) {
        $bmp = [Drawing.Bitmap]::new($side,$side)
        $g = [Drawing.Graphics]::FromImage($bmp)
        $pen = [Drawing.Pen]::new([Drawing.Color]::White,2.5)
        $fill = [Drawing.SolidBrush]::new([Drawing.Color]::FromArgb(30,81,210))
        $shape = [Drawing.Drawing2D.GraphicsPath]::new()
        $buf = [IO.MemoryStream]::new()
        try {
            $g.SmoothingMode = 'AntiAlias'
            $g.ScaleTransform($side/32.0,$side/32.0)
            $shape.AddArc(0,0,14,14,180,90)
            $shape.AddArc(18,0,14,14,270,90)
            $shape.AddArc(18,18,14,14,0,90)
            $shape.AddArc(0,18,14,14,90,90)
            $shape.CloseFigure()
            $g.FillPath($fill,$shape)
            $pen.LineJoin = 'Round'
            $pen.StartCap = 'Round'
            $pen.EndCap = 'Round'
            $g.DrawLines($pen,[Drawing.Point[]]@(
                [Drawing.Point]::new(12,21), [Drawing.Point]::new(9,21), [Drawing.Point]::new(9,10),
                [Drawing.Point]::new(23,22), [Drawing.Point]::new(23,11), [Drawing.Point]::new(20,11)))
            $bmp.Save($buf,[Drawing.Imaging.ImageFormat]::Png)
            $images.Add($buf.ToArray())
        } finally { $buf.Dispose(); $shape.Dispose(); $fill.Dispose(); $pen.Dispose(); $g.Dispose(); $bmp.Dispose() }
    }
    $writer = [IO.BinaryWriter]::new([IO.File]::Open($Path,'CreateNew','Write','None'))
    try {
        $writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$sizes.Count)
        $offset = 6 + 16 * $sizes.Count
        for ($i=0; $i -lt $sizes.Count; $i++) {
            $v = [byte]($sizes[$i] % 256)
            $writer.Write([byte[]]@($v,$v,0,0))
            $writer.Write([uint16]1); $writer.Write([uint16]32)
            $writer.Write([uint32]$images[$i].Length); $writer.Write([uint32]$offset)
            $offset += $images[$i].Length
        }
        foreach ($image in $images) { $writer.Write($image) }
    } finally { $writer.Dispose() }
}

# Старые клиенты принимают в tools только .ps1 при обновлении по архиву тега.
$definition = @'
#define AppVersion "@VERSION@"
#define PowerShell "{sys}\WindowsPowerShell\v1.0\powershell.exe"
#define LaunchArgs '-NoLogo -NoProfile -STA -ExecutionPolicy RemoteSigned -File ""{app}\scripts\NetFix.ps1"" -Action Gui'
[Setup]
AppId=NetFix.FriendPack.Panel
AppName=NetFix FriendPack
AppVersion={#AppVersion}
AppPublisher=NetFix FriendPack
AppPublisherURL=https://github.com/Patobann/NetFix-FriendPack
AppUpdatesURL=https://github.com/Patobann/NetFix-FriendPack/releases
VersionInfoVersion={#AppVersion}.0
VersionInfoDescription=NetFix FriendPack
OutputBaseFilename=NetFix-Setup
OutputDir=out
SetupIconFile=NetFix.ico
SetupArchitecture=x64
ArchitecturesAllowed=x64os
MinVersion=10.0.14393
PrivilegesRequired=lowest
DefaultDirName={localappdata}\Programs\NetFix FriendPack
UsePreviousAppDir=no
DisableDirPage=yes
DisableProgramGroupPage=yes
DisableReadyPage=yes
DisableWelcomePage=yes
UsePreviousTasks=yes
UninstallDisplayIcon={app}\NetFix.ico
UninstallDisplayName=NetFix FriendPack
AppMutex=Local\NetFixFriendPack2_Panel
SetupMutex=Local\NetFixFriendPack2_Setup
CloseApplications=no
RestartApplications=no
Compression=lzma2
SolidCompression=yes
WizardStyle=modern dynamic

[Languages]
Name: "ru"; MessagesFile: "compiler:Languages\Russian.isl"

[Messages]
WizardSelectTasks=Установка NetFix FriendPack {#AppVersion}
SelectTasksDesc=Панель управления появится в меню «Пуск». Для установки службы потребуется подтверждение Windows.
FinishedHeadingLabel=Панель NetFix установлена
FinishedLabel=Откройте NetFix и нажмите «Установить / Обновить службу». Подтвердите запрос Windows и проверьте нужный сайт или звонок. Если всё работает, выберите «Да».
ConfirmUninstall=Удалить панель NetFix и ярлыки? Если служба установлена, её можно будет удалить отдельно.

[Tasks]
Name: "desktopicon"; Description: "Создать ярлык на рабочем столе"

[Files]
Source: "pack\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs
Source: "NetFix.ico"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{userprograms}\NetFix FriendPack"; Filename: "{#PowerShell}"; Parameters: "{#LaunchArgs}"; WorkingDir: "{app}"; IconFilename: "{app}\NetFix.ico"; Flags: runminimized
Name: "{userdesktop}\NetFix FriendPack"; Filename: "{#PowerShell}"; Parameters: "{#LaunchArgs}"; WorkingDir: "{app}"; IconFilename: "{app}\NetFix.ico"; Flags: runminimized; Tasks: desktopicon

[Run]
Filename: "{#PowerShell}"; Parameters: "{#LaunchArgs}"; WorkingDir: "{app}"; Description: "Открыть NetFix для настройки службы"; Flags: nowait postinstall skipifsilent runminimized

[Code]
function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  Folder, ScriptPath, Prefix, V: String;
  Lines: TArrayOfString;
  I: Integer;
  OldVersion, Target: Int64;
begin
  Result := '';
  Folder := ExpandConstant('{app}');
  if not DirExists(Folder) then exit;
  Result := 'Папка уже занята. Проверьте прежнюю установку NetFix. Файлы не изменены.';
  if not FileExists(Folder + '\unins000.dat') then exit;
  ScriptPath := Folder + '\scripts\NetFix.ps1';
  if not LoadStringsFromFile(ScriptPath, Lines) then exit;
  Prefix := '$script:AppVersion=' + #39;
  for I := 0 to GetArrayLength(Lines)-1 do
    if Pos(Prefix, Lines[I]) = 1 then begin
      V := Copy(Lines[I], Length(Prefix)+1, Length(Lines[I])-Length(Prefix)-1);
      if not StrToVersion(V, OldVersion) or not StrToVersion('{#AppVersion}', Target) then exit;
      if ComparePackedVersion(OldVersion, Target) > 0 then
        Result := 'На этом компьютере установлена более новая панель NetFix ' + V + '.'
      else Result := '';
      exit;
    end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Rescue, Args: String;
  Code: Integer;
begin
  { Удаление панели пользователя само по себе не даёт разрешения удалить общую службу. }
  if (CurUninstallStep <> usPostUninstall) or UninstallSilent then exit;
  if not RegKeyExists(HKLM, 'SYSTEM\CurrentControlSet\Services\NetFixFriendPack2') then exit;
  if SuppressibleMsgBox('Удалить также службу NetFix для всех пользователей компьютера и вернуть прежние настройки? Нажмите «Нет», чтобы оставить службу и удалить только панель.',
      mbConfirmation, MB_YESNO or MB_DEFBUTTON2, IDNO) <> IDYES then exit;
  Rescue := ExpandConstant('{commonpf64}\NetFix FriendPack 2');
  Args := '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File "' + Rescue + '\scripts\NetFix.ps1" -Action Undo';
  if FileExists(Rescue + '\scripts\NetFix.ps1') then
    if ShellExec('runas', ExpandConstant('{#PowerShell}'), Args, ExpandConstant('{sys}'), SW_SHOWNORMAL, ewWaitUntilTerminated, Code) then
      if Code = 0 then exit;
  MsgBox('Удаление службы не подтверждено. Проверьте её состояние и при необходимости запустите ' + Rescue + '\UNDO.bat.', mbError, MB_OK);
end;
'@

$metaFile = Join-Path $OutDir 'release.json'
$meta = Get-Content -LiteralPath $metaFile -Encoding UTF8 -Raw | ConvertFrom-Json
if ($meta.format -cne 'NetFix-Release-1' -or $meta.version -cnotmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}\z' -or
    $meta.asset -cne "NetFix-FriendPack-$($meta.version).zip" -or $meta.tag -cne "v$($meta.version)") {
    throw 'Сначала соберите ZIP через tools\build-release.ps1.'
}
$base = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')
$name = 'netfix-setup-' + [guid]::NewGuid().ToString('N')
$stage = Join-Path $base $name
if (Test-Path -LiteralPath $stage) { throw 'Папка сборки уже существует.' }
Assert-PlainPath $stage
[void][IO.Directory]::CreateDirectory($stage)
try {
    Expand-VerifiedNetFixRelease (Join-Path $stage 'pack') $meta
    $compiler = Get-SetupCompiler -Stage $stage -Compiler $CompilerPath
    New-NetFixSetupIcon (Join-Path $stage 'NetFix.ico')
    $iss = Join-Path $stage 'NetFix.iss'
    [IO.File]::WriteAllText($iss, $definition.Replace('@VERSION@',$meta.version), [Text.UTF8Encoding]::new($true))
    & $compiler '-ni' '-q' $iss
    if ($LASTEXITCODE) { throw "Inno Setup завершился с кодом $LASTEXITCODE." }
    $fileName = 'NetFix-Setup.exe'
    $output = Join-Path $OutDir $fileName
    $built = Join-Path $stage "out\$fileName"
    $hash = Get-FileSha256 $built
    $size = (Get-Item -LiteralPath $built).Length
    $meta | Add-Member -NotePropertyName setup -NotePropertyValue $fileName -Force
    $meta | Add-Member -NotePropertyName setup_sha256 -NotePropertyValue $hash -Force
    $meta | Add-Member -NotePropertyName setup_bytes -NotePropertyValue $size -Force
    $enc = [Text.UTF8Encoding]::new($false)
    Write-NetFixBytes (Join-Path $OutDir 'SHA256SUMS.txt') ([IO.File]::ReadAllBytes((Join-Path $stage 'pack\SHA256SUMS.txt')))
    Write-NetFixBytes $output ([IO.File]::ReadAllBytes($built))
    Write-NetFixBytes "$output.sha256" ($enc.GetBytes("$hash  $fileName`r`n"))
    Write-NetFixBytes $metaFile ($enc.GetBytes(($meta | ConvertTo-Json -Depth 4) + "`r`n"))
    Test-NetFixFileHash $output $hash
    Write-Output "[OK] $fileName v$($meta.version) ($size bytes) SHA-256 $hash"
} finally {
    if ([IO.Directory]::Exists($stage) -and [IO.Path]::GetFullPath($stage) -ceq "$base\$name" -and $name -cmatch '^netfix-setup-[a-f0-9]{32}$') {
        Assert-NetFixPlainTree $stage
        Remove-Item -LiteralPath $stage -Force -Recurse -ErrorAction Stop
    }
}
