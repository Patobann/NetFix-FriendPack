#requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('Install','Check','Options','Undo','Verify','Update','ApplyUpdate')][string]$Action='Check',
    [switch]$ElevatedWindow, [switch]$Interactive, [switch]$Offline,
    [string]$SyncBase=''
)
$ErrorActionPreference='Stop'
$script:AppVersion='2.1.3'
$script:Base=Split-Path -Parent $PSScriptRoot
$script:Self=$PSCommandPath
$script:Root=Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'NetFix FriendPack 2'
$script:EngineRoot=$script:Root
$script:StatePath=Join-Path $Root 'state.json'
$script:Sc=Join-Path ([Environment]::SystemDirectory) 'sc.exe'
$script:Svc='NetFixFriendPack2'
$script:Legacy='zapret'
$script:State=$null
$script:PendingUpdateExec=$null
$script:DelegatedToElevated=$false
$script:Utf8=[Text.UTF8Encoding]::new($false)
$script:Utf8Bom=[Text.UTF8Encoding]::new($true)
$script:Files=[ordered]@{
    'bin\ACTIVE_DISCORD_UDP.bin' = '2fe18b3bd20807d36704d0b072092ee49ae84edca907a4420ab9a0f0f28fddcf'
    'bin\ACTIVE_GAME_UDP.bin' = 'e065870cb0d13152e6132807bbf42218a9e7cd8d96f5602b61674cc540f3a56e'
    'bin\cygwin1.dll' = '103104a52e5293ce418944725df19e2bf81ad9269b9a120d71d39028e821499b'
    'bin\quic_initial_4pda_to.bin' = 'e065870cb0d13152e6132807bbf42218a9e7cd8d96f5602b61674cc540f3a56e'
    'bin\quic_initial_5ka_ru.bin' = '247dcd97f53bfae5482e4b2b66acdb01e48ee6c29c5ca526c9b241fa38c233b5'
    'bin\quic_initial_lemana_pro.bin' = 'c2ff932a40d69a61321c1fa091a6182e16a2fb85f36881b6864f864f07508848'
    'bin\quic_initial_rutube_ru.bin' = '74b1dfbdec125263c9407436658b0a848b8f0a934b8063d11571a6a2146a4a7b'
    'bin\quic_initial_steam_chat_com.bin' = '1da1407166f5d2ade80f1d3c86d828178e13f08050c40fda2b0a4d276318642a'
    'bin\quic_initial_steamcommunity_com.bin' = '2fe18b3bd20807d36704d0b072092ee49ae84edca907a4420ab9a0f0f28fddcf'
    'bin\quic_initial_steamstatic_com.bin' = '4f1468adcc30ac7ffd9e04627c7289968f8c4ae476626d05f282da8064fe64b4'
    'bin\quic_initial_tencent_com.bin' = 'd250051d6200946a7ba0629c59c5641432957fa3513081a6c3c5aaa91a62ac03'
    'bin\quic_initial_www_google_com.bin' = 'f4589c57749f956bb30538197a521d7005f8b0a8723b4707e72405e51ddac50a'
    'bin\quic_initial_www_google_com_2.bin' = '0a396c1cc4114927e543a708cb674cffcf8d88147df5f4871fd7d83d4a3fc1cd'
    'bin\quic_initial_www_google_com_3.bin' = '790ebc8b60f2cf0c84ba6ed3c8ab2573353e4771fb44cb43185b7ef9ba372ce8'
    'bin\stun.bin' = '9cd5469309780ca56c0bd97266524a48c7ee529d02c3179cfecb20b260a59641'
    'bin\stun2.bin' = 'b7c2497496039c541f7337ac8536813f0a1cf52363ab2faa5213b7816d458813'
    'bin\tls_clienthello_4pda_to.bin' = 'eefeaf09dde8d69b1f176212541f63c68b314a33a335eced99a8a29f17254da8'
    'bin\tls_clienthello_5ka_ru.bin' = '1e8871e272591c5a277d38a6166af597c1fecb1cf58e85162e8f1968ec08d018'
    'bin\tls_clienthello_awswaf_com.bin' = '6405e264eff9f33632e727f6d696ff39503d3652f0f0be00921f06f97720a5b0'
    'bin\tls_clienthello_max_ru.bin' = '4ee0870abe0a0128600b0095189987ba1d210dae8bf963bc725aff49cf922624'
    'bin\tls_clienthello_sochi_park.bin' = 'ad552922acfe029521da884ea29f4bb28bb6bdcee9b1a70b46adbfd266c11d4d'
    'bin\tls_clienthello_steam_chat_com.bin' = '388e9a09bb2758ebbce34a0e27d8efa41bbd59954c9c32d8fb74b4bce2d99c67'
    'bin\tls_clienthello_steamstatic_com.bin' = '3f8ba0b0de17a3feda593ef2cd82a1b44ca566f96acaa42f6fccd69f2484ecea'
    'bin\tls_clienthello_teamspeak_com.bin' = '1336b7529c050a9c5a4728368430686311c448d4b3ba61bfc8d1e10a15de438a'
    'bin\tls_clienthello_www_google_com.bin' = '936c2bee4cfb80aa3c426b2dcbcc834b3fbcd1adb17172959dc569c73a14275c'
    'bin\tls_clienthello_www_google_com_2.bin' = 'b307219d4729ca5b2a7de8b905fb896356b29d86163dd6eef06a4c0ea269cf55'
    'bin\tls_clienthello_www_google_com_3.bin' = '05e92aa4d8648b0a9ed29cbab02cb9ac495cb84c07b321715207c13c80489cbc'
    'bin\tls_clienthello_www_sferum_ru.bin' = 'e6dd8d724eecc6a7340bf64e2ebec81c60bc4e078c6f702b4b6ba9bf184180ad'
    'bin\WinDivert.dll' = '16abd6a029e65557c6a309bea7b13bf81fff4e193567582e1cddbf6719f323e0'
    'bin\WinDivert64.sys' = '8da085332782708d8767bcace5327a6ec7283c17cfb85e40b03cd2323a90ddc2'
    'bin\winws2.exe' = '9f25492575ff7c3f9e0d6211daac85704c309a0ca695423f0276d9ebde3156aa'
    'lists\ipset-all.txt' = '19123a22bf1108815c07bda3cda8df282b30bd63e4939949928969c0fd195873'
    'lists\ipset-exclude.txt' = '1d2c30e0c5f6683b050cf3ada6bac5e637a20c875081d9eff718a3c04a570a63'
    'lists\ipset-exclude-user.txt' = '19123a22bf1108815c07bda3cda8df282b30bd63e4939949928969c0fd195873'
    'lists\list-custom-user.txt' = '2658b801240c05512de542bdb7b9f14214ddfd556f8f428dcef385c09e8f3857'
    'lists\list-exclude.txt' = '2f830d9616d9af30a46708972a17d353431276a6a59ffd95738bf891bcf755aa'
    'lists\list-exclude-user.txt' = '9d9832f02f42e60be30f94a7a1b051342db0b1b0092c656a7bc10e730d63b234'
    'lists\list-general.txt' = '1ffe3da68a9f4269f1201112775a7334dd756eda9bfbfdda8bb24de6b4fffd4e'
    'lists\list-general-user.txt' = 'c441e09399a93a87bcab5028ac2638504bda7310c7439d2e5a957672f15e454a'
    'lists\list-google.txt' = '4104b8f5119f76a3642e3176987bbcf817d98daa4899a7ecf9ee2c254958e33b'
    'lua\blobs.lua' = '7442f8f32d4d72ef6b24b754f02c9dbba2e40b0c609865350178a21ac984b18e'
    'lua\quic-upgrade.lua' = '3442b4a6a2cf17231750ea679a46f3f555a664f53b8fbf7d1b4cfb9b6d23c6b1'
    'lua\wssize-compensate.lua' = 'c35f447284eca0c3f17ac8520e004ef88230a74be3863e5dd6ece2d9a8e7b02a'
    'lua\wssize-retry.lua' = 'e4b9c19ce54f1ff5a6e8cd775147fc6e43d8bfeb6f1865210ee67a264a67608e'
    'lua\zapret-antidpi.lua' = 'e4e07321921e8f28d2e93844d51674eddff19901d04f8f659ae06d589edd7ce7'
    'lua\zapret-lib.lua' = '030c92f6b42d98348c4f7d2ffa1a27af6743baa0bb38fa45cc0a08d6b02ea150'
    'profiles\ALT.conf' = '8dacbab602e0e54354d71b934ccf452cb64bf3113c926174966283bd53faed77'
    'profiles\ALT10.conf' = 'f985422b4c717a4dbee8e38b77ed2cc5e681cae5740d45534d7888d35fbe0c34'
    'profiles\ALT11.conf' = 'fbe052702fd0745f1bc8744c18160a35cae39b8adb2dcbcea676cecec8a5f212'
    'profiles\ALT12.conf' = '64c3adc7bdc974d7d867415cabedfd9c006c0de4f930b8bc99e8b1081071e216'
    'profiles\ALT13.conf' = 'edaee1d9207b8d05a10bfffe8a1bd6b4291fc869517f577cc22c6a6929975404'
    'profiles\ALT14.conf' = '5f1d4163e88c04c6f81d98baf565b44779686e67e3d2840cf9d3cfdea92966b4'
    'profiles\ALT2.conf' = '680b335e405995bac06b38b6d6876cec683fa8c556a816822d8bcddefe5db127'
    'profiles\ALT3.conf' = 'df187989a26d2eda4d1b62a414700f32e599ee0724a9d916379644981794c882'
    'profiles\ALT4.conf' = '8fceefb746f04a734e7b07f73bfbdf7c3c3b7c48b35d2157d4aee79fe89c25f0'
    'profiles\ALT5.conf' = '949dd6c290596b2baa3e41825aa6073a89277e1fa547474c1e06749ea8982280'
    'profiles\ALT6.conf' = '083fd6b5e3c18e0a4eefcb735ae894791b508aecc692a0056c14d18e56226345'
    'profiles\ALT7.conf' = '026c39bfda6226637a5e2c22d4a95de182900be0ff99857f0ba1890abd5869b6'
    'profiles\ALT8.conf' = 'b7ee372e2d5666007929e29f405638bd046e7f3257ce75448969ffd6a89134df'
    'profiles\ALT9.conf' = 'cacc280e8a015c0e30f6f36b46ed379241ea9401fbab9d2a81c23dc9b5361994'
    'profiles\EXP.conf' = 'c6e04ad3595f50d341cb412b3167f0711fa3c9f835d407f0c6f649b3a5f04766'
    'profiles\FAKE-TLS-AUTO.conf' = '7257707e5eac2979239dcbfcde3e5cf1ae9c54a2574d905a145deb3386b2fcbe'
    'profiles\FAKE-TLS-AUTO-ALT.conf' = '32307531ed81cab866ad83de2cce5028a01228b0eca7d353bfe3ab20fb3f1456'
    'profiles\FAKE-TLS-AUTO-ALT2.conf' = '4ace024ef16ad29ee61d63c2be5d633cc36b73c0a0dffa575fa52b0211315826'
    'profiles\FAKE-TLS-AUTO-ALT3.conf' = 'c51d0d1f0fac0b4e157760cb8e4c53ddfac72e902997aeaba3569eed0c0ac34f'
    'profiles\FAKE-TLS-AUTO-ALT4.conf' = '7a317b2fd59820d820231a590b35477cd6039064d884c46f0364be0d5f5cc936'
    'profiles\General.conf' = '00ea9bb72711f51cd07b973e3fe334dff4828baa00698febc3f0fc02befe53f1'
    'profiles\Hybrid.conf' = 'd9cfe3740437870e5fa00d684576ecaf1499b7d3228cc39503790290a7b3cab2'
    'profiles\SIMPLE-FAKE.conf' = 'aad9a088f8ca9cc04d20f25f42ba80cc5dc7e0ef8523ad3d0f8b48ffb7fbb8dd'
    'profiles\SIMPLE-FAKE-ALT.conf' = 'ce4dd4139ecaaef14be0bd6f21a7418d9ce6281c9a17fecaabb704eb88de1e50'
    'profiles\SIMPLE-FAKE-ALT2.conf' = '72d6dcfb19cf043ae1070a51de0c5d163a25785b4138582f71f8c5aee7e395a3'
}
$script:Profiles=@('Hybrid','ALT2','General')+@($Files.Keys | Where-Object { $_ -like 'profiles\*' } | ForEach-Object {[IO.Path]::GetFileNameWithoutExtension($_)} | Where-Object {$_ -notin @('Hybrid','ALT2','General')})
$script:RunDir=$null
$script:LogFile=$null

function Write-NetFixLog([string]$Line){
    if(-not $script:LogFile){return}
    try{
        $payload=$Line+[Environment]::NewLine
        if(-not [IO.File]::Exists($script:LogFile) -or (Get-Item -LiteralPath $script:LogFile).Length -eq 0){
            [IO.File]::WriteAllText($script:LogFile,$payload,$script:Utf8Bom)
        }else{
            [IO.File]::AppendAllText($script:LogFile,$payload,$script:Utf8)
        }
    }catch{ Write-Host 'Журнал недоступен.' -ForegroundColor Yellow }
}
function Say([string]$Text,[string]$Kind='INFO'){
    $color=switch($Kind){'OK'{'Green'} 'FAIL'{'Red'} 'WARN'{'Yellow'} default{'Cyan'}}
    Write-Host "[$Kind] $Text" -ForegroundColor $color
    Write-NetFixLog ((Get-Date -Format s)+' ['+$Kind+'] '+$Text)
}
function Ask([string]$Text) {
    $reply=Read-Host ($Text+' [Y/Д = да, Enter = нет]')
    return ($null -ne $reply -and $reply.Trim() -match '^(y|yes|д|да)$')
}
function Assert-PlainPath([string]$Path) {
    $item=[IO.Path]::GetFullPath($Path)
    while($item){
        if(Test-Path -LiteralPath $item){
            if(([IO.File]::GetAttributes($item) -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw "Ссылка или точка подключения вместо обычного файла или каталога: $item"}
        }
        $item=[IO.Path]::GetDirectoryName($item)
    }
}
function File-Hash([string]$Path){return (Get-FileHash -LiteralPath $Path -Algorithm SHA256 -ErrorAction Stop).Hash}
function Check-File([string]$Path,[string]$Expected) {
    if(-not [IO.File]::Exists($Path)){throw "Нет файла $Path. Распакуйте весь архив. Проверьте уведомления защиты Windows."}
    if((File-Hash $Path) -ne $Expected){throw "Контрольная сумма не совпала: $Path"}
}
function Test-Source {
    $src=Join-Path $script:Base 'payload'
    if(-not [IO.Directory]::Exists($src)){throw 'Папка payload не найдена. Полностью извлеките архив.'}
    foreach($key in $script:Files.Keys){ Check-File (Join-Path $src $key) $script:Files[$key] }
    $driver=Get-AuthenticodeSignature -LiteralPath (Join-Path $src 'bin\WinDivert64.sys')
    if($driver.Status -ne 'Valid'){throw "Не удалось подтвердить подпись WinDivert64.sys ($($driver.Status)). Установка остановлена. Не отключайте проверку подписей."}
    Say "Целостность проверена. $($script:Files.Count) файлов, $($script:Profiles.Count) профилей, действительная подпись драйвера." OK
}
function Test-System {
    $os=Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $build=[int]$os.CurrentBuildNumber
    $arch=(Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment').PROCESSOR_ARCHITECTURE
    if($build -lt 14393 -or $os.InstallationType -ne 'Client' -or $arch -ne 'AMD64' -or -not [Environment]::Is64BitProcess){
        throw "Нужны Windows 10 версии 1607 или новее либо Windows 11, x64, Windows PowerShell 5.1 x64. Обнаружено: сборка $build, $arch."
    }
    Say "Windows $(if($build -ge 22000){'11'}else{'10'}) x64, сборка $build. PowerShell $($PSVersionTable.PSVersion)."
}
function Test-Extracted {
    $p=[IO.Path]::GetFullPath($script:Base).TrimEnd('\')+'\'
    $tmp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    if($p.StartsWith('\\') -or $p.StartsWith($tmp,[StringComparison]::OrdinalIgnoreCase) -or $p -match '(?i)\\(?:Temp|Rar\$[^\\]*|7z[Oo][^\\]*|[^\\]*\.zip)(?:\\|$)'){
        throw 'Извлеките весь ZIP в отдельную обычную папку на локальном диске, например на рабочий стол.'
    }
}
function Write-Atomic([string]$Path,[string]$Content) {
    $tmp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    [IO.File]::WriteAllText($tmp,$Content,$script:Utf8)
    if([IO.File]::Exists($Path)){
        [IO.File]::Replace($tmp,$Path,($Path+'.prev'),$true)
    }else{ [IO.File]::Move($tmp,$Path) }
}
function Use-Run([string]$Id){
    if($Id -cnotmatch '^[a-f0-9]{32}$'){throw 'Неверный идентификатор снимка.'}
    $script:RunDir=Join-Path (Join-Path $script:EngineRoot 'runs') $Id
    Assert-PlainPath $script:RunDir
}
function Read-State {
    $script:State=$null
    if(-not [IO.File]::Exists($script:StatePath)){return}
    Assert-PlainPath $script:StatePath
    $s=[IO.File]::ReadAllText($script:StatePath,$script:Utf8) | ConvertFrom-Json -ErrorAction Stop
    if($s.Format -ne 'NetFix-2.1' -or $s.Phase -notin @('Prepared','Installing','TrialInstall','CommittingInstall','Active','Switching','Updating','Restoring','Restored') -or $s.Profile -notin $script:Profiles -or -not ($s.PSObject.Properties.Name -contains 'Previous') -or -not ($s.PSObject.Properties.Name -contains 'Policies')){throw 'Неизвестный формат state.json. Сохраните папку и state.json.prev. Действия остановлены.'}
    if($s.Previous -and ($s.Previous.Mode -notin @('auto','delayed-auto','demand','disabled') -or -not $s.Previous.Image -or $s.Previous.WasRunning -isnot [bool])){throw 'Данные прежней службы не прошли проверку.'}
    if($s.EngineParent){$ep=Test-NetFixProtectedDir $s.EngineParent;$script:EngineRoot=Join-Path $ep 'NetFix FriendPack 2'}
    if([IO.Directory]::Exists($script:EngineRoot)){[void](Test-NetFixProtectedDir $script:EngineRoot)}
    if([IO.Directory]::Exists((Join-Path $script:EngineRoot 'runs'))){[void](Test-NetFixProtectedDir (Join-Path $script:EngineRoot 'runs'))}
    Use-Run $s.Id
    $script:State=$s
}
function Save-State {
    $json=$script:State | ConvertTo-Json -Depth 10
    Write-Atomic $script:StatePath $json
    if([IO.File]::ReadAllText($script:StatePath,$script:Utf8) -cne $json){throw 'Не удалось сохранить состояние. Не продолжайте установку.'}
}
function Read-Svc([string]$Name){
    $path='HKLM:\SYSTEM\CurrentControlSet\Services\'+$Name
    $ctl=Get-Service -Name $Name -ErrorAction SilentlyContinue
    try{
        if(-not (Test-Path -LiteralPath $path)){
            if($ctl){throw "Сведения о службе $Name неполные."}
            return $null
        }
        if(-not $ctl){throw "Недоступно состояние $Name. Если служба удаляется, перезагрузите ПК и повторите."}
        $v=Get-ItemProperty -LiteralPath $path
        $mode=switch([int]$v.Start){ 2 { if($v.DelayedAutoStart -eq 1){ 'delayed-auto' }else{'auto'} } 3 {'demand'} 4 {'disabled'} default {throw "Неизвестный режим $Name."} }
        return [pscustomobject]@{Mode=$mode; Image=[string]$v.ImagePath; Status=[string]$ctl.Status; DependentCount=@($ctl.DependentServices).Count}
    }finally{if($ctl){$ctl.Dispose()}}
}
function Wait-Svc([string]$Name,[string]$Status,[int]$Seconds=20) {
    $clock=[Diagnostics.Stopwatch]::StartNew()
    do{
        $ctl=Get-Service -Name $Name -ErrorAction SilentlyContinue
        try{
            if($Status -eq 'Absent'){
                if(-not $ctl -and -not (Test-Path -LiteralPath ('HKLM:\SYSTEM\CurrentControlSet\Services\'+$Name))){return}
            }elseif($ctl -and [string]$ctl.Status -eq $Status){return}
        }finally{if($ctl){$ctl.Dispose()}}
        Start-Sleep -Milliseconds 400
    }while($clock.Elapsed.TotalSeconds -lt $Seconds)
    throw "$Name не перешла в состояние $Status. Если служба помечена на удаление, закройте оснастку служб или перезагрузите ПК и повторите UNDO."
}
function Invoke-ScTool([string[]]$Arguments){
    $out=& $script:Sc @Arguments 2>&1
    $rc=$LASTEXITCODE
    if($rc -ne 0){throw "sc.exe $($Arguments -join ' ') вернул $rc. $($out -join ' ')"}
}
function Set-SvcMode([string]$Name,[ValidateSet('auto','delayed-auto','demand','disabled')][string]$Mode){
    Invoke-ScTool @('config',$Name,'start=',$Mode)
    if((Read-Svc $Name).Mode -ne $Mode){throw "Ошибка проверки режима запуска $Name."}
}
function Stop-One([string]$Name){
    $v=Read-Svc $Name
    if(-not $v -or $v.Status -eq 'Stopped'){return}
    if($v.DependentCount -gt 0){throw "$Name имеет зависимые службы, остановка отменена."}
    if($v.Status -ne 'StopPending'){ Stop-Service -Name $Name -ErrorAction Stop }
    Wait-Svc $Name 'Stopped'
}
function Start-One([string]$Name) {
    if((Read-Svc $Name).Status -ne 'Running'){ Start-Service -Name $Name -ErrorAction Stop }
    Wait-Svc $Name 'Running'
    Start-Sleep -Seconds 3
    if((Read-Svc $Name).Status -ne 'Running'){throw "$Name запустилась, но завершилась сразу после запуска."}
}
function Get-StateAutoHostlist($StateObj){
    return ($null -ne $StateObj -and ($StateObj.PSObject.Properties.Name -contains 'AutoHostlist') -and [bool]$StateObj.AutoHostlist)
}
function Get-AutoHostlistPath {
    return (Join-Path $script:RunDir 'lists\autohostlist.txt')
}
function Get-AutoHostlistDebugPath {
    return (Join-Path $script:RunDir 'lists\autohostlist-debug.log')
}
function Get-AutoHostlistDomains {
    $p=Get-AutoHostlistPath
    if(-not [IO.File]::Exists($p)){return @()}
    return @([IO.File]::ReadAllLines($p,$script:Utf8) | ForEach-Object {$_.Trim()} | Where-Object {$_ -and -not $_.StartsWith('#')})
}
function Get-ProfileArgs([string]$Name,[bool]$AutoHostlist=$false,[switch]$ForDryRun,[switch]$WithDebugLog){
    $raw=Get-ProfileText $Name
    if(-not $script:RunDir){throw 'Не задан каталог выполнения.'}
    $runFwd=($script:RunDir -replace '\\','/').TrimEnd('/')
    if($runFwd -match '"'){throw 'Недопустимые кавычки в пути выполнения.'}
    $flat=($raw -replace '\r?\n',' ').Trim()
    $sb=[Text.StringBuilder]::new($flat.Length+$runFwd.Length+16)
    $inQ=$false;$prevSp=$false
    for($i=0;$i -lt $flat.Length;$i++){
        $ch=$flat[$i]
        if($ch -eq '"'){$inQ=-not $inQ;$prevSp=$false;[void]$sb.Append($ch);continue}
        if(-not $inQ -and ($ch -eq ' ' -or $ch -eq "`t")){
            if(-not $prevSp){[void]$sb.Append(' ');$prevSp=$true}
            continue
        }
        $prevSp=$false;[void]$sb.Append($ch)
    }
    $argsText=$sb.ToString()
    $chdirOpt='--chdir="'+$runFwd+'"'
    if($argsText -eq '--chdir'){
        $argsText=$chdirOpt
    }elseif($argsText.StartsWith('--chdir ',[StringComparison]::Ordinal)){
        $argsText=$chdirOpt+$argsText.Substring(7)
    }else{
        $argsText=$chdirOpt+' '+$argsText
    }
    $argsText=($argsText -replace '"\.\./','"')
    if($AutoHostlist){
        if($argsText -notmatch '--wf-tcp-in='){
            $tcpOutRx=[regex]::new('--wf-tcp-out=\S+')
            $argsText=$tcpOutRx.Replace($argsText,[Text.RegularExpressions.MatchEvaluator]{param($m) $m.Value+' --wf-tcp-in=80,443'},1)
        }
        if($argsText -notmatch '--wf-udp-in='){
            $udpOutRx=[regex]::new('--wf-udp-out=\S+')
            $argsText=$udpOutRx.Replace($argsText,[Text.RegularExpressions.MatchEvaluator]{param($m) $m.Value+' --wf-udp-in=443'},1)
        }
        if($WithDebugLog -and -not $ForDryRun){
            $argsText=$chdirOpt+' --hostlist-auto-debug="lists/autohostlist-debug.log"'+$argsText.Substring($chdirOpt.Length)
        }
        $sections=$argsText -split ' --new '
        $hasTls=$false;$hasQuic=$false
        for($s=0;$s -lt $sections.Count;$s++){
            if($sections[$s] -match '--name="Domain TLS"'){
                $sections[$s]=$sections[$s]+' --hostlist-auto="lists/autohostlist.txt"'
                $hasTls=$true
            }elseif($sections[$s] -match '--name="Domain Quic"'){
                $sections[$s]=$sections[$s]+' --hostlist-auto="lists/autohostlist.txt"'
                $hasQuic=$true
            }
        }
        if(-not ($hasTls -and $hasQuic)){throw "Профиль $Name не поддерживает autohostlist (не найдены секции Domain TLS / Domain Quic)."}
        $argsText=$sections -join ' --new '
    }
    return $argsText
}
function Get-ActiveArgsPath {
    return (Join-Path $script:RunDir 'active.args')
}
function Get-LegacyOwnImage([string]$Name='',$AutoHostlist=$null,[switch]$WithDebugLog){
    if(-not $Name){
        if($script:State -and $script:State.Profile){$Name=$script:State.Profile}
        else{throw 'Не задан профиль для команды службы.'}
    }
    $ahl=if($null -ne $AutoHostlist){[bool]$AutoHostlist}elseif($script:State){Get-StateAutoHostlist $script:State}else{$false}
    return ('"'+(Join-Path $script:RunDir 'bin\winws2.exe')+'" '+(Get-ProfileArgs $Name $ahl -WithDebugLog:$WithDebugLog))
}
function Get-RunOwnImage([string]$Dir){
    return ('"'+(Join-Path $Dir 'bin\winws2.exe')+'" @"'+(Join-Path $Dir 'active.args')+'"')
}
function Get-OwnImage {
    return (Get-RunOwnImage $script:RunDir)
}
function Assert-Owned {
    $v=Read-Svc $script:Svc
    if(-not $v){return $null}
    if(-not $script:State -or -not $script:State.Profile){throw "Команда службы $script:Svc обнаружена без состояния пакета. Чужая конфигурация оставлена на месте."}
    $allowed=@((Get-OwnImage))
    if($script:State.Id -cmatch '^[a-f0-9]{32}$'){
        $stateImg=Get-RunOwnImage (Join-Path (Join-Path $script:EngineRoot 'runs') $script:State.Id)
        if($allowed -cnotcontains $stateImg){$allowed+=@($stateImg)}
    }
    if($script:State.Phase -eq 'Updating' -and ($script:State.PSObject.Properties.Name -contains 'PendingRunId') -and $script:State.PendingRunId -cmatch '^[a-f0-9]{32}$'){
        $pendImg=Get-RunOwnImage (Join-Path (Join-Path $script:EngineRoot 'runs') $script:State.PendingRunId)
        if($allowed -cnotcontains $pendImg){$allowed+=@($pendImg)}
    }
    if($allowed -ccontains $v.Image){return $v}
    $curAhl=Get-StateAutoHostlist $script:State
    $legacyCur=Get-LegacyOwnImage $script:State.Profile $curAhl
    if($allowed -cnotcontains $legacyCur){$allowed+=@($legacyCur)}
    if($curAhl){
        $legacyDbg=Get-LegacyOwnImage $script:State.Profile $true -WithDebugLog
        if($allowed -cnotcontains $legacyDbg){$allowed+=@($legacyDbg)}
    }
    if($script:State.Phase -in @('Switching','Restoring')){
        $pendProf=if($script:State.Pending -in $script:Profiles){$script:State.Pending}else{$script:State.Profile}
        $pendAhl=if(($script:State.PSObject.Properties.Name -contains 'PendingAutoHostlist') -and $null -ne $script:State.PendingAutoHostlist){[bool]$script:State.PendingAutoHostlist}else{$curAhl}
        $cands=@((Get-LegacyOwnImage $pendProf $pendAhl))
        if($pendAhl){$cands+=@((Get-LegacyOwnImage $pendProf $true -WithDebugLog))}
        if($pendProf -ne $script:State.Profile -and $pendAhl -ne $curAhl){
            $cands+=@((Get-LegacyOwnImage $script:State.Profile $pendAhl),(Get-LegacyOwnImage $pendProf $curAhl))
            if($pendAhl){$cands+=@((Get-LegacyOwnImage $script:State.Profile $true -WithDebugLog))}
            if($curAhl){$cands+=@((Get-LegacyOwnImage $pendProf $true -WithDebugLog))}
        }
        foreach($cand in $cands){
            if($allowed -cnotcontains $cand){$allowed+=@($cand)}
        }
    }
    if($allowed -cnotcontains $v.Image){throw "Команда службы $script:Svc изменилась вне пакета. Чужая конфигурация оставлена на месте."}
    return $v
}
function Set-OwnImage {
    $cur=Assert-Owned
    if(-not $cur){throw "Собственная служба $script:Svc не найдена."}
    $target=Get-OwnImage
    if($cur.Image -ceq $target){return}
    if(-not ('NetFix.NativeService' -as [type])){
        Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace NetFix {
    public static class NativeService {
        private const uint SC_MANAGER_CONNECT = 0x0001;
        private const uint SERVICE_CHANGE_CONFIG = 0x0002;
        private const uint SERVICE_NO_CHANGE = 0xFFFFFFFF;
        [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern IntPtr OpenSCManagerW(string machine, string db, uint access);
        [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern IntPtr OpenServiceW(IntPtr scm, string name, uint access);
        [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern bool ChangeServiceConfigW(IntPtr svc, uint svcType, uint startType, uint errCtrl, string binPath, string loadOrder, IntPtr tagId, string deps, string startName, string password, string displayName);
        [DllImport("advapi32.dll", SetLastError = true)]
        private static extern bool CloseServiceHandle(IntPtr handle);
        public static void SetBinaryPath(string serviceName, string binaryPath) {
            IntPtr scm = OpenSCManagerW(null, null, SC_MANAGER_CONNECT);
            if (scm == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(), "OpenSCManagerW failed");
            try {
                IntPtr svc = OpenServiceW(scm, serviceName, SERVICE_CHANGE_CONFIG);
                if (svc == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(), "OpenServiceW failed");
                try {
                    if (!ChangeServiceConfigW(svc, SERVICE_NO_CHANGE, SERVICE_NO_CHANGE, SERVICE_NO_CHANGE, binaryPath, null, IntPtr.Zero, null, null, null, null))
                        throw new Win32Exception(Marshal.GetLastWin32Error(), "ChangeServiceConfigW failed");
                } finally { CloseServiceHandle(svc); }
            } finally { CloseServiceHandle(scm); }
        }
    }
}
'@ -ErrorAction Stop
    }
    [NetFix.NativeService]::SetBinaryPath($script:Svc,$target)
    if((Read-Svc $script:Svc).Image -cne $target){throw "Ошибка проверки команды запуска службы $script:Svc."}
}
function Add-Own {
    if(Read-Svc $script:Svc){throw 'Имя службы занято.'}
    $service=New-Service -Name $script:Svc -DisplayName 'NetFix FriendPack 2' -BinaryPathName (Get-OwnImage) -StartupType Manual -ErrorAction Stop
    if($service){$service.Dispose()}
    if(-not (Assert-Owned)){throw 'Служба не зарегистрирована.'}
    Invoke-ScTool @('qc',$script:Svc)
}
function Remove-Own {
    if(-not (Assert-Owned)){return}
    Stop-One $script:Svc
    if(Assert-Owned){Invoke-ScTool @('delete',$script:Svc)}
    Wait-Svc $script:Svc 'Absent'
}
function Get-Previous {
    $v=Read-Svc $script:Legacy
    if(-not $v){return $null}
    if($v.Status -notin @('Running','Stopped') -or $v.DependentCount -ne 0 -or ($v.Mode -eq 'disabled' -and $v.Status -eq 'Running')){throw 'Прежняя служба занята, отключена при работающем процессе или имеет зависимые службы. Изменения отменены.'}
    if($v.Image -notmatch '^\s*(?:"([a-z]:\\[^"]+\\winws2\.exe)"|([a-z]:\\[^"\s]+\\winws2\.exe))(?:\s|$)'){throw 'Найдена другая служба zapret. Пакет не может подтвердить её происхождение. Конфигурация сохранена.'}
    $oldExe=$Matches[1]+$Matches[2]
    Assert-PlainPath $oldExe
    if(-not [IO.File]::Exists($oldExe) -or (File-Hash $oldExe) -ne $script:Files['bin\winws2.exe']){throw 'Прежний zapret использует другую версию ядра. Сначала удалите его службу штатным средством этой версии, сохранив свою папку.'}
    return [pscustomobject]@{Mode=$v.Mode;WasRunning=($v.Status -eq 'Running');Image=$v.Image;Exe=$oldExe}
}
function Assert-NoConflict($Old,[switch]$OwnAllowed){
    $exceptIds=@()
    if($Old -and $Old.WasRunning){
        $exceptId=[int](Get-CimInstance -ClassName Win32_Service -Filter "Name='zapret'" -ErrorAction Stop).ProcessId
        if($exceptId -le 0){throw 'Не удалось подтвердить процесс прежней службы zapret.'}
    }
    if($Old -and $Old.WasRunning){$exceptIds+=@($exceptId)}
    if($OwnAllowed){
        $own=Assert-Owned
        if(-not $own -or $own.Status -ne 'Running'){throw 'Не подтверждена собственная служба в пробном режиме.'}
        $ownId=[int](Get-CimInstance -ClassName Win32_Service -Filter "Name='NetFixFriendPack2'" -ErrorAction Stop).ProcessId
        if($ownId -le 0 -or (Get-Process -Id $ownId -ErrorAction Stop).ProcessName -ne 'winws2'){throw 'Не найден собственный подтверждённый процесс пробной службы.'}
        $exceptIds+=@($ownId)
    }
    $others=@(Get-Process -Name 'winws','winws2','goodbyedpi' -ErrorAction SilentlyContinue | Where-Object {$_.Id -notin $exceptIds})
    if($others.Count){throw 'Уже работает другой экземпляр winws или GoodbyeDPI. Закройте его штатно и повторите. Процессы не завершались.'}
}
function Suspend-Previous {
    $p=$script:State.Previous
    if(-not $p){return}
    $now=Get-Previous
    if(-not $now -or $now.Image -cne $p.Image -or $now.WasRunning -ne $p.WasRunning -or $now.Mode -ne $p.Mode){throw 'Прежняя служба изменилась с момента проверки.'}
    if($p.WasRunning){$script:State.LegacyTouched=$true;Save-State;Stop-One $script:Legacy}
}
function Commit-Previous {
    $p=$script:State.Previous
    if(-not $p){return}
    $now=Get-Previous
    if(-not $now -or $now.Image -cne $p.Image -or $now.WasRunning -or $now.Mode -ne $p.Mode){throw 'Прежняя служба изменилась во время пробы. Изменения не будут сохранены.'}
    if($p.Mode -ne 'disabled'){if(-not $script:State.LegacyTouched){$script:State.LegacyTouched=$true;Save-State};Set-SvcMode $script:Legacy 'disabled'}
}
function Resume-Previous {
    $p=$script:State.Previous
    if(-not $p){return}
    $v=Read-Svc $script:Legacy
    if(-not $v){throw 'Старая служба удалена извне. Её снимок сохранён в before.json. Автоматический запуск отсутствующей службы невозможен.'}
    if($v.Image -cne $p.Image -or $v.Mode -notin @('disabled',$p.Mode)){throw 'Прежняя служба изменена другим приложением. Её настройки оставлены без изменений.'}
    Check-File $p.Exe $script:Files['bin\winws2.exe']
    if($v.Status -ne 'Running' -and ($p.WasRunning -or $p.Mode -in @('auto','delayed-auto'))){Assert-NoConflict $null}
    if($v.Mode -ne $p.Mode){ Set-SvcMode $script:Legacy $p.Mode }
    if($p.WasRunning -and $v.Status -ne 'Running'){ Start-One $script:Legacy }
    $now=Read-Svc $script:Legacy
    if($now.Mode -ne $p.Mode -or $now.Image -cne $p.Image -or $p.WasRunning -ne ($now.Status -eq 'Running')){throw 'Статус прежней службы отличается от исходного. Снимок сохранён.'}
    Say 'Подтверждены исходный режим и состояние службы zapret.' OK
}

function Sync-RescueFiles {
    $rescue=Join-Path $script:Root 'scripts'
    Assert-PlainPath $rescue
    [void][IO.Directory]::CreateDirectory($rescue)
    $updated=0
    foreach($rel in @('START.bat','INSTALL.bat','UNDO.bat','CHECK.bat','OPTIONS.bat','UPDATE.bat','scripts\NetFix.ps1','README.txt','LICENSE.txt','UPDATE-REPO.txt')){
        $to=Join-Path $script:Root $rel
        $from=Join-Path $script:Base $rel
        if(-not [IO.File]::Exists($from) -or $to -ieq $from){continue}
        Assert-PlainPath $to
        $srcHash=File-Hash $from
        if(-not [IO.File]::Exists($to) -or (File-Hash $to) -ne $srcHash){
            [IO.File]::Copy($from,$to,$true)
            Check-File $to $srcHash
            $updated++
        }
    }
    return $updated
}
function Get-WinDivertInfo {
    $regPath='HKLM:\SYSTEM\CurrentControlSet\Services\WinDivert'
    $hasReg=Test-Path -LiteralPath $regPath
    $ctl=Get-Service -Name 'WinDivert' -ErrorAction SilentlyContinue
    try{
        if(-not $hasReg -and -not $ctl){return $null}
        $status=if($ctl){[string]$ctl.Status}else{'Unknown'}
        $img='';$delFlag=$false
        if($hasReg){
            $prop=Get-ItemProperty -LiteralPath $regPath -ErrorAction SilentlyContinue
            if($prop){
                if($prop.PSObject.Properties.Name -contains 'ImagePath'){$img=[string]$prop.ImagePath}
                if($prop.PSObject.Properties.Name -contains 'DeleteFlag'){$delFlag=([int]$prop.DeleteFlag -eq 1)}
            }
        }
        $fp=$img.Trim().Trim('"')
        if($fp.StartsWith('\??\',[StringComparison]::Ordinal)){$fp=$fp.Substring(4)}
        return [pscustomobject]@{Status=$status;ImagePath=$img;FilePath=$fp;DeleteFlag=$delFlag}
    }finally{if($ctl){$ctl.Dispose()}}
}
function Test-OwnedWinDivertPath([string]$FilePath){
    if([string]::IsNullOrWhiteSpace($FilePath)){return $false}
    try{
        $norm=[IO.Path]::GetFullPath($FilePath)
        if([IO.Path]::GetFileName($norm) -ine 'WinDivert64.sys'){return $false}
        $runsPrefix=([IO.Path]::GetFullPath((Join-Path $script:EngineRoot 'runs')).TrimEnd('\')+'\')
        if($norm.StartsWith($runsPrefix,[StringComparison]::OrdinalIgnoreCase)){return $true}
        if($script:State -and $script:State.Previous -and $script:State.Previous.Exe){
            $prevSys=[IO.Path]::GetFullPath((Join-Path ([IO.Path]::GetDirectoryName($script:State.Previous.Exe)) 'WinDivert64.sys'))
            if($norm -ieq $prevSys){return $true}
        }
    }catch{return $false}
    return $false
}
function Reset-OwnedWinDivert {
    $active=@(Get-Process -Name 'winws','winws2','goodbyedpi' -ErrorAction SilentlyContinue)
    if($active.Count){return}
    $wd=Get-WinDivertInfo
    if(-not $wd -or -not (Test-OwnedWinDivertPath $wd.FilePath)){return}
    if($wd.Status -eq 'Running'){
        $null=& $script:Sc stop WinDivert 2>&1
        $clock=[Diagnostics.Stopwatch]::StartNew()
        do{
            Start-Sleep -Milliseconds 250
            $wd=Get-WinDivertInfo
        }while($wd -and $wd.Status -ne 'Stopped' -and $clock.Elapsed.TotalSeconds -lt 5)
    }
    $wd=Get-WinDivertInfo
    if($wd -and $wd.Status -eq 'Stopped' -and -not $wd.DeleteFlag){
        $null=& $script:Sc delete WinDivert 2>&1
        $clock=[Diagnostics.Stopwatch]::StartNew()
        do{
            Start-Sleep -Milliseconds 250
            $wd=Get-WinDivertInfo
        }while($wd -and $clock.Elapsed.TotalSeconds -lt 3)
    }
    $wd=Get-WinDivertInfo
    if(-not $wd){
        Say 'Драйвер WinDivert выгружен для запуска из актуальной папки.' OK
    }else{
        Say "Драйвер WinDivert пока остался загружен ($($wd.Status), $($wd.FilePath)); путь обновится после перезагрузки." WARN
    }
}
function Remove-InactiveRuns([switch]$Silent) {
    $runsDir=Join-Path $script:EngineRoot 'runs'
    if(-not [IO.Directory]::Exists($runsDir)){return}
    Assert-PlainPath $runsDir
    $activeId=if($script:State -and $script:State.Id){[string]$script:State.Id}else{''}
    $oldRuns=@(Get-ChildItem -LiteralPath $runsDir -Directory -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -cmatch '^[a-f0-9]{32}$' -and $_.Name -cne $activeId -and (([IO.File]::GetAttributes($_.FullName) -band [IO.FileAttributes]::ReparsePoint) -eq 0)
    })
    if(-not $oldRuns.Count){return}
    $wd=Get-WinDivertInfo
    $wdFile=if($wd -and $wd.FilePath){$wd.FilePath}else{''}
    $totalBytes=0L
    foreach($d in $oldRuns){
        $sz=(Get-ChildItem -LiteralPath $d.FullName -Recurse -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
        if($sz){$totalBytes+=[int64]$sz}
    }
    $mb=[Math]::Round($totalBytes/1MB,1)
    if(-not $Silent -and -not (Ask "Найдено $($oldRuns.Count) старых неактивных папок в runs\ (~$mb МБ). Удалить их для освобождения места?")){return}
    $removed=0
    foreach($d in $oldRuns){
        if($wdFile){
            try{
                $dPrefix=([IO.Path]::GetFullPath($d.FullName).TrimEnd('\')+'\')
                $wdFull=[IO.Path]::GetFullPath($wdFile)
                if($wdFull.StartsWith($dPrefix,[StringComparison]::OrdinalIgnoreCase)){
                    Say "Папка $($d.Name) пропущена: из неё сейчас загружен драйвер WinDivert ($wdFile)." WARN
                    continue
                }
            }catch{}
        }
        try{
            Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction Stop
            $removed++
        }catch{
            Say "Не удалось удалить $($d.Name): $($_.Exception.Message)" WARN
        }
    }
    if($removed -gt 0 -or -not $Silent){
        Say "Удалено старых папок в runs\: $removed из $($oldRuns.Count)." OK
    }
}
function Copy-Engine([switch]$SkipRescueSync) {
    if(Test-Path -LiteralPath $script:RunDir){throw 'Каталог для этой установки уже существует.'}
    foreach($key in $script:Files.Keys){
        $dst=Join-Path $script:RunDir $key
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dst))
        [IO.File]::Copy((Join-Path (Join-Path $script:Base 'payload') $key),$dst,$false)
        Check-File $dst $script:Files[$key]
    }
    $script:LogFile=Join-Path $script:RunDir 'netfix.log'
    if(-not $SkipRescueSync){[void](Sync-RescueFiles)}
}
function Merge-PreviousLists($Previous){
    if(-not $Previous){ return }
    $where=Get-CheckedLegacyRoot $Previous.Exe
    if(-not $where){Say 'Неизвестная структура прежнего пакета. Его файлы оставлены на месте.' WARN;return}
    $count=0
    foreach($name in @('list-custom-user.txt','list-general-user.txt','list-exclude-user.txt','ipset-exclude-user.txt')){
        $key='lists\'+$name
        $old=Join-Path $where $key
        if(-not [IO.File]::Exists($old)){continue}
        Assert-PlainPath $old
        if((Get-Item -LiteralPath $old).Length -gt 2097152){throw "Слишком большой список $name. Исходные данные не изменены."}
        $dst=Join-Path $script:RunDir $key
        $countBefore=$count;$seen=@{}
        $lines=[Collections.Generic.List[string]]::new()
        foreach($file in @($dst,$old)){
            foreach($text in [IO.File]::ReadAllLines($file)){
                $line=($text -replace '\s*#.*$','').Trim()
                if(-not $line -or $seen.ContainsKey($line)){ continue }
                if($file -eq $old){
                    if($name -like 'ipset-*'){
                        if($line -notmatch '^[0-9a-f:.]+(?:/[0-9]{1,3})?$'){throw "Неизвестный формат IP в $name. Список не заменён."}
                    }elseif($line -notmatch '^\^?[a-z0-9._-]{1,253}$'){throw "Неизвестный формат домена в $name. Список не заменён."}
                    $count++
                }
                $seen[$line]=$true
                $lines.Add($line)
            }
        }
        if($count -gt $countBefore){[IO.File]::WriteAllLines($dst,$lines.ToArray(),$script:Utf8)}
    }
    $src=Join-Path $where 'bin\ACTIVE_DISCORD_UDP.bin'
    if([IO.File]::Exists($src)){
        Assert-PlainPath $src
        $h=File-Hash $src
        $known=@($script:Files.Keys | Where-Object {$_ -like 'bin\*.bin' -and $script:Files[$_] -eq $h})
        if($known.Count){
            $blob=Join-Path $script:RunDir 'bin\ACTIVE_DISCORD_UDP.bin'
            if((File-Hash $blob) -ne $h){[IO.File]::Copy((Join-Path $script:RunDir $known[0]),$blob,$true)}
            Check-File $blob $h
            Say 'Сохранён выбор штатного шаблона Discord.' OK
        }else{Say 'Шаблон Discord не распознан. В новой папке используется комплектный, старый файл сохранён.' WARN}
    }
    Say "Перенос пользовательских списков завершён. Добавлено строк: $count." OK
}
function Test-Engine {
    foreach($key in $script:Files.Keys){
        $path=Join-Path $script:RunDir $key
        if($key -like 'lists\*-user.txt'){
            if(-not [IO.File]::Exists($path) -or (Get-Item -LiteralPath $path).Length -eq 0){throw "Файл списка пуст или отсутствует: $key"}
        }elseif($key -eq 'bin\ACTIVE_DISCORD_UDP.bin'){
            $hash=File-Hash $path
            if(-not @($script:Files.Keys | Where-Object {$_ -like 'bin\*.bin' -and $script:Files[$_] -eq $hash}).Count){throw 'Неизвестный файл шаблона Discord.'}
        }else{ Check-File $path $script:Files[$key] }
    }
}
function Get-ProfileText([string]$Name){
    if($Name -notin $script:Profiles){throw 'Неизвестный профиль.'}
    $key='profiles\'+$Name+'.conf'
    $path=Join-Path $script:RunDir $key
    Check-File $path $script:Files[$key]
    return [IO.File]::ReadAllText($path,$script:Utf8)
}
function Test-Profile([string]$Name,$AutoHostlist=$null){
    Test-Engine
    $ahl=if($null -ne $AutoHostlist){[bool]$AutoHostlist}elseif($script:State){Get-StateAutoHostlist $script:State}else{$false}
    $probeContent='--dry-run --wf-dup-check=0 '+(Get-ProfileArgs $Name $ahl -ForDryRun)
    $probe=Join-Path $script:RunDir ('probe-'+[guid]::NewGuid().ToString('N')+'.args')
    [IO.File]::WriteAllText($probe,$probeContent,$script:Utf8)
    $proc=$null
    try{
        $si=[Diagnostics.ProcessStartInfo]::new()
        $si.FileName=Join-Path $script:RunDir 'bin\winws2.exe'
        $si.Arguments='@"'+$probe+'"'
        $si.WorkingDirectory=Join-Path $script:RunDir 'bin'
        $si.UseShellExecute=$false
        $si.RedirectStandardOutput=$true
        $si.RedirectStandardError=$true
        $si.CreateNoWindow=$true
        $proc=[Diagnostics.Process]::Start($si)
        $outTask=$proc.StandardOutput.ReadToEndAsync()
        $errTask=$proc.StandardError.ReadToEndAsync()
        if(-not $proc.WaitForExit(20000)){
            if(-not $proc.HasExited){$proc.Kill()}
            if($script:LogFile){
                Write-NetFixLog ((Get-Date -Format s)+" [WINWS2] $Name TIMEOUT (20s)")
            }
            throw 'Проверка конфигурации не завершилась за 20 секунд.'
        }
        [void]$proc.WaitForExit()
        $stdout=$outTask.GetAwaiter().GetResult()
        $stderr=$errTask.GetAwaiter().GetResult()
        if($proc.ExitCode -ne 0){
            $combined=(@($stderr,$stdout) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join [Environment]::NewLine
            if($script:LogFile -and $combined){
                Write-NetFixLog ((Get-Date -Format s)+" [WINWS2] $Name (exit $($proc.ExitCode)):"+[Environment]::NewLine+$combined.Trim())
            }
            $errLines=@($stderr -split '\r?\n' | ForEach-Object {$_.Trim()} | Where-Object {$_})
            $outLines=@($stdout -split '\r?\n' | ForEach-Object {$_.Trim()} | Where-Object {$_ -and $_ -notmatch '^github version '})
            $detail=if($errLines.Count){$errLines -join ' | '}elseif($outLines.Count){$outLines -join ' | '}else{''}
            if($detail.Length -gt 400){$detail=$detail.Substring(0,400)+'...'}
            if($detail){throw "Профиль $Name не прошёл проверку winws2, код $($proc.ExitCode): $detail"}
            throw "Профиль $Name не прошёл проверку winws2, код $($proc.ExitCode)."
        }
    }finally{
        if($proc){$proc.Dispose()}
        if([IO.File]::Exists($probe)){try{[IO.File]::Delete($probe)}catch{}}
    }
    Say "Профиль $Name прошёл проверку параметров winws2." OK
}
function Set-ActiveProfile([string]$Name,$AutoHostlist=$null){
    $txt=Get-ProfileText $Name
    $cfg=Join-Path $script:RunDir 'active.conf'
    Write-Atomic $cfg $txt
    Check-File $cfg $script:Files['profiles\'+$Name+'.conf']
    $ahl=if($null -ne $AutoHostlist){[bool]$AutoHostlist}elseif($script:State){Get-StateAutoHostlist $script:State}else{$false}
    $argsContent=Get-ProfileArgs $Name $ahl
    $argsPath=Get-ActiveArgsPath
    Write-Atomic $argsPath $argsContent
    if([IO.File]::ReadAllText($argsPath,$script:Utf8) -cne $argsContent){throw 'Не удалось подтвердить запись active.args.'}
}
function Test-TcpTimestampsEnabled {
    $netsh=Join-Path ([Environment]::SystemDirectory) 'netsh.exe'
    try{
        $txt=(& $netsh interface tcp show global 2>$null) -join ' '
        return ($LASTEXITCODE -eq 0 -and $txt -match '1323[^:]*:\s*(enabled|вкл)')
    }catch{ return $false }
}
function Get-DefaultProfile {
    if(Test-TcpTimestampsEnabled){return 'Hybrid'}
    return 'ALT2'
}
function Verify-Own([ValidateSet('auto','demand')][string]$ExpectedMode='auto') {
    $v=Assert-Owned
    if(-not $v -or $v.Status -ne 'Running' -or $v.Mode -ne $ExpectedMode){throw 'Не подтверждены работа и автозапуск службы NetFix.'}
    Invoke-ScTool @('qc',$script:Svc)
    $procId=[int](Get-CimInstance -ClassName Win32_Service -Filter "Name='NetFixFriendPack2'" -ErrorAction Stop).ProcessId
    if($procId -le 0 -or (Get-Process -Id $procId -ErrorAction Stop).ProcessName -ne 'winws2'){throw 'Не подтверждён процесс службы winws2.'}
}
function Start-OwnSafely([ValidateSet('auto','demand')][string]$FinalMode='auto'){
    $before=Assert-Owned
    if(-not $before -or $before.Status -ne 'Stopped' -or $before.Mode -ne 'demand'){throw 'Перед безопасным запуском не подтверждена остановленная собственная служба в ручном режиме.'}
    Assert-NoConflict $null
    try{
        Start-One $script:Svc
        Verify-Own demand
        Assert-NoConflict $null -OwnAllowed
        if($FinalMode -eq 'auto'){Set-SvcMode $script:Svc 'auto';Verify-Own}
    }catch{
        if(Assert-Owned){Stop-One $script:Svc;Set-SvcMode $script:Svc 'demand'}
        throw
    }
}
function Restore-NetFix {
    if(-not $script:State -or $script:State.Phase -eq 'Restored'){
        if(Read-Svc $script:Svc){throw 'У службы нет действующего снимка. Автоматическое удаление отменено.'}
        Say 'Активных изменений NetFix 2.1 нет.' OK
        return
    }
    $script:State.Phase='Restoring'
    Save-State
    $failures=[Collections.Generic.List[string]]::new()
    try{Undo-Policies}catch{$failures.Add($_.Exception.Message)}
    $safe=$false
    try{Remove-Own; $safe=$true}catch{$failures.Add($_.Exception.Message)}
    if($safe){try{Reset-OwnedWinDivert}catch{}}
    if($safe -and $script:State.LegacyTouched){
        try{ Resume-Previous }catch{$failures.Add($_.Exception.Message)}
    }
    if($failures.Count){
        throw ("Откат неполный. Состояние оставлено для повторного UNDO. "+($failures -join ' / '))
    }
    $script:State.Phase='Restored'
    $script:State.Pending=''
    Save-State
    Say 'Служба NetFix удалена. Откат подтверждён. Если меняли DNS браузеров, полностью перезапустите их.' OK
    Say "Снимки и неактивные файлы оставлены в $script:Root. Если пакет больше не нужен, эту папку можно удалить после выхода."
}
function Install-NetFix {
    if($script:State -and $script:State.Phase -in @('Prepared','Installing','TrialInstall','CommittingInstall','Restoring')){Restore-NetFix;Say 'Незавершённое подтверждение первой установки: возвращена исходная конфигурация.' WARN;return}
    if($script:State -and $script:State.Phase -ne 'Restored'){
        if($script:State.Phase -eq 'Active'){
            $installedVer=[version]'0.0.0'
            if(($script:State.PSObject.Properties.Name -contains 'AppVersion') -and $script:State.AppVersion -cmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}$'){
                $installedVer=[version]$script:State.AppVersion
            }
            $packVer=[version]$script:AppVersion
            if($packVer -lt $installedVer){
                Say "На ПК уже установлена более новая версия $installedVer (эта папка: $packVer). Откат версии через INSTALL.bat не выполняется; файлы в $script:Root оставлены без изменений." WARN
                return
            }
            if($packVer -gt $installedVer -and [IO.Directory]::Exists((Join-Path $script:Base 'payload'))){
                Say "Обнаружена активная версия $installedVer; обновляю до $packVer с сохранением профиля, списков, autohostlist и DNS..."
                Apply-NetFixUpdate
                return
            }
            Test-Engine
            Check-File (Join-Path $script:RunDir 'active.conf') $script:Files['profiles\'+$script:State.Profile+'.conf']
            Verify-Own
            $updated=Sync-RescueFiles
            if($updated -gt 0){Say "Обновлены файлы оболочки в $script:Root ($updated шт.)." OK}
            if((Read-Svc $script:Svc).Image -cne (Get-OwnImage)){
                Set-ActiveProfile $script:State.Profile (Get-StateAutoHostlist $script:State)
                Stop-One $script:Svc
                Set-OwnImage
                Start-One $script:Svc
                Verify-Own
                $oldDbg=Get-AutoHostlistDebugPath
                if([IO.File]::Exists($oldDbg)){try{[IO.File]::Delete($oldDbg)}catch{}}
                Say 'Служба обновлена на короткий формат запуска (@"active.args") без бесконечного отладочного лога.' OK
            }else{
                $argsPath=Get-ActiveArgsPath
                $expectedArgs=Get-ProfileArgs $script:State.Profile (Get-StateAutoHostlist $script:State)
                if(-not [IO.File]::Exists($argsPath) -or [IO.File]::ReadAllText($argsPath,$script:Utf8) -cne $expectedArgs){
                    Set-ActiveProfile $script:State.Profile (Get-StateAutoHostlist $script:State)
                    Stop-One $script:Svc
                    Start-One $script:Svc
                    Verify-Own
                    Say 'Файл active.args синхронизирован с активным профилем; служба перезапущена.' OK
                }
            }
            Remove-InactiveRuns
            if(-not ($script:State.PSObject.Properties.Name -contains 'AppVersion') -or $script:State.AppVersion -cne $script:AppVersion){
                $script:State | Add-Member -NotePropertyName AppVersion -NotePropertyValue $script:AppVersion -Force
                Save-State
            }
            Say "Версия $script:AppVersion уже установлена; файлы оболочки и служба в актуальном состоянии. Настройки доступны в OPTIONS.bat." OK
            return
        }
        throw 'Предыдущая операция не завершилась. Используйте UNDO.bat, затем повторите установку.'
    }
    if(Read-Svc $script:Svc){throw 'Имя службы занято другой установкой. Система не изменена.'}
    Test-Source
    $old=Get-Previous
    Assert-NoConflict $old
    $script:EngineRoot=$script:Root
    $parentPath='';$selector=Join-Path $script:Base 'INSTALL-PATH.txt'
    if([IO.File]::Exists($selector)){
        Assert-PlainPath $selector
        if((Get-Item -LiteralPath $selector).Length -gt 1024){throw 'INSTALL-PATH.txt слишком длинный.'}
        $parentPath=Test-NetFixProtectedDir ([IO.File]::ReadAllText($selector).Trim())
        $script:EngineRoot=Join-Path $parentPath 'NetFix FriendPack 2'
        if([IO.Directory]::Exists($script:EngineRoot)){[void](Test-NetFixProtectedDir $script:EngineRoot)}
    }
    foreach($d in @($script:Root,(Join-Path $script:Root 'scripts'),$script:EngineRoot,(Join-Path $script:EngineRoot 'runs'))|Select-Object -Unique){if([IO.Directory]::Exists($d)){[void](Test-NetFixProtectedDir $d)}}
    Say ("Рабочие файлы: "+$script:EngineRoot+". Чужие файлы не перезаписываются.")
    $which=Get-DefaultProfile
    $autoHostlist=$true
    Say "Профиль по умолчанию: $which. При неподтверждённых временных метках TCP используется ALT2."
    Say 'Автоопределение заблокированных сайтов (autohostlist): ВКЛ. Домены из list-exclude.txt (банки, Госуслуги, магазин Steam и др.) не затрагиваются; управление доступно в OPTIONS.bat.'
    Say 'Будет запущена пробная служба NetFix без автозапуска до подтверждения. Поддержка Chrome, Firefox и приложений Windows через WinDivert проверяется отдельно.'
    Say 'DNS и политики браузеров, питание, порты и настройки адаптера не меняются.'
    if($old){Say 'Обнаружена прежняя служба zapret. На время пробы она будет остановлена, а её автозапуск сохранён до принятия. UNDO вернёт исходный режим и состояние. Файлы не удаляются.' WARN}
    if($old -and -not (Ask 'Остановить прежнюю службу на время работы новой и сохранить её для отката?')){Say 'Установка отменена.';return}
    try{
        Use-Run ([guid]::NewGuid().ToString('N'))
        Copy-Engine
        if($old){Merge-PreviousLists $old}
        Test-Profile $which $autoHostlist
        Set-ActiveProfile $which $autoHostlist
        if(-not [IO.File]::Exists((Get-AutoHostlistPath))){[IO.File]::WriteAllText((Get-AutoHostlistPath),'',$script:Utf8)}
    }catch{
        $setupErr=$_.Exception.Message
        if($script:LogFile -and [IO.File]::Exists($script:LogFile)){
            try{
                $lastErr=Join-Path $script:Root 'last-install-error.log'
                [IO.File]::Copy($script:LogFile,$lastErr,$true)
                Write-Host "Журнал ошибки установки сохранён: $lastErr" -ForegroundColor Yellow
            }catch{}
        }
        $script:LogFile=$null
        if($script:RunDir -and [IO.Directory]::Exists($script:RunDir)){
            try{ Remove-Item -LiteralPath $script:RunDir -Recurse -Force -ErrorAction Stop }catch{}
        }
        throw $setupErr
    }
    $script:State=[pscustomobject]@{
        Format='NetFix-2.1';AppVersion=$script:AppVersion;EngineParent=$parentPath;Id=(Split-Path -Leaf $script:RunDir);Created=(Get-Date -Format o)
        Phase='Prepared';Profile=$which;Pending='';PendingRunId='';AutoHostlist=$autoHostlist;PendingAutoHostlist=$null;Previous=$old;LegacyTouched=$false;Policies=@()
    }
    Write-Atomic (Join-Path $script:RunDir 'before.json') ($script:State | ConvertTo-Json -Depth 10)
    Save-State
    try{
        $script:State.Phase='Installing'
        Save-State
        Add-Own
        if($old){Suspend-Previous}
        Reset-OwnedWinDivert
        Start-OwnSafely demand
        $script:State.Phase='TrialInstall'
        Save-State
    }catch{
        $why=$_.Exception.Message
        Say "Не удалось закончить установку. $why" FAIL
        Restore-NetFix
        throw 'Установка не выполнена. Исходное состояние служб восстановлено.'
    }
    Say "Служба запущена и проверена. Профиль $which." OK
    Say 'Проверьте сайты в браузерах, воспроизведение и голос. Для диагностики есть CHECK.bat. Выбор профиля и DNS браузеров доступен в OPTIONS.bat.'
    Say "Копия UNDO.bat находится в $script:Root"
    Say 'Служба запустилась, но практическая работа ещё не подтверждена. Откройте Steam Workshop (конкретный предмет), используйте целевое приложение и один ранее работавший контрольный ресурс.'
    if(-not (Ask 'Нужный ресурс действительно работает и контроль не стал хуже? Оставить установку (Y/Д), иначе выполнить полный откат')){Restore-NetFix;Say 'Пробный запуск отменён. Прежняя конфигурация восстановлена.' WARN;return}
    try{
        $script:State.Phase='CommittingInstall';Save-State
        Verify-Own demand
        Assert-NoConflict $null -OwnAllowed
        Commit-Previous
        Set-SvcMode $script:Svc 'auto'
        Verify-Own
        $script:State.Phase='Active';Save-State
    }catch{
        Restore-NetFix
        throw 'Не удалось сохранить подтверждённую установку. Исходная конфигурация восстановлена.'
    }
    Say 'Проверка пользователем подтверждена; конфигурация сохранена.' OK
}
function Switch-Profile([string]$Name,[switch]$Revert){
    $previous=$script:State.Profile
    if($Name -eq $previous){Say 'Этот профиль уже выбран.';return}
    $ahl=Get-StateAutoHostlist $script:State
    Verify-Own
    Test-Profile $Name $ahl
    Check-File (Join-Path $script:RunDir 'active.conf') $script:Files['profiles\'+$previous+'.conf']
    $baseline=if(-not $Revert){Start-ProfileTrial}else{$null}
    $script:State.Pending=$Name
    $script:State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
    $script:State.Phase='Switching'
    Save-State
    $rollbackReason=$null
    $rejected=$false
    try{
        Set-SvcMode $script:Svc 'demand'
        Stop-One $script:Svc
        Set-ActiveProfile $Name $ahl
        Set-OwnImage
        Start-OwnSafely demand
        Say 'Служба запустилась, но это ещё не успех. Откройте тот же проблемный адрес и контрольный ресурс в том же браузере или клиенте.'
        if(-not $Revert -and -not (Confirm-ProfileTrial $baseline)){
            $rejected=$true
        }else{
            Assert-NoConflict $null -OwnAllowed
            Set-SvcMode $script:Svc 'auto'
            Verify-Own
            $script:State | Add-Member -NotePropertyName PreviousProfile -NotePropertyValue $previous -Force
            $script:State.Profile=$Name
            $script:State.Pending=''
            $script:State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
            $script:State.Phase='Active'
            Save-State
            Say "Активирован $Name. Проверьте воспроизведение. Чтобы вернуться, выберите $previous." OK
            return
        }
    }catch{
        $rollbackReason=$_.Exception.Message
        Say 'Смена профиля не удалась. Возвращаю прежний.' WARN
    }
    if(-not (Assert-Owned)){throw 'Собственная служба исчезла во время пробы; журнал сохранён. Необходимо восстановление.'}
    Stop-One $script:Svc
    Set-ActiveProfile $previous $ahl
    Set-OwnImage
    Set-SvcMode $script:Svc 'demand'
    try{Start-OwnSafely auto}catch{
        Say 'Не удалось безопасно запустить прежний профиль. Конфигурация сохранена, служба оставлена остановленной до устранения препятствия. Повторите INSTALL/OPTIONS для восстановления. Не завершайте чужие процессы принудительно.' WARN
        throw
    }
    $script:State.Profile=$previous
    $script:State.Pending=''
    $script:State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
    $script:State.Phase='Active'
    Save-State
    if($rejected){
        Say "Профиль $Name не принят. Восстановлен $previous." WARN
        return
    }
    throw "Профиль не сменился. Восстановлен $previous. $rollbackReason"
}
function Set-AutoHostlist([bool]$Enabled){
    if(-not $script:State -or $script:State.Phase -ne 'Active'){throw 'Нет активной установки.'}
    Verify-Own
    $prev=Get-StateAutoHostlist $script:State
    if($Enabled -eq $prev){Say ('Autohostlist уже '+(if($Enabled){'включён.'}else{'выключен.'}));return}
    $prof=$script:State.Profile
    Test-Profile $prof $Enabled
    if($Enabled -and -not [IO.File]::Exists((Get-AutoHostlistPath))){[IO.File]::WriteAllText((Get-AutoHostlistPath),'',$script:Utf8)}
    $script:State.Pending=$prof
    $script:State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $Enabled -Force
    $script:State.Phase='Switching'
    Save-State
    $why=''
    try{
        Set-SvcMode $script:Svc 'demand'
        Stop-One $script:Svc
        Set-ActiveProfile $prof $Enabled
        Set-OwnImage
        Start-OwnSafely auto
        $script:State | Add-Member -NotePropertyName AutoHostlist -NotePropertyValue $Enabled -Force
        $script:State.Pending=''
        $script:State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
        $script:State.Phase='Active'
        Save-State
        Say ('Автоопределение заблокированных сайтов (autohostlist): '+(if($Enabled){'ВКЛ.'}else{'ВЫКЛ.'})) OK
        return
    }catch{
        $why=$_.Exception.Message
        Say 'Переключение autohostlist не удалось. Возвращаю прежнее состояние.' WARN
    }
    if(-not (Assert-Owned)){throw 'Собственная служба исчезла во время переключения autohostlist; журнал сохранён.'}
    Stop-One $script:Svc
    Set-ActiveProfile $prof $prev
    Set-OwnImage
    Set-SvcMode $script:Svc 'demand'
    try{Start-OwnSafely auto}catch{
        Say 'Не удалось безопасно запустить прежнюю конфигурацию. Повторите INSTALL/OPTIONS для восстановления.' WARN
        throw
    }
    $script:State.Pending=''
    $script:State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force
    $script:State.Phase='Active'
    Save-State
    throw "Не удалось переключить autohostlist. Восстановлено прежнее состояние. $why"
}
function Add-DomainToUserList([string]$ListFileName,[string]$Domain){
    $dom=Test-NetFixHostName $Domain
    $listPath=Join-Path $script:RunDir ('lists\'+$ListFileName)
    Assert-PlainPath $listPath
    $lines=[Collections.Generic.List[string]]::new()
    $already=$false
    if([IO.File]::Exists($listPath)){
        foreach($ln in [IO.File]::ReadAllLines($listPath,$script:Utf8)){
            $t=$ln.Trim()
            if($t){
                $lines.Add($t)
                if($t.TrimStart('^').ToLowerInvariant() -eq $dom){$already=$true}
            }
        }
    }
    if($already){return $false}
    $lines.Add($dom)
    [IO.File]::WriteAllLines($listPath,$lines.ToArray(),$script:Utf8)
    return $true
}
function Manage-AutoHostlist {
    if(-not $script:State -or $script:State.Phase -ne 'Active'){throw 'Нет активной установки.'}
    $on=Get-StateAutoHostlist $script:State
    $path=Get-AutoHostlistPath
    $dbg=Get-AutoHostlistDebugPath
    $domains=@(Get-AutoHostlistDomains)
    Say ('Autohostlist: '+(if($on){'ВКЛ'}else{'ВЫКЛ'})+". Файл: $path. Доменов: $($domains.Count).")
    if($domains.Count){
        $show=$domains | Select-Object -First 40
        $show | ForEach-Object { Write-Host "  - $_" }
        if($domains.Count -gt 40){ Write-Host "  ... и ещё $($domains.Count - 40)" }
    }else{
        Write-Host '  (пока пуст — домены добавляются автоматически при повторных признаках блокировки DPI)'
    }
    if([IO.File]::Exists($dbg)){
        $tail=@([IO.File]::ReadAllLines($dbg,$script:Utf8) | Select-Object -Last 10)
        if($tail.Count){
            Write-Host 'Последние записи autohostlist-debug.log:'
            $tail | ForEach-Object { Write-Host "  $_" }
        }
    }
    Write-Host '1. Очистить весь автосписок (начать сбор заблокированных сайтов заново)'
    Write-Host '2. Убрать сайт из автосписка и добавить в исключения (больше не будет обходиться и добавляться)'
    Write-Host '3. Добавить сайт в обход вручную (в list-general-user.txt — полезно при зависании после 16 КБ)'
    switch(Read-Host 'Номер или Enter для выхода'){
        '1'{
            if(-not (Ask 'Очистить автосписок autohostlist.txt?')){return}
            [IO.File]::WriteAllText($path,'',$script:Utf8)
            if($on){
                Verify-Own
                Stop-One $script:Svc
                Start-One $script:Svc
                Verify-Own
            }
            Say 'Автосписок очищен.' OK
        }
        '2'{
            $dom=Test-NetFixHostName (Read-Host 'Введите домен без пути')
            [void](Add-DomainToUserList 'list-exclude-user.txt' $dom)
            if([IO.File]::Exists($path)){
                $kept=@($domains | Where-Object { $_.ToLowerInvariant().TrimStart('^') -ne $dom })
                $text=if($kept.Count){($kept -join [Environment]::NewLine)+[Environment]::NewLine}else{''}
                [IO.File]::WriteAllText($path,$text,$script:Utf8)
            }
            Verify-Own
            Stop-One $script:Svc
            Start-One $script:Svc
            Verify-Own
            Say "Домен $dom добавлен в исключения и убран из автосписка. Служба перезапущена." OK
        }
        '3'{
            $dom=Test-NetFixHostName (Read-Host 'Введите домен без пути (например example.org)')
            foreach($exName in @('list-exclude.txt','list-exclude-user.txt')){
                $exPath=Join-Path $script:RunDir ('lists\'+$exName)
                if([IO.File]::Exists($exPath)){
                    $hit=@([IO.File]::ReadAllLines($exPath,$script:Utf8) | ForEach-Object {$_.Trim().TrimStart('^').ToLowerInvariant()} | Where-Object {$_ -and -not $_.StartsWith('#') -and ($dom -eq $_ -or $dom.EndsWith('.'+$_))})
                    if($hit.Count){
                        Say "Внимание: домен $dom попадает под исключение '$($hit[0])' в $exName (исключения имеют приоритет над списком обхода)." WARN
                    }
                }
            }
            $added=Add-DomainToUserList 'list-general-user.txt' $dom
            Verify-Own
            Stop-One $script:Svc
            Start-One $script:Svc
            Verify-Own
            if($added){Say "Домен $dom добавлен в list-general-user.txt. Служба перезапущена." OK}
            else{Say "Домен $dom уже был в list-general-user.txt. Служба перезапущена." OK}
        }
        ''{return}
        default{throw 'Неверный пункт.'}
    }
}

$script:Resolvers=@('https://dns.google/dns-query','https://cloudflare-dns.com/dns-query','https://dns.quad9.net/dns-query')
$script:Question='AAABAAABAAAAAAAAA3d3dwd5b3V0dWJlA2NvbQAAAQAB'
function Read-NetFixDnsName([byte[]]$B,[int]$Start){
    $labels=[Collections.Generic.List[string]]::new()
    $pos=$Start;$after=-1;$hops=0;$wire=0
    while($true){
        if($pos -ge $B.Length -or (++$hops) -gt 128){throw 'bad DNS name'}
        $size=[int]$B[$pos];$pos++
        if($size -eq 0){if($after -lt 0){$after=$pos};break}
        if(($size -band 192) -eq 192){
            if($pos -ge $B.Length){throw 'short DNS pointer'}
            $to=(($size -band 63)*256)+[int]$B[$pos];if($to -lt 12 -or $to -ge $pos-1){throw 'bad DNS pointer'}
            $pos++;if($after -lt 0){$after=$pos};$pos=$to;continue
        }
        if($size -gt 63 -or $pos+$size -gt $B.Length){throw 'bad DNS label'}
        $label=[Text.Encoding]::ASCII.GetString($B,$pos,$size)
        if($label -notmatch '^[A-Za-z0-9_-]+$'){throw 'unexpected hostname'}
        $wire+=$size+1;if($wire -gt 254){throw 'long DNS name'}
        $labels.Add($label.ToLowerInvariant());$pos+=$size
    }
    return [pscustomobject]@{Name=($labels -join '.');Next=$after}
}
function Test-NetFixPublicV4([int]$x,[int]$y,[int]$z){
    return -not ($x -in @(0,10,127) -or $x -ge 224 -or ($x -eq 100 -and $y -ge 64 -and $y -le 127) -or ($x -eq 169 -and $y -eq 254) -or ($x -eq 172 -and $y -ge 16 -and $y -le 31) -or ($x -eq 192 -and ($y -eq 168 -or ($y -eq 0 -and $z -in @(0,2)) -or ($y -eq 88 -and $z -eq 99))) -or ($x -eq 198 -and ($y -in @(18,19) -or ($y -eq 51 -and $z -eq 100))) -or ($x -eq 203 -and $y -eq 0 -and $z -eq 113))
}
function Test-DnsBody([byte[]]$Bytes){
    try{
        $q=[Convert]::FromBase64String($script:Question)
        if($null -eq $Bytes -or $Bytes.Length -lt $q.Length -or $Bytes.Length -gt 65535 -or $Bytes[0] -ne $q[0] -or $Bytes[1] -ne $q[1] -or ($Bytes[2] -band 250) -ne 128 -or ($Bytes[3] -band 15) -or $Bytes[4] -or $Bytes[5] -ne 1){return $false}
        for($i=12;$i -lt $q.Length;$i++){if($q[$i] -ne $Bytes[$i]){return $false}}
        $name=(Read-NetFixDnsName $q 12).Name
        $counts=@((256*[int]$Bytes[6]+$Bytes[7]),(256*[int]$Bytes[8]+$Bytes[9]),(256*[int]$Bytes[10]+$Bytes[11]))
        $pos=$q.Length;$aliases=@{};$addresses=@{}
        for($set=0;$set -lt 3;$set++){for($i=0;$i -lt $counts[$set];$i++){
            $rr=Read-NetFixDnsName $Bytes $pos;$pos=$rr.Next
            if($pos+10 -gt $Bytes.Length){return $false}
            $type=256*[int]$Bytes[$pos]+$Bytes[$pos+1];$class=256*[int]$Bytes[$pos+2]+$Bytes[$pos+3]
            $len=256*[int]$Bytes[$pos+8]+$Bytes[$pos+9];$pos+=10
            if($pos+$len -gt $Bytes.Length){return $false}
            if($set -eq 0 -and $class -eq 1){
                if($type -eq 5){$a=Read-NetFixDnsName $Bytes $pos;if($a.Next -ne $pos+$len -or ($aliases.ContainsKey($rr.Name) -and $aliases[$rr.Name] -ne $a.Name)){return $false};$aliases[$rr.Name]=$a.Name}
                if($type -eq 1){if($len -ne 4){return $false};$ok=Test-NetFixPublicV4 $Bytes[$pos] $Bytes[$pos+1] $Bytes[$pos+2];if($addresses.ContainsKey($rr.Name)){$ok=$ok -and $addresses[$rr.Name]};$addresses[$rr.Name]=$ok}
            }
            $pos+=$len
        }}
        if($pos -ne $Bytes.Length){return $false}
        for($i=0;$i -lt 12;$i++){
            if($addresses.ContainsKey($name)){return ($addresses[$name] -and -not $aliases.ContainsKey($name))}
            if(-not $aliases.ContainsKey($name)){return $false};$name=$aliases[$name]
        };return $false
    }catch{return $false}
}

function Read-NetFixProbeBody([IO.Stream]$Stream,[int]$Code,[int]$MaxBytes=32768,[int]$TimeoutMs=7000){
    $buf=New-Object byte[] 8192
    $total=0
    $cts=[Threading.CancellationTokenSource]::new($TimeoutMs)
    try{
        while($total -lt $MaxBytes){
            $want=[Math]::Min($buf.Length,$MaxBytes-$total)
            $read=$Stream.ReadAsync($buf,0,$want,$cts.Token).GetAwaiter().GetResult()
            if($read -le 0){break}
            $total+=$read
        }
        return [pscustomobject]@{Ok=$true;Code=$Code;Note="HTTP $Code"}
    }catch{
        $e=$_.Exception
        while($e){
            if($e -is [OperationCanceledException] -or $e -is [TimeoutException]){
                return [pscustomobject]@{Ok=$false;Code=$Code;Note="HTTP $Code, но чтение ответа зависло после $total Б (возможна дросселяция/ТСПУ)"}
            }
            if($e -is [IO.IOException] -or $e -is [Net.Sockets.SocketException]){
                return [pscustomobject]@{Ok=$false;Code=$Code;Note="HTTP $Code, обрыв соединения после $total Б"}
            }
            $e=$e.InnerException
        }
        return [pscustomobject]@{Ok=$false;Code=$Code;Note="HTTP $Code, ошибка чтения тела после $total Б: $($_.Exception.GetBaseException().Message)"}
    }finally{
        $cts.Dispose()
    }
}
function Invoke-WebProbe([uri]$Address,[switch]$Dns){
    Add-Type -AssemblyName System.Net.Http
    $handler=[Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect=$false
    $handler.UseCookies=$false
    $handler.UseProxy=$false
    $client=[Net.Http.HttpClient]::new($handler)
    $client.Timeout=[TimeSpan]::FromSeconds(7)
    $client.MaxResponseContentBufferSize=65536
    $resp=$null
    $code=0
    $saveTls=[Net.ServicePointManager]::SecurityProtocol
    try{
        $tls=[Net.SecurityProtocolType]::Tls12
        try{$tls=$tls -bor [Net.SecurityProtocolType]::Tls13}catch{}
        [Net.ServicePointManager]::SecurityProtocol=$tls
        if($Dns){$client.DefaultRequestHeaders.Accept.ParseAdd('application/dns-message')}
        $nextUri=$Address
        for($step=0;$step -lt 4;$step++){
            if($nextUri.Scheme -ne 'https' -or $nextUri.Port -ne 443 -or $nextUri.Host -ine $Address.Host){throw 'Переход за пределы исходного сайта не проверялся.'}
            if($Dns){
                $resp=$client.GetAsync($nextUri).GetAwaiter().GetResult()
            }else{
                $resp=$client.GetAsync($nextUri,[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
            }
            $code=[int]$resp.StatusCode
            if(-not $Dns -and $code -in @(301,302,303,307,308) -and $resp.Headers.Location){
                $nextUri=[uri]::new($nextUri,$resp.Headers.Location)
                $resp.Dispose(); $resp=$null
                continue
            }
            if($code -lt 200 -or $code -gt 299){throw "HTTP $code"}
            if($Dns){
                if($code -ne 200 -or $resp.Content.Headers.ContentType.MediaType -ine 'application/dns-message'){throw 'Не получен ответ DNS.'}
                $data=$resp.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
                if(-not (Test-DnsBody $data)){throw 'DNS не вернул подходящую запись A.'}
                return [pscustomobject]@{Ok=$true;Code=$code;Note="HTTP $code"}
            }
            $bodyStream=$resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
            try{
                return (Read-NetFixProbeBody $bodyStream $code 32768 7000)
            }finally{
                if($bodyStream){$bodyStream.Dispose()}
            }
        }
        throw 'Слишком много перенаправлений.'
    }catch{
        return [pscustomobject]@{Ok=$false;Code=$code;Note=(Get-NetFixWebReason $_.Exception $code)}
    }finally{
        if($resp){$resp.Dispose()}
        $client.Dispose()
        [Net.ServicePointManager]::SecurityProtocol=$saveTls
    }
}
function Find-Resolver {
    foreach($d in $script:Resolvers){
        $r=Invoke-WebProbe ($d+'?dns='+$script:Question) -Dns
        if($r.Ok){Say "Подтверждён ответ DNS через $d" OK;return $d}
        Say "$d — $($r.Note)" WARN
    }
    throw 'Проверка DNS не пройдена. Политики не менялись.'
}
function Test-ConfiguredBrowserDoh {
    if(-not $script:State -or -not @($script:State.Policies).Count){return 0}
    $cache=@{}
    $dohFails=0
    foreach($entry in @($script:State.Policies)){
        $res=[string]$entry.Resolver
        if(-not $cache.ContainsKey($res)){
            $cache[$res]=Invoke-WebProbe ($res+'?dns='+$script:Question) -Dns
        }
        $r=$cache[$res]
        $mode=if(($entry.PSObject.Properties.Name -contains 'Mode') -and $entry.Mode){[string]$entry.Mode}else{'secure'}
        $modeRu=if($mode -eq 'automatic'){'мягкий'}else{'строгий'}
        if($r.Ok){
            Say "Защищённый DNS ($($entry.Browser), $modeRu, $res) — отвечает нормально." OK
        }else{
            $dohFails++
            if($mode -eq 'automatic'){
                Say "ВНИМАНИЕ: сервер DoH $res НЕ отвечает ($($r.Note))! В мягком режиме $($entry.Browser) мог незаметно откатиться на обычный DNS провайдера." WARN
            }else{
                Say "ВНИМАНИЕ: сервер DoH $res НЕ отвечает ($($r.Note))! В строгом режиме $($entry.Browser) не сможет открывать сайты — отключите DoH через OPTIONS.bat → 4." WARN
            }
        }
    }
    return $dohFails
}
function Check-Web {
    $failCount=0
    $failCount += (Test-ConfiguredBrowserDoh)
    foreach($site in @('steamcommunity.com','discord.com','open.spotify.com','www.youtube.com','www.deviantart.com','www.reddit.com','x.com','example.com')){
        $r=Invoke-WebProbe ('https://'+$site+'/')
        if($r.Ok){Say "$site — $($r.Note) (ответ сайта)" OK}
        else{Say "$site — $($r.Note)" WARN; $failCount++}
    }
    Say 'Проверены только HTTPS-ответы без прокси. Ошибка может означать защиту сайта от автоматических запросов. VPN способен изменить маршрут.'
    Say 'Проверьте отдельно в Chrome и Firefox страницу и перемотку видео, запуск трека Spotify, затем звонок в Discord.'
    return $failCount
}

function Get-PolicyPath([ValidateSet('Chrome','Firefox')][string]$Browser){
    if($Browser -eq 'Chrome'){ return 'SOFTWARE\Policies\Google\Chrome' }
    return 'SOFTWARE\Policies\Mozilla\Firefox\DNSOverHTTPS'
}
function Get-PolicySpec([ValidateSet('Chrome','Firefox')][string]$Browser,[string]$Resolver,[ValidateSet('automatic','secure')][string]$Mode='secure'){
    if($Resolver -notin $script:Resolvers){throw 'Неизвестный адрес резолвера.'}
    if($Browser -eq 'Chrome'){
        [pscustomobject]@{Name='DnsOverHttpsTemplates';Kind='String';Value=$Resolver+'{?dns}'}
        [pscustomobject]@{Name='DnsOverHttpsMode';Kind='String';Value=$Mode}
    }else{
        [pscustomobject]@{Name='ProviderURL';Kind='String';Value=$Resolver}
        [pscustomobject]@{Name='Fallback';Kind='DWord';Value=$(if($Mode -eq 'automatic'){1}else{0})}
        [pscustomobject]@{Name='Enabled';Kind='DWord';Value=1}
    }
}
function Read-PolicyValue([string]$Browser,[string]$Name){
    $k=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey((Get-PolicyPath $Browser))
    if(-not $k){return $null}
    try{if($k.GetValueNames() -contains $Name){return [pscustomobject]@{Kind=$k.GetValueKind($Name).ToString();Value=$k.GetValue($Name)}}}finally{$k.Dispose()}
}
function Add-PolicyValue([string]$Browser,$Spec){
    $k=[Microsoft.Win32.Registry]::LocalMachine.CreateSubKey((Get-PolicyPath $Browser))
    try{
        if($k.GetValueNames() -contains $Spec.Name){throw 'Конфликт настроек; существующее значение не менялось.'}
        $k.SetValue($Spec.Name,$Spec.Value,[Microsoft.Win32.RegistryValueKind]$Spec.Kind)
    }finally{$k.Dispose()}
}
function Remove-MatchingPolicy([string]$Browser,$Spec){
    $k=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey((Get-PolicyPath $Browser),$true)
    if(-not $k){return}
    try{
        if($k.GetValueNames() -notcontains $Spec.Name){return}
        if($k.GetValueKind($Spec.Name).ToString() -cne $Spec.Kind -or [string]$k.GetValue($Spec.Name) -cne [string]$Spec.Value){
            Say ("Другой администратор изменил "+$Browser+"/"+$Spec.Name+". Оставлено как есть.") WARN; return
        }
        $k.DeleteValue($Spec.Name)
    }finally{$k.Dispose()}
}
function Remove-EmptyPolicyKey([string]$Browser){
    $paths=@(Get-PolicyPath $Browser)
    if($Browser -eq 'Firefox'){$paths+='SOFTWARE\Policies\Mozilla\Firefox'}
    foreach($path in $paths){
        $k=[Microsoft.Win32.Registry]::LocalMachine.OpenSubKey($path)
        if(-not $k){continue}
        try{$empty=($k.ValueCount -eq 0 -and $k.SubKeyCount -eq 0)}finally{$k.Dispose()}
        if($empty){[Microsoft.Win32.Registry]::LocalMachine.DeleteSubKey($path,$false)}
    }
}
function Test-UnmanagedBrowser([string]$Browser){
    if((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).PartOfDomain){throw 'ПК в домене. Управляемые настройки не меняются.'}
    $name=if($Browser -eq 'Chrome'){'Google\Chrome'}else{'Mozilla\Firefox'}
    foreach($h in 'HKLM:','HKCU:'){
        if(Test-Path -LiteralPath "$h\SOFTWARE\Policies\$name"){throw "$Browser уже имеет ключ политик. Существующую конфигурацию не меняю."}
    }
    $folder=if($Browser -eq 'Chrome'){'Google\Chrome\Application\chrome.exe'}else{'Mozilla Firefox\firefox.exe'}
    $installed=@(@($env:ProgramFiles,[Environment]::GetEnvironmentVariable('ProgramFiles(x86)'),$env:LOCALAPPDATA)|Where-Object {$_}|ForEach-Object {Join-Path $_ $folder}|Where-Object {[IO.File]::Exists($_)})
    if(-not $installed.Count){throw "$Browser в стандартном каталоге не найден. Настройки не изменены."}
    foreach($file in $installed){
        $major=[Diagnostics.FileVersionInfo]::GetVersionInfo($file).FileMajorPart
        if(($Browser -eq 'Chrome' -and $major -lt 83) -or ($Browser -eq 'Firefox' -and $major -lt 124)){throw 'Сначала обновите браузер.'}
        if($Browser -eq 'Firefox' -and [IO.File]::Exists((Join-Path ([IO.Path]::GetDirectoryName($file)) 'distribution\policies.json'))){throw 'Обнаружены политики Firefox из файла; они не меняются.'}
    }
}
function Undo-Policies([string]$Only=''){
    if(-not $script:State){return}
    foreach($entry in @($script:State.Policies)){
        if($Only -and $entry.Browser -ne $Only){continue}
        $browser=[string]$entry.Browser
        if($browser -notin @('Chrome','Firefox')){throw 'Неизвестная запись браузера в журнале; автоматический откат остановлен.'}
        $mode=if(($entry.PSObject.Properties.Name -contains 'Mode') -and $entry.Mode){[string]$entry.Mode}else{'secure'}
        if($mode -notin @('automatic','secure')){throw 'Неизвестный режим DNS в журнале; автоматический откат остановлен.'}
        $spec=@(Get-PolicySpec $browser $entry.Resolver $mode)
        foreach($key in @($entry.Names)){if($key -notin $spec.Name){throw 'Неизвестное имя настройки в журнале.'}}
        [array]::Reverse($spec)
        foreach($s in $spec){if($entry.Names -contains $s.Name){Remove-MatchingPolicy $browser $s}}
        Remove-EmptyPolicyKey $browser
        $script:State.Policies=@($script:State.Policies|Where-Object {$_.Browser -ne $browser});Save-State
    }
}
function Set-NetFixBrowser([ValidateSet('Chrome','Firefox')][string]$Browser){
    if($script:State.Phase -ne 'Active'){throw 'Сначала завершите установку.'}
    if(@($script:State.Policies|Where-Object {$_.Browser -eq $Browser}).Count){throw "DNS уже отмечен для $Browser; сначала выберите отмену DNS."}
    Test-UnmanagedBrowser $Browser
    Say "Это необязательная политика Windows для ВСЕХ профилей $Browser на этом домашнем ПК (в меню браузера появится надпись «управляется организацией»). Другой браузер и системный DNS не меняются."
    Write-Host 'Выберите режим защищённого DNS (DoH):'
    Write-Host '  1. Мягкий (рекомендуется) — использует Google/Cloudflare/Quad9, а при сбое или для локальной сети сам вернётся к обычному DNS'
    Write-Host '  2. Строгий — только Google/Cloudflare/Quad9 без отката (если сервер DNS недоступен, сайты в браузере не откроются)'
    $modePick=Read-Host 'Номер режима (Enter = отмена)'
    $mode=switch($modePick){
        '1'{'automatic'}
        '2'{'secure'}
        ''{return}
        default{throw 'Неверный выбор режима.'}
    }
    $modeRu=if($mode -eq 'automatic'){'мягкий'}else{'строгий'}
    if($mode -eq 'automatic'){
        Say 'В мягком режиме браузер сам не показывает всплывающее окно при переходе на обычный DNS — проверить, жив ли сервер DoH, можно через CHECK.bat.' WARN
    }else{
        Say 'Будет строгий DNS поверх HTTPS. Если провайдер DNS станет недоступен, сайты могут перестать открываться. Вернуть: OPTIONS → 4, либо UNDO.' WARN
    }
    if(-not (Ask "Проверить Google / Cloudflare / Quad9 по HTTPS и включить $modeRu DoH для $Browser?")){return}
    $dns=Find-Resolver
    $spec=@(Get-PolicySpec $Browser $dns $mode)
    Test-UnmanagedBrowser $Browser
    $entry=[pscustomobject]@{Browser=$Browser;Resolver=$dns;Mode=$mode;Names=@()}
    $script:State.Policies=@($script:State.Policies)+@($entry);Save-State
    try{
        foreach($s in $spec){
            if($null -ne (Read-PolicyValue $Browser $s.Name)){throw 'Конфликт настроек.'}
            $entry.Names=@($entry.Names)+@($s.Name);Save-State
            Add-PolicyValue $Browser $s
            $actual=Read-PolicyValue $Browser $s.Name
            if(-not $actual -or $actual.Kind -cne $s.Kind -or [string]$actual.Value -cne [string]$s.Value){throw 'Запись политики не подтвердилась.'}
        }
    }catch{ $why=$_.Exception.Message; Undo-Policies $Browser; throw "Не удалось записать DNS: $why" }
    Say "Для $Browser записан $modeRu режим DoH ($dns). Перезапустите браузер (отключить можно через OPTIONS → 4). Проверить применение: chrome://policy либо about:policies." OK
}


function Get-CheckedLegacyRoot([string]$Exe){
    $path=[IO.Path]::GetFullPath($Exe)
    if([IO.Path]::GetFileName($path) -ine 'winws2.exe'){throw 'Неподдерживаемое имя исполняемого файла.'}
    $bin=[IO.Path]::GetDirectoryName($path)
    if([IO.Path]::GetFileName($bin) -ine 'bin'){return $null}
    $base=[IO.Path]::GetDirectoryName($bin)
    if(-not $base -or -not [IO.Directory]::Exists((Join-Path $base 'lists'))){return $null}
    Assert-PlainPath $base
    return $base
}
function Test-NetFixProtectedDir([string]$Path){
    $p=[IO.Path]::GetFullPath($Path)
    if($p -notmatch '^[a-zA-Z]:\\' -or $p.TrimEnd('\') -eq [IO.Path]::GetPathRoot($p).TrimEnd('\') -or -not [IO.Directory]::Exists($p)){throw 'Выберите уже существующий защищённый каталог, не корень диска.'}
    $drive=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($p))
    if($drive.DriveType -ne 'Fixed' -or $drive.DriveFormat -ne 'NTFS'){throw 'Для службы нужен локальный несъёмный диск NTFS.'}
    Assert-PlainPath $p
    $trusted=@('S-1-5-18','S-1-5-32-544','S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464')
    $rights=[Security.AccessControl.FileSystemRights]
    $take=[int]($rights::ChangePermissions -bor $rights::TakeOwnership -bor $rights::Delete -bor $rights::DeleteSubdirectoriesAndFiles)
    $write=[int]($rights::WriteData -bor $rights::AppendData -bor $rights::WriteAttributes -bor $rights::WriteExtendedAttributes)
    $dir=$p;$first=$true
    while($dir){
        $acl=Get-Acl -LiteralPath $dir
        if($acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -notin $trusted){throw "Владелец каталога не системный: $dir. Такое расположение небезопасно для службы."}
        $mask=$take;if($first){$mask=$mask -bor $write}
        foreach($ace in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])){
            if($ace.AccessControlType -ne 'Allow' -or $ace.IdentityReference.Value -in $trusted){continue}
            if(($ace.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) -ne 0){if(-not $first){continue};if($ace.IdentityReference.Value -eq 'S-1-3-0'){continue}}
            if(([int]$ace.FileSystemRights -band $mask) -ne 0){throw "Обычные пользователи могут менять содержимое или путь службы: $dir. Выберите защищённый каталог."}
        }
        $first=$false;$dir=[IO.Path]::GetDirectoryName($dir)
    }
    return $p
}

function Get-NetFixWebReason([Exception]$Err,[int]$Code){
    if($Code -in @(401,403)){return "HTTP $Code : сервер ответил, но отказал в доступе. Возможны права, авторизация или защита сайта."}
    if($Code -eq 429){return 'HTTP 429: сервер ограничил частоту запросов.'}
    if($Code -ge 500){return "HTTP $Code : ошибка сервера или его шлюза."}
    $e=$Err
    while($e){
        if($e -is [Security.Authentication.AuthenticationException]){return 'Ошибка TLS: сертификат или защищённое соединение не подтверждены.'}
        if($e -is [Net.WebException] -and $e.Status -in @('TrustFailure','SecureChannelFailure')){return 'Ошибка проверки TLS.'}
        if($e -is [Net.Sockets.SocketException]){return ('Сетевая ошибка: '+$e.SocketErrorCode+'. Причина блокировки не определена.')}
        if($e -is [OperationCanceledException] -or $e -is [TimeoutException]){return 'Тайм-аут. Это не доказывает блокировку.'}
        $e=$e.InnerException
    }
    return $Err.GetBaseException().Message
}
function Test-NetFixHostName([string]$InputText){
    $s=$InputText.Trim().TrimEnd('.').ToLowerInvariant()
    if($s.Length -lt 4 -or $s.Length -gt 253 -or $s -notmatch '^(?:(?!-)[a-z0-9-]{1,63}(?<!-)\.)+[a-z]{2,63}$' -or $s -match '(?:^|\.)(?:localhost|local|internal|onion|test|invalid|example|home|lan|arpa)$'){throw 'Нужен публичный домен без пути, порта, IP или ссылок с токенами.'}
    return $s
}
function Test-OneHostDns([string]$Name){
    $name=Test-NetFixHostName $Name
    try{
        $wait=[Net.Dns]::GetHostAddressesAsync($name)
        if(-not $wait.Wait(5000)){throw [TimeoutException]::new('DNS: тайм-аут')}
        $addresses=@($wait.GetAwaiter().GetResult())
        if(-not $addresses.Count){throw 'Нет записей A/AAAA.'}
        Say ("DNS "+$name+" : "+$addresses.Count+" адрес(ов); это ещё не проверка страницы.")
        return $true
    }catch{Say ("DNS "+$name+" : "+$_.Exception.GetBaseException().Message) WARN;return $false}
}
function Get-WorkshopUri([string]$id){
    $id=if($null -ne $id){$id.Trim()}else{''}
    if(-not $id){return [uri]'https://steamcommunity.com/workshop/'}
    if($id -cnotmatch '^[1-9][0-9]{0,18}$'){throw 'Нужен только публичный числовой id предмета, без ссылки, cookie и личных данных.'}
    return [uri]('https://steamcommunity.com/sharedfiles/filedetails/?id='+$id)
}
function Show-SiteDiagnostics {
    Write-Host '1. Проверить Мастерскую Steam (главную страницу или конкретный предмет по ID)'
    Write-Host '2. Проверить DNS любого сайта (отдаёт ли провайдер IP-адрес, без открытия страницы)'
    switch(Read-Host 'Номер или Enter для выхода'){
        '1'{
            $u=Get-WorkshopUri (Read-Host 'Цифровой ID общедоступного предмета или Enter для главной Мастерской')
            if(-not (Ask 'Проверить только steamcommunity.com без cookies, прокси и входа?')){return}
            if(Test-OneHostDns 'steamcommunity.com'){
                $r=Invoke-WebProbe $u
                Say ("Steam Workshop: "+$r.Note) $(if($r.Ok){'OK'}else{'WARN'})
            }
            Say 'Даже HTTP 200 не доказывает загрузку содержимого. Откройте тот же общедоступный предмет в браузере без входа и в Steam. Если сломан только клиент, проверяйте клиент/сессию; если только закрытый лот, проверьте доступность и права. Иллюстрации и API требуют отдельных запросов и здесь не проверялись.'
        }
        '2'{
            $n=Test-NetFixHostName (Read-Host 'Введите только домен без пути')
            if(Ask ("Отправить один DNS-запрос для "+$n+"?")){[void](Test-OneHostDns $n)}
        }
        ''{return}
        default{throw 'Неверный пункт.'}
    }
}

function Parse-UpdateRepoText([string]$Text){
    if([string]::IsNullOrWhiteSpace($Text)){return $null}
    foreach($raw in ($Text -split '\r?\n')){
        $line=$raw.Trim()
        if(-not $line -or $line.StartsWith('#')){continue}
        $line=$line -replace '^https?://github\.com/',''
        $line=($line.Trim('/') -replace '\.git$','')
        if($line -cnotmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$'){throw "Неверный формат репозитория GitHub в UPDATE-REPO.txt: '$line'. Нужен формат owner/repo."}
        return $line
    }
    return $null
}
function Get-UpdateRepo {
    foreach($cand in @((Join-Path $script:Base 'UPDATE-REPO.txt'),(Join-Path $script:Root 'UPDATE-REPO.txt'))){
        if([IO.File]::Exists($cand)){
            Assert-PlainPath $cand
            $r=Parse-UpdateRepoText ([IO.File]::ReadAllText($cand,$script:Utf8))
            if($r){return $r}
        }
    }
    return $null
}
function Test-GitHubReleaseUri([uri]$Uri){
    if(-not $Uri -or $Uri.Scheme -cne 'https' -or $Uri.Port -ne 443 -or $Uri.UserInfo -or $Uri.Host -cnotin @('github.com','api.github.com','codeload.github.com','release-assets.githubusercontent.com','objects.githubusercontent.com')){
        throw "Недопустимый адрес загрузки: $Uri"
    }
}
function Format-GitHubError([Exception]$Err,[uri]$Uri,[int]$TimeoutSec){
    $hostLabel=if($Uri -and $Uri.Host){$Uri.Host}else{'github.com'}
    $e=$Err
    while($e){
        if($e -is [OperationCanceledException] -or $e -is [TimeoutException]){
            return "Тайм-аут ($TimeoutSec с) при обращении к $hostLabel."
        }
        if($e -is [Security.Authentication.AuthenticationException]){
            return "Ошибка TLS при обращении к $hostLabel."
        }
        if($e -is [Net.Sockets.SocketException]){
            return "Сетевая ошибка ($($e.SocketErrorCode)) при обращении к $hostLabel."
        }
        $e=$e.InnerException
    }
    $msg=if($Err){$Err.GetBaseException().Message}else{'неизвестная ошибка'}
    return "Ошибка при обращении к ${hostLabel}: $msg"
}
function Invoke-GitHubDownload([uri]$Url,[string]$DestPath='',[int]$MaxRedirects=5,[int64]$MaxBytes=67108864,[int64]$ExactBytes=0,[int]$TimeoutSec=25,[string]$Accept='',[switch]$DirectOnly){
    Add-Type -AssemblyName System.Net.Http
    $saveTls=[Net.ServicePointManager]::SecurityProtocol
    try{
        $tls=[Net.SecurityProtocolType]::Tls12
        try{$tls=$tls -bor [Net.SecurityProtocolType]::Tls13}catch{}
        [Net.ServicePointManager]::SecurityProtocol=$tls
        $proxyModes=@($false)
        if(-not $DirectOnly){
            try{
                $sysProxy=[Net.WebRequest]::GetSystemWebProxy()
                if($sysProxy -and -not $sysProxy.IsBypassed($Url)){
                    $proxyUri=$sysProxy.GetProxy($Url)
                    if($proxyUri -and $proxyUri.AbsoluteUri -ine $Url.AbsoluteUri){
                        $proxyModes=@($true,$false)
                    }
                }
            }catch{$proxyModes=@($false)}
        }
        $lastErr=$null
        foreach($useProxy in $proxyModes){
            $handler=$null;$client=$null;$resp=$null;$cancel=$null;$part=$null
            $curUri=$Url
            try{
                $handler=[Net.Http.HttpClientHandler]::new()
                $handler.AllowAutoRedirect=$false
                $handler.UseCookies=$false
                $handler.UseProxy=$useProxy
                $client=[Net.Http.HttpClient]::new($handler)
                $client.Timeout=[TimeSpan]::FromSeconds($TimeoutSec)
                $client.DefaultRequestHeaders.UserAgent.ParseAdd('NetFix-FriendPack-Updater/'+$script:AppVersion)
                if($Accept){$client.DefaultRequestHeaders.Accept.ParseAdd($Accept)}
                $u=$Url
                for($hop=0;$hop -le $MaxRedirects;$hop++){
                    $curUri=$u
                    Test-GitHubReleaseUri $u
                    $resp=$client.GetAsync($u,[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
                    $code=[int]$resp.StatusCode
                    if($code -in @(301,302,303,307,308) -and $resp.Headers.Location){
                        $next=[uri]::new($u,$resp.Headers.Location)
                        if($hop -eq $MaxRedirects){
                            $loc=$next.AbsoluteUri
                            return [pscustomobject]@{StatusCode=$code;Location=$loc;Text=$null;Bytes=0L}
                        }
                        $resp.Dispose();$resp=$null
                        $u=$next
                        $curUri=$next
                        continue
                    }
                    break
                }
                $code=[int]$resp.StatusCode
                if($useProxy -and $proxyModes.Count -gt 1 -and $code -in @(407,502,503,504)){throw "Ошибка прокси HTTP $code"}
                if($MaxRedirects -eq 0){
                    $loc=if($resp.Headers.Location){([uri]::new($u,$resp.Headers.Location)).AbsoluteUri}else{''}
                    return [pscustomobject]@{StatusCode=$code;Location=$loc;Text=$null;Bytes=0L}
                }
                if($code -ne 200){
                    return [pscustomobject]@{StatusCode=$code;Location='';Text=$null;Bytes=0L}
                }
                $cl=$resp.Content.Headers.ContentLength
                if($null -ne $cl){
                    if($ExactBytes -gt 0 -and $cl -ne $ExactBytes){throw "Размер файла на сервере ($cl) не совпадает с ожидаемым ($ExactBytes)."}
                    if($cl -gt $MaxBytes){throw "Файл превышает допустимый размер ($MaxBytes Б)."}
                }
                $cancel=[Threading.CancellationTokenSource]::new([Math]::Max(30000,$TimeoutSec*2000))
                $ins=$resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
                try{
                    if($DestPath){
                        $part=$DestPath+'.'+[guid]::NewGuid().ToString('N')+'.part'
                        $outs=[IO.File]::Open($part,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
                        $n=0L
                        try{
                            $buf=New-Object byte[] 32768
                            while(($take=$ins.ReadAsync($buf,0,$buf.Length,$cancel.Token).GetAwaiter().GetResult()) -gt 0){
                                $n+=$take
                                if($ExactBytes -gt 0 -and $n -gt $ExactBytes){throw 'Превышен ожидаемый размер файла.'}
                                if($n -gt $MaxBytes){throw 'Превышен максимально допустимый размер файла.'}
                                $outs.Write($buf,0,$take)
                            }
                        }finally{$outs.Dispose()}
                        if($ExactBytes -gt 0 -and $n -ne $ExactBytes){throw "Файл загружен не полностью ($n из $ExactBytes Б)."}
                        if([IO.File]::Exists($DestPath)){[IO.File]::Delete($DestPath)}
                        [IO.File]::Move($part,$DestPath);$part=$null
                        return [pscustomobject]@{StatusCode=200;Location='';Text=$null;Bytes=$n}
                    }else{
                        $ms=[IO.MemoryStream]::new()
                        try{
                            $buf=New-Object byte[] 8192;$n=0L
                            while(($take=$ins.ReadAsync($buf,0,$buf.Length,$cancel.Token).GetAwaiter().GetResult()) -gt 0){
                                $n+=$take
                                if($n -gt $MaxBytes){throw 'Ответ сервера слишком большой.'}
                                $ms.Write($buf,0,$take)
                            }
                            $txt=$script:Utf8.GetString($ms.ToArray())
                            return [pscustomobject]@{StatusCode=200;Location='';Text=$txt;Bytes=$n}
                        }finally{$ms.Dispose()}
                    }
                }finally{$ins.Dispose()}
            }catch{
                $friendly=Format-GitHubError $_.Exception $curUri $TimeoutSec
                $lastErr=$friendly
                if($part -and [IO.File]::Exists($part)){try{[IO.File]::Delete($part)}catch{}}
                if(-not ($useProxy -and $proxyModes.Count -gt 1)){throw $friendly}
            }finally{
                if($resp){$resp.Dispose()}
                if($client){$client.Dispose()}
                if($cancel){$cancel.Dispose()}
                if($part -and [IO.File]::Exists($part)){try{[IO.File]::Delete($part)}catch{}}
            }
        }
        throw $lastErr
    }finally{
        [Net.ServicePointManager]::SecurityProtocol=$saveTls
    }
}
function Get-GitHubTagSums([string]$Repo,[string]$Tag,[int]$TimeoutSec=12,[switch]$DirectOnly){
    $url=[uri]("https://api.github.com/repos/$Repo/contents/SHA256SUMS.txt?ref=$Tag")
    $resp=Invoke-GitHubDownload $url -MaxRedirects 3 -MaxBytes 262144 -TimeoutSec $TimeoutSec -Accept 'application/vnd.github+json' -DirectOnly:$DirectOnly
    if($resp.StatusCode -ne 200){throw "Не удалось получить SHA256SUMS.txt для тега $Tag через GitHub API (HTTP $($resp.StatusCode))."}
    $obj=$resp.Text | ConvertFrom-Json -ErrorAction Stop
    if([string]$obj.encoding -cne 'base64' -or [string]::IsNullOrWhiteSpace([string]$obj.content)){
        throw "Некорректный ответ GitHub API для SHA256SUMS.txt ($Tag)."
    }
    $rawBytes=[Convert]::FromBase64String(([string]$obj.content -replace '\s',''))
    if($rawBytes.Length -eq 0 -or $rawBytes.Length -gt 262144){
        throw "Недопустимый размер SHA256SUMS.txt для тега $Tag ($($rawBytes.Length) Б)."
    }
    $shaObj=[Security.Cryptography.SHA256]::Create()
    try{
        $hash=([BitConverter]::ToString($shaObj.ComputeHash($rawBytes)) -replace '-','').ToLowerInvariant()
    }finally{$shaObj.Dispose()}
    return [pscustomobject]@{Bytes=$rawBytes;SHA=$hash;Text=$script:Utf8.GetString($rawBytes)}
}
function Get-NetFixLatestRelease([string]$Repo,[version]$CurrentVersion=$null,[switch]$DirectOnly){
    $latestUrl=[uri]("https://github.com/$Repo/releases/latest")
    $r=Invoke-GitHubDownload $latestUrl -MaxRedirects 0 -TimeoutSec 15 -DirectOnly:$DirectOnly
    if($r.StatusCode -eq 404){throw "Репозиторий GitHub '$Repo' не найден (HTTP 404). Проверьте UPDATE-REPO.txt."}
    if($r.StatusCode -eq 200){return $null}
    if($r.StatusCode -notin @(301,302,303,307,308) -or -not $r.Location){throw "GitHub вернул неожиданный ответ HTTP $($r.StatusCode) для $Repo."}
    $locUri=[uri]$r.Location
    Test-GitHubReleaseUri $locUri
    if($locUri.AbsolutePath -notmatch '^/[^/]+/[^/]+/releases/tag/([^/?#]+)$'){
        if($locUri.AbsolutePath -match '/releases/?$'){return $null}
        throw "Не удалось определить тег последнего релиза из адреса: $($r.Location)"
    }
    $tag=$Matches[1]
    if($tag -cnotmatch '^v?(\d{1,4}\.\d{1,4}\.\d{1,4})$'){throw "Нестандартный тег релиза '$tag'. Ожидается формат v2.2.0 или 2.2.0."}
    $ver=[version]$Matches[1]
    if($null -ne $CurrentVersion -and $ver -le $CurrentVersion){
        return [pscustomobject]@{Repo=$Repo;Tag=$tag;Version=$ver;UpToDate=$true;Asset='';Url='';ArchiveUrl='';SHA='';SumsSHA='';Bytes=0L;Notes='';PreferArchive=$false}
    }
    $archiveUrl="https://github.com/$Repo/archive/refs/tags/$tag.zip"
    $releaseJsonErr=''
    $mResp=$null
    $manifestUrl=[uri]("https://github.com/$Repo/releases/download/$tag/release.json")
    try{
        $mResp=Invoke-GitHubDownload $manifestUrl -MaxRedirects 5 -MaxBytes 65536 -TimeoutSec 8 -DirectOnly:$DirectOnly
    }catch{
        $releaseJsonErr=$_.Exception.Message
    }
    if($mResp -and $mResp.StatusCode -eq 200){
        $m=$mResp.Text | ConvertFrom-Json -ErrorAction Stop
        if($m.format -cne 'NetFix-Release-1'){throw 'Неподдерживаемый формат release.json.'}
        if(([string]$m.version) -cnotmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}$' -or [version]$m.version -ne $ver){throw 'Версия в release.json не совпадает с тегом релиза.'}
        if([string]$m.tag -cne $tag){throw 'Тег в release.json не совпадает с тегом релиза.'}
        $asset=[string]$m.asset
        if($asset -cnotmatch '^[A-Za-z0-9._-]+\.zip$'){throw 'Недопустимое имя архива в release.json.'}
        $sha=([string]$m.sha256).ToLowerInvariant()
        if($sha -cnotmatch '^[0-9a-f]{64}$'){throw 'Неверный SHA-256 в release.json.'}
        $bytes=[int64]$m.bytes
        if($bytes -lt 1024 -or $bytes -gt 67108864){throw 'Недопустимый размер архива в release.json.'}
        $sumsSha=''
        if(($m.PSObject.Properties.Name -contains 'sums_sha256') -and $m.sums_sha256){
            $sumsSha=([string]$m.sums_sha256).ToLowerInvariant()
            if($sumsSha -cnotmatch '^[0-9a-f]{64}$'){throw 'Неверный sums_sha256 в release.json.'}
        }
        $notes=if($m.PSObject.Properties.Name -contains 'notes' -and $m.notes){[string]$m.notes}else{''}
        $zipUrl="https://github.com/$Repo/releases/download/$tag/$asset"
        return [pscustomobject]@{Repo=$Repo;Tag=$tag;Version=$ver;UpToDate=$false;Asset=$asset;Url=$zipUrl;ArchiveUrl=$archiveUrl;SHA=$sha;SumsSHA=$sumsSha;Bytes=$bytes;Notes=$notes;PreferArchive=$false}
    }
    if(-not $releaseJsonErr){
        $fallbackName="NetFix-FriendPack-$ver.zip"
        $shaUrl=[uri]("https://github.com/$Repo/releases/download/$tag/$fallbackName.sha256")
        try{
            $sResp=Invoke-GitHubDownload $shaUrl -MaxRedirects 5 -MaxBytes 4096 -TimeoutSec 8 -DirectOnly:$DirectOnly
            if($sResp.StatusCode -eq 200){
                $firstLine=@($sResp.Text -split '\r?\n' | ForEach-Object {$_.Trim()} | Where-Object {$_}) | Select-Object -First 1
                if(-not $firstLine -or $firstLine -notmatch '^([0-9a-fA-F]{64})\s+\*?([A-Za-z0-9._-]+\.zip)$'){throw "Неверный формат файла $fallbackName.sha256."}
                $sha=$Matches[1].ToLowerInvariant()
                $asset=$Matches[2]
                $zipUrl="https://github.com/$Repo/releases/download/$tag/$asset"
                return [pscustomobject]@{Repo=$Repo;Tag=$tag;Version=$ver;UpToDate=$false;Asset=$asset;Url=$zipUrl;ArchiveUrl=$archiveUrl;SHA=$sha;SumsSHA='';Bytes=0L;Notes='';PreferArchive=$false}
            }
        }catch{
            $releaseJsonErr=$_.Exception.Message
        }
    }
    $apiUrl=[uri]("https://api.github.com/repos/$Repo/releases/tags/$tag")
    $aResp=Invoke-GitHubDownload $apiUrl -MaxRedirects 3 -MaxBytes 131072 -TimeoutSec 12 -Accept 'application/vnd.github+json' -DirectOnly:$DirectOnly
    if($aResp.StatusCode -ne 200){
        if($releaseJsonErr){throw "$releaseJsonErr Запасная проверка через GitHub API вернула HTTP $($aResp.StatusCode)."}
        throw "В релизе $tag не найден release.json или $fallbackName.sha256 (GitHub API: HTTP $($aResp.StatusCode))."
    }
    $api=$aResp.Text | ConvertFrom-Json -ErrorAction Stop
    if($api.draft -eq $true -or $api.prerelease -eq $true){throw "Релиз $tag является черновиком или предрелизом."}
    $notes=''
    if($api.PSObject.Properties.Name -contains 'name' -and $api.name){
        $notes=[string]$api.name
    }elseif($api.PSObject.Properties.Name -contains 'body' -and $api.body){
        $first=@([string]$api.body -split '\r?\n' | ForEach-Object {$_.Trim()} | Where-Object {$_}) | Select-Object -First 1
        if($first){$notes=$first}
    }
    if($notes.Length -gt 200){$notes=$notes.Substring(0,200)}
    $expectedAsset="NetFix-FriendPack-$ver.zip"
    $assetUrl='';$assetBytes=0L;$assetSha=''
    $match=@(@($api.assets) | Where-Object {$_ -and [string]$_.name -ceq $expectedAsset})
    if($match.Count -eq 1){
        $a=$match[0]
        if([string]$a.browser_download_url -ceq "https://github.com/$Repo/releases/download/$tag/$expectedAsset"){
            $assetUrl=[string]$a.browser_download_url
        }
        if(($a.PSObject.Properties.Name -contains 'size') -and [int64]$a.size -ge 1024 -and [int64]$a.size -le 67108864){
            $assetBytes=[int64]$a.size
        }
        if(($a.PSObject.Properties.Name -contains 'digest') -and [string]$a.digest -cmatch '^sha256:([0-9a-f]{64})$'){
            $assetSha=$Matches[1]
        }
    }
    return [pscustomobject]@{Repo=$Repo;Tag=$tag;Version=$ver;UpToDate=$false;Asset=$expectedAsset;Url=$assetUrl;ArchiveUrl=$archiveUrl;SHA=$assetSha;SumsSHA='';Bytes=$assetBytes;Notes=$notes;PreferArchive=([bool]$releaseJsonErr)}
}
function Expand-VerifiedZip([string]$ZipPath,[string]$DestDir){
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    Assert-PlainPath $ZipPath
    [void][IO.Directory]::CreateDirectory($DestDir)
    $destFull=[IO.Path]::GetFullPath($DestDir).TrimEnd('\')
    $destPrefix=$destFull+'\'
    $archive=[IO.Compression.ZipFile]::OpenRead($ZipPath)
    try{
        if($archive.Entries.Count -eq 0 -or $archive.Entries.Count -gt 500){throw "Недопустимое число файлов в архиве ($($archive.Entries.Count))."}
        $totalUncompressed=0L
        foreach($entry in $archive.Entries){
            $rawName=$entry.FullName
            if(-not $rawName -or $rawName.StartsWith('/') -or $rawName.StartsWith('\') -or $rawName -match '^[A-Za-z]:' -or $rawName -match '(^|[\\/])\.\.([\\/]|$)'){
                throw "Небезопасный путь в архиве: $rawName"
            }
            $rel=$rawName.Replace('/','\')
            $target=[IO.Path]::GetFullPath((Join-Path $destFull $rel))
            if(-not $target.StartsWith($destPrefix,[StringComparison]::OrdinalIgnoreCase) -and $target -ine $destFull){
                throw "Попытка распаковки за пределы каталога: $rawName"
            }
            if($rawName.EndsWith('/') -or $rawName.EndsWith('\')){
                [void][IO.Directory]::CreateDirectory($target)
                continue
            }
            $totalUncompressed+=[int64]$entry.Length
            if($totalUncompressed -gt 134217728){throw 'Распакованный архив превышает допустимый размер (128 МБ).'}
            $parent=[IO.Path]::GetDirectoryName($target)
            [void][IO.Directory]::CreateDirectory($parent)
            $inS=$entry.Open()
            try{
                $outS=[IO.File]::Open($target,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
                try{$inS.CopyTo($outS)}finally{$outS.Dispose()}
            }finally{$inS.Dispose()}
        }
    }finally{$archive.Dispose()}
}
function Test-ExtractedReleaseDir([string]$StageDir){
    $packRoot=$null
    if([IO.File]::Exists((Join-Path $StageDir 'scripts\NetFix.ps1'))){
        $packRoot=$StageDir
    }else{
        $topDirs=@(Get-ChildItem -LiteralPath $StageDir -Directory)
        $topFiles=@(Get-ChildItem -LiteralPath $StageDir -File)
        if($topDirs.Count -eq 1 -and $topFiles.Count -eq 0 -and [IO.File]::Exists((Join-Path $topDirs[0].FullName 'scripts\NetFix.ps1'))){
            $packRoot=$topDirs[0].FullName
        }
    }
    if(-not $packRoot){throw 'В скачанном архиве не найден scripts\NetFix.ps1.'}
    $sumsPath=Join-Path $packRoot 'SHA256SUMS.txt'
    if(-not [IO.File]::Exists($sumsPath)){throw 'В скачанном архиве отсутствует SHA256SUMS.txt.'}
    $listed=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $hasScript=$false
    foreach($raw in [IO.File]::ReadAllLines($sumsPath,$script:Utf8)){
        $line=$raw.Trim()
        if(-not $line){continue}
        if($line -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$'){throw "Некорректная строка в SHA256SUMS.txt: $line"}
        $expHash=$Matches[1].ToLowerInvariant()
        $rel=$Matches[2].Trim().Replace('/','\')
        if($rel.StartsWith('\') -or $rel -match '^[A-Za-z]:' -or $rel -match '(^|\\)\.\.(\\|$)' -or $rel -ieq 'SHA256SUMS.txt'){
            throw "Небезопасный путь в SHA256SUMS.txt: $rel"
        }
        $full=Join-Path $packRoot $rel
        Check-File $full $expHash
        [void]$listed.Add($rel)
        if($rel -ieq 'scripts\NetFix.ps1'){$hasScript=$true}
    }
    if(-not $hasScript -or $listed.Count -lt 10){throw 'SHA256SUMS.txt неполный или не содержит scripts\NetFix.ps1.'}
    $packPrefix=([IO.Path]::GetFullPath($packRoot).TrimEnd('\')+'\')
    foreach($f in (Get-ChildItem -LiteralPath $packRoot -Recurse -File)){
        $rel=$f.FullName.Substring($packPrefix.Length)
        if($rel -ieq 'SHA256SUMS.txt'){continue}
        if(-not $listed.Contains($rel)){throw "В архиве обнаружен лишний непроверенный файл: $rel"}
    }
    $drv=Join-Path $packRoot 'payload\bin\WinDivert64.sys'
    if(-not [IO.File]::Exists($drv)){throw 'В архиве отсутствует WinDivert64.sys.'}
    $sig=Get-AuthenticodeSignature -LiteralPath $drv
    if($sig.Status -ne 'Valid'){throw "Подпись драйвера WinDivert64.sys в обновлении недействительна ($($sig.Status))."}
    $psExe=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
    $newScript=Join-Path $packRoot 'scripts\NetFix.ps1'
    $verifyArgs='-NoLogo -NoProfile -ExecutionPolicy Bypass -File "'+($newScript -replace '"','\"')+'" -Action Verify'
    $p=Start-Process -FilePath $psExe -ArgumentList $verifyArgs -NoNewWindow -PassThru -Wait
    if($p.ExitCode -ne 0){throw "Самопроверка нового NetFix.ps1 (-Action Verify) завершилась с кодом $($p.ExitCode)."}
    return $packRoot
}
function Stage-VerifiedTagArchive([string]$StageDir,[string]$Repo,[string]$Tag,[version]$ExpectedVersion,[string]$ExpectedSumsSha='',[switch]$DirectOnly){
    $topDirs=@(Get-ChildItem -LiteralPath $StageDir -Directory)
    $topFiles=@(Get-ChildItem -LiteralPath $StageDir -File)
    if($topDirs.Count -ne 1 -or $topFiles.Count -ne 0){throw 'Неожиданная структура архива тега GitHub.'}
    $srcRoot=$topDirs[0].FullName
    $srcSums=Join-Path $srcRoot 'SHA256SUMS.txt'
    $srcScript=Join-Path $srcRoot 'scripts\NetFix.ps1'
    if(-not [IO.File]::Exists($srcSums) -or -not [IO.File]::Exists($srcScript)){throw 'В архиве тега GitHub отсутствуют SHA256SUMS.txt или scripts\NetFix.ps1.'}
    Assert-PlainPath $srcSums
    Assert-PlainPath $srcScript
    $apiSums=Get-GitHubTagSums $Repo $Tag -DirectOnly:$DirectOnly
    if($ExpectedSumsSha -and $apiSums.SHA -cne $ExpectedSumsSha){throw 'Контрольная сумма SHA256SUMS.txt в GitHub API не совпадает с release.json.'}
    Check-File $srcSums $apiSums.SHA
    $cleanDir=Join-Path $StageDir '_pack'
    [void][IO.Directory]::CreateDirectory($cleanDir)
    $srcPrefix=([IO.Path]::GetFullPath($srcRoot).TrimEnd('\')+'\')
    $cleanPrefix=([IO.Path]::GetFullPath($cleanDir).TrimEnd('\')+'\')
    $listed=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $hasScript=$false
    foreach($raw in ($apiSums.Text -split '\r?\n')){
        $line=$raw.Trim()
        if(-not $line){continue}
        if($line -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$'){throw "Некорректная строка в SHA256SUMS.txt: $line"}
        $rel=$Matches[2].Trim().Replace('/','\')
        if($rel.StartsWith('\') -or $rel -match '^[A-Za-z]:' -or $rel -match '(^|\\)\.\.(\\|$)' -or $rel -ieq 'SHA256SUMS.txt'){
            throw "Небезопасный путь в SHA256SUMS.txt: $rel"
        }
        $srcFile=[IO.Path]::GetFullPath((Join-Path $srcRoot $rel))
        if(-not $srcFile.StartsWith($srcPrefix,[StringComparison]::OrdinalIgnoreCase)){throw "Путь выходит за пределы архива: $rel"}
        if(-not [IO.File]::Exists($srcFile)){throw "В архиве тега отсутствует файл из SHA256SUMS.txt: $rel"}
        Assert-PlainPath $srcFile
        $dstFile=[IO.Path]::GetFullPath((Join-Path $cleanDir $rel))
        if(-not $dstFile.StartsWith($cleanPrefix,[StringComparison]::OrdinalIgnoreCase)){throw "Недопустимый путь назначения: $rel"}
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($dstFile))
        [IO.File]::Copy($srcFile,$dstFile,$false)
        [void]$listed.Add($rel)
        if($rel -ieq 'scripts\NetFix.ps1'){$hasScript=$true}
    }
    if(-not $hasScript -or $listed.Count -lt 10){throw 'SHA256SUMS.txt неполный или не содержит scripts\NetFix.ps1.'}
    [IO.File]::Copy($srcSums,(Join-Path $cleanDir 'SHA256SUMS.txt'),$false)
    $cleanScript=Join-Path $cleanDir 'scripts\NetFix.ps1'
    $scriptText=[IO.File]::ReadAllText($cleanScript,$script:Utf8)
    if($scriptText -notmatch '\$script:AppVersion=''(\d{1,4}\.\d{1,4}\.\d{1,4})'''){throw 'Не удалось определить версию внутри нового scripts\NetFix.ps1.'}
    $scriptVer=[version]$Matches[1]
    if($scriptVer -ne $ExpectedVersion){throw "Версия внутри нового NetFix.ps1 ($scriptVer) не совпадает с тегом $Tag ($ExpectedVersion)."}
    return (Test-ExtractedReleaseDir $cleanDir)
}
function Copy-UserCustomizations([string]$OldRunDir){
    if(-not $OldRunDir -or -not [IO.Directory]::Exists($OldRunDir)){return}
    Assert-PlainPath $OldRunDir
    $added=0
    foreach($name in @('list-custom-user.txt','list-general-user.txt','list-exclude-user.txt','ipset-exclude-user.txt')){
        $key='lists\'+$name
        $old=Join-Path $OldRunDir $key
        if(-not [IO.File]::Exists($old)){continue}
        Assert-PlainPath $old
        if((Get-Item -LiteralPath $old).Length -gt 2097152){throw "Слишком большой пользовательский список $name."}
        $dst=Join-Path $script:RunDir $key
        $seen=@{}
        $lines=[Collections.Generic.List[string]]::new()
        $before=$added
        foreach($file in @($dst,$old)){
            if(-not [IO.File]::Exists($file)){continue}
            foreach($text in [IO.File]::ReadAllLines($file,$script:Utf8)){
                $line=($text -replace '\s*#.*$','').Trim()
                if(-not $line -or $seen.ContainsKey($line)){continue}
                if($file -eq $old){
                    if($name -like 'ipset-*'){
                        if($line -notmatch '^[0-9a-f:.]+(?:/[0-9]{1,3})?$'){continue}
                    }elseif($line -notmatch '^\^?[a-z0-9._-]{1,253}$'){continue}
                    $added++
                }
                $seen[$line]=$true
                $lines.Add($line)
            }
        }
        if($added -gt $before){[IO.File]::WriteAllLines($dst,$lines.ToArray(),$script:Utf8)}
    }
    $oldAhl=Join-Path $OldRunDir 'lists\autohostlist.txt'
    $newAhl=Get-AutoHostlistPath
    if([IO.File]::Exists($oldAhl) -and (Get-Item -LiteralPath $oldAhl).Length -le 2097152){
        Assert-PlainPath $oldAhl
        $ahlLines=@([IO.File]::ReadAllLines($oldAhl,$script:Utf8) | ForEach-Object {($_ -replace '\s*#.*$','').Trim()} | Where-Object {$_ -and $_ -match '^\^?[a-z0-9._-]{1,253}$'} | Select-Object -Unique)
        $ahlText=if($ahlLines.Count){($ahlLines -join [Environment]::NewLine)+[Environment]::NewLine}else{''}
        [IO.File]::WriteAllText($newAhl,$ahlText,$script:Utf8)
    }elseif(-not [IO.File]::Exists($newAhl)){
        [IO.File]::WriteAllText($newAhl,'',$script:Utf8)
    }
    $oldBlob=Join-Path $OldRunDir 'bin\ACTIVE_DISCORD_UDP.bin'
    if([IO.File]::Exists($oldBlob)){
        Assert-PlainPath $oldBlob
        $h=File-Hash $oldBlob
        $known=@($script:Files.Keys | Where-Object {$_ -like 'bin\*.bin' -and $script:Files[$_] -eq $h})
        if($known.Count){
            $dstBlob=Join-Path $script:RunDir 'bin\ACTIVE_DISCORD_UDP.bin'
            if((File-Hash $dstBlob) -ne $h){[IO.File]::Copy((Join-Path $script:RunDir $known[0]),$dstBlob,$true)}
            Check-File $dstBlob $h
        }
    }
    $oldBefore=Join-Path $OldRunDir 'before.json'
    $newBefore=Join-Path $script:RunDir 'before.json'
    if([IO.File]::Exists($oldBefore) -and -not [IO.File]::Exists($newBefore)){
        try{
            Assert-PlainPath $oldBefore
            if((Get-Item -LiteralPath $oldBefore).Length -le 2097152){
                [IO.File]::Copy($oldBefore,$newBefore,$false)
            }
        }catch{}
    }
    Say "Пользовательские списки и autohostlist перенесены (доп. строк: $added)." OK
}
function Sync-PackFolder([string]$TargetBase){
    if([string]::IsNullOrWhiteSpace($TargetBase)){return}
    try{
        $srcFull=[IO.Path]::GetFullPath($script:Base).TrimEnd('\')
        $dstFull=[IO.Path]::GetFullPath($TargetBase).TrimEnd('\')
        $rootFull=[IO.Path]::GetFullPath($script:Root).TrimEnd('\')
        if($dstFull -ieq $srcFull -or $dstFull -ieq $rootFull){return}
        if(-not [IO.Directory]::Exists($dstFull)){return}
        if(-not [IO.File]::Exists((Join-Path $dstFull 'scripts\NetFix.ps1')) -or -not [IO.File]::Exists((Join-Path $dstFull 'SHA256SUMS.txt'))){return}
        Assert-PlainPath $dstFull
        $sumsPath=Join-Path $srcFull 'SHA256SUMS.txt'
        if(-not [IO.File]::Exists($sumsPath)){return}
        $dstSums=Join-Path $dstFull 'SHA256SUMS.txt'
        $dstPrefix=$dstFull+'\'
        $oldListed=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        if([IO.File]::Exists($dstSums)){
            foreach($raw in [IO.File]::ReadAllLines($dstSums,$script:Utf8)){
                $line=$raw.Trim()
                if(-not $line -or $line -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$'){continue}
                $rel=$Matches[2].Trim().Replace('/','\')
                if($rel.StartsWith('\') -or $rel -match '^[A-Za-z]:' -or $rel -match '(^|\\)\.\.(\\|$)' -or $rel -ieq 'SHA256SUMS.txt'){continue}
                [void]$oldListed.Add($rel)
            }
        }
        $newListed=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $count=0
        foreach($raw in [IO.File]::ReadAllLines($sumsPath,$script:Utf8)){
            $line=$raw.Trim()
            if(-not $line -or $line -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$'){continue}
            $rel=$Matches[2].Trim().Replace('/','\')
            if($rel.StartsWith('\') -or $rel -match '^[A-Za-z]:' -or $rel -match '(^|\\)\.\.(\\|$)' -or $rel -ieq 'SHA256SUMS.txt'){continue}
            [void]$newListed.Add($rel)
            $from=Join-Path $srcFull $rel
            $to=[IO.Path]::GetFullPath((Join-Path $dstFull $rel))
            if(-not $to.StartsWith($dstPrefix,[StringComparison]::OrdinalIgnoreCase)){continue}
            if(-not [IO.File]::Exists($from)){continue}
            Assert-PlainPath $to
            [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
            $h=File-Hash $from
            if(-not [IO.File]::Exists($to) -or (File-Hash $to) -ne $h){
                [IO.File]::Copy($from,$to,$true)
                Check-File $to $h
                $count++
            }
        }
        [IO.File]::Copy($sumsPath,$dstSums,$true)
        $removed=0
        foreach($oldRel in $oldListed){
            if($newListed.Contains($oldRel)){continue}
            $stale=[IO.Path]::GetFullPath((Join-Path $dstFull $oldRel))
            if(-not $stale.StartsWith($dstPrefix,[StringComparison]::OrdinalIgnoreCase)){continue}
            if([IO.File]::Exists($stale)){
                Assert-PlainPath $stale
                [IO.File]::Delete($stale)
                $removed++
                $parentDir=[IO.Path]::GetDirectoryName($stale)
                while($parentDir -and $parentDir.Length -gt $dstFull.Length -and $parentDir.StartsWith($dstPrefix,[StringComparison]::OrdinalIgnoreCase)){
                    if([IO.Directory]::Exists($parentDir) -and @(Get-ChildItem -LiteralPath $parentDir -Force -ErrorAction SilentlyContinue).Count -eq 0){
                        [IO.Directory]::Delete($parentDir,$false)
                        $parentDir=[IO.Path]::GetDirectoryName($parentDir)
                    }else{break}
                }
            }
        }
        if($count -gt 0 -or $removed -gt 0){
            $rmText=if($removed -gt 0){", удалено устаревших: $removed"}else{''}
            Say "Папка запуска ($dstFull) также обновлена ($count файлов$rmText)." OK
        }
    }catch{
        Say ("Не удалось обновить папку запуска ($TargetBase): $($_.Exception.Message). Рабочая служба в $script:Root уже обновлена.") WARN
    }
}
function Apply-NetFixUpdate {
    Test-Source
    if(-not $script:State -or $script:State.Phase -ne 'Active'){throw 'Обновление службы возможно только при активной установке NetFix.'}
    Verify-Own
    $oldId=[string]$script:State.Id
    $oldRunDir=$script:RunDir
    $oldProfile=[string]$script:State.Profile
    $oldAhl=Get-StateAutoHostlist $script:State
    $targetProfile=if($oldProfile -in $script:Profiles){$oldProfile}else{
        $def=Get-DefaultProfile
        Say "Прежний профиль $oldProfile отсутствует в новой версии; выбран $def." WARN
        $def
    }
    $newId=[guid]::NewGuid().ToString('N')
    $newRunDir=Join-Path (Join-Path $script:EngineRoot 'runs') $newId
    try{
        Use-Run $newId
        Copy-Engine -SkipRescueSync
        Copy-UserCustomizations $oldRunDir
        Test-Profile $targetProfile $oldAhl
        Set-ActiveProfile $targetProfile $oldAhl
    }catch{
        $err=$_.Exception.Message
        $script:RunDir=$oldRunDir
        $script:LogFile=Join-Path $oldRunDir 'netfix.log'
        if([IO.Directory]::Exists($newRunDir)){try{Remove-Item -LiteralPath $newRunDir -Recurse -Force -ErrorAction Stop}catch{}}
        throw "Подготовка новой версии не удалась (действующая служба не останавливалась): $err"
    }
    $script:State | Add-Member -NotePropertyName PendingRunId -NotePropertyValue $newId -Force
    $script:State.Pending=$targetProfile
    $script:State.Phase='Updating'
    Save-State
    $switchErr=$null
    try{
        Set-SvcMode $script:Svc 'demand'
        Stop-One $script:Svc
        Set-OwnImage
        Reset-OwnedWinDivert
        Start-OwnSafely auto
    }catch{
        $switchErr=$_.Exception.Message
        Say "Запуск новой версии не удался ($switchErr). Выполняю автоматический откат на прежний снимок..." WARN
    }
    if($switchErr){
        $script:RunDir=$oldRunDir
        $script:LogFile=Join-Path $oldRunDir 'netfix.log'
        try{
            if(Assert-Owned){
                Stop-One $script:Svc
                Set-OwnImage
                Reset-OwnedWinDivert
                Set-SvcMode $script:Svc 'demand'
                Start-OwnSafely auto
            }
            $script:State.Pending=''
            $script:State | Add-Member -NotePropertyName PendingRunId -NotePropertyValue '' -Force
            $script:State.Phase='Active'
            Save-State
            if([IO.Directory]::Exists($newRunDir)){try{Remove-Item -LiteralPath $newRunDir -Recurse -Force -ErrorAction Stop}catch{}}
        }catch{
            throw "Ошибка при откате обновления: $($_.Exception.Message). Запустите UNDO или OPTIONS для восстановления."
        }
        throw "Обновление отменено, прежняя версия восстановлена и работает. Причина: $switchErr"
    }
    $script:State.Id=$newId
    $script:State.Profile=$targetProfile
    $script:State.Pending=''
    $script:State | Add-Member -NotePropertyName PendingRunId -NotePropertyValue '' -Force
    $script:State | Add-Member -NotePropertyName AppVersion -NotePropertyValue $script:AppVersion -Force
    $script:State.Phase='Active'
    Save-State
    [void](Sync-RescueFiles)
    if($SyncBase){Sync-PackFolder $SyncBase}
    Say "NetFix успешно обновлён до версии $script:AppVersion! Профиль ($targetProfile), autohostlist, списки и DNS браузеров сохранены." OK
    Remove-InactiveRuns -Silent
}
function Repair-PendingUpdate {
    if(-not $script:State -or $script:State.Phase -ne 'Updating'){return}
    $oldRunDir=Join-Path (Join-Path $script:EngineRoot 'runs') $script:State.Id
    $pendId=if($script:State.PSObject.Properties.Name -contains 'PendingRunId'){[string]$script:State.PendingRunId}else{''}
    $script:RunDir=$oldRunDir
    if(-not (Assert-Owned)){throw 'Собственная служба не найдена при восстановлении после прерванного обновления. Используйте UNDO.'}
    Set-SvcMode $script:Svc 'demand'
    Stop-One $script:Svc
    Set-OwnImage
    Reset-OwnedWinDivert
    Start-OwnSafely auto
    $script:State.Pending=''
    $script:State | Add-Member -NotePropertyName PendingRunId -NotePropertyValue '' -Force
    $script:State.Phase='Active'
    Save-State
    if($pendId -cmatch '^[a-f0-9]{32}$' -and $pendId -cne $script:State.Id){
        $pendDir=Join-Path (Join-Path $script:EngineRoot 'runs') $pendId
        if([IO.Directory]::Exists($pendDir)){
            $wd=Get-WinDivertInfo
            $skipPend=$false
            if($wd -and $wd.FilePath){
                try{
                    $pPrefix=([IO.Path]::GetFullPath($pendDir).TrimEnd('\')+'\')
                    if(([IO.Path]::GetFullPath($wd.FilePath)).StartsWith($pPrefix,[StringComparison]::OrdinalIgnoreCase)){
                        Say "Папка прерванного обновления $pendId оставлена: из неё сейчас загружен драйвер WinDivert ($($wd.FilePath))." WARN
                        $skipPend=$true
                    }
                }catch{}
            }
            if(-not $skipPend){
                try{Remove-Item -LiteralPath $pendDir -Recurse -Force -ErrorAction Stop}catch{}
            }
        }
    }
    Say "Прерванное обновление отменено. Восстановлена прежняя рабочая версия ($($script:State.Profile))." OK
}
function Invoke-NetFixUpdate([switch]$CheckOnly){
    $repo=Get-UpdateRepo
    if(-not $repo){
        if(-not $CheckOnly){
            Say 'Репозиторий GitHub для обновлений ещё не указан.' WARN
            Say 'Впишите строку вида username/repo в файл UPDATE-REPO.txt (или соберите релиз командой tools\build-release.ps1 -Repo username/repo).'
        }
        return
    }
    $localVer=[version]$script:AppVersion
    if($script:State -and ($script:State.PSObject.Properties.Name -contains 'AppVersion') -and $script:State.AppVersion -cmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}$'){
        $stVer=[version]$script:State.AppVersion
        if($stVer -gt $localVer){$localVer=$stVer}
    }
    Say "Проверяю обновления NetFix в github.com/$repo (текущая версия: $localVer)..."
    $rel=Get-NetFixLatestRelease $repo $localVer
    if(-not $rel){
        Say "В репозитории github.com/$repo пока нет опубликованных релизов."
        return
    }
    if($rel.UpToDate -or $rel.Version -le $localVer){
        Say "Установлена актуальная версия $localVer (последний релиз на GitHub: $($rel.Version))." OK
        return
    }
    Say "Доступна новая версия NetFix: $($rel.Version) (тег $($rel.Tag), установлена $localVer)!" WARN
    if($rel.Notes){Write-Host ("  Изменения: "+$rel.Notes)}
    if($rel.PreferArchive){
        Say 'Ресурс release-assets.githubusercontent.com недоступен напрямую — обновление будет скачано через архив тега (codeload.github.com) с проверкой SHA256SUMS.txt через GitHub API.'
    }elseif($rel.Bytes -gt 0){
        Write-Host ("  Архив    : $($rel.Asset) (~$([Math]::Round($rel.Bytes/1MB,2)) МБ)")
    }
    if($CheckOnly){
        Say 'Запустите UPDATE.bat (или START.bat → 5 / OPTIONS.bat → 6) для обновления в 1 клик.'
        return
    }
    $hasActive=($null -ne $script:State -and $script:State.Phase -eq 'Active')
    $prompt=if($hasActive){"Скачать и установить NetFix $($rel.Version)? Профиль, списки, autohostlist и DNS сохранятся."}else{"Скачать и проверить архив NetFix $($rel.Version)?"}
    if(-not (Ask $prompt)){Say 'Обновление отменено.';return}
    $updRoot=Join-Path $script:Root 'updates'
    Assert-PlainPath $updRoot
    [void][IO.Directory]::CreateDirectory($updRoot)
    [void](Test-NetFixProtectedDir $updRoot)
    $zipPath=Join-Path $updRoot $rel.Asset
    $stageDir=Join-Path $updRoot ('staging-'+[guid]::NewGuid().ToString('N'))
    try{
        $useArchive=[bool]$rel.PreferArchive
        if(-not $useArchive -and $rel.Url -and $rel.SHA){
            Say "Скачиваю $($rel.Asset)..."
            try{
                $dl=Invoke-GitHubDownload ([uri]$rel.Url) -DestPath $zipPath -MaxRedirects 5 -MaxBytes 67108864 -ExactBytes $rel.Bytes -TimeoutSec 30
                if($dl.StatusCode -ne 200){throw "Не удалось скачать архив (HTTP $($dl.StatusCode))."}
            }catch{
                if([IO.File]::Exists($zipPath)){try{[IO.File]::Delete($zipPath)}catch{}}
                Say "Загрузка архива релиза не удалась ($($_.Exception.Message)). Пробую архив тега через codeload.github.com..." WARN
                $useArchive=$true
            }
            if(-not $useArchive){
                Check-File $zipPath $rel.SHA
                Say 'SHA-256 архива подтверждён. Распаковываю и проверяю целостность всех файлов...' OK
            }
        }else{
            $useArchive=$true
        }
        if($useArchive){
            Say "Скачиваю архив тега $($rel.Tag) с codeload.github.com..."
            $dl=Invoke-GitHubDownload ([uri]$rel.ArchiveUrl) -DestPath $zipPath -MaxRedirects 5 -MaxBytes 67108864 -ExactBytes 0 -TimeoutSec 40
            if($dl.StatusCode -ne 200){throw "Не удалось скачать архив тега (HTTP $($dl.StatusCode))."}
            Say 'Распаковываю архив тега и сверяю SHA256SUMS.txt через GitHub API...'
            Expand-VerifiedZip $zipPath $stageDir
            $packRoot=Stage-VerifiedTagArchive $stageDir $repo $rel.Tag $rel.Version $rel.SumsSHA
            Say 'Архив тега, контрольные суммы SHA256SUMS.txt (через GitHub API), подпись драйвера и самопроверка нового NetFix.ps1 пройдены.' OK
        }else{
            Expand-VerifiedZip $zipPath $stageDir
            $packRoot=Test-ExtractedReleaseDir $stageDir
            Say 'Все контрольные суммы (SHA256SUMS.txt), подпись драйвера и самопроверка нового NetFix.ps1 пройдены.' OK
        }
        if($hasActive){
            $script:PendingUpdateExec=[pscustomobject]@{
                Script=(Join-Path $packRoot 'scripts\NetFix.ps1')
                StageDir=$stageDir
                ZipPath=$zipPath
                SyncBase=$script:Base
            }
            return
        }
        $readyDir=Join-Path $updRoot ("NetFix-FriendPack-$($rel.Version)")
        if([IO.Directory]::Exists($readyDir)){Remove-Item -LiteralPath $readyDir -Recurse -Force}
        [IO.Directory]::Move($packRoot,$readyDir)
        if([IO.Directory]::Exists($stageDir)){Remove-Item -LiteralPath $stageDir -Recurse -Force}
        if([IO.File]::Exists($zipPath)){[IO.File]::Delete($zipPath)}
        Say "Новая версия проверена и распакована в: $readyDir" OK
        Say 'Так как служба сейчас не установлена, запустите INSTALL.bat из этой папки.'
    }catch{
        if([IO.Directory]::Exists($stageDir)){try{Remove-Item -LiteralPath $stageDir -Recurse -Force}catch{}}
        if([IO.File]::Exists($zipPath)){try{[IO.File]::Delete($zipPath)}catch{}}
        throw
    }
}

function Get-UpstreamReleaseDescriptor($Metadata){
    $tag=[string]$Metadata.tag_name
    if($tag -notmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}$' -or $Metadata.draft -ne $false -or $Metadata.prerelease -ne $false -or $Metadata.immutable -ne $true){throw 'Пропущен неопубликованный, изменяемый или нестандартный релиз.'}
    $file="zapret-discord-youtube-$tag.zip"
    $url="https://github.com/Flowseal/zapret-discord-youtube/releases/download/$tag/$file"
    $a=@($Metadata.assets|Where-Object {$_.name -ceq $file -and $_.browser_download_url -ceq $url})
    if($a.Count -ne 1 -or $a[0].digest -cnotmatch '^sha256:[0-9a-f]{64}$' -or [int64]$a[0].size -le 0 -or [int64]$a[0].size -gt 33554432){throw 'Не найден единственный подходящий ZIP с SHA-256 и допустимым размером.'}
    return [pscustomobject]@{Version=[version]$tag;Url=$url;SHA=$a[0].digest.Substring(7);Bytes=[int64]$a[0].size;Name=$file}
}
function Get-UpstreamCandidate {
    $baseVersion=[Version]'2.0.0'
    $part=$null
    try{
        $apiResp=Invoke-GitHubDownload ([uri]'https://api.github.com/repos/Flowseal/zapret-discord-youtube/releases/latest') -MaxRedirects 0 -MaxBytes 1048576 -TimeoutSec 12 -Accept 'application/vnd.github+json'
        if($apiResp.StatusCode -ne 200){throw "GitHub API вернул HTTP $($apiResp.StatusCode) для Flowseal/zapret-discord-youtube."}
        $meta=$apiResp.Text | ConvertFrom-Json -ErrorAction Stop
        $d=Get-UpstreamReleaseDescriptor $meta
        if($d.Version -le $baseVersion){Say ("Upstream "+$d.Version+"; новее базы $baseVersion нет.");return}
        $dir=Join-Path $script:Root 'update-candidates';Assert-PlainPath $dir
        [void][IO.Directory]::CreateDirectory($dir)
        $dest=Join-Path $dir $d.Name;Assert-PlainPath $dest
        if([IO.File]::Exists($dest)){Check-File $dest $d.SHA;Say ('Кандидат уже загружен: '+$dest);return}
        $part=Join-Path $dir ([guid]::NewGuid().ToString('N')+'.part')
        try{
            $dl=Invoke-GitHubDownload ([uri]$d.Url) -DestPath $part -MaxRedirects 4 -MaxBytes 33554432 -ExactBytes $d.Bytes -TimeoutSec 30
        }catch{
            $errMsg=$_.Exception.Message
            if($errMsg -match 'release-assets\.githubusercontent\.com|objects\.githubusercontent\.com'){
                throw "$errMsg Оригинальный архив Flowseal загружается с release-assets.githubusercontent.com; если хост недоступен напрямую, включите VPN/прокси или скачайте релиз вручную с GitHub."
            }
            throw
        }
        if($dl.StatusCode -ne 200){throw "Не удалось получить ZIP (HTTP $($dl.StatusCode))."}
        Check-File $part $d.SHA
        [IO.File]::Move($part,$dest);$part=$null
        Say ("Проверен и сохранён официальный ZIP: "+$dest+". Его совместимость с NetFix пока не проверена. Запущенная версия не менялась.") OK
    }finally{
        if($part -and [IO.File]::Exists($part)){[IO.File]::Delete($part)}
    }
}

function Repair-PendingProfile {
    if(-not $script:State -or $script:State.Phase -ne 'Switching'){return}
    $name=$script:State.Profile;$pending=$script:State.Pending
    $prevAhl=Get-StateAutoHostlist $script:State
    if($name -notin $script:Profiles -or $pending -notin $script:Profiles){throw 'Запись о профилях повреждена.'}
    if(-not (Assert-Owned)){throw 'Собственная служба не найдена. Используйте UNDO.'}
    $f=Join-Path $script:RunDir 'active.conf'
    $current=File-Hash $f
    if($current -notin @($script:Files['profiles\'+$name+'.conf'],$script:Files['profiles\'+$pending+'.conf'])){throw 'Активная конфигурация изменена извне, автоматической замены не будет.'}
    Set-SvcMode $script:Svc 'demand'; Stop-One $script:Svc; Set-ActiveProfile $name $prevAhl; Set-OwnImage; Start-OwnSafely auto
    $script:State.Pending='';$script:State | Add-Member -NotePropertyName PendingAutoHostlist -NotePropertyValue $null -Force;$script:State.Phase='Active';Save-State
    Say ("Незавершённая проба отменена. Снова включён "+$name+".") OK
}

function Get-SampleSummary([int[]]$Values){
    if(-not $Values -or $Values.Count -ne 3){throw 'Нужны три времени.'}
    return [int](@($Values|Sort-Object)[1])
}
function Compare-NetFixTiming([int]$Baseline,[int]$Trial){
    if($Baseline -lt 0 -or $Trial -lt 0){return 'unmeasured'}
    if($Trial -gt $Baseline*1.35 -and $Trial-$Baseline -gt 300){return 'slower'}
    if($Baseline -gt $Trial*1.35 -and $Baseline-$Trial -gt 300){return 'faster'}
    return 'similar'
}
function Get-TrialTimings([uri]$Goal){
    $result=@{}
    foreach($item in @(@('Target',$Goal),@('Control',[uri]'https://example.com/'))){
        $samples=@()
        for($i=0;$i -lt 3;$i++){
            $sw=[Diagnostics.Stopwatch]::StartNew()
            $r=Invoke-WebProbe $item[1];$sw.Stop()
            if(-not $r.Ok){Say ("HTTP "+$item[0]+" : "+$r.Note+"; причину блокировки это не устанавливает.") WARN;break}
            $samples += [int]$sw.ElapsedMilliseconds
        }
        $result[$item[0]]=if($samples.Count -eq 3){Get-SampleSummary $samples}else{-1}
    }
    return $result
}
function Select-TrialGoal {
    Write-Host 'Цель: 1 Steam Workshop, 2 Discord, 3 Spotify, 4 YouTube. Enter: без HTTP-замеров, проверка человеком.'
    $x=Read-Host 'Номер'
    switch($x){
        '1'{return Get-WorkshopUri (Read-Host 'ID публичного предмета либо Enter')}
        '2'{return [uri]'https://discord.com/'}
        '3'{return [uri]'https://open.spotify.com/'}
        '4'{return [uri]'https://www.youtube.com/'}
        ''{return $null}
        default{throw 'Неизвестный номер цели.'}
    }
}
function Start-ProfileTrial {
    if(-not $script:TrialGoal){return $null}
    Say 'Будет два коротких замера до/после: по три HTTPS-ответа от цели и example.com, без cookies/прокси. Время включает DNS/TLS/заголовки, но не полный рендер, звук или видео.'
    if(-not (Ask 'Провести этот замер перед сменой и после?')){return $null}
    $pre=Get-TrialTimings $script:TrialGoal
    Say ("До: цель "+$pre.Target+" мс, контроль "+$pre.Control+" мс. -1 значит нет успешной серии.")
    return $pre
}
function Confirm-ProfileTrial($Before){
    if($Before){
        $post=Get-TrialTimings $script:TrialGoal
        Say ("После: цель "+$post.Target+" мс, контроль "+$post.Control+" мс.")
        if(($Before.Control -ge 0 -and $post.Control -lt 0) -or ($Before.Target -ge 0 -and $post.Target -lt 0)){Say 'Ранее отвечавший контроль или целевой URL перестал отвечать. Отмена.' WARN;return $false}
        if((Compare-NetFixTiming $Before.Control $post.Control) -eq 'slower' -or (Compare-NetFixTiming $Before.Target $post.Target) -eq 'slower'){Say 'Медиана стала хуже более чем на 35% и 300 мс. Это шумный сетевой замер, поэтому не оставляем изменение автоматически.' WARN;return $false}
    }
    Say 'Steam: та же публичная карточка и изображения. Discord: загрузка чата и реальный звонок. Spotify: старт и продолжение трека. YouTube: старт видео и перемотка. Проверяйте свою цель там же, где возникла проблема.'
    return (Ask 'Проблемная операция реально заработала лучше, прежний рабочий ресурс не пострадал и профиль нужно оставить?')
}


function Assert-ScriptMatchesInstalledVersion([string]$ActionLabel){
    if(-not $script:State -or $script:State.Phase -ne 'Active'){return}
    if(($script:State.PSObject.Properties.Name -contains 'AppVersion') -and $script:State.AppVersion -cmatch '^\d{1,4}\.\d{1,4}\.\d{1,4}$'){
        $installedVer=[version]$script:State.AppVersion
        $scriptVer=[version]$script:AppVersion
        if($scriptVer -ne $installedVer){
            throw "Запущен $ActionLabel от версии $script:AppVersion, но на ПК установлена версия $installedVer. Запустите скрипт из $script:Root (или обновите установку через INSTALL.bat более новой версии)."
        }
    }
}
function Get-DiscordUdpTemplates {
    $preferred=[ordered]@{
        'bin\quic_initial_steamcommunity_com.bin' = 'Steam Community (по умолчанию)'
        'bin\quic_initial_rutube_ru.bin'          = 'Rutube'
        'bin\quic_initial_www_google_com_2.bin'   = 'Google #2'
        'bin\quic_initial_www_google_com.bin'     = 'Google'
        'bin\quic_initial_www_google_com_3.bin'   = 'Google #3'
        'bin\stun.bin'                            = 'STUN'
        'bin\stun2.bin'                           = 'STUN #2'
    }
    $extraLabels=@{
        'bin\quic_initial_steam_chat_com.bin'  = 'Steam Chat'
        'bin\quic_initial_steamstatic_com.bin' = 'Steam Static'
        'bin\quic_initial_4pda_to.bin'         = '4PDA'
        'bin\quic_initial_5ka_ru.bin'          = '5ka'
        'bin\quic_initial_lemana_pro.bin'      = 'Lemana Pro'
        'bin\quic_initial_tencent_com.bin'     = 'Tencent'
    }
    $list=[Collections.Generic.List[object]]::new()
    foreach($k in $preferred.Keys){
        if($script:Files.Contains($k)){
            $list.Add([pscustomobject]@{Key=$k;Label=$preferred[$k]})
        }
    }
    $rest=@($script:Files.Keys | Where-Object { ($_ -like 'bin\quic_initial_*.bin' -or $_ -like 'bin\stun*.bin') -and -not $preferred.Contains($_) } | Sort-Object)
    foreach($k in $rest){
        $lbl=if($extraLabels.ContainsKey($k)){$extraLabels[$k]}else{[IO.Path]::GetFileNameWithoutExtension($k)}
        $list.Add([pscustomobject]@{Key=$k;Label=$lbl})
    }
    return $list.ToArray()
}
function Get-ActiveDiscordUdpTemplate {
    if(-not $script:RunDir){return $null}
    $activePath=Join-Path $script:RunDir 'bin\ACTIVE_DISCORD_UDP.bin'
    if(-not [IO.File]::Exists($activePath)){return $null}
    $curHash=(File-Hash $activePath).ToLowerInvariant()
    foreach($tpl in (Get-DiscordUdpTemplates)){
        if($script:Files[$tpl.Key] -eq $curHash){return $tpl}
    }
    return $null
}
function Set-DiscordUdpTemplate {
    if(-not $script:State -or $script:State.Phase -ne 'Active'){throw 'Нет активной установки.'}
    Verify-Own
    $templates=@(Get-DiscordUdpTemplates)
    if(-not $templates.Count){throw 'Не найдены встроенные шаблоны голоса Discord.'}
    $curTpl=Get-ActiveDiscordUdpTemplate
    $activePath=Join-Path $script:RunDir 'bin\ACTIVE_DISCORD_UDP.bin'
    $curHash=if([IO.File]::Exists($activePath)){(File-Hash $activePath).ToLowerInvariant()}else{''}
    $prevLabel=if($curTpl){$curTpl.Label}else{'пользовательский/не распознан'}
    Write-Host ''
    Say 'Выберите шаблон фейкового UDP-пакета для голоса Discord (ACTIVE_DISCORD_UDP.bin):'
    for($i=0;$i -lt $templates.Count;$i++){
        $mark=if($curTpl -and $templates[$i].Key -eq $curTpl.Key){' [активен]'}else{''}
        Write-Host ("{0}. {1}{2}" -f ($i+1),$templates[$i].Label,$mark)
    }
    $sel=Read-Host 'Номер шаблона (Enter = отмена)'
    if(-not $sel){return}
    $idx=0
    if(-not [int]::TryParse($sel,[ref]$idx) -or $idx -lt 1 -or $idx -gt $templates.Count){throw 'Неверный номер шаблона.'}
    $chosen=$templates[$idx-1]
    $targetHash=$script:Files[$chosen.Key]
    if($curHash -eq $targetHash){Say 'Этот шаблон голоса Discord уже активен.';return}
    $srcPath=Join-Path $script:RunDir $chosen.Key
    Check-File $srcPath $targetHash
    if(-not (Ask "Применить шаблон голоса Discord '$($chosen.Label)' и перезапустить службу?")){return}
    $prevBytes=[IO.File]::ReadAllBytes($activePath)
    $switched=$false
    try{
        Stop-One $script:Svc
        [IO.File]::Copy($srcPath,$activePath,$true)
        Check-File $activePath $targetHash
        $switched=$true
        Start-One $script:Svc
        Verify-Own
    }catch{
        $why=$_.Exception.Message
        if($switched){
            try{
                Stop-One $script:Svc
                [IO.File]::WriteAllBytes($activePath,$prevBytes)
                Start-One $script:Svc
                Verify-Own
            }catch{
                throw "Ошибка при откате шаблона Discord: $($_.Exception.Message). Исходная причина: $why"
            }
        }
        throw "Не удалось применить шаблон голоса Discord '$($chosen.Label)'. Возвращён прежний ($prevLabel). Причина: $why"
    }
    if(Ask "Проверьте голосовой канал в Discord (зелёный пинг, нет «Нет маршрута»). Оставить шаблон '$($chosen.Label)'?"){
        Say "Шаблон голоса Discord сохранён: $($chosen.Label)." OK
    }else{
        Stop-One $script:Svc
        [IO.File]::WriteAllBytes($activePath,$prevBytes)
        Start-One $script:Svc
        Verify-Own
        Say "Шаблон не принят. Возвращён прежний: $prevLabel." WARN
    }
}
function Show-Options {
    if(-not $script:State -or $script:State.Phase -ne 'Active'){throw 'Нет активной установки. Незавершённую операцию сначала отмените через UNDO.'}
    Assert-ScriptMatchesInstalledVersion 'OPTIONS.bat'
    $ahlOn=Get-StateAutoHostlist $script:State
    $ahlCnt=@(Get-AutoHostlistDomains).Count
    $ahlLabel=if($ahlOn){'ВКЛ'}else{'ВЫКЛ'}
    $discTpl=Get-ActiveDiscordUdpTemplate
    $discLabel=if($discTpl){$discTpl.Label}else{'не распознан'}
    $updOn=($script:State.PSObject.Properties.Name -contains 'AutoStage') -and [bool]$script:State.AutoStage
    $updLabel=if($updOn){'ВКЛ'}else{'ВЫКЛ'}
    $repoLabel=Get-UpdateRepo
    if(-not $repoLabel){$repoLabel='не задан (UPDATE-REPO.txt)'}
    $browsers=@($script:State.Policies | ForEach-Object {
        $bm=if(($_.PSObject.Properties.Name -contains 'Mode') -and $_.Mode -eq 'automatic'){'мягкий'}else{'строгий'}
        "$($_.Browser) ($bm)"
    })
    $browsersLabel=if($browsers.Count){$browsers -join ', '}else{'не настроен'}
    $prevLabel=if(($script:State.PSObject.Properties.Name -contains 'PreviousProfile') -and $script:State.PreviousProfile -and $script:State.PreviousProfile -ne $script:State.Profile){" (предыдущий: $($script:State.PreviousProfile))"}else{''}
    Write-Host ''
    Say "Текущее состояние (NetFix v$script:AppVersion):"
    Write-Host "  Профиль обхода : $($script:State.Profile)$prevLabel"
    Write-Host "  Автопоиск ТСПУ : $ahlLabel (найдено сайтов: $ahlCnt)"
    Write-Host "  Голос Discord  : $discLabel"
    Write-Host "  DNS браузеров  : $browsersLabel"
    Write-Host "  Обновления     : $updLabel | GitHub: $repoLabel"
    Write-Host ''
    Write-Host '--- Обход блокировок ---'
    Write-Host '1. Сменить профиль обхода (если нужный сайт не открывается — пробный запуск с откатом)'
    Write-Host '8. Вернуть предыдущий профиль (быстрый откат на прошлый вариант)'
    Write-Host "9. Автопоиск заблокированных сайтов [сейчас: $ahlLabel] (сам добавляет домены при блокировке ТСПУ)"
    Write-Host '10. Списки сайтов: посмотреть/очистить автосписок, добавить сайт в обход или в исключения'
    Write-Host "12. Шаблон голоса Discord UDP [сейчас: $discLabel] (при «Нет маршрута» / «Подключение RTC»)"
    Write-Host ''
    Write-Host '--- Защищённый DNS в браузерах (если провайдер блокирует сайты по DNS) ---'
    Write-Host '2. Включить защищённый DNS (DoH) в Google Chrome (мягкий или строгий режим)'
    Write-Host '3. Включить защищённый DNS (DoH) в Mozilla Firefox (мягкий или строгий режим)'
    Write-Host '4. Отключить настройки DNS браузеров от NetFix (вернуть обычный DNS в Chrome/Firefox)'
    Write-Host ''
    Write-Host '--- Диагностика и обновления ---'
    Write-Host '5. Проверить Мастерскую Steam или DNS любого сайта'
    Write-Host '6. Проверить и установить обновление NetFix с GitHub (в 1 клик, с проверкой SHA-256 и откатом)'
    Write-Host "7. Автопроверка обновлений раз в сутки [сейчас: $updLabel] (только уведомляет, сама не ставит)"
    Write-Host '11. Скачать оригинальную базу Zapret (Flowseal) в отдельную папку (текущую версию не трогает)'
    Write-Host ''
    $pick=Read-Host 'Введите номер пункта (или Enter для выхода)'
    switch($pick){
        '1'{for($i=0;$i -lt $script:Profiles.Count;$i++){$mark=if($script:Profiles[$i] -eq $script:State.Profile){' [активен]'}else{''};Write-Host ("{0}. {1}{2}" -f ($i+1),$script:Profiles[$i],$mark)}
            $sel=Read-Host 'Номер профиля (Enter = отмена)';if(-not $sel){return}
            $idx=0;if(-not [int]::TryParse($sel,[ref]$idx) -or $idx -lt 1 -or $idx -gt $script:Profiles.Count){throw 'Неверный номер.'}
            $chosen=$script:Profiles[$idx-1]
            if(-not (Test-TcpTimestampsEnabled) -and (Get-ProfileText $chosen) -match 'tcp_ts='){
                Say "В Windows не подтверждены RFC 1323 TCP Timestamps; профиль $chosen использует tcp_ts и может не работать. Рекомендуемые профили без tcp_ts: ALT2, General, ALT4, ALT6, ALT7, ALT8, ALT14, FAKE-TLS-AUTO* (без tcp_ts). Пробный запуск можно продолжить." WARN
            }
            if(Ask 'Сменить профиль своей службы?'){$script:TrialGoal=Select-TrialGoal;Switch-Profile $chosen}}
        '2'{Set-NetFixBrowser 'Chrome'}
        '3'{Set-NetFixBrowser 'Firefox'}
        '4'{if(Ask 'Отменить DNS-политики, созданные NetFix?'){Undo-Policies; Say 'Готово. Перезапустите браузеры.'}}
        '5'{Show-SiteDiagnostics}
        '6'{Invoke-NetFixUpdate}
        '7'{$on=-not $updOn; $script:State|Add-Member -NotePropertyName AutoStage -NotePropertyValue $on -Force;Save-State;Say ('Автопроверка обновлений раз в сутки: '+(if($on){'ВКЛ'}else{'ВЫКЛ'}))}
        '8'{if($script:State.PreviousProfile -and $script:State.PreviousProfile -ne $script:State.Profile){Switch-Profile $script:State.PreviousProfile -Revert}else{Say 'Отдельного предыдущего профиля ещё нет.'}}
        '9'{$target=-not $ahlOn;$prompt=if($target){'Включить автопоиск заблокированных сайтов (autohostlist) и перезапустить службу?'}else{'Выключить автопоиск заблокированных сайтов (autohostlist) и перезапустить службу?'};if(Ask $prompt){Set-AutoHostlist $target}}
        '10'{Manage-AutoHostlist}
        '11'{Get-UpstreamCandidate}
        '12'{Set-DiscordUdpTemplate}
        ''{return}
        default{throw 'Неверный пункт меню.'}
    }
}
function Invoke-NetFixEntry {
    Say "NetFix FriendPack v$script:AppVersion / база Zapret Flowseal 2.0.0. Статус службы и работа нужного сайта оцениваются отдельно."
    if($Action -eq 'Verify'){Test-Extracted; Test-Source; return 0}
    Test-System
    if($Action -eq 'Check'){
        Read-State
        if(-not $script:State -or $script:State.Phase -eq 'Restored'){
            Say 'Активная установка 2.1 не найдена. Это не результат проверки сайтов.' WARN
        }elseif($script:State.Phase -eq 'Active'){
            Assert-ScriptMatchesInstalledVersion 'CHECK.bat'
            Test-Engine; Verify-Own
            Check-File (Join-Path $script:RunDir 'active.conf') $script:Files['profiles\'+$script:State.Profile+'.conf']
            if((Read-Svc $script:Svc).Image -ceq (Get-OwnImage)){
                $argsPath=Get-ActiveArgsPath
                if(-not [IO.File]::Exists($argsPath) -or [IO.File]::ReadAllText($argsPath,$script:Utf8) -cne (Get-ProfileArgs $script:State.Profile (Get-StateAutoHostlist $script:State))){throw 'Файл active.args не совпадает с активным профилем.'}
            }
            $ahlState=if(Get-StateAutoHostlist $script:State){'ВКЛ'}else{'ВЫКЛ'}
            $ahlCnt=@(Get-AutoHostlistDomains).Count
            Say ("Служба работает; профиль: "+$script:State.Profile+"; autohostlist: "+$ahlState+" (доменов: "+$ahlCnt+")") OK
            $wd=Get-WinDivertInfo
            if($wd){
                $expectedWd=Join-Path $script:RunDir 'bin\WinDivert64.sys'
                if($wd.FilePath -ieq $expectedWd){
                    Say "Драйвер WinDivert: $($wd.Status) (актуальный путь: $($wd.FilePath))" OK
                }elseif(Test-OwnedWinDivertPath $wd.FilePath){
                    Say "Драйвер WinDivert: $($wd.Status), путь $($wd.FilePath) (хэш совместим; обновится при перезапуске/обновлении или перезагрузке)" WARN
                }else{
                    Say "Драйвер WinDivert: $($wd.Status), внешний путь $($wd.FilePath)" WARN
                }
            }
        }else{throw "Незавершённая операция ($($script:State.Phase)). Используйте UNDO."}
        if($Offline){Say 'Внешних запросов не было.';return 0}
        if(Ask 'Провести отдельную диагностику Steam Workshop / домена?'){Show-SiteDiagnostics}
        if(Ask 'Проверить HTTPS-ответы Steam Community, Discord, Spotify, YouTube, DeviantArt, Reddit, X и example.com напрямую, без прокси?'){
            $n=Check-Web;if($n -ne 0){return 3}
        };return 0
    }
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
    try{$elevated=[Security.Principal.WindowsPrincipal]::new($identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)}finally{$identity.Dispose()}
    if(-not $elevated){
        if($ElevatedWindow){throw 'Права администратора не предоставлены. Никаких изменений.'}
        $exe=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $arguments='-NoLogo -NoProfile -ExecutionPolicy Bypass -File "'+$PSCommandPath+'" -Action '+$Action+' -ElevatedWindow'
        if($Offline){$arguments+=' -Offline'}
        try{$child=Start-Process -FilePath $exe -ArgumentList $arguments -Verb RunAs -PassThru -Wait -WindowStyle Normal;$script:DelegatedToElevated=$true;return $child.ExitCode} catch{throw 'Отменён или недоступен запрос Windows на повышение прав; система не изменена.'}
    }
    if($Action -in @('Install','ApplyUpdate')){ Test-Extracted; Assert-PlainPath $script:Base }
    Assert-PlainPath $script:Root
    foreach($d in @($script:Root,(Join-Path $script:Root 'runs'),$script:EngineRoot,(Join-Path $script:EngineRoot 'runs'))|Select-Object -Unique){if([IO.Directory]::Exists($d)){[void](Test-NetFixProtectedDir $d)}}
    $gate=[Threading.Mutex]::new($false,'Global\NetFixFriendPack2_Configuration')
    $held=$false
    try{
        try{$held=$gate.WaitOne(0)}catch [Threading.AbandonedMutexException]{$held=$true}
        if(-not $held){throw 'Сейчас уже выполняется операция NetFix. Дождитесь окончания.'}
        Read-State
        if($script:State -and $script:RunDir -and [IO.Directory]::Exists($script:RunDir)){
            $logPath=Join-Path $script:RunDir 'netfix.log'
            Assert-PlainPath $logPath
            $script:LogFile=$logPath
        }
        if($Action -in @('Options','Update') -and $script:State -and $script:State.Phase -in @('Prepared','Installing','TrialInstall','CommittingInstall','Restoring')){Restore-NetFix;Say 'Незавершённая первая проба отменена.' WARN;return 0}
        if($Action -in @('Install','Options','Update') -and $script:State -and $script:State.Phase -eq 'Switching'){Repair-PendingProfile;return 0}
        if($Action -in @('Install','Options','Update') -and $script:State -and $script:State.Phase -eq 'Updating'){Repair-PendingUpdate;return 0}
        switch($Action){
            'Install'{Install-NetFix}
            'Options'{Show-Options}
            'Undo'{Restore-NetFix}
            'Update'{if($Offline){throw 'Обновление в автономном режиме (-Offline) невозможно.'};Invoke-NetFixUpdate}
            'ApplyUpdate'{Apply-NetFixUpdate}
        }
        if(-not $Offline -and -not $script:PendingUpdateExec -and $Action -in @('Install','Options') -and $script:State -and $script:State.Phase -eq 'Active' -and $script:State.AutoStage){
            $today=(Get-Date).ToUniversalTime().ToString('yyyy-MM-dd')
            if($script:State.StageDay -ne $today){
                try{
                    if(Get-UpdateRepo){Invoke-NetFixUpdate -CheckOnly}else{Get-UpstreamCandidate}
                    $script:State|Add-Member -NotePropertyName StageDay -NotePropertyValue $today -Force
                    Save-State
                }catch{
                    Say ('Проверка обновлений не удалась. Рабочая версия не менялась. '+$_.Exception.Message) WARN
                }
            }
        }
    }finally{if($held){$gate.ReleaseMutex();$held=$false};$gate.Dispose()}
    if($script:PendingUpdateExec){
        $exec=$script:PendingUpdateExec;$script:PendingUpdateExec=$null
        $psExe=Join-Path ([Environment]::SystemDirectory) 'WindowsPowerShell\v1.0\powershell.exe'
        $childArgs='-NoLogo -NoProfile -ExecutionPolicy Bypass -File "'+($exec.Script -replace '"','\"')+'" -Action ApplyUpdate'
        if($exec.SyncBase){$childArgs+=' -SyncBase "'+($exec.SyncBase.TrimEnd('\') -replace '"','\"')+'"'}
        try{
            $p=Start-Process -FilePath $psExe -ArgumentList $childArgs -NoNewWindow -PassThru -Wait
            if($p.ExitCode -ne 0){throw "Применение обновления завершилось с кодом $($p.ExitCode)."}
        }finally{
            if($exec.StageDir -and [IO.Directory]::Exists($exec.StageDir)){try{Remove-Item -LiteralPath $exec.StageDir -Recurse -Force}catch{}}
            if($exec.ZipPath -and [IO.File]::Exists($exec.ZipPath)){try{[IO.File]::Delete($exec.ZipPath)}catch{}}
        }
    }
    return 0
}
try{
    $rc=Invoke-NetFixEntry
    if($ElevatedWindow -or ($Interactive -and -not $script:DelegatedToElevated)){[void](Read-Host 'Enter для закрытия')}
    exit [int]$rc
}catch{
    Say $_.Exception.Message FAIL
    if($ElevatedWindow -or ($Interactive -and -not $script:DelegatedToElevated)){[void](Read-Host 'Enter для закрытия')}
    exit 1
}

