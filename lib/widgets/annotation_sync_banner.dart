// UI banner for local/plugin annotation sync state (E4-T9/E4-T10).

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';

class AnnotationSyncBanner extends StatelessWidget {
  final AnnotationSyncController controller;

  const AnnotationSyncBanner({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => _buildBanner(context, controller.uiState),
    );
  }

  Widget _buildBanner(BuildContext context, AnnotationSyncUiState state) {
    final theme = Theme.of(context);
    final colors = _bannerColors(theme, state);
    final text = _bannerText(state);
    return Container(
      key: const Key('annotationSyncBanner'),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.foreground.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (state.isSyncing)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(colors.icon, size: 18, color: colors.foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text.title,
                  key: const Key('annotationSyncBannerTitle'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  text.message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (!state.isSyncing)
            IconButton(
              key: const Key('annotationSyncRetryButton'),
              tooltip: 'Reintentar sincronización',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              onPressed: () => unawaited(controller.retry()),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
    );
  }

  _BannerColors _bannerColors(
    ThemeData theme,
    AnnotationSyncUiState state,
  ) {
    switch (state.phase) {
      case AnnotationSyncPhase.pluginUnavailable:
        return _BannerColors(
          foreground: Colors.orange.shade800,
          background: Colors.orange.withValues(alpha: 0.10),
          icon: Icons.cloud_off_outlined,
        );
      case AnnotationSyncPhase.error:
        return _BannerColors(
          foreground: theme.colorScheme.error,
          background: theme.colorScheme.errorContainer.withValues(alpha: 0.35),
          icon: Icons.sync_problem_outlined,
        );
      case AnnotationSyncPhase.synced:
        return _BannerColors(
          foreground: Colors.green.shade700,
          background: Colors.green.withValues(alpha: 0.08),
          icon: state.pendingCount > 0
              ? Icons.cloud_upload_outlined
              : Icons.cloud_done_outlined,
        );
      case AnnotationSyncPhase.syncing:
        return _BannerColors(
          foreground: theme.colorScheme.primary,
          background: theme.colorScheme.primaryContainer.withValues(alpha: 0.25),
          icon: Icons.sync,
        );
      case AnnotationSyncPhase.idle:
        return _BannerColors(
          foreground: theme.colorScheme.onSurfaceVariant,
          background: theme.colorScheme.surfaceContainerHighest
              .withValues(alpha: 0.45),
          icon: state.pendingCount > 0
              ? Icons.cloud_upload_outlined
              : Icons.cloud_queue_outlined,
        );
    }
  }

  _BannerText _bannerText(AnnotationSyncUiState state) {
    switch (state.phase) {
      case AnnotationSyncPhase.pluginUnavailable:
        return _BannerText(
          'Sincronización no disponible',
          state.errorMessage ??
              'El plugin Jellybris no está instalado o no está activo en Jellyfin. Tus anotaciones siguen funcionando en local.',
        );
      case AnnotationSyncPhase.error:
        return _BannerText(
          'No se pudo sincronizar',
          state.errorMessage ??
              'Las anotaciones siguen guardadas en local. Puedes reintentar.',
        );
      case AnnotationSyncPhase.syncing:
        return const _BannerText(
          'Sincronizando anotaciones…',
          'Subiendo cambios locales y descargando novedades.',
        );
      case AnnotationSyncPhase.synced:
        if (state.pendingCount > 0) {
          return _BannerText(
            'Sincronización parcial',
            '${state.pendingCount} cambios pendientes en local.',
          );
        }
        return _BannerText(
          'Anotaciones sincronizadas',
          state.lastSyncedAt == null
              ? 'Todo en local y en Jellyfin.'
              : 'Última sincronización: ${_formatTime(state.lastSyncedAt!)}.',
        );
      case AnnotationSyncPhase.idle:
        if (state.pendingCount > 0) {
          return _BannerText(
            'Cambios pendientes en local',
            '${state.pendingCount} anotaciones pendientes de subir.',
          );
        }
        return const _BannerText(
          'Sincronización en local',
          'Las anotaciones se guardan en este dispositivo y se sincronizan con el plugin Jellybris.',
        );
    }
  }

  static String _formatTime(DateTime value) {
    final local = value.toLocal();
    String two(int part) => part.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}';
  }
}

class _BannerColors {
  final Color foreground;
  final Color background;
  final IconData icon;

  const _BannerColors({
    required this.foreground,
    required this.background,
    required this.icon,
  });
}

class _BannerText {
  final String title;
  final String message;

  const _BannerText(this.title, this.message);
}

void maybeShowAnnotationSyncSnackBar(
  BuildContext context,
  AnnotationSyncController controller,
) {
  final state = controller.uiState;
  if (!state.isDegraded) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        state.errorMessage ?? 'Sincronización no disponible. Las anotaciones se guardan en local.',
      ),
      duration: const Duration(seconds: 5),
      action: SnackBarAction(
        label: 'Reintentar',
        onPressed: () => unawaited(controller.retry()),
      ),
    ),
  );
}
