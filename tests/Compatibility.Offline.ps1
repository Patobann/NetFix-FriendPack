$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$src=Join-Path $root 'scripts\NetFix.Core.ps1'
$t=$null;$e=$null
$ast=[System.Management.Automation.Language.Parser]::ParseFile($src,[ref]$t,[ref]$e)
if($e.Count){throw 'AST failed'}
$names=@('Get-AvailableProfiles','Resolve-NetFixContext','Get-DefaultProfile','Get-NetFixProfileRecommendation','Get-NetFixPrimaryInterface','Get-ProfileText','Get-ProfileArgs','Test-NetFixFileHash','Get-FileSha256','Assert-PlainPath','Assert-NetFixSafeProfile','Assert-NetFixModeChange','Assert-NetFixRestartAllowed','Get-NetFixConnectionMode','Restore-NetFix','Remove-Own','Apply-NetFixUpdate','Get-NetFixUpdateProfile','Remove-InactiveRuns','Get-StateAutoHostlist','Get-NetFixWebListsEnabled','Get-NetFixDiscordProfileHash','Test-NetFixDiscordLanAvailable','Get-NetFixLegacyDirectPair','Get-NetFixBytesHash')
$defs=$ast.FindAll({param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -in $names},$false)
if ($defs.Count -ne $names.Count){throw 'Missing functions'}
foreach($fn in $defs){Set-Item -Path ("Function:\local:"+$fn.Name) -Value $fn.Body.GetScriptBlock()}
$script:Utf8=[Text.UTF8Encoding]::new($false)
$script:NetFixDefaultFiles=@{}
foreach($line in [IO.File]::ReadAllLines($src)){
 if($line -match "^\s+'([^']+)' = '([0-9a-f]{64})'"){ $script:NetFixDefaultFiles[$Matches[1]]=$Matches[2] }
}
$ctx=[pscustomobject]@{State=$null;RunDir='';BaseDir=$root;Files=$script:NetFixDefaultFiles;IsSandbox=$true}
$avail=@(Get-AvailableProfiles -Context $ctx)
Write-Output ("Profiles="+$avail.Count)
if ($avail.Count -ne 27 -or (Get-DefaultProfile -Context $ctx) -ne 'VPN-Safe'){throw 'default'}
foreach ($name in $avail) {
 $compiled=Get-ProfileArgs -Name $name -Context $ctx
 if(!$compiled){throw $name}
}
$compiled=Get-ProfileArgs -Name 'VPN-Safe' -Context $ctx
if ($compiled -match 'wf-udp|filter-udp|hostlist-auto|--ipset=|list-general|wf-tcp-in' -or ($compiled -split ' --new ').Count -ne 4){throw 'scope'}
$blocked=$false
try { $null=Get-ProfileArgs -Name 'VPN-Safe' -AutoHostlist $true -Context $ctx }catch{ $blocked=$_.Exception.Message.Contains('VPN-Safe') }
if (!$blocked){throw 'learning'}
$blocked=$false
try { $null=Get-ProfileArgs -Name 'Discord-LAN' -AutoHostlist $true -Context $ctx }catch{ $blocked=$_.Exception.Message.Contains('Discord-LAN') }
if (!$blocked){throw 'learning Discord-LAN'}
$script:NetFixDefaultFiles['lists\managed-direct.txt']='0'*64
$blocked=$false
try { $null=Get-ProfileArgs -Name 'VPN-Safe' -Context $ctx }catch{ $blocked=$_.Exception.Message.Contains('managed-direct.txt') }
if(!$blocked){throw 'integrity'}
function Get-Process { if ($script:game) {return [pscustomobject]@{ProcessName='PioneerGame'}} }
function Get-NetFixConnectionMode {return $script:mode}
function Test-NetFixDiscordLanAvailable {return $script:wired}
$ctx.IsSandbox=$false
$transitions=0
foreach($script:game in @($true,$false)){
 foreach($script:wired in @($true,$false)){
  foreach($script:mode in @('TUN','PROXY','TUN+PROXY','CONFLICT','UNKNOWN','NO_KNOWN_TUN')){
   foreach($target in @('VPN-Safe','ALT2','Discord-LAN')){
    $allowed=$true
    try { Assert-NetFixModeChange $ctx $target }catch{$allowed=$false}
    $expected=(!$game -and ($target -eq 'VPN-Safe' -or ($target -eq 'Discord-LAN' -and $wired) -or ($target -eq 'ALT2' -and $mode -eq 'NO_KNOWN_TUN')))
    if($allowed -ne $expected){throw "mode=$mode target=$target wired=$wired"}
    $transitions++
   }
  }
 }
}
Write-Output "OK 27 profiles, default, learning, integrity, $transitions transitions"

function Assert-Owned {param($Context)
 if($script:fault -eq 'foreign'){throw 'foreign'}
 if ($script:gone){return $null}
 return [pscustomobject]@{DependentCount=[int]($script:fault -eq 'dependencies');Mode='auto';Image='mock-image'}
}
function Save-State {param($Context)
 if ($script:fault -eq 'write' -or ($script:fault -eq 'final' -and $Context.State.Phase -eq 'Restored')) { throw 'write error' }
}
function Undo-Policies { param($Context) $script:actions+='policy' }
function Set-SvcMode {param($Context,$Mode,$Name)
 if($Mode -ne 'demand'){throw 'wrong mode'}
 if ($script:fault -eq 'mode'){throw 'mode'}
 $script:actions+='manual'
}
function Stop-One {param($Context,$Name) $script:actions+='stop'}
function Wait-Svc {param($Context,$Name,$Status) if(!$script:gone){throw 'delete failed'}}
function Reset-OwnedWinDivert {param($Context)}
function Say {}
$runner=[pscustomobject]@{}
$runner|Add-Member -MemberType ScriptMethod -Name DeleteService -Value {param($name) $script:gone=$true; $script:actions+='delete'}
foreach($script:fault in @('foreign','dependencies','write','mode','final','ok')){
 $script:actions=@();$script:gone=$false
 $ctx=[pscustomobject]@{InstallDir='test';State=[pscustomobject]@{Phase='Updating';Pending='x';LegacyTouched=$false};ServiceRunner=$runner;ServiceName='test'}
 $failed=$false
 try {Restore-NetFix -Context $ctx}catch{$failed=$true}
 if ($failed -ne ($fault -ne 'ok')){throw "wrong result $fault"}
 if($fault -in @('foreign','dependencies','write') -and ($actions.Count -or $ctx.State.Phase -ne 'Updating')){throw 'side effects'}
 if($fault -eq 'mode' -and ($actions -contains 'stop' -or $gone)){throw 'mode failure'}
 if($fault -eq 'final' -and $ctx.State.Phase -ne 'Restoring'){throw 'retry unavailable'}
 if($fault -eq 'ok' -and ($actions -join ',') -ne 'policy,manual,stop,delete'){throw 'order'}
}
Write-Output 'OK 6 simulated rollback scenarios'

function Test-Source {}
function Verify-Own {}
function Get-OwnImage { return 'mock-image' }
function Test-Engine {}
function Assert-ActiveNetFixFiles {}
function Assert-NetFixMigratedLists { $script:listsChecked=$true }
function Use-Run {param($Id,$Context) $Context.RunDir=Join-Path $Context.EngineRoot $Id}
function Get-AvailableProfiles {return @('VPN-Safe','Discord-LAN','ALT2')}
function Copy-Engine {}
function Copy-UserCustomizations {}
function Test-Profile {param($Name,$AutoHostlist,$Context) if ($AutoHostlist -ne $script:expectedLearning -or $Name -ne $script:expectedProfile){throw 'wrong profile'}}
function Set-ActiveProfile {}
function Set-OwnImage {}
function Start-OwnSafely {param($FinalMode) $script:actions+=$FinalMode }
function Set-SvcMode {param($Mode) $script:actions+='start-'+$Mode}
function Sync-RescueFiles {}
function Remove-Item { throw 'No filesystem removal expected' }
function Ask {param($text,$ctx) $script:prompts++;return ($script:decision -gt $script:prompts)}
$script:game=$false
$script:expectedLearning=$false
$script:mode='PROXY'
$script:fault='ok'
$script:gone=$false
foreach($script:wired in @($true,$false)) {
 $script:expectedProfile=if($wired){'Discord-LAN'}else{'VPN-Safe'}
 foreach($script:decision in 1,2,3) {
 $script:prompts=0;$script:actions=@();$script:listsChecked=$false
 $ctx=[pscustomobject]@{IsSandbox=$false;BaseDir=$root;State=[pscustomobject]@{Phase='Active';Id='old';AutoHostlist=$true;Profile='ALT2';Pending=''};AppVersion='2.1.6';EngineRoot=(Join-Path $root 'nonexistent-test-only');RunDir=$root;Profiles=@();LogFile='';SyncBase=''}
 $failed=$false
 try{Apply-NetFixUpdate -Context $ctx}catch{$failed=$true; $msg=$_.Exception.Message}
 if($failed -ne ($decision -eq 2)){throw "outcome $decision $msg"}
 if($ctx.State.Phase -ne 'Active'){throw 'phase'}
    if($listsChecked -ne ($decision -ne 1)){throw 'migration list check'}
 if($decision -eq 1 -and $actions.Count){throw 'cancel before switch'}
 if($decision -eq 2 -and ($ctx.State.Profile -ne 'ALT2' -or !$ctx.State.AutoHostlist -or $actions[-1] -ne 'auto' -or $actions -notcontains 'demand')){throw "revert $msg"}
 if($decision -eq 3 -and ($ctx.State.CompatBackupId -ne 'old' -or $ctx.State.Profile -ne $expectedProfile -or $ctx.State.AutoHostlist -or $actions[-1] -ne 'start-auto')){throw 'confirm'}
}
}
Write-Output 'OK 6 migrations: cancellation, rollback, confirmation with and without LAN'

# Используем ту же ветку выбора, что и при реальном обновлении, с имитацией сети и службы.
function Get-NetFixInactiveRun { return @() }
$kept=0
foreach ($script:wired in @($true,$false)) {
 foreach ($script:mode in @('PROXY','NO_KNOWN_TUN')) {
  foreach ($old in @('VPN-Safe','Discord-LAN','ALT2','RemovedProfile')) {
   $script:expectedProfile=if ($old -eq 'VPN-Safe' -or ($old -eq 'ALT2' -and $mode -eq 'NO_KNOWN_TUN')) { $old }
                           elseif ($wired) { 'Discord-LAN' } else { 'VPN-Safe' }
   $script:expectedLearning=$expectedProfile -eq 'ALT2'
   $script:decision=3; $script:prompts=0; $script:actions=@(); $script:listsChecked=$false
   $ctx=[pscustomobject]@{IsSandbox=$false;BaseDir=$root;State=[pscustomobject]@{Phase='Active';Id='old';AutoHostlist=($old -eq 'ALT2');Profile=$old;Pending=''};AppVersion='2.2.2';EngineRoot=(Join-Path $root 'nonexistent-test-only');RunDir=$root;Profiles=@();LogFile='';SyncBase=''}
   Apply-NetFixUpdate -Context $ctx
   if($ctx.State.Profile -ne $expectedProfile -or $ctx.State.AutoHostlist -ne $expectedLearning -or
      $ctx.State.PreviousProfile -ne $old -or $ctx.State.Phase -ne 'Active' -or !$listsChecked -or $prompts -ne 2){
       throw "profile $old, mode $mode, Ethernet $wired"
   }
   $kept++
  }
 }
}
Write-Output "OK $kept update profile choices with working, incompatible and missing profiles"
