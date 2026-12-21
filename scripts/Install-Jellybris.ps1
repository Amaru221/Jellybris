# Installs Jellybris for Windows per-user (no administrator rights required).
# Usage: powershell -ExecutionPolicy Bypass -File .\Install-Jellybris.ps1
$ErrorActionPreference = 'Stop'

$source = Split-Path -Parent $MyInvocation.MyCommand.Path
$installDir = Join-Path $env:LOCALAPPDATA 'Programs\Jellybris'
$exe = Join-Path $installDir 'jellybris.exe'

if (-not (Test-Path (Join-Path $source 'jellybris.exe'))) {
    throw "jellybris.exe was not found next to this script. Extract the full ZIP first."
}

$sourceFull = (Resolve-Path $source).Path.TrimEnd('\')
$installFull = [System.IO.Path]::GetFullPath($installDir).TrimEnd('\')

if ($sourceFull -ne $installFull) {
    Write-Host "Installing Jellybris to $installDir ..."
    New-Item -ItemType Directory -Force -Path $installDir | Out-Null
    # /E copies subdirectories (data, data\tools, ...); exit codes < 8 mean success.
    & robocopy $sourceFull $installFull /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "Could not copy files to $installDir (robocopy exit code $LASTEXITCODE)." }
    $global:LASTEXITCODE = 0
}

$shell = New-Object -ComObject WScript.Shell

function New-JellybrisShortcut([string]$linkPath) {
    $shortcut = $shell.CreateShortcut($linkPath)
    $shortcut.TargetPath = $exe
    $shortcut.WorkingDirectory = $installDir
    $shortcut.IconLocation = "$exe,0"
    $shortcut.Description = 'Jellybris - books, comics and audiobooks from Jellyfin'
    $shortcut.Save()
}

$desktop = [Environment]::GetFolderPath('Desktop')
$startMenu = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'
New-Item -ItemType Directory -Force -Path $startMenu | Out-Null

New-JellybrisShortcut (Join-Path $desktop 'Jellybris.lnk')
New-JellybrisShortcut (Join-Path $startMenu 'Jellybris.lnk')
Write-Host 'Shortcuts created on the Desktop and in the Start Menu.'

# Register the per-user installation in Windows Settings -> Apps (ARP).
$uninstaller = Join-Path $installDir 'Uninstall-Jellybris.exe'
$version = '1.0.0'
if (Test-Path (Join-Path $installDir 'VERSION')) {
    $version = (Get-Content (Join-Path $installDir 'VERSION') -Raw).Trim()
}
$estimatedSize = 0L
try {
    $estimatedSize = [int64]([math]::Ceiling(((Get-ChildItem -LiteralPath $installDir -Recurse -File -ErrorAction SilentlyContinue |
        Measure-Object -Property Length -Sum).Sum) / 1024.0))
} catch { $estimatedSize = 1L }
if ($estimatedSize -lt 1) { $estimatedSize = 1L }
if ($estimatedSize -gt [int]::MaxValue) { $estimatedSize = [int]::MaxValue }
$uninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Jellybris'
New-Item -Path $uninstallKey -Force | Out-Null
$existingDate = (Get-ItemProperty -Path $uninstallKey -Name InstallDate -ErrorAction SilentlyContinue).InstallDate
Set-ItemProperty -Path $uninstallKey -Name DisplayName -Value 'Jellybris'
Set-ItemProperty -Path $uninstallKey -Name DisplayVersion -Value $version
Set-ItemProperty -Path $uninstallKey -Name Publisher -Value 'Amaru221'
Set-ItemProperty -Path $uninstallKey -Name DisplayIcon -Value "`"$exe`",0"
Set-ItemProperty -Path $uninstallKey -Name InstallLocation -Value $installDir
Set-ItemProperty -Path $uninstallKey -Name UninstallString -Value "`"$uninstaller`""
Set-ItemProperty -Path $uninstallKey -Name QuietUninstallString -Value "`"$uninstaller`" /silent"
if (-not $existingDate) {
    Set-ItemProperty -Path $uninstallKey -Name InstallDate -Value (Get-Date -Format 'yyyyMMdd')
}
Set-ItemProperty -Path $uninstallKey -Name EstimatedSize -Value ([int]$estimatedSize) -Type DWord
Set-ItemProperty -Path $uninstallKey -Name NoModify -Value 1 -Type DWord
Set-ItemProperty -Path $uninstallKey -Name NoRepair -Value 1 -Type DWord
Set-ItemProperty -Path $uninstallKey -Name URLInfoAbout -Value 'https://github.com/Amaru221/Jellybris'
Set-ItemProperty -Path $uninstallKey -Name URLUpdateInfo -Value 'https://github.com/Amaru221/Jellybris/releases/latest'
Write-Host 'Registered Jellybris in Settings -> Apps -> Installed apps.'
Write-Host ''
Write-Host 'Jellybris is installed. Your library will be stored in Documents\Jellybris by default.'

$answer = Read-Host 'Open Jellybris now? [Y/n]'
if ($answer -eq '' -or $answer -match '^[YySs]') {
    Start-Process -FilePath $exe -WorkingDirectory $installDir
}
