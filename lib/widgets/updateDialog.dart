// Dialog used both for the startup update notice and for the manual check in
// Settings. It listens to UpdateChangeNotifier so download progress and
// errors are reflected live.

import 'package:flutter/material.dart';
import 'package:jellybris/providers/updateProvider.dart';
import 'package:jellybris/services/update_service.dart';

Future<void> showUpdateAvailableDialog(
  BuildContext context,
  UpdateChangeNotifier updater, {
  bool atStartup = false,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _UpdateDialog(updater: updater, atStartup: atStartup),
  );
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.updater, required this.atStartup});

  final UpdateChangeNotifier updater;
  final bool atStartup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnimatedBuilder(
      animation: updater,
      builder: (context, _) {
        final release = updater.latestRelease;
        if (release == null) return const SizedBox.shrink();
        final downloading = updater.isDownloading;
        final canAuto = updater.canAutoInstall;
        final error = updater.error;
        final status = updater.statusMessage;
        final published = release.publishedAt;
        final dateLabel = published == null
            ? ''
            : '${published.toLocal().year}-${published.toLocal().month.toString().padLeft(2, '0')}-${published.toLocal().day.toString().padLeft(2, '0')}';
        final platformNote = updater.installer.platform == UpdatePlatform.ios
            ? 'On iOS, updates are installed from the App Store or TestFlight. You can review this release on GitHub.'
            : 'This release does not include an automatic update package for this platform yet. You can download it from GitHub.';

        return AlertDialog(
          icon: const Icon(Icons.system_update_alt),
          title: const Text('New version available'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jellybris ${release.displayVersion} is available. You have v${updater.currentVersion}.',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (dateLabel.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Published $dateLabel',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text('Release notes',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 200),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withOpacity(0.45),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        release.body.trim().isEmpty
                            ? 'No release notes.'
                            : release.body.trim(),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                  if (!canAuto) ...[
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline,
                            size: 18, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(platformNote,
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ),
                      ],
                    ),
                  ],
                  if (downloading) ...[
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                      value: updater.totalBytes > 0
                          ? updater.downloadProgress
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _progressLabel(updater),
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                  if (!downloading && status != null && status.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      status,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.primary),
                    ),
                  ],
                  if (error != null && error.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline,
                            size: 18, color: theme.colorScheme.error),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            error,
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: theme.colorScheme.error),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            if (atStartup)
              TextButton(
                onPressed: downloading
                    ? null
                    : () {
                        updater.skipCurrentVersion();
                        Navigator.of(context).pop();
                      },
                child: const Text('Skip this version'),
              ),
            TextButton(
              onPressed:
                  downloading ? null : () => Navigator.of(context).pop(),
              child: const Text('Later'),
            ),
            TextButton.icon(
              onPressed: downloading ? null : () => updater.openReleasePage(),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('GitHub'),
            ),
            if (canAuto)
              FilledButton.icon(
                onPressed: downloading ? null : () => updater.installUpdate(),
                icon: downloading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.system_update_alt, size: 18),
                label: Text(downloading ? 'Updating…' : 'Update now'),
              )
            else
              FilledButton.icon(
                onPressed: downloading ? null : () => updater.openReleasePage(),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Open on GitHub'),
              ),
          ],
        );
      },
    );
  }

  String _progressLabel(UpdateChangeNotifier updater) {
    final received = _formatBytes(updater.downloadedBytes);
    if (updater.totalBytes > 0) {
      final pct = (updater.downloadProgress * 100).round();
      return '$pct%  ($received / ${_formatBytes(updater.totalBytes)})';
    }
    return '$received downloaded';
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
