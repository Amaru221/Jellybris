# Uninstalls the per-user installation of JellyBook for Windows.
# Usage: powershell -ExecutionPolicy Bypass -File .\Uninstall-JellyBook.ps1
$ErrorActionPreference = 'Stop'

$installDir = Join-Path $env:LOCALAPPDATA 'Programs\JellyBook'
$desktopLink = Join-Path ([Environment]::GetFolderPath('Desktop')) 'JellyBook.lnk'
$startLink = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\JellyBook.lnk'

Get-Process jellybook -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 500

foreach ($link in @($desktopLink, $startLink)) {
    if (Test-Path $link) {
        Remove-Item $link -Force
        Write-Host "Removed shortcut: $link"
    }
}

if (Test-Path $installDir) {
    $resolved = (Resolve-Path $installDir).Path
    $expected = [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Programs\JellyBook'))
    if ($resolved -ne $expected) { throw "Unexpected installation path: $resolved" }
    Remove-Item $resolved -Recurse -Force
    Write-Host "Removed application files: $resolved"
} else {
    Write-Host 'JellyBook was not installed in the default per-user location.'
}

Write-Host ''
Write-Host 'Your downloaded books in Documents\JellyBook were NOT deleted.'
$answer = Read-Host 'Delete local app data too (database, settings, saved session)? [y/N]'
if ($answer -match '^[Yy]') {
    $data = Join-Path $env:APPDATA 'JellyBook'
    if (Test-Path $data) {
        Remove-Item $data -Recurse -Force
        Write-Host "Removed app data: $data"
    }
}
Write-Host 'Done.'
