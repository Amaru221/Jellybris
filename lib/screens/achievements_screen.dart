// Full achievements screen: summary, filters (all/unlocked/locked/in
// progress), lazy row-based grid with all 87 cards and sync controls.
//
// The grid is built lazily with SliverList rows so only the visible cards
// (plus a small cache extent) are created, and animations are paused while
// the user is scrolling.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/data/achievements_catalog.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/services/achievement_controller.dart';
import 'package:jellybris/widgets/achievement_card.dart';

enum _StatusFilter { all, unlocked, locked, inProgress }

class AchievementsScreen extends StatefulWidget {
  final AchievementController? controller;

  const AchievementsScreen({super.key, this.controller});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  _StatusFilter _status = _StatusFilter.all;
  bool _scrolling = false;
  Timer? _scrollEndTimer;
  late final AchievementController _controller =
      widget.controller ?? AchievementController.instance;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _scrollEndTimer?.cancel();
    _controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification ||
        notification is ScrollEndNotification) {
      _scrollEndTimer?.cancel();
      if (!_scrolling) {
        setState(() => _scrolling = true);
      }
      _scrollEndTimer = Timer(const Duration(milliseconds: 140), () {
        if (mounted) setState(() => _scrolling = false);
      });
    }
    return false;
  }

  List<AchievementProgress> get _filtered {
    return _controller.progress.where((progress) {
      switch (_status) {
        case _StatusFilter.all:
          return true;
        case _StatusFilter.unlocked:
          return progress.unlocked;
        case _StatusFilter.locked:
          return !progress.unlocked &&
              progress.completedPhases == 0 &&
              progress.currentValue <= 0;
        case _StatusFilter.inProgress:
          return !progress.unlocked &&
              (progress.completedPhases > 0 || progress.currentValue > 0);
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
            tooltip: sync.isSyncing ? 'Sincronizando...' : 'Sincronizar logros',
            onPressed: sync.isSyncing ? null : () => _controller.syncNow(),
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
          child: LayoutBuilder(
            builder: (context, constraints) {
              final contentWidth = constraints.maxWidth - 32;
              final columns = contentWidth >= 980
                  ? 3
                  : contentWidth >= 560
                      ? 2
                      : 1;
              const spacing = 10.0;
              final cardWidth =
                  (contentWidth - spacing * (columns - 1)) / columns;
              final rowCount =
                  (filtered.length + columns - 1) ~/ columns;
              return NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: TickerMode(
                  enabled: !_scrolling,
                  child: CustomScrollView(
                    cacheExtent: 320,
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        sliver: SliverToBoxAdapter(
                          child: _summaryCard(theme, total, unlocked, sync),
                        ),
                      ),
                      if (sync.isDegraded)
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          sliver: SliverToBoxAdapter(
                            child: _syncErrorCard(theme, sync),
                          ),
                        ),
                      if (filtered.isEmpty)
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 40,
                          ),
                          sliver: SliverToBoxAdapter(
                            child: Center(
                              child: Text(
                                'No hay logros con estos filtros.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, rowIndex) {
                                final start = rowIndex * columns;
                                final end = (start + columns) > filtered.length
                                    ? filtered.length
                                    : start + columns;
                                final rowItems = filtered.sublist(start, end);
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: spacing),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (var i = 0; i < columns; i++) ...[
                                        if (i > 0) const SizedBox(width: spacing),
                                        SizedBox(
                                          width: cardWidth,
                                          child: i < rowItems.length
                                              ? AchievementCard(
                                                  progress: rowItems[i],
                                                  onTogglePin: rowItems[i].unlocked
                                                      ? () => _controller
                                                          .togglePinned(rowItems[i]
                                                              .definition
                                                              .id)
                                                      : null,
                                                  onTap: () =>
                                                      showAchievementDetail(
                                                    context,
                                                    rowItems[i],
                                                    onTogglePin:
                                                        rowItems[i].unlocked
                                                            ? () => _controller
                                                                .togglePinned(
                                                                    rowItems[i]
                                                                        .definition
                                                                        .id)
                                                            : null,
                                                  ),
                                                )
                                              : const SizedBox.shrink(),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                              childCount: rowCount,
                              addAutomaticKeepAlives: false,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(
    ThemeData theme,
    int total,
    int unlocked,
    AchievementSyncUiState sync,
  ) {
    return Card(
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
                  onSelected: (_) =>
                      setState(() => _status = _StatusFilter.unlocked),
                ),
                ChoiceChip(
                  label: const Text('Bloqueados'),
                  selected: _status == _StatusFilter.locked,
                  onSelected: (_) =>
                      setState(() => _status = _StatusFilter.locked),
                ),
                ChoiceChip(
                  label: const Text('En progreso'),
                  selected: _status == _StatusFilter.inProgress,
                  onSelected: (_) =>
                      setState(() => _status = _StatusFilter.inProgress),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _syncErrorCard(ThemeData theme, AchievementSyncUiState sync) {
    return Card(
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
        ? 'Sincronizando...'
        : sync.isDegraded
            ? (sync.phase == AchievementSyncPhase.pluginUnavailable
                ? 'Solo local'
                : 'Sin sincronizar')
            : sync.pending
                ? 'Pendiente'
                : sync.phase == AchievementSyncPhase.synced
                    ? 'Sincronizado'
                    : 'Local';
    final icon = sync.isDegraded
        ? Icons.cloud_off_outlined
        : sync.pending
            ? Icons.cloud_upload_outlined
            : sync.phase == AchievementSyncPhase.synced
                ? Icons.cloud_done_outlined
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
