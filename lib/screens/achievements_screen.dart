// Full achievements screen: summary, filters, responsive grid with all 84
// cards (counter + progress bar + locked/unlocked phases) and sync controls.

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/data/achievements_catalog.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/services/achievement_controller.dart';
import 'package:jellybris/widgets/achievement_card.dart';

enum _StatusFilter { all, unlocked, inProgress, locked }

class AchievementsScreen extends StatefulWidget {
  final AchievementController? controller;

  const AchievementsScreen({super.key, this.controller});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  AchievementCategory? _category;
  _StatusFilter _status = _StatusFilter.all;
  late final AchievementController _controller =
      widget.controller ?? AchievementController.instance;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  List<AchievementProgress> get _filtered {
    return _controller.progress.where((progress) {
      if (_category != null &&
          progress.definition.category != _category) {
        return false;
      }
      switch (_status) {
        case _StatusFilter.all:
          return true;
        case _StatusFilter.unlocked:
          return progress.unlocked;
        case _StatusFilter.inProgress:
          return !progress.unlocked &&
              (progress.completedPhases > 0 || progress.currentValue > 0);
        case _StatusFilter.locked:
          return !progress.unlocked && progress.completedPhases == 0;
      }
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = visibleAchievementsCatalog.length;
    final unlocked = _controller.unlockedCount;
    final filtered = _filtered;
    final sync = _controller.syncState;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Logros',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            key: const Key('achievementsSyncButton'),
            tooltip: sync.isSyncing ? 'Sincronizando…' : 'Sincronizar logros',
            onPressed: sync.isSyncing
                ? null
                : () => _controller.syncNow(),
            icon: sync.isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                key: const Key('achievementsSummaryCard'),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.emoji_events_rounded,
                              color: theme.colorScheme.primary),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$unlocked de $total logros',
                              key: const Key('achievementsSummaryText'),
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                          ),
                          _SyncChip(sync: sync),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : unlocked / total,
                          minHeight: 8,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'CATEGORÍAS',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          FilterChip(
                            label: const Text('Todas'),
                            selected: _category == null,
                            onSelected: (_) =>
                                setState(() => _category = null),
                          ),
                          for (final category in AchievementCategory.values)
                            FilterChip(
                              label: Text(category.label),
                              selected: _category == category,
                              onSelected: (_) =>
                                  setState(() => _category = category),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('Todos'),
                            selected: _status == _StatusFilter.all,
                            onSelected: (_) =>
                                setState(() => _status = _StatusFilter.all),
                          ),
                          ChoiceChip(
                            label: const Text('Desbloqueados'),
                            selected: _status == _StatusFilter.unlocked,
                            onSelected: (_) => setState(
                                () => _status = _StatusFilter.unlocked),
                          ),
                          ChoiceChip(
                            label: const Text('En progreso'),
                            selected: _status == _StatusFilter.inProgress,
                            onSelected: (_) => setState(
                                () => _status = _StatusFilter.inProgress),
                          ),
                          ChoiceChip(
                            label: const Text('Bloqueados'),
                            selected: _status == _StatusFilter.locked,
                            onSelected: (_) => setState(
                                () => _status = _StatusFilter.locked),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (sync.isDegraded) ...[
                const SizedBox(height: 8),
                Card(
                  color: theme.colorScheme.errorContainer.withValues(alpha: 0.4),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      sync.phase == AchievementSyncPhase.pluginUnavailable
                          ? 'Sincronización no disponible: los logros se guardan en local y se subirán cuando el plugin esté actualizado.'
                          : 'No se pudieron sincronizar los logros. Se conservan en local y se reintentará.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: Text(
                      'No hay logros con estos filtros.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final columns = width >= 980
                        ? 3
                        : width >= 560
                            ? 2
                            : 1;
                    const spacing = 10.0;
                    final cardWidth =
                        (width - spacing * (columns - 1)) / columns;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        for (final progress in filtered)
                          SizedBox(
                            width: cardWidth,
                            child: AchievementCard(
                              progress: progress,
                              onTogglePin: progress.unlocked
                                  ? () => _controller
                                      .togglePinned(progress.definition.id)
                                  : null,
                              onTap: () => showAchievementDetail(
                                context,
                                progress,
                                onTogglePin: progress.unlocked
                                    ? () => _controller.togglePinned(
                                        progress.definition.id)
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncChip extends StatelessWidget {
  final AchievementSyncUiState sync;

  const _SyncChip({required this.sync});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = sync.isSyncing
        ? 'Sincronizando…'
        : sync.phase == AchievementSyncPhase.synced
            ? 'Sincronizado'
            : sync.isDegraded
                ? (sync.phase == AchievementSyncPhase.pluginUnavailable
                    ? 'Solo local'
                    : 'Sin sincronizar')
                : sync.pending
                    ? 'Pendiente'
                    : 'Local';
    final icon = sync.phase == AchievementSyncPhase.synced
        ? Icons.cloud_done_outlined
        : sync.isDegraded
            ? Icons.cloud_off_outlined
            : Icons.cloud_outlined;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Text(label, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}
