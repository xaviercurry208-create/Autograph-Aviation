# Autograph Aviation 1.1. No save files or shared runtimes are managed here.
[CmdletBinding()]
param(
 [Parameter(Mandatory=$true)][ValidateSet('Install','Uninstall')][string]$Mode,
 [string]$Runner = (Join-Path $env:USERPROFILE 'Downloads\vodka-win64')
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2
$assets=[ordered]@{
'scripts\autograph.luau' = '170D59CDC967E559BA89F78678215E7258A3F022D48BE22B7A1C95CF27D04844'
'scripts\phone_kit\apps\autograph\app.json' = 'BA3FF94DC159A892AC5A580EF2ADF101B1AF1A0B00C31C77AE29C09D3904F57C'
'scripts\phone_kit\apps\autograph\aviation.css' = '15A7FDBBF3CA948EBF967ADA7F2F09E917003385D7243CF2D94D79D94B5815C5'
'scripts\phone_kit\apps\autograph\aviation.js' = 'CC0D2BECFE6A2DB615EF21672E0234877BCD8BAA6367D7EFD8B15B1CA068DC70'
'scripts\phone_kit\apps\autograph\icon.png' = '1EE38873247D293EE39EE7A37A74A5AC29F8B4DE73ED6AD4F067B0A4EDD99ED5'
'scripts\phone_kit\apps\autograph\index.html' = '4E9A491D7D990E953E391F7BFFF4E070285213AABD899059D92AD46A52EF427A'
'scripts\phone_kit\apps\autograph\sky.svg' = '79F82A55A2C7730B0D8A6B53245ED1263370F27B97A0BB0D79E16F5FB829425D'
}
$old=@('741D3A4A0FF869D4A8E7D65D946DBF4257661CFE1D08C04957F6C9093A4CF68F','69299CF9D496E4730FAEA955130EC5862BC2E735E5E362A16AAD60F14C8722AF')
$main='scripts\autograph.luau'
$tile='scripts\phone_kit\apps\autograph'
function Get-Digest([string]$Path) {
 if (Test-Path -LiteralPath $Path -PathType Leaf) {
  $hash=[System.Security.Cryptography.SHA256]::Create()
  try{
   $stream=[IO.File]::OpenRead($Path)
   try{return [BitConverter]::ToString($hash.ComputeHash($stream)).Replace('-','')}
   finally{$stream.Dispose()}
  }finally{$hash.Dispose()}
 }
 if (Test-Path -LiteralPath $Path) { throw "Expected file at $Path" }
 return ''
}
function Get-Target([string]$Name) {
 $p=[IO.Path]::GetFullPath([IO.Path]::Combine($root,$Name))
 if (!$p.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) {throw 'Invalid destination'}
 $q=$p
 while($q.Length -gt $root.Length) {
  if([IO.File]::Exists($q) -or [IO.Directory]::Exists($q)){
   if(([IO.File]::GetAttributes($q) -band [IO.FileAttributes]::ReparsePoint) -ne 0){throw "Linked destination. Check $q"}
  }
  $q=[IO.Path]::GetDirectoryName($q)
 }
 return $p
}
function Write-VerifiedFile([string]$Path,[byte[]]$Bytes,[string]$Expected){
 $parent=[IO.Path]::GetDirectoryName($Path)
 [void][IO.Directory]::CreateDirectory($parent)
 $temp=Join-Path $parent ([guid]::NewGuid().ToString()+'.tmp')
 try {
  [IO.File]::WriteAllBytes($temp,$Bytes)
  if((Get-Digest $Path) -ne $Expected){throw "File changed during setup. Check $Path"}
  if($Expected){[IO.File]::Replace($temp,$Path,[NullString]::Value)}
  else{[IO.File]::Move($temp,$Path)}
 }finally{if(Test-Path -LiteralPath $temp -PathType Leaf){Remove-Item -LiteralPath $temp -Force}}
}
function Remove-EmptyFolder([string]$Name){
 $d=Get-Target $Name
 if([IO.Directory]::Exists($d) -and [IO.Directory]::GetFileSystemEntries($d).Length -eq 0){
   [IO.Directory]::Delete($d,$false)
 }
}
function Start-AviationSetup {
 if(!(Test-Path -LiteralPath $Runner -PathType Container)){throw 'Drag the folder that contains vise_core.dll onto the command file.'}
 $root=(Get-Item -LiteralPath $Runner).FullName.TrimEnd('\')
 $prefix=$root+'\'
 if(![IO.File]::Exists((Join-Path $root 'vise_core.dll'))){throw "No VISE installation found in $root"}
 Write-Host "Autograph Aviation 1.1  /  $Mode"
 Write-Host $root
 $install=$Mode -eq 'Install'
 $backup=Get-Target 'Autograph-Aviation-backup\previous.luau.bak'
 if($install){
  foreach($dep in @('plugins\vise-luau.asi','scripts\lib\ui_kit.luau','scripts\lib\world_nav.luau','scripts\lib\prompt_helpers.luau','scripts\lib\door_helpers.luau')){
   if(![IO.File]::Exists((Join-Path $root $dep))){throw "Install VISE with Luau and its libraries first. Missing $dep"}
  }
 }
 $files=@()
 $makeBackup=$false
 $restore=$false
 $warnings=0
 $backupHash=Get-Digest $backup
 foreach($name in $assets.Keys){
  $output=Get-Target $name
  $src=Join-Path $PSScriptRoot $name
  $have=Get-Digest $output
  $want=$assets[$name]
  if($install){
   if((Get-Digest $src) -ne $want){throw "Incomplete or changed package. Extract the entire ZIP again. See $name"}
   if($have -eq $want){continue}
   if($have){
    if($name -eq $main -and $old -contains $have){
     if($backupHash -and $backupHash -ne $have){throw "Keep your earlier backup safe. Check $backup"}
     $makeBackup=!$backupHash
    }else{throw "A different file is installed. Back it up and move it aside before continuing. $output"}
   }
  }else{
   if($name -eq $main -and $backupHash -and ($old -contains $backupHash) -and (!$have -or $have -eq $want)){
    $restore=$true
   }elseif(!$have){continue}
   elseif($have -ne $want){
    Write-Warning "Kept a different version of $output"
    $warnings++
    continue
   }
  }
  $files+=@{dest=$output;source=$src;previous=$have;hash=$want;name=$name}
 }
 if(!$install -or @($files | Where-Object {$_.name -eq $main}).Count -gt 0){
   foreach($proc in @(Get-Process -Name vodka -ErrorAction SilentlyContinue)){
     if($proc.Path -and [IO.Path]::GetDirectoryName($proc.Path) -eq $root){throw 'Return your jet and close the game before changing the flight service.'}
   }
 }
 if($install){
  $made=@()
  try {
   if($makeBackup) {
    $orig=Get-Target $main
    Write-VerifiedFile $backup ([IO.File]::ReadAllBytes($orig)) ''
    if((Get-Digest $backup) -ne (Get-Digest $orig)){throw 'Could not verify the earlier edition.'}
    Write-Host "Saved your previous version to $backup"
   }
   foreach($file in $files){
    Write-VerifiedFile $file.dest ([IO.File]::ReadAllBytes($file.source)) $file.previous
    $made+=@($file)
    if((Get-Digest $file.dest) -ne $file.hash){throw "Copy failed for $($file.dest)"}
   }
  } catch {
   $failure=$_
   foreach($file in $made){
    if((Get-Digest $file.dest) -ne $file.hash){continue}
    if($file.previous){Write-VerifiedFile $file.dest ([IO.File]::ReadAllBytes($backup)) $file.hash}
    else{Remove-Item -LiteralPath $file.dest}
   }
   throw $failure
  }
  Write-Host "Verified the desk and phone app. Updated $($made.Count) files."
  foreach($part in @('plugins\phone-kit.asi','plugins\PhoneKit\phone-kit-host.exe','scripts\phone_kit_runtime.luau','scripts\phone_kit\sdk\phone-kit.js')){
    if(![IO.File]::Exists((Join-Path $root $part))){Write-Warning 'The desk works independently. Install Phone Kit for the phone tile.';break}
  }
  Write-Host 'Start story mode. Use F10 or the round Autograph tile.'
 }else{
  foreach($file in $files){
   if((Get-Digest $file.dest) -ne $file.previous){throw "Changed during removal. Check $($file.dest)"}
   if($restore -and $file.name -eq $main){
    Write-VerifiedFile $file.dest ([IO.File]::ReadAllBytes($backup)) $file.previous
    if((Get-Digest $file.dest) -eq $backupHash -and (Get-Digest $backup) -eq $backupHash){
      Remove-Item -LiteralPath $backup
      Write-Host 'Restored the previous Autograph version.'
    }
   }else{Remove-Item -LiteralPath $file.dest}
  }
  foreach($dir in @($tile,'Autograph-Aviation-backup')){Remove-EmptyFolder $dir}
  Write-Host "Removal finished. Kept saves and $warnings different files."
 }
}
try{Start-AviationSetup;exit 0}catch{Write-Host ("Setup stopped. "+$_.Exception.Message) -ForegroundColor Red;exit 1}
