// Downloads and installs Jellybris updates per platform.
//
//  Windows       Release ZIP -> helper PowerShell script waits for this
//                process to exit, copies the new files over the install
//                folder and relaunches the app.
//  Linux         AppImage: replaces the running AppImage and relaunches it.
//                Portable tar.gz bundle: swaps the bundle directory and
//                relaunches the executable.
//  macOS         ZIP/DMG containing Jellybris.app: replaces the .app bundle
//                and reopens it.
//  Android       APK: opens the system package installer through a method
//                channel (REQUEST_INSTALL_PACKAGES + FileProvider).
//  iOS           No sideloading: opens the GitHub release page.

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:jellybris/services/update_archive_validator.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/legacy.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/variables.dart';

enum UpdateInstallResult { started, needsPermission, openedReleasePage }

class UpdateInstaller {
  UpdateInstaller(
    this.service, {
    UpdatePlatform? platformOverride,
    Future<Directory> Function()? temporaryDirectoryResolver,
  })  : _platformOverride = platformOverride,
        _temporaryDirectoryResolver =
            temporaryDirectoryResolver ?? getTemporaryDirectory;

  final UpdateService service;
  final UpdatePlatform? _platformOverride;
  final Future<Directory> Function() _temporaryDirectoryResolver;

  static const MethodChannel _androidChannel =
      MethodChannel('com.amaru221.jellybris/updater');

  UpdatePlatform get platform => _platformOverride ?? currentUpdatePlatform();

  String get appImagePath => Platform.environment['APPIMAGE'] ?? '';

  bool get linuxIsAppImage => Platform.isLinux && appImagePath.isNotEmpty;

  ReleaseAsset? assetFor(AppRelease release) => selectAssetForPlatform(
        platform,
        release.assets,
        linuxAppImage: linuxIsAppImage,
      );

  bool canAutoInstall(AppRelease release) =>
      platform != UpdatePlatform.ios &&
      platform != UpdatePlatform.other &&
      assetFor(release) != null;

  Future<Directory> _stagingRoot(AppRelease release) async {
    final temp = await _temporaryDirectoryResolver();
    final safeVersion = release.version.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final root = Directory(p.join(temp.path, 'jellybris_update', safeVersion));
    try {
      if (await root.exists()) await root.delete(recursive: true);
    } catch (_) {
      // A leftover helper script may still hold a file; use a unique folder.
    }
    final unique = Directory(
        p.join(root.path, DateTime.now().millisecondsSinceEpoch.toString()));
    await unique.create(recursive: true);
    return unique;
  }

  Future<void> openReleasePage(AppRelease release) async {
    final url = release.htmlUrl.isNotEmpty ? release.htmlUrl : jellybrisReleasesPage;
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      throw UpdateException('Could not open $url');
    }
  }

  /// Downloads, verifies and installs [release]. On Windows, Linux and macOS
  /// the process exits and is relaunched by a detached helper script; on
  /// Android the package installer is opened.
  Future<UpdateInstallResult> install(
    AppRelease release, {
    void Function(int received, int total)? onProgress,
    void Function(String stage)? onStage,
  }) async {
    if (platform == UpdatePlatform.ios || platform == UpdatePlatform.other) {
      await openReleasePage(release);
      return UpdateInstallResult.openedReleasePage;
    }

    final asset = assetFor(release);
    if (asset == null) {
      await openReleasePage(release);
      return UpdateInstallResult.openedReleasePage;
    }

    final staging = await _stagingRoot(release);
    onStage?.call('Downloading ${asset.name}…');
    final archive = await service.downloadAsset(
      asset: asset,
      destination: staging,
      onProgress: onProgress,
    );

    final expected = await service.fetchExpectedSha256(release.assets, asset);
    if (expected == null) {
      try {
        await archive.delete();
      } catch (e) { logger.w('Swallowed error in update_installer.dart: $e'); }
      throw UpdateException(
          'The release does not publish a SHA-256 checksum for ${asset.name}. '
          'The update was cancelled.');
    }
    onStage?.call('Verifying SHA-256 checksum…');
    final actual = await sha256OfFile(archive);
    if (actual != expected) {
      try {
        await archive.delete();
      } catch (e) { logger.w('Swallowed error in update_installer.dart: $e'); }
      throw const UpdateException(
          'The downloaded file failed the SHA-256 verification. The update was cancelled.');
    }

    final name = asset.name.toLowerCase();
    switch (platform) {
      case UpdatePlatform.windows:
        if (!name.endsWith('.zip')) {
          await openReleasePage(release);
          return UpdateInstallResult.openedReleasePage;
        }
        return _installWindows(archive, staging);
      case UpdatePlatform.linux:
        if (name.endsWith('.appimage')) {
          if (!linuxIsAppImage) {
            await openReleasePage(release);
            return UpdateInstallResult.openedReleasePage;
          }
          return _installLinuxAppImage(archive, staging);
        }
        if (name.endsWith('.tar.gz') || name.endsWith('.tgz')) {
          return _installLinuxTarball(archive, staging, onStage);
        }
        await openReleasePage(release);
        return UpdateInstallResult.openedReleasePage;
      case UpdatePlatform.macos:
        return _installMacOS(archive, staging, name, onStage);
      case UpdatePlatform.android:
        return _installAndroid(archive);
      case UpdatePlatform.ios:
      case UpdatePlatform.other:
        await openReleasePage(release);
        return UpdateInstallResult.openedReleasePage;
    }
  }

  // -------------------------------------------------------------------------
  // Android
  // -------------------------------------------------------------------------

  Future<UpdateInstallResult> _installAndroid(File apk) async {
    try {
      final result = await _androidChannel.invokeMethod<String>(
        'installApk',
        {'path': apk.path},
      );
      if (result == 'started') return UpdateInstallResult.started;
      if (result == 'permission') return UpdateInstallResult.needsPermission;
      throw const UpdateException('The Android package installer could not be opened.');
    } on PlatformException catch (e) {
      throw UpdateException(
          e.message ?? 'The Android package installer could not be opened.');
    } on MissingPluginException {
      throw const UpdateException(
          'The Android update installer is not available in this build.');
    }
  }

  // -------------------------------------------------------------------------
  // Windows
  // -------------------------------------------------------------------------

  String _ps(String value) => value.replaceAll("'", "''");

  Future<UpdateInstallResult> _installWindows(
    File archive,
    Directory staging,
  ) async {
    final exePath = Platform.resolvedExecutable;
    final exeName = p.basename(exePath);
    final installDir = p.dirname(exePath);
    _ensureWritableDirectory(
      installDir,
      'The installation folder is not writable. Run Jellybris from a folder you own '
      'or download the update manually from GitHub.',
    );

    final extractDir = Directory(p.join(staging.path, 'extracted'));
    await extractDir.create(recursive: true);
    await validateZipArchiveForUpdate(archive);
    final expand = await Process.run(
      'powershell.exe',
      [
        '-NoProfile',
        '-NonInteractive',
        '-ExecutionPolicy',
        'Bypass',
        '-Command',
        "Expand-Archive -LiteralPath '${_ps(archive.path)}' "
            "-DestinationPath '${_ps(extractDir.path)}' -Force",
      ],
      runInShell: false,
    );
    if (expand.exitCode != 0) {
      throw UpdateException(
          'Could not extract the update package: ${expand.stderr}');
    }

    final extractedExe = _findFile(extractDir, exeName);
    if (extractedExe == null) {
      throw UpdateException(
          'The downloaded package does not contain $exeName.');
    }
    final sourceDir = p.dirname(extractedExe.path);
    final scriptFile = File(p.join(staging.path, 'apply_update.ps1'));
    final logFile = p.join(staging.path, 'update.log');
    final oldPid = pid;

    final script = '''
\$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath \$env:TEMP
\$oldPid = $oldPid
\$sourceDir = '${_ps(sourceDir)}'
\$installDir = '${_ps(installDir)}'
\$exePath = '${_ps(exePath)}'
\$logFile = '${_ps(logFile)}'
\$backupDir = "\$installDir.jellybris-backup-$oldPid"
\$moved = \$false
try {
  "started \$(Get-Date -Format o) pid=\$oldPid" | Out-File -FilePath \$logFile -Append -Encoding utf8
  \$deadline = (Get-Date).AddSeconds(90)
  while ((Get-Process -Id \$oldPid -ErrorAction SilentlyContinue) -and ((Get-Date) -lt \$deadline)) {
    Start-Sleep -Milliseconds 300
  }
  Start-Sleep -Milliseconds 700
  if (Test-Path -LiteralPath \$backupDir) { Remove-Item -LiteralPath \$backupDir -Recurse -Force -ErrorAction SilentlyContinue }
  for (\$attempt = 0; \$attempt -lt 20; \$attempt++) {
    try {
      if (Test-Path -LiteralPath \$installDir) {
        Move-Item -LiteralPath \$installDir -Destination \$backupDir -Force -ErrorAction Stop
      }
      \$moved = \$true
      break
    } catch {
      Start-Sleep -Milliseconds 500
    }
  }
  if (-not \$moved) { throw "The installation folder is still in use: \$installDir" }
  New-Item -ItemType Directory -Path \$installDir -Force | Out-Null
  & robocopy \$sourceDir \$installDir /E /IS /IT /R:3 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
  if (\$LASTEXITCODE -ge 8) { throw "robocopy exit code \$LASTEXITCODE" }
  "copied \$(Get-Date -Format o)" | Out-File -FilePath \$logFile -Append -Encoding utf8
  Start-Process -FilePath \$exePath -WorkingDirectory \$installDir
  "relaunched \$(Get-Date -Format o)" | Out-File -FilePath \$logFile -Append -Encoding utf8
  Remove-Item -LiteralPath \$backupDir -Recurse -Force -ErrorAction SilentlyContinue
} catch {
  (\$_ | Out-String) | Out-File -FilePath \$logFile -Append -Encoding utf8
  if (\$moved) {
    try {
      if (Test-Path -LiteralPath \$installDir) { Remove-Item -LiteralPath \$installDir -Recurse -Force -ErrorAction SilentlyContinue }
      if (Test-Path -LiteralPath \$backupDir) { Move-Item -LiteralPath \$backupDir -Destination \$installDir -Force }
    } catch {}
  }
  exit 1
}
''';
    await scriptFile.writeAsString(script);

    // Dart's ProcessStartMode.detached on Windows can leave PowerShell without
    // a usable console so the helper silently never runs. Let Start-Process
    // create an independent hidden helper that survives this process exiting.
    // Use a working directory outside the install folder so the helper does
    // not lock the folder it needs to move.
    final helperArgs = <String>[
      '-NoProfile',
      '-NonInteractive',
      '-ExecutionPolicy',
      'Bypass',
      '-WindowStyle',
      'Hidden',
      '-File',
      '"${scriptFile.path}"',
    ];
    final argumentList =
        helperArgs.map((arg) => "'${_ps(arg)}'").join(',');
    final launcher = await Process.run(
      'powershell.exe',
      [
        '-NoProfile',
        '-NonInteractive',
        '-ExecutionPolicy',
        'Bypass',
        '-Command',
        "Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden "
            "-WorkingDirectory '${_ps(staging.path)}' "
            '-ArgumentList @($argumentList)',
      ],
      runInShell: false,
    );
    if (launcher.exitCode != 0) {
      throw UpdateException(
        'Could not launch the update helper: ${launcher.stderr}',
      );
    }
    await _exitForUpdate();
    return UpdateInstallResult.started;
  }

  // -------------------------------------------------------------------------
  // Linux
  // -------------------------------------------------------------------------

  String _sh(String value) => "'${value.replaceAll("'", "'\"'\"'")}'";

  Future<UpdateInstallResult> _installLinuxAppImage(
    File archive,
    Directory staging,
  ) async {
    final target = appImagePath;
    _ensureWritableDirectory(
      p.dirname(target),
      'The folder that contains the AppImage is not writable. Move Jellybris '
      'to your home folder or download the update manually from GitHub.',
    );
    await Process.run('chmod', ['+x', archive.path]);

    final scriptFile = File(p.join(staging.path, 'apply_update.sh'));
    final logFile = p.join(staging.path, 'update.log');
    final script = '''#!/bin/sh
OLD_PID=$pid
TARGET=${_sh(target)}
NEW=${_sh(archive.path)}
LOG=${_sh(logFile)}
BACKUP="\$TARGET.bak.$pid"
while kill -0 "\$OLD_PID" 2>/dev/null; do sleep 0.3; done
sleep 0.4
HAD_TARGET=0
if [ -f "\$TARGET" ]; then
  if mv -f "\$TARGET" "\$BACKUP"; then HAD_TARGET=1; fi
fi
if mv -f "\$NEW" "\$TARGET"; then
  chmod +x "\$TARGET" 2>/dev/null
  cd "\$(dirname "\$TARGET")" 2>/dev/null
  nohup "\$TARGET" >/dev/null 2>&1 &
  rm -f "\$BACKUP" 2>/dev/null
else
  if [ "\$HAD_TARGET" = "1" ]; then mv -f "\$BACKUP" "\$TARGET" 2>/dev/null; fi
  echo "Could not replace \$TARGET" >> "\$LOG" 2>/dev/null
fi
''';
    await scriptFile.writeAsString(script);
    await Process.run('chmod', ['+x', scriptFile.path]);
    await Process.start('/bin/sh', [scriptFile.path],
        mode: ProcessStartMode.detached);
    await _exitForUpdate();
    return UpdateInstallResult.started;
  }

  Future<UpdateInstallResult> _installLinuxTarball(
    File archive,
    Directory staging,
    void Function(String stage)? onStage,
  ) async {
    final exePath = Platform.resolvedExecutable;
    final exeName = p.basename(exePath);
    final installDir = p.dirname(exePath);
    _ensureWritableDirectory(
      p.dirname(installDir),
      'The installation folder is not writable (system-wide install?). '
      'Update it with your package manager or download the new version manually from GitHub.',
    );

    onStage?.call('Extracting the update…');
    final extractDir = Directory(p.join(staging.path, 'extracted'));
    await extractDir.create(recursive: true);
    await validateTarGzArchiveForUpdate(archive);
    final tar = await Process.run(
        'tar', ['-xzf', archive.path, '-C', extractDir.path]);
    if (tar.exitCode != 0) {
      throw UpdateException('Could not extract the update package: ${tar.stderr}');
    }
    final newBundle = _findBundleDir(extractDir, exeName);
    if (newBundle == null) {
      throw UpdateException(
          'The downloaded package does not contain a valid Jellybris bundle.');
    }
    await Process.run('chmod', ['+x', p.join(newBundle.path, exeName)]);

    final scriptFile = File(p.join(staging.path, 'apply_update.sh'));
    final logFile = p.join(staging.path, 'update.log');
    final script = '''#!/bin/sh
OLD_PID=$pid
INSTALL_DIR=${_sh(installDir)}
NEW_DIR=${_sh(newBundle.path)}
EXE_NAME=${_sh(exeName)}
BACKUP="\${INSTALL_DIR}.old-\$(date +%s)"
LOG=${_sh(logFile)}
while kill -0 "\$OLD_PID" 2>/dev/null; do sleep 0.3; done
sleep 0.4
if ! mv "\$INSTALL_DIR" "\$BACKUP"; then
  echo "Could not move \$INSTALL_DIR" >> "\$LOG" 2>/dev/null
  exit 1
fi
if mv "\$NEW_DIR" "\$INSTALL_DIR"; then
  chmod +x "\$INSTALL_DIR/\$EXE_NAME" 2>/dev/null
  cd "\$INSTALL_DIR" 2>/dev/null
  nohup "\$INSTALL_DIR/\$EXE_NAME" >/dev/null 2>&1 &
  sleep 1
  rm -rf "\$BACKUP" 2>/dev/null
else
  mv "\$BACKUP" "\$INSTALL_DIR" 2>/dev/null
  echo "Could not install \$NEW_DIR into \$INSTALL_DIR" >> "\$LOG" 2>/dev/null
fi
''';
    await scriptFile.writeAsString(script);
    await Process.run('chmod', ['+x', scriptFile.path]);
    await Process.start('/bin/sh', [scriptFile.path],
        mode: ProcessStartMode.detached);
    await _exitForUpdate();
    return UpdateInstallResult.started;
  }

  // -------------------------------------------------------------------------
  // macOS
  // -------------------------------------------------------------------------

  Future<UpdateInstallResult> _installMacOS(
    File archive,
    Directory staging,
    String lowerName,
    void Function(String stage)? onStage,
  ) async {
    final resolved = Platform.resolvedExecutable;
    final marker = resolved.indexOf('.app/');
    if (marker < 0) {
      throw const UpdateException(
          'Could not locate Jellybris.app for the update.');
    }
    final targetApp = resolved.substring(0, marker + 4);
    _ensureWritableDirectory(
      p.dirname(targetApp),
      'Jellybris.app is not in a writable folder. Move it to Applications '
      'or update it manually from GitHub.',
    );

    Directory? newApp;
    if (lowerName.endsWith('.zip')) {
      onStage?.call('Extracting the update…');
      await validateZipArchiveForUpdate(archive);
      final extractDir = Directory(p.join(staging.path, 'extracted'));
      await extractDir.create(recursive: true);
      final result = await Process.run(
          'ditto', ['-x', '-k', archive.path, extractDir.path]);
      if (result.exitCode != 0) {
        throw UpdateException('Could not extract the update package: ${result.stderr}');
      }
      newApp = _findAppBundle(extractDir);
    } else if (lowerName.endsWith('.dmg')) {
      onStage?.call('Mounting the disk image…');
      final mountDir = Directory(p.join(staging.path, 'mnt'));
      await mountDir.create(recursive: true);
      final attach = await Process.run('hdiutil', [
        'attach',
        '-nobrowse',
        '-noautoopen',
        '-mountpoint',
        mountDir.path,
        archive.path,
      ]);
      if (attach.exitCode != 0) {
        throw UpdateException('Could not mount the DMG: ${attach.stderr}');
      }
      try {
        final mountedApp = _findAppBundle(mountDir);
        if (mountedApp != null) {
          final dest = p.join(
              staging.path, 'newapp', p.basename(mountedApp.path));
          final copy = await Process.run('ditto', [mountedApp.path, dest]);
          if (copy.exitCode == 0) newApp = Directory(dest);
        }
      } finally {
        await Process.run('hdiutil', ['detach', mountDir.path, '-quiet']);
      }
    }
    if (newApp == null) {
      throw const UpdateException(
          'The downloaded package does not contain Jellybris.app.');
    }

    final scriptFile = File(p.join(staging.path, 'apply_update.sh'));
    final logFile = p.join(staging.path, 'update.log');
    final script = '''#!/bin/sh
OLD_PID=$pid
TARGET=${_sh(targetApp)}
NEW_APP=${_sh(newApp.path)}
LOG=${_sh(logFile)}
BACKUP="\${TARGET}.jellybris-backup-$pid"
while kill -0 "\$OLD_PID" 2>/dev/null; do sleep 0.3; done
sleep 0.5
if [ -d "\$TARGET" ]; then
  rm -rf "\$BACKUP" 2>/dev/null
  mv "\$TARGET" "\$BACKUP" 2>/dev/null
fi
if mv "\$NEW_APP" "\$TARGET"; then
  open "\$TARGET"
  rm -rf "\$BACKUP" 2>/dev/null
else
  if [ -d "\$BACKUP" ]; then mv "\$BACKUP" "\$TARGET" 2>/dev/null; fi
  echo "Could not replace \$TARGET" >> "\$LOG" 2>/dev/null
fi
''';
    await scriptFile.writeAsString(script);
    await Process.run('chmod', ['+x', scriptFile.path]);
    await Process.start('/bin/sh', [scriptFile.path],
        mode: ProcessStartMode.detached);
    await _exitForUpdate();
    return UpdateInstallResult.started;
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  /// Closes the desktop window gracefully so Flutter/Windows shuts down cleanly
  /// before the helper replaces the installation folder. Falls back to exit(0)
  /// if the window cannot be closed (for example in headless environments).
  Future<void> _exitForUpdate() async {
    if (isDesktopPlatform) {
      try {
        await windowManager.destroy().timeout(const Duration(seconds: 3));
        await Future<void>.delayed(const Duration(milliseconds: 500));
      } catch (_) {
        // Fall through to exit(0).
      }
    }
    exit(0);
  }

  void _ensureWritableDirectory(String dirPath, String message) {
    try {
      final probe = File(p.join(
        dirPath,
        '.jellybris-update-probe-$pid-${DateTime.now().microsecondsSinceEpoch}',
      ));
      probe.writeAsStringSync('probe');
      probe.deleteSync();
    } catch (_) {
      throw UpdateException(message);
    }
  }

  File? _findFile(Directory root, String fileName) {
    final wanted = fileName.toLowerCase();
    final files = root
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .toList()
      ..sort((a, b) => p.split(a.path).length.compareTo(p.split(b.path).length));
    for (final file in files) {
      if (p.basename(file.path).toLowerCase() == wanted) return file;
    }
    return null;
  }

  Directory? _findBundleDir(Directory root, String exeName) {
    final dirs = <Directory>[
      root,
      ...root.listSync(recursive: true, followLinks: false).whereType<Directory>(),
    ]..sort((a, b) => p.split(a.path).length.compareTo(p.split(b.path).length));
    for (final dir in dirs) {
      if (File(p.join(dir.path, exeName)).existsSync() &&
          Directory(p.join(dir.path, 'lib')).existsSync()) {
        return dir;
      }
    }
    return null;
  }

  Directory? _findAppBundle(Directory root) {
    final dirs = root
        .listSync(recursive: true, followLinks: false)
        .whereType<Directory>()
        .where((d) =>
            d.path.toLowerCase().endsWith('.app') &&
            Directory(p.join(d.path, 'Contents')).existsSync())
        .toList()
      ..sort((a, b) => p.split(a.path).length.compareTo(p.split(b.path).length));
    return dirs.isEmpty ? null : dirs.first;
  }
}
