# Builds the Windows Release bundle and creates:
#   dist\Jellybris-Windows-x64.zip          (portable/auto-updater)
#   dist\Jellybris-Setup-Windows-x64.exe    (autonomous per-user installer)
#   dist\*.sha256                           (SHA-256 checksums)
# Usage: powershell -ExecutionPolicy Bypass -File .\scripts\package_windows.ps1 [-SkipBuild]
param([switch]$SkipBuild)
$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Push-Location $root
try {
    if (-not $SkipBuild) {
        $flutter = Get-Command flutter -ErrorAction SilentlyContinue
        if (-not $flutter) { throw 'flutter was not found in PATH. Install Flutter 3.50+ first.' }
        Write-Host '==> flutter pub get'
        & flutter pub get
        if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
        Write-Host '==> flutter build windows --release'
        & flutter build windows --release
        if ($LASTEXITCODE -ne 0) { throw 'flutter build windows --release failed.' }
    }

    $release = Join-Path $root 'build\windows\x64\runner\Release'
    if (-not (Test-Path (Join-Path $release 'jellybris.exe'))) {
        throw "Release build not found at $release. Run without -SkipBuild first."
    }
    $distRoot = Join-Path $root 'dist'
    $packageDir = Join-Path $distRoot 'Jellybris-Windows-x64'
    $zipPath = Join-Path $distRoot 'Jellybris-Windows-x64.zip'
    if (Test-Path $packageDir) { Remove-Item $packageDir -Recurse -Force }
    if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
    New-Item -ItemType Directory -Force -Path $packageDir | Out-Null

    Write-Host '==> Copying Release files'
    Copy-Item (Join-Path $release '*') $packageDir -Recurse -Force

    Write-Host '==> Adding docs and installer scripts'
    foreach ($file in @('README.md', 'LICENSE', 'LICENSE.md', 'THIRD_PARTY_NOTICES.md')) {
        $src = Join-Path $root $file
        if (Test-Path $src) { Copy-Item $src $packageDir -Force }
    }
    Copy-Item (Join-Path $root 'scripts\Install-Jellybris.ps1') $packageDir -Force
    Copy-Item (Join-Path $root 'scripts\Uninstall-Jellybris.ps1') $packageDir -Force

    $tools = Join-Path $packageDir 'data\tools'
    if (-not (Test-Path (Join-Path $tools '7z.exe'))) {
        throw "Bundled 7-Zip extractor is missing from $tools."
    }

    Write-Host '==> Writing version file'
    $pubspec = Join-Path $root 'pubspec.yaml'
    $versionMatch = Select-String -LiteralPath $pubspec -Pattern '^version:\s*(\S+)' | Select-Object -First 1
    if (-not $versionMatch) { throw 'Could not read version from pubspec.yaml.' }
    $version = $versionMatch.Matches[0].Groups[1].Value.Trim()
    $version | Set-Content -LiteralPath (Join-Path $packageDir 'VERSION') -Encoding ascii

    $csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
    if (-not (Test-Path $csc)) {
        $cscX86 = Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe'
        if (Test-Path $cscX86) { $csc = $cscX86 }
    }
    if (-not (Test-Path $csc)) {
        throw 'csc.exe from .NET Framework 4.x was not found. Install .NET Framework 4.x to build the installer.'
    }
    $iconPath = Join-Path $root 'windows\runner\resources\app_icon.ico'

    Write-Host '==> Compiling uninstaller'
    $uninstallerSource = Join-Path $root 'scripts\JellybrisUninstaller.cs'
    $uninstallerPath = Join-Path $packageDir 'Uninstall-Jellybris.exe'
    if (Test-Path $uninstallerPath) { Remove-Item $uninstallerPath -Force }
    $uninstallerArgs = @(
        '/nologo',
        '/target:winexe',
        '/optimize+',
        "/out:$uninstallerPath",
        '/r:System.dll',
        '/r:System.Core.dll',
        '/r:System.Drawing.dll',
        '/r:System.Windows.Forms.dll',
        $uninstallerSource
    )
    if (Test-Path $iconPath) {
        $uninstallerArgs = @("/win32icon:$iconPath") + $uninstallerArgs
    }
    & $csc @uninstallerArgs
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $uninstallerPath)) {
        throw 'Could not compile the Windows uninstaller.'
    }

    Write-Host '==> Creating ZIP'
    Compress-Archive -Path (Join-Path $packageDir '*') -DestinationPath $zipPath -CompressionLevel Optimal
    # The in-app updater verifies <asset>.sha256 when it is published alongside the asset.
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $zipPath).Hash.ToLower()
    "$hash  $(Split-Path -Leaf $zipPath)" | Set-Content -LiteralPath "$zipPath.sha256" -Encoding ascii
    $zipSize = [math]::Round((Get-Item $zipPath).Length / 1MB, 1)
    Write-Host "Package ready: $zipPath ($zipSize MB)"
    Write-Host "Portable folder: $packageDir"

    Write-Host '==> Compiling autonomous Windows installer'
    $installerSource = Join-Path $root 'scripts\JellybrisInstaller.cs'
    $setupPath = Join-Path $distRoot 'Jellybris-Setup-Windows-x64.exe'
    if (Test-Path $setupPath) { Remove-Item $setupPath -Force }
    $cscArgs = @(
        '/nologo',
        '/target:winexe',
        '/optimize+',
        "/out:$setupPath",
        "/resource:$zipPath,JellybrisPayload.zip",
        '/r:System.dll',
        '/r:System.Core.dll',
        '/r:System.Drawing.dll',
        '/r:System.Windows.Forms.dll',
        '/r:System.IO.Compression.dll',
        '/r:System.IO.Compression.FileSystem.dll',
        '/r:Microsoft.CSharp.dll',
        $installerSource
    )
    if (Test-Path $iconPath) {
        $cscArgs = @("/win32icon:$iconPath") + $cscArgs
    }
    & $csc @cscArgs
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $setupPath)) {
        throw 'Could not compile the autonomous Windows installer.'
    }
    $setupHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $setupPath).Hash.ToLower()
    "$setupHash  $(Split-Path -Leaf $setupPath)" | Set-Content -LiteralPath "$setupPath.sha256" -Encoding ascii
    $setupSize = [math]::Round((Get-Item $setupPath).Length / 1MB, 1)
    Write-Host "Installer ready: $setupPath ($setupSize MB)"
    # Remove the old standalone 179 KB executable: the .exe is now the installer.
    $legacyExe = Join-Path $distRoot 'Jellybris-Windows-x64.exe'
    if (Test-Path $legacyExe) { Remove-Item $legacyExe -Force }
    if (Test-Path "$legacyExe.sha256") { Remove-Item "$legacyExe.sha256" -Force }
} finally {
    Pop-Location
}
