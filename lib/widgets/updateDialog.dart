// Dialog used both for the startup update notice and for the manual check in
// Settings. It listens to UpdateChangeNotifier so download progress and
// errors are reflected live.

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/providers/updateProvider.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:jellybris/l10n/l10n.dart';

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
          icon: Icon(Icons.system_update_alt),
          title: Text(context.l10n.newVersionAvailable),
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
                    SizedBox(height: 4),
                    Text(
                      'Published $dateLabel',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                  SizedBox(height: 14),
                  Text(context.l10n.releaseNotes,
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    constraints: BoxConstraints(maxHeight: 200),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.45),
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
                    SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline,
                            size: 18, color: theme.colorScheme.primary),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(platformNote,
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ),
                      ],
                    ),
                  ],
                  if (downloading) ...[
                    SizedBox(height: 14),
                    LinearProgressIndicator(
                      value: updater.totalBytes > 0
                          ? updater.downloadProgress
                          : null,
                    ),
                    SizedBox(height: 6),
                    Text(
                      _progressLabel(updater),
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                  if (!downloading && status != null && status.isNotEmpty) ...[
                    SizedBox(height: 12),
                    Text(
                      status,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.primary),
                    ),
                  ],
                  if (error != null && error.isNotEmpty) ...[
                    SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.error_outline,
                            size: 18, color: theme.colorScheme.error),
                        SizedBox(width: 8),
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
                child: Text(context.l10n.skipThisVersion),
              ),
            TextButton(
              onPressed:
                  downloading ? null : () => Navigator.of(context).pop(),
              child: Text(context.l10n.later),
            ),
            TextButton.icon(
              onPressed: downloading ? null : () => updater.openReleasePage(),
              icon: Icon(Icons.open_in_new, size: 16),
              label: Text(context.l10n.githubLabel),
            ),
            if (canAuto)
              FilledButton.icon(
                onPressed: downloading ? null : () => updater.installUpdate(),
                icon: downloading
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.system_update_alt, size: 18),
                label: Text(downloading ? 'Updating…' : 'Update now'),
              )
            else
              FilledButton.icon(
                onPressed: downloading ? null : () => updater.openReleasePage(),
                icon: Icon(Icons.open_in_new, size: 18),
                label: Text(context.l10n.openOnGitHub),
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
