// Reading statistics screen backed by the Jellybris plugin
// (`GET /Jellybris/Statistics`, E6-T6). Shows synchronization state, degraded
// mode when the plugin is unavailable, and the user's aggregated stats.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/reading_sync_dto.dart';
import 'package:jellybris/services/annotation_api.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/utils/item_id.dart';
import 'package:jellybris/widgets/achievement_showcase.dart';
import 'package:jellybris/widgets/reading_sync_status_banner.dart';
import 'package:jellybris/l10n/l10n.dart';

class ReadingStatisticsScreen extends StatefulWidget {
  final Future<ReadingStatisticsDto> Function()? statisticsLoader;
  final Future<Map<String, String>> Function()? bookTitlesLoader;
  final ReadingSyncController? controller;

  const ReadingStatisticsScreen({
    super.key,
    this.statisticsLoader,
    this.bookTitlesLoader,
    this.controller,
  });

  @override
  State<ReadingStatisticsScreen> createState() =>
      _ReadingStatisticsScreenState();
}

class _ReadingStatisticsData {
  final ReadingStatisticsDto stats;
  final Map<String, String> bookTitles;

  const _ReadingStatisticsData({
    required this.stats,
    required this.bookTitles,
  });
}

/// Indexes local library entries by both their raw Jellyfin id and canonical
/// dashed GUID, because the plugin returns canonical item ids in statistics.
Map<String, String> buildBookTitleIndex(Iterable<Entry> entries) {
  final titles = <String, String>{};
  for (final Entry entry in entries) {
    final title = entry.title.trim();
    if (entry.id.isEmpty || title.isEmpty) continue;
    titles[entry.id] = title;
    titles[canonicalItemId(entry.id)] = title;
  }
  return titles;
}

class _ReadingStatisticsScreenState extends State<ReadingStatisticsScreen> {
  late Future<_ReadingStatisticsData> _future;

  ReadingSyncController get _controller =>
      widget.controller ?? ReadingSyncController.instance;

  @override
  void initState() {
    super.initState();
    _future = _createFuture();
    unawaited(_controller.refreshPendingCount());
  }

  Future<_ReadingStatisticsData> _createFuture() async {
    final loader =
        widget.statisticsLoader ?? () => _controller.fetchStatistics();
    final stats = await loader();
    Map<String, String> titles = const {};
    try {
      final titleLoader = widget.bookTitlesLoader ?? _loadLocalBookTitles;
      titles = await titleLoader();
    } catch (_) {
      titles = const {};
    }
    return _ReadingStatisticsData(stats: stats, bookTitles: titles);
  }

  Future<Map<String, String>> _loadLocalBookTitles() async {
    final isar = Isar.getInstance();
    if (isar == null) return const {};
    final entries = await isar.entrys.where().findAll();
    return buildBookTitleIndex(entries);
  }

  void _load() {
    setState(() {
      _future = _createFuture();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Estadísticas de lectura',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: _load,
            icon: Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ReadingSyncStatusBanner(controller: _controller),
              const SizedBox(height: 12),
              FutureBuilder<_ReadingStatisticsData>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return _errorCard(context, theme, snapshot.error);
                  }
                  final data = snapshot.data ??
                      const _ReadingStatisticsData(
                        stats: ReadingStatisticsDto(),
                        bookTitles: {},
                      );
                  return _statsContent(
                    context,
                    theme,
                    data.stats,
                    data.bookTitles,
                  );
                },
              ),
              const SizedBox(height: 12),
              const AchievementsShowcase(),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorCard(BuildContext context, ThemeData theme, Object? error) {
    final message = error is AnnotationApiException
        ? readingSyncErrorMessage(error)
        : error is FormatException
            ? 'Respuesta inesperada del plugin Jellybris.'
            : 'No se pudieron cargar las estadísticas de lectura.';
    final unavailable =
        error is AnnotationApiException && error.isPluginUnavailable;
    return Card(
      key: Key('readingStatsErrorCard'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  unavailable ? Icons.cloud_off_outlined : Icons.error_outline,
                  color: unavailable
                      ? Colors.orange.shade800
                      : theme.colorScheme.error,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    unavailable
                        ? 'Sincronización no disponible'
                        : 'No se pudieron cargar las estadísticas',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            SizedBox(height: 10),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            SizedBox(height: 12),
            FilledButton.tonalIcon(
              key: Key('readingStatsRetryButton'),
              onPressed: _load,
              icon: Icon(Icons.refresh),
              label: Text(context.l10n.actionRetry),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statsContent(
    BuildContext context,
    ThemeData theme,
    ReadingStatisticsDto stats,
    Map<String, String> bookTitles,
  ) {
    final cards = [
      _StatCard(
        icon: Icons.schedule_rounded,
        label: 'Tiempo total',
        value: formatReadingDuration(stats.totalReadingSeconds),
      ),
      _StatCard(
        icon: Icons.menu_book_rounded,
        label: 'Sesiones',
        value: '${stats.totalSessions}',
      ),
      _StatCard(
        icon: Icons.task_alt_rounded,
        label: 'Libros terminados',
        value: '${stats.booksFinished}',
      ),
      _StatCard(
        icon: Icons.calendar_today_rounded,
        label: 'Media diaria',
        value: formatReadingDuration(stats.dailyAverageSeconds),
      ),
      _StatCard(
        icon: Icons.local_fire_department_rounded,
        label: 'Racha actual',
        value: '${stats.currentStreakDays} días',
      ),
      _StatCard(
        icon: Icons.emoji_events_rounded,
        label: 'Racha más larga',
        value: '${stats.longestStreakDays} días',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 700
                ? 3
                : constraints.maxWidth >= 440
                    ? 2
                    : 2;
            const spacing = 10.0;
            final width =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final card in cards)
                  SizedBox(
                    width: width,
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(card.icon,
                                    size: 17, color: theme.colorScheme.primary),
                                SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    card.label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 8),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                card.value,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        SizedBox(height: 18),
        Text(
          'ÚLTIMOS 30 DÍAS',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        SizedBox(height: 8),
        Card(
          key: Key('readingStatsLast30Days'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: _Last30DaysChart(days: stats.last30Days),
          ),
        ),
        SizedBox(height: 18),
        Text(
          'TIEMPO POR LIBRO',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
        SizedBox(height: 8),
        Card(
          key: Key('readingStatsTimePerBook'),
          child: stats.timePerBook.isEmpty
              ? Padding(
                  padding: EdgeInsets.all(18),
                  child: Text(context.l10n.noReadingTimePerBook),
                )
              : Column(
                  children: [
                    for (var index = 0;
                        index < stats.timePerBook.length;
                        index++) ...[
                      if (index > 0) Divider(height: 1),
                      Builder(builder: (context) {
                        final book = stats.timePerBook[index];
                        final title = bookTitles[book.itemId] ??
                            bookTitles[canonicalItemId(book.itemId)] ??
                            bookTitles[compactItemId(book.itemId)] ??
                            _fallbackBookTitle(book.itemId);
                        final sessionsLabel =
                            book.sessions == 1 ? '1 sesión' : '${book.sessions} sesiones';
                        return ListTile(
                          dense: true,
                          leading: Icon(Icons.book_outlined),
                          title: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(sessionsLabel),
                          trailing: Text(
                            formatReadingDuration(book.readingSeconds),
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
        ),
        SizedBox(height: 24),
      ],
    );
  }
}

class _Last30DaysChart extends StatelessWidget {
  final List<DailyReadingStatisticsDto> days;

  const _Last30DaysChart({required this.days});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (days.isEmpty) {
      return Text(context.l10n.noLast30DaysData);
    }
    final maxSeconds = days.fold<int>(
      0,
      (max, day) => day.readingSeconds > max ? day.readingSeconds : max,
    );
    final total = days.fold<int>(0, (sum, day) => sum + day.readingSeconds);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 84,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final day in days)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.2),
                    child: Tooltip(
                      message:
                          '${_formatDay(day.date)}: ${formatReadingDuration(day.readingSeconds)}',
                      child: Container(
                        height: maxSeconds == 0
                            ? 3
                            : 8 + 68 * (day.readingSeconds / maxSeconds),
                        decoration: BoxDecoration(
                          color: day.readingSeconds > 0
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant
                                  .withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 8),
        Text(
          '${_formatDay(days.first.date)} — ${_formatDay(days.last.date)} · '
          '${formatReadingDuration(total)} en 30 días',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  static String _formatDay(DateTime date) {
    final utc = date.toUtc();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(utc.day)}/${two(utc.month)}';
  }
}

class _StatCard {
  final IconData icon;
  final String label;
  final String value;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
  });
}

String _fallbackBookTitle(String itemId) {
  final trimmed = itemId.trim();
  if (trimmed.isEmpty) return 'Libro desconocido';
  final short = trimmed.length > 8 ? trimmed.substring(0, 8) : trimmed;
  return 'Libro $short';
}

String formatReadingDuration(num seconds) {
  final total = seconds.isFinite && seconds > 0 ? seconds.round() : 0;
  if (total < 60) return '$total s';
  if (total < 3600) return '${total ~/ 60} min';
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  return minutes == 0 ? '$hours h' : '$hours h $minutes min';
}
