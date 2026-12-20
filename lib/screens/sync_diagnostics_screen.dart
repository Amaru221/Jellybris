// Sync health diagnostics screen (E7-T4): last sync, pending per book,
// conflicts, recent errors, plugin/session status, "Sincronizar ahora",
// per-item retry and actionable causes.

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/sync_error_record.dart';
import 'package:jellybris/screens/annotation_conflicts_screen.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_session_tracker.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/sync_diagnostics_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/l10n/l10n.dart';

typedef SyncDiagnosticsReportLoader = Future<SyncHealthReport> Function();
typedef SyncDiagnosticsSyncNowHandler = Future<void> Function();
typedef SyncDiagnosticsRetryItemHandler = Future<void> Function(
  String itemId,
);

class SyncDiagnosticsScreen extends StatefulWidget {
  final SyncDiagnosticsReportLoader? reportLoader;
  final AnnotationSyncController? annotationController;
  final ReadingSyncController? readingController;
  final String? userId;
  final SyncDiagnosticsSyncNowHandler? onSyncNow;
  final SyncDiagnosticsRetryItemHandler? onRetryItem;
  final VoidCallback? onOpenConflicts;

  const SyncDiagnosticsScreen({
    super.key,
    this.reportLoader,
    this.annotationController,
    this.readingController,
    this.userId,
    this.onSyncNow,
    this.onRetryItem,
    this.onOpenConflicts,
  });

  @override
  State<SyncDiagnosticsScreen> createState() => _SyncDiagnosticsScreenState();
}

class _SyncDiagnosticsScreenState extends State<SyncDiagnosticsScreen> {
  SyncHealthReport? _report;
  bool _loading = true;
  String? _error;
  bool _syncing = false;
  String? _retryingItemId;

  AnnotationSyncController get _annotationController =>
      widget.annotationController ?? AnnotationSyncController.instance;

  ReadingSyncController get _readingController =>
      widget.readingController ?? ReadingSyncController.instance;

  @override
  void initState() {
    super.initState();
    _annotationController.addListener(_onControllerChanged);
    _readingController.addListener(_onControllerChanged);
    unawaited(_load());
  }

  @override
  void dispose() {
    _annotationController.removeListener(_onControllerChanged);
    _readingController.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    unawaited(_load(silent: true));
  }

  Future<SyncHealthReport> _buildDefaultReport() async {
    final isar = Isar.getInstance();
    if (isar == null) {
      throw StateError('La base de datos local no está disponible.');
    }
    final prefs = await SharedPreferences.getInstance();
    final userId =
        widget.userId?.trim() ?? prefs.getString('UserId')?.trim() ?? '';
    final session = SyncSessionDiagnostics.fromPreferences(
      prefs,
      activeSessionId: ReadingSessionTracker.instance.sessionId,
    );
    final service = SyncDiagnosticsService(isar: isar);
    return service.buildReport(
      userId: userId,
      annotationState: _annotationController.uiState,
      readingState: _readingController.uiState,
      session: session,
    );
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final report = widget.reportLoader != null
          ? await widget.reportLoader!()
          : await _buildDefaultReport();
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$error';
      });
    }
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    setState(() => _syncing = true);
    try {
      if (widget.onSyncNow != null) {
        await widget.onSyncNow!();
      } else {
        await Future.wait([
          _annotationController.syncNow(),
          _readingController.syncNow(),
          ReaderSettingsController.instance.syncNow(),
        ]);
      }
    } catch (_) {
      // Errors are reflected in controller state and the reloaded report.
    }
    if (!mounted) return;
    setState(() => _syncing = false);
    await _load(silent: true);
  }

  Future<void> _retryItem(String itemId) async {
    if (_retryingItemId != null) return;
    setState(() => _retryingItemId = itemId);
    try {
      if (widget.onRetryItem != null) {
        await widget.onRetryItem!(itemId);
      } else {
        await _annotationController.retryItem(itemId);
        await _readingController.retryItem(itemId);
      }
    } catch (_) {
      // Errors are reflected in controller state and the reloaded report.
    }
    if (!mounted) return;
    setState(() => _retryingItemId = null);
    await _load(silent: true);
  }

  Future<void> _openConflicts() async {
    if (widget.onOpenConflicts != null) {
      widget.onOpenConflicts!();
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => AnnotationConflictsScreen()),
      );
    }
    if (!mounted) return;
    await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Diagnóstico de sincronización',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            key: Key('syncDiagnosticsRefresh'),
            tooltip: 'Actualizar',
            onPressed: () => unawaited(_load()),
            icon: Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error_outline_rounded,
                            color: theme.colorScheme.error, size: 40),
                        SizedBox(height: 10),
                        Text(
                          'No se pudo cargar el diagnóstico: $_error',
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => unawaited(_load()),
                          icon: Icon(Icons.refresh_rounded),
                          label: Text(context.l10n.actionRetry),
                        ),
                      ],
                    ),
                  ),
                )
              : _buildContent(context, theme, _report!),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ThemeData theme,
    SyncHealthReport report,
  ) {
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 960),
          child: ListView(
            physics: AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            children: [
              _buildSummaryCard(theme, report),
              SizedBox(height: 18),
              _sectionTitle('Sesión y plugin', theme),
              _buildSessionCard(theme, report),
              SizedBox(height: 18),
              _sectionTitle('Pendientes por libro', theme),
              _buildPendingSection(theme, report),
              SizedBox(height: 18),
              _sectionTitle('Conflictos', theme),
              _buildConflictsCard(theme, report),
              SizedBox(height: 18),
              _sectionTitle('Errores recientes', theme),
              _buildErrorsCard(theme, report),
              SizedBox(height: 18),
              _sectionTitle('Causas y acciones', theme),
              _buildIssuesSection(theme, report),
              SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String text, ThemeData theme) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
        child: Text(
          text.toUpperCase(),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      );

  Color _levelColor(ThemeData theme, SyncHealthLevel level) {
    switch (level) {
      case SyncHealthLevel.healthy:
        return Colors.green.shade700;
      case SyncHealthLevel.attention:
        return Colors.orange.shade800;
      case SyncHealthLevel.critical:
        return theme.colorScheme.error;
    }
  }

  IconData _levelIcon(SyncHealthLevel level) {
    switch (level) {
      case SyncHealthLevel.healthy:
        return Icons.check_circle_outline_rounded;
      case SyncHealthLevel.attention:
        return Icons.warning_amber_rounded;
      case SyncHealthLevel.critical:
        return Icons.error_outline_rounded;
    }
  }

  Widget _metricChip(
    ThemeData theme,
    String label, {
    Key? key,
    Color? color,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: (color ?? theme.colorScheme.primary).withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (color ?? theme.colorScheme.primary).withValues(alpha: 0.30),
        ),
      ),
      child: Text(
        label,
        softWrap: true,
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: color ?? theme.colorScheme.onSurface,
        ),
      ),
    );
  }

  Widget _buildSummaryCard(ThemeData theme, SyncHealthReport report) {
    final levelColor = _levelColor(theme, report.level);
    final syncing = _syncing ||
        report.annotationState.isSyncing ||
        report.readingState.isSyncing;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(_levelIcon(report.level), color: levelColor, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.levelLabel,
                        key: Key('syncDiagnosticsStatus'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: levelColor,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Actualizado: ${_formatDateTime(report.generatedAt)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _metricChip(
                  theme,
                  'Última sincronización: ${_formatDateTime(report.lastSyncedAt) ?? 'Nunca'}',
                  key: Key('syncDiagnosticsLastSync'),
                ),
                _metricChip(
                  theme,
                  'Pendientes: ${report.pendingTotal}',
                  key: Key('syncDiagnosticsPendingTotal'),
                  color: report.pendingTotal > 0
                      ? Colors.orange.shade800
                      : Colors.green.shade700,
                ),
                _metricChip(
                  theme,
                  'Conflictos: ${report.conflictCount}',
                  key: Key('syncDiagnosticsConflicts'),
                  color: report.conflictCount > 0
                      ? theme.colorScheme.error
                      : Colors.green.shade700,
                ),
                _metricChip(
                  theme,
                  report.pluginStatusLabel,
                  key: Key('syncDiagnosticsPluginStatus'),
                  color: report.pluginStatus == SyncPluginStatus.available
                      ? Colors.green.shade700
                      : report.pluginStatus == SyncPluginStatus.unknown
                          ? Colors.orange.shade800
                          : theme.colorScheme.error,
                ),
                _metricChip(
                  theme,
                  _sessionLabel(report.session),
                  key: Key('syncDiagnosticsSessionStatus'),
                  color: report.session.authenticated
                      ? Colors.green.shade700
                      : theme.colorScheme.error,
                ),
              ],
            ),
            SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: Key('syncDiagnosticsSyncNow'),
                  onPressed: _syncing ? null : _syncNow,
                  icon: syncing
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(Icons.sync_rounded, size: 18),
                  label:
                      Text(_syncing ? 'Sincronizando…' : 'Sincronizar ahora'),
                ),
                OutlinedButton.icon(
                  onPressed: () => unawaited(_load()),
                  icon: Icon(Icons.refresh_rounded, size: 18),
                  label: Text(context.l10n.refreshDiagnostics),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _sessionLabel(SyncSessionDiagnostics session) {
    if (!session.configured) return 'Sin sesión';
    if (!session.authenticated) return 'Sesión sin credenciales';
    return 'Sesión activa';
  }

  Widget _buildSessionCard(ThemeData theme, SyncHealthReport report) {
    final session = report.session;
    final annotationPhase = _phaseLabel(report.annotationState.phase.name);
    final readingPhase = _phaseLabel(report.readingState.phase.name);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _infoRow(theme, Icons.person_outline_rounded, 'Sesión',
                _sessionLabel(session)),
            if (session.serverUrl.isNotEmpty)
              _infoRow(
                  theme, Icons.dns_outlined, 'Servidor', session.serverUrl),
            if (session.userId.isNotEmpty)
              _infoRow(theme, Icons.badge_outlined, 'Usuario', session.userId),
            _infoRow(
              theme,
              Icons.menu_book_outlined,
              'Sesión de lectura',
              session.activeSessionId == null ||
                      session.activeSessionId!.isEmpty
                  ? 'Sin sesión de lectura activa'
                  : session.activeSessionId!,
            ),
            Divider(height: 20),
            _infoRow(
              theme,
              report.pluginStatus == SyncPluginStatus.available
                  ? Icons.extension_rounded
                  : Icons.extension_off_rounded,
              'Plugin Jellybris',
              report.pluginStatusLabel,
              valueColor: report.pluginStatus == SyncPluginStatus.available
                  ? Colors.green.shade700
                  : report.pluginStatus == SyncPluginStatus.unknown
                      ? Colors.orange.shade800
                      : theme.colorScheme.error,
            ),
            _infoRow(
                theme, Icons.notes_rounded, 'Anotaciones', annotationPhase),
            _infoRow(
                theme, Icons.auto_stories_outlined, 'Progreso', readingPhase),
            if (report.annotationState.errorMessage != null)
              _infoRow(
                theme,
                Icons.error_outline_rounded,
                'Error de anotaciones',
                report.annotationState.errorMessage!,
                valueColor: theme.colorScheme.error,
              ),
            if (report.readingState.errorMessage != null)
              _infoRow(
                theme,
                Icons.error_outline_rounded,
                'Error de progreso',
                report.readingState.errorMessage!,
                valueColor: theme.colorScheme.error,
              ),
          ],
        ),
      ),
    );
  }

  String _phaseLabel(String name) {
    switch (name) {
      case 'idle':
        return 'Sin actividad';
      case 'syncing':
        return 'Sincronizando';
      case 'synced':
        return 'Sincronizado';
      case 'pluginUnavailable':
        return 'Plugin no disponible';
      case 'error':
        return 'Error';
      default:
        return name;
    }
  }

  Widget _infoRow(
    ThemeData theme,
    IconData icon,
    String label,
    String value, {
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 1),
                Text(
                  value,
                  softWrap: true,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: valueColor,
                    fontWeight: valueColor != null ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingSection(ThemeData theme, SyncHealthReport report) {
    if (report.pendingBooks.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.check_circle_outline_rounded,
                  color: Colors.green.shade700),
              SizedBox(width: 10),
              Expanded(
                child: Text(context.l10n.noPendingSyncChanges),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        for (final book in report.pendingBooks)
          Card(
            key: Key('syncDiagnosticsPending-${book.itemId}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.book_outlined,
                          color: theme.colorScheme.primary),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          book.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 6),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Text(context.l10n.progressCount('${book.progressCount}')),
                      Text(context.l10n.settingsCount('${book.blobCount}')),
                      Text(context.l10n.annotationsCount('${book.annotationCount}')),
                      Text(context.l10n.totalCount('${book.total}')),
                      if (book.latestChangeAt != null)
                        Text(
                            'Último cambio: ${_formatDateTime(book.latestChangeAt)}'),
                    ],
                  ),
                  SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        key: Key('syncDiagnosticsRetry-${book.itemId}'),
                        onPressed: _retryingItemId == null
                            ? () => _retryItem(book.itemId)
                            : null,
                        icon: _retryingItemId == book.itemId
                            ? SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(Icons.refresh_rounded, size: 16),
                        label: Text(_retryingItemId == book.itemId
                            ? 'Reintentando…'
                            : 'Reintentar este libro'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildConflictsCard(ThemeData theme, SyncHealthReport report) {
    final hasConflicts = report.conflictCount > 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.sync_problem_outlined,
                  color: hasConflicts
                      ? theme.colorScheme.error
                      : Colors.green.shade700,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    hasConflicts
                        ? (report.conflictCount == 1
                            ? 'Hay 1 conflicto pendiente de resolver.'
                            : 'Hay ${report.conflictCount} conflictos pendientes de resolver.')
                        : 'No hay conflictos pendientes.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (hasConflicts) ...[
              SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonalIcon(
                  key: Key('syncDiagnosticsOpenConflicts'),
                  onPressed: () => unawaited(_openConflicts()),
                  icon: Icon(Icons.compare_arrows_rounded, size: 18),
                  label: Text(context.l10n.reviewConflicts),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildErrorsCard(ThemeData theme, SyncHealthReport report) {
    if (report.recentErrors.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.verified_outlined, color: Colors.green.shade700),
              SizedBox(width: 10),
              Expanded(child: Text(context.l10n.noRecentErrors)),
            ],
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          children: [
            for (var i = 0; i < report.recentErrors.length; i++)
              _buildErrorTile(theme, report.recentErrors[i], i),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorTile(
    ThemeData theme,
    SyncErrorRecord error,
    int index,
  ) {
    final sourceLabel = switch (error.source) {
      SyncErrorSource.annotations => 'Anotaciones',
      SyncErrorSource.reading => 'Progreso y ajustes',
      SyncErrorSource.session => 'Sesión',
    };
    return ListTile(
      key: Key('syncDiagnosticsError-$index'),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      leading: Icon(Icons.error_outline_rounded,
          color: theme.colorScheme.error, size: 20),
      title: Text(
        '$sourceLabel · ${error.code}',
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(error.message, softWrap: true),
          SizedBox(height: 2),
          Text(
            _formatDateTime(error.occurredAt) ?? '',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIssuesSection(ThemeData theme, SyncHealthReport report) {
    if (report.issues.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.check_circle_outline_rounded,
                  color: Colors.green.shade700),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Sin incidencias detectadas. La sincronización está al día.',
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        for (final issue in report.issues)
          Card(
            key: Key('syncDiagnosticsIssue-${issue.code}'),
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    issue.severity == SyncDiagnosticSeverity.critical
                        ? Icons.error_outline_rounded
                        : Icons.warning_amber_rounded,
                    color: issue.severity == SyncDiagnosticSeverity.critical
                        ? theme.colorScheme.error
                        : Colors.orange.shade800,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          issue.title,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 3),
                        Text(issue.description, softWrap: true),
                        SizedBox(height: 6),
                        Text(
                          'Acción: ${issue.actionLabel}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static String? _formatDateTime(DateTime? value) {
    if (value == null) return null;
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} '
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }
}
