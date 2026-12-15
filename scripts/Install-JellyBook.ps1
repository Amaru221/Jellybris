# Installs JellyBook for Windows per-user (no administrator rights required).
# Usage: powershell -ExecutionPolicy Bypass -File .\Install-JellyBook.ps1
$ErrorActionPreference = 'Stop'

$source = Split-Path -Parent $MyInvocation.MyCommand.Path
$installDir = Join-Path $env:LOCALAPPDATA 'Programs\JellyBook'
$exe = Join-Path $installDir 'jellybook.exe'

if (-not (Test-Path (Join-Path $source 'jellybook.exe'))) {
    throw "jellybook.exe was not found next to this script. Extract the full ZIP first."
}

$sourceFull = (Resolve-Path $source).Path.TrimEnd('\')
$installFull = [System.IO.Path]::GetFullPath($installDir).TrimEnd('\')

if ($sourceFull -ne $installFull) {
    Write-Host "Installing JellyBook to $installDir ..."
    New-Item -ItemType Directory -Force -Path $installDir | Out-Null
    # /E copies subdirectories (data, data\tools, ...); exit codes < 8 mean success.
    & robocopy $sourceFull $installFull /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Could not copy files to $installDir (robocopy exit code $LASTEXITCODE)." }
    $global:LASTEXITCODE = 0
}

$shell = New-Object -ComObject WScript.Shell

function New-JellyBookShortcut([string]$linkPath) {
    $shortcut = $shell.CreateShortcut($linkPath)
    $shortcut.TargetPath = $exe
    $shortcut.WorkingDirectory = $installDir
    $shortcut.IconLocation = "$exe,0"
    $shortcut.Description = 'JellyBook - books, comics and audiobooks from Jellyfin'
    $shortcut.Save()
}

$desktop = [Environment]::GetFolderPath('Desktop')
$startMenu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
New-Item -ItemType Directory -Force -Path $startMenu | Out-Null

New-JellyBookShortcut (Join-Path $desktop 'JellyBook.lnk')
New-JellyBookShortcut (Join-Path $startMenu 'JellyBook.lnk')
Write-Host 'Shortcuts created on the Desktop and in the Start Menu.'
Write-Host ''
Write-Host 'JellyBook is installed. Your library will be stored in Documents\JellyBook by default.'

$answer = Read-Host 'Open JellyBook now? [Y/n]'
if ($answer -eq '' -or $answer -match '^[YySs]') {
    Start-Process -FilePath $exe -WorkingDirectory $installDir
}
