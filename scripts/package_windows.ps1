# Builds the Windows Release bundle and creates dist\Jellybris-Windows-x64.zip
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

    Write-Host '==> Creating ZIP'
    Compress-Archive -Path (Join-Path $packageDir '*') -DestinationPath $zipPath -CompressionLevel Optimal
    # The in-app updater verifies <asset>.sha256 when it is published alongside the asset.
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $zipPath).Hash.ToLower()
    "$hash  $(Split-Path -Leaf $zipPath)" | Set-Content -LiteralPath "$zipPath.sha256" -Encoding ascii
    $size = [math]::Round((Get-Item $zipPath).Length / 1MB, 1)
    Write-Host "Package ready: $zipPath ($size MB)"
    Write-Host "Portable folder: $packageDir"
} finally {
    Pop-Location
}
