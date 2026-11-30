# Optional current-user setup. Never changes Windows UserChoice or another app's default.
[CmdletBinding()]
param([string]$CodePath, [switch]$Unregister, [switch]$Status)
$ErrorActionPreference = 'Stop'
$progId = 'Kingsofnine.SSSL.0.6' # Keep existing association identity for upgrades.
$appName = 'Kingsofnine SSSL'
$classes = 'Software\Classes\'
$ext = $classes + '.sssl'
$prog = $classes + $progId
$openWith = $ext + '\OpenWithProgids'
$choice = 'Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.sssl\UserChoice'
$cap = 'Software\Kingsofnine Studios\SSSL\Capabilities'
$registered = 'Software\RegisteredApplications'
$stable = Join-Path $env:LOCALAPPDATA 'Kingsofnine Studios\SSSL'
$ico = Join-Path $stable 'sssl.ico'
$cu = [Microsoft.Win32.Registry]::CurrentUser
$cr = [Microsoft.Win32.Registry]::ClassesRoot
function Read-Value($root, [string]$key, [string]$name) {
    $k = $root.OpenSubKey($key)
    if ($null -eq $k) { return $null }
    try { return $k.GetValue($name, $null) } finally { $k.Dispose() }
}
function Write-Value([string]$key, [string]$name, [string]$value) {
    $k = $cu.CreateSubKey($key)
    try { $k.SetValue($name, $value, [Microsoft.Win32.RegistryValueKind]::String) } finally { $k.Dispose() }
}
function Remove-Value([string]$key, [string]$name) {
    $k = $cu.OpenSubKey($key, $true)
    if ($null -ne $k) { try { $k.DeleteValue($name, $false) } finally { $k.Dispose() } }
}
function Has-Key([string]$key) {
    $k = $cu.OpenSubKey($key)
    if ($null -eq $k) { return $false }
    $k.Dispose(); return $true
}
function Show-Status {
    $default = Read-Value $cr '.sssl' ''
    $selected = Read-Value $cu $choice 'ProgId'
    $command = Read-Value $cu ($prog + '\shell\open\command') ''
    Write-Host "Registered command: $command"
    Write-Host "Effective class default: $default"
    Write-Host "Windows user-selected handler: $selected"
    Write-Host "Persistent icon exists: $(Test-Path -LiteralPath $ico -PathType Leaf)"
    if ($selected -and $selected -ne $progId) {
        Write-Host 'Another app is selected; use Settings > Apps > Default apps to choose SSSL if offered.'
    } elseif (-not $selected -and $default -ne $progId) {
        Write-Host 'SSSL is not the current class default. Choose SSSL in Windows if offered.'
    }
}
function Refresh-Associations {
    try {
        if (-not ('SSSLShell.Notify' -as [type])) {
            Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace SSSLShell { public static class Notify {
    [DllImport("shell32.dll")] public static extern void SHChangeNotify(int e, uint flags, IntPtr a, IntPtr b);
} }
'@
        }
        [SSSLShell.Notify]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero)
    } catch { Write-Warning 'Could not notify Explorer. Refresh or sign out/in if necessary.' }
}
if ($Status -and $Unregister) { throw 'Use either -Status or -Unregister, not both.' }
if ($Status) { Show-Status; return }
if ($Unregister) {
    if ((Read-Value $cu $ext '') -eq $progId) { Remove-Value $ext '' }
    Remove-Value $openWith $progId
    if ((Read-Value $cu $registered $appName) -eq $cap) { Remove-Value $registered $appName }
    $cu.DeleteSubKeyTree($cap, $false)
    $cu.DeleteSubKeyTree($prog, $false)
    if (Test-Path -LiteralPath $ico -PathType Leaf) { Remove-Item -LiteralPath $ico -Force }
    Refresh-Associations
    Write-Host 'SSSL registration removed. Select another default in Windows if necessary; UserChoice was not edited.'
    return
}
# Search standard locations and the command-line shim, not the project working directory.
if (-not $CodePath) {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\Code.exe')
        (Join-Path $env:ProgramFiles 'Microsoft VS Code\Code.exe')
    )
    if (${env:ProgramFiles(x86)}) { $candidates += Join-Path ${env:ProgramFiles(x86)} 'Microsoft VS Code\Code.exe' }
    $codeCommand = Get-Command code -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($codeCommand) {
        $bin = Split-Path -Parent $codeCommand.Source
        $candidates += Join-Path (Split-Path -Parent $bin) 'Code.exe'
        $candidates += Join-Path $bin 'Code.exe'
    }
    $CodePath = $candidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
}
if (-not $CodePath) {
    $CodePath = Read-Host 'VS Code was not found. Enter full path to Code.exe (or press Enter to cancel)'
    $CodePath = $CodePath.Trim().Trim('"')
    if (-not $CodePath) { throw 'Setup cancelled: no Code.exe selected.' }
}
if (-not [IO.Path]::IsPathRooted($CodePath) -or [IO.Path]::GetFileName($CodePath) -ine 'Code.exe' -or -not (Test-Path -LiteralPath $CodePath -PathType Leaf)) { throw 'Expected an existing absolute path to Code.exe.' }
$exe = (Get-Item -LiteralPath $CodePath).FullName
$sourceIcon = Join-Path $PSScriptRoot 'sssl.ico'
if (-not (Test-Path -LiteralPath $sourceIcon -PathType Leaf)) { throw 'sssl.ico is missing. Extract the entire GENESIS ZIP, not just this script.' }
# Keep the icon after the original download is moved or deleted.
New-Item -ItemType Directory -Path $stable -Force | Out-Null
if ($sourceIcon -ne $ico) { Copy-Item -LiteralPath $sourceIcon -Destination $ico -Force }
# Read existing effective defaults BEFORE creating the registration.
$previous = Read-Value $cr '.sssl' ''
$hasChoice = Has-Key $choice
Write-Value $prog '' 'SSSL Program'
Write-Value $prog 'FriendlyTypeName' 'SSSL Program'
Write-Value ($prog + '\DefaultIcon') '' ('"' + $ico + '",0')
Write-Value ($prog + '\shell\open\command') '' ('"' + $exe + '" "%1"')
Write-Value $openWith $progId ''
Write-Value $cap 'ApplicationName' $appName
Write-Value $cap 'ApplicationDescription' 'Streaming Server Scripting Language - Kingsofnine Studios (opens in Visual Studio Code)'
Write-Value $cap 'ApplicationIcon' ('"' + $ico + '",0')
Write-Value ($cap + '\FileAssociations') '.sssl' $progId
Write-Value $registered $appName $cap
# Explicit setup may fill an unassigned extension, but never replace an existing choice.
if (-not $hasChoice -and [string]::IsNullOrEmpty([string]$previous)) {
    Write-Value $ext '' $progId
    Write-Host 'Assigned SSSL as the previously unassigned .sssl class default.'
} else { Write-Host 'Existing default/Windows user choice preserved.' }
Refresh-Associations
Write-Host 'SSSL registration installed for the current user.' -ForegroundColor Green
Show-Status
Write-Host 'If the icon is unchanged, choose SSSL in Windows Default apps if offered, then refresh Explorer.'
