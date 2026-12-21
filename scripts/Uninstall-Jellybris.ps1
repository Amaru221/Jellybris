# Uninstalls the per-user installation of Jellybris for Windows.
# Usage: powershell -ExecutionPolicy Bypass -File .\Uninstall-Jellybris.ps1
$ErrorActionPreference = 'Stop'

$installDir = Join-Path $env:LOCALAPPDATA 'Programs\Jellybris'
$desktopLink = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Jellybris.lnk'
$startLink = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Jellybris.lnk'
$uninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Jellybris'

Get-Process jellybris -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 500

if (Test-Path $uninstallKey) {
    Remove-Item $uninstallKey -Recurse -Force
    Write-Host 'Removed Add/Remove Programs entry.'
}

foreach ($link in @($desktopLink, $startLink)) {
    if (Test-Path $link) {
        Remove-Item $link -Force
        Write-Host "Removed shortcut: $link"
    }
}

if (Test-Path $installDir) {
    $resolved = (Resolve-Path $installDir).Path
    $expected = [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs\Jellybris'))
    if ($resolved -ne $expected) { throw "Unexpected installation path: $resolved" }
    Remove-Item $resolved -Recurse -Force
    Write-Host "Removed application files: $resolved"
} else {
    Write-Host 'Jellybris was not installed in the default per-user location.'
}

Write-Host ''
Write-Host 'Your downloaded books in Documents\Jellybris were NOT deleted.'
$answer = Read-Host 'Delete local app data too (database, settings, saved session)? [y/N]'
if ($answer -match '^[Yy]') {
    $data = Join-Path $env:APPDATA 'Amaru221\Jellybris'
    if (Test-Path $data) {
        Remove-Item $data -Recurse -Force
        Write-Host "Removed app data: $data"
    }
}
Write-Host 'Done.'
