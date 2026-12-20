// Compact status banner for reading progress/blob synchronization (E6-T6).

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/services/reading_sync_controller.dart';

class ReadingSyncStatusBanner extends StatelessWidget {
  final ReadingSyncController controller;

  const ReadingSyncStatusBanner({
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

  Widget _buildBanner(BuildContext context, ReadingSyncUiState state) {
    final theme = Theme.of(context);
    final colors = _colors(theme, state);
    final text = _text(state);
    return Container(
      key: const Key('readingSyncStatusBanner'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.foreground.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          if (state.isSyncing)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            Icon(colors.icon, size: 20, color: colors.foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  text.title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (text.message.isNotEmpty)
                  Text(
                    text.message,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (!state.isSyncing)
            IconButton(
              key: const Key('readingSyncRetryButton'),
              tooltip: 'Reintentar sincronización',
              visualDensity: VisualDensity.compact,
              iconSize: 19,
              onPressed: () => unawaited(controller.retry()),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
    );
  }

  _BannerColors _colors(ThemeData theme, ReadingSyncUiState state) {
    switch (state.phase) {
      case ReadingSyncPhase.pluginUnavailable:
        return _BannerColors(
          foreground: Colors.orange.shade800,
          background: Colors.orange.withValues(alpha: 0.10),
          icon: Icons.cloud_off_outlined,
        );
      case ReadingSyncPhase.error:
        return _BannerColors(
          foreground: theme.colorScheme.error,
          background: theme.colorScheme.errorContainer.withValues(alpha: 0.35),
          icon: Icons.sync_problem_outlined,
        );
      case ReadingSyncPhase.synced:
        return _BannerColors(
          foreground: Colors.green.shade700,
          background: Colors.green.withValues(alpha: 0.08),
          icon: state.pendingCount > 0
              ? Icons.cloud_upload_outlined
              : Icons.cloud_done_outlined,
        );
      case ReadingSyncPhase.syncing:
        return _BannerColors(
          foreground: theme.colorScheme.primary,
          background:
              theme.colorScheme.primaryContainer.withValues(alpha: 0.25),
          icon: Icons.sync,
        );
      case ReadingSyncPhase.idle:
        return _BannerColors(
          foreground: theme.colorScheme.onSurfaceVariant,
          background:
              theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
          icon: state.pendingCount > 0
              ? Icons.cloud_upload_outlined
              : Icons.cloud_queue_outlined,
        );
    }
  }

  _BannerText _text(ReadingSyncUiState state) {
    switch (state.phase) {
      case ReadingSyncPhase.pluginUnavailable:
        return _BannerText(
          'Sincronización no disponible (modo local)',
          state.errorMessage ??
              'El plugin Jellybris no está instalado o no está activo en Jellyfin. El progreso y los datos se guardan en local.',
        );
      case ReadingSyncPhase.error:
        return _BannerText(
          'No se pudo sincronizar el progreso',
          state.errorMessage ??
              'Los cambios siguen guardados en local. Puedes reintentar.',
        );
      case ReadingSyncPhase.syncing:
        return const _BannerText(
          'Sincronizando progreso de lectura',
          'Subiendo cambios pendientes y descargando novedades.',
        );
      case ReadingSyncPhase.synced:
        if (state.pendingCount > 0) {
          return _BannerText(
            'Sincronización parcial',
            '${state.pendingCount} cambios pendientes en local.',
          );
        }
        return _BannerText(
          'Progreso sincronizado',
          state.lastSyncedAt == null
              ? 'Todo en local y en Jellyfin.'
              : 'Última sincronización: ${_formatTime(state.lastSyncedAt!)}.',
        );
      case ReadingSyncPhase.idle:
        if (state.pendingCount > 0) {
          return _BannerText(
            'Cambios pendientes en local',
            '${state.pendingCount} cambios pendientes de subir.',
          );
        }
        return const _BannerText(
          'Sincronización en local',
          'El progreso de lectura se guarda en este dispositivo y se sincroniza con el plugin Jellybris.',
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
