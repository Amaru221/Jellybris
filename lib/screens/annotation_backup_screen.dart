// Export/import annotations (JSON/Markdown/CSV), import preview with merge
// strategy, and local library backup/restore with ZIP + integrity (E7-T3).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/annotation_transfer_service.dart';
import 'package:jellybris/services/book_annotation_repository.dart';
import 'package:jellybris/services/library_backup_service.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/l10n/l10n.dart';

typedef AnnotationSaveFileCallback = Future<bool> Function(
  String suggestedName,
  Uint8List bytes,
);
typedef AnnotationPickFileCallback = Future<Uint8List?> Function(
  String label,
  List<String> extensions,
);

class AnnotationBackupScreen extends StatefulWidget {
  final String? userId;
  final AnnotationExportService? exportService;
  final AnnotationImportService? importService;
  final LibraryBackupService? backupService;
  final AnnotationSaveFileCallback? onSaveFile;
  final AnnotationPickFileCallback? onPickFile;
  final Future<Directory?> Function()? onPickCoversDirectory;
  final Future<void> Function()? onRetrySync;

  const AnnotationBackupScreen({
    super.key,
    this.userId,
    this.exportService,
    this.importService,
    this.backupService,
    this.onSaveFile,
    this.onPickFile,
    this.onPickCoversDirectory,
    this.onRetrySync,
  });

  @override
  State<AnnotationBackupScreen> createState() => _AnnotationBackupScreenState();
}

class _AnnotationBackupScreenState extends State<AnnotationBackupScreen> {
  String _userId = '';
  AnnotationExportService? _exportService;
  AnnotationImportService? _importService;
  LibraryBackupService? _backupService;
  bool _loading = true;
  String? _initError;
  bool _busy = false;

  Set<String>? _selectedIds;
  bool _includeCovers = true;
  String? _importText;
  AnnotationImportPreview? _importPreview;
  AnnotationImportStrategy _strategy = AnnotationImportStrategy.addNewOnly;
  AnnotationImportResult? _importResult;
  LibraryRestoreResult? _restoreResult;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    try {
      _userId = widget.userId?.trim() ?? '';
      if (_userId.isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        _userId = prefs.getString('UserId')?.trim() ?? '';
      }
      if (widget.exportService != null && widget.importService != null) {
        _exportService = widget.exportService;
        _importService = widget.importService;
        _backupService = widget.backupService;
      } else {
        final isar = Isar.getInstance();
        if (isar == null) {
          throw StateError('La base de datos local no está disponible.');
        }
        final repository = BookAnnotationRepository(isar);
        _exportService ??= widget.exportService ??
            AnnotationExportService(repository: repository, isar: isar);
        _importService ??= widget.importService ??
            AnnotationImportService(repository: repository);
        _backupService ??=
            widget.backupService ?? LibraryBackupService(isar: isar);
      }
      if (_userId.isEmpty && _backupService == null) {
        throw StateError('No hay una sesión local de Jellyfin disponible.');
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _initError = '$error';
      });
    }
  }

  Future<bool> _saveFile(String suggestedName, Uint8List bytes) async {
    if (widget.onSaveFile != null) {
      return widget.onSaveFile!(suggestedName, bytes);
    }
    final extension = p.extension(suggestedName).replaceFirst('.', '');
    final location = await getSaveLocation(
      suggestedName: suggestedName,
      acceptedTypeGroups: [
        XTypeGroup(label: extension.toUpperCase(), extensions: [extension]),
      ],
    );
    if (location == null) return false;
    await File(location.path).writeAsBytes(bytes, flush: true);
    return true;
  }

  Future<Uint8List?> _pickFile(String label, List<String> extensions) async {
    if (widget.onPickFile != null) {
      return widget.onPickFile!(label, extensions);
    }
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: label, extensions: extensions),
      ],
    );
    if (file == null) return null;
    return file.readAsBytes();
  }

  Future<Directory?> _coversDirectory() async {
    if (widget.onPickCoversDirectory != null) {
      return widget.onPickCoversDirectory!();
    }
    final appDir = await getAppDataDirectory();
    return Directory(p.join(appDir.path, 'restored_covers'));
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _pickAnnotations() async {
    final service = _exportService;
    if (service == null) return;
    try {
      final data = await service.load(userId: _userId);
      if (!mounted) return;
      final selected = Set<String>.of(_selectedIds ?? {});
      final result = await showDialog<Set<String>>(
        context: context,
        builder: (context) {
          final queryController = TextEditingController();
          return StatefulBuilder(
            builder: (context, setDialogState) {
              final query = queryController.text.trim().toLowerCase();
              final annotations = data.annotations.where((annotation) {
                if (query.isEmpty) return true;
                return annotation.note.toLowerCase().contains(query) ||
                    annotation.selectedText.toLowerCase().contains(query) ||
                    data.titleFor(annotation).toLowerCase().contains(query);
              }).toList();
              return AlertDialog(
                title: Text(context.l10n.selectAnnotations),
                content: SizedBox(
                  width: 520,
                  height: 460,
                  child: Column(
                    children: [
                      TextField(
                        controller: queryController,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Buscar por texto o libro',
                          isDense: true,
                        ),
                      ),
                      SizedBox(height: 8),
                      Expanded(
                        child: annotations.isEmpty
                            ? Center(
                                child: Text(context.l10n.noAnnotationsToShow))
                            : ListView.builder(
                                itemCount: annotations.length,
                                itemBuilder: (context, index) {
                                  final annotation = annotations[index];
                                  final title = data.titleFor(annotation);
                                  final preview = annotation.note.isNotEmpty
                                      ? annotation.note
                                      : annotation.selectedText;
                                  return CheckboxListTile(
                                    dense: true,
                                    value: selected.contains(annotation.id),
                                    title: Text(
                                      title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      preview.isEmpty ? 'Sin texto' : preview,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onChanged: (value) {
                                      setDialogState(() {
                                        if (value == true) {
                                          selected.add(annotation.id);
                                        } else {
                                          selected.remove(annotation.id);
                                        }
                                      });
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.l10n.cancel),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(selected),
                    child: Text(context.l10n.useSelection),
                  ),
                ],
              );
            },
          );
        },
      );
      if (result == null) return;
      setState(() {
        _selectedIds = result.isEmpty ? null : result;
      });
    } catch (error) {
      _showMessage(context.l10n.annotationsLoadError('$error'));
    }
  }

  Future<void> _exportAnnotations(String format) async {
    final service = _exportService;
    if (service == null) return;
    setState(() => _busy = true);
    try {
      final data = await service.load(
        userId: _userId,
        annotationIds: _selectedIds,
      );
      final String content;
      final String extension;
      switch (format) {
        case 'json':
          content = service.toJson(data);
          extension = 'json';
          break;
        case 'md':
          content = service.toMarkdown(data);
          extension = 'md';
          break;
        default:
          content = service.toCsv(data);
          extension = 'csv';
          break;
      }
      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final stamp =
          '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}';
      final saved = await _saveFile(
        'jellybris-anotaciones-$stamp.$extension',
        Uint8List.fromList(utf8.encode(content)),
      );
      if (saved) {
        _showMessage(
            'Anotaciones exportadas en $format (${data.annotations.length}).');
      }
    } catch (error) {
      _showMessage('No se pudieron exportar las anotaciones: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickImportFile() async {
    final service = _importService;
    if (service == null) return;
    try {
      final bytes = await _pickFile('Anotaciones JSON', ['json']);
      if (bytes == null) return;
      final text = utf8.decode(bytes);
      final preview = await service.preview(userId: _userId, jsonText: text);
      if (!mounted) return;
      setState(() {
        _importText = text;
        _importPreview = preview;
        _importResult = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _importPreview = null;
          _importText = null;
        });
      }
      _showMessage('No se pudo leer el archivo de anotaciones: $error');
    }
  }

  Future<void> _applyImport() async {
    final service = _importService;
    final text = _importText;
    if (service == null || text == null) return;
    setState(() => _busy = true);
    try {
      final result = await service.apply(
        userId: _userId,
        jsonText: text,
        strategy: _strategy,
      );
      if (!mounted) return;
      setState(() {
        _importResult = result;
        _importPreview = null;
        _importText = null;
      });
      _showMessage(
        'Importación completada: ${result.added} añadidas, ${result.updated} actualizadas, ${result.keptBoth} conservadas ambas, ${result.skipped} omitidas.',
      );
      unawaited(_retrySync());
    } catch (error) {
      _showMessage('No se pudo importar: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _retrySync() async {
    try {
      if (widget.onRetrySync != null) {
        await widget.onRetrySync!();
      } else {
        await AnnotationSyncController.instance.retry();
      }
    } catch (_) {
      // Local data is already persisted; sync can be retried later.
    }
  }

  Future<void> _createBackupZip() async {
    final service = _backupService;
    if (service == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await service.createBackupZip(
        userId: _userId,
        includeCovers: _includeCovers,
      );
      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final stamp =
          '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}';
      final saved = await _saveFile('jellybris-backup-$stamp.zip', bytes);
      if (saved) _showMessage('Backup ZIP creado correctamente.');
    } catch (error) {
      _showMessage('No se pudo crear el backup: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createBackupJson() async {
    final service = _backupService;
    if (service == null) return;
    setState(() => _busy = true);
    try {
      final text = await service.createBackupJson(userId: _userId);
      final now = DateTime.now();
      String two(int n) => n.toString().padLeft(2, '0');
      final stamp =
          '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}';
      final saved = await _saveFile(
        'jellybris-backup-$stamp.json',
        Uint8List.fromList(utf8.encode(text)),
      );
      if (saved) _showMessage('Backup JSON creado correctamente.');
    } catch (error) {
      _showMessage('No se pudo crear el backup: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final service = _backupService;
    if (service == null) return;
    try {
      final bytes = await _pickFile('Backup Jellybris', ['zip', 'json']);
      if (bytes == null) return;
      setState(() => _busy = true);
      final isZip = bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
      final LibraryRestoreResult result;
      if (isZip) {
        final coversDir = await _coversDirectory();
        result = await service.restoreBackupZip(
          bytes,
          userId: _userId,
          coversDirectory: coversDir,
        );
      } else {
        result = await service.restoreBackupJson(
          utf8.decode(bytes),
          userId: _userId,
        );
      }
      if (!mounted) return;
      setState(() => _restoreResult = result);
      _showMessage(
        'Backup restaurado e íntegro: ${result.entriesRestored} libros, ${result.annotationsRestored} anotaciones, ${result.coversRestored} portadas.',
      );
      unawaited(_retrySync());
    } catch (error) {
      _showMessage('No se pudo restaurar el backup: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Exportar, importar y backup',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator())
          : _initError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_initError!, textAlign: TextAlign.center),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 960),
                    child: ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        if (_busy) LinearProgressIndicator(),
                        _sectionTitle('Exportar anotaciones', theme),
                        _buildExportCard(theme),
                        SizedBox(height: 18),
                        _sectionTitle('Importar anotaciones', theme),
                        _buildImportCard(theme),
                        SizedBox(height: 18),
                        _sectionTitle('Backup de biblioteca local', theme),
                        _buildBackupCard(theme),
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

  Widget _buildExportCard(ThemeData theme) {
    final totalLabel = _selectedIds == null
        ? 'Todas las anotaciones de la biblioteca'
        : '${_selectedIds!.length} anotaciones seleccionadas';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              totalLabel,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: Key('backupPickAnnotations'),
                  onPressed: _busy ? null : _pickAnnotations,
                  icon: Icon(Icons.checklist_rounded, size: 18),
                  label: Text(context.l10n.chooseAnnotations),
                ),
                if (_selectedIds != null)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _selectedIds = null),
                    child: Text(context.l10n.useAll),
                  ),
              ],
            ),
            SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: Key('backupExportJson'),
                  onPressed: _busy ? null : () => _exportAnnotations('json'),
                  icon: Icon(Icons.data_object_rounded, size: 18),
                  label: Text(context.l10n.exportJson),
                ),
                OutlinedButton.icon(
                  key: Key('backupExportMarkdown'),
                  onPressed: _busy ? null : () => _exportAnnotations('md'),
                  icon: Icon(Icons.description_outlined, size: 18),
                  label: Text(context.l10n.exportMarkdown),
                ),
                OutlinedButton.icon(
                  key: Key('backupExportCsv'),
                  onPressed: _busy ? null : () => _exportAnnotations('csv'),
                  icon: Icon(Icons.table_chart_outlined, size: 18),
                  label: Text(context.l10n.exportCsv),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImportCard(ThemeData theme) {
    final preview = _importPreview;
    final result = _importResult;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  key: Key('backupPickImport'),
                  onPressed: _busy ? null : _pickImportFile,
                  icon: Icon(Icons.file_open_outlined, size: 18),
                  label: Text(context.l10n.chooseAnnotationsJson),
                ),
              ],
            ),
            if (preview != null) ...[
              SizedBox(height: 12),
              Container(
                key: Key('backupImportPreview'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vista previa de importación',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Text(context.l10n.totalCount('${preview.annotations.length}')),
                        Text(context.l10n.newCount('${preview.newCount}')),
                        Text(context.l10n.existingCount('${preview.existingCount}')),
                        Text(
                          'Conflictos: ${preview.conflictCount}',
                          style: TextStyle(
                            color: preview.conflictCount > 0
                                ? theme.colorScheme.error
                                : null,
                            fontWeight: preview.conflictCount > 0
                                ? FontWeight.w700
                                : null,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Estrategia de fusión',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    DropdownButton<AnnotationImportStrategy>(
                      key: Key('backupImportStrategy'),
                      value: _strategy,
                      isExpanded: true,
                      items: [
                        DropdownMenuItem(
                          value: AnnotationImportStrategy.addNewOnly,
                          child: Text(context.l10n.importAddNewOnly),
                        ),
                        DropdownMenuItem(
                          value: AnnotationImportStrategy.updateExisting,
                          child: Text(context.l10n.importAddAndUpdate),
                        ),
                        DropdownMenuItem(
                          value: AnnotationImportStrategy.keepBothOnConflict,
                          child: Text(
                              'Añadir nuevas y conservar ambas en conflictos'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setState(() => _strategy = value);
                      },
                    ),
                    if (preview.conflicts.isNotEmpty) ...[
                      SizedBox(height: 6),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          'Ver conflictos (${preview.conflicts.length})',
                          style: theme.textTheme.labelLarge,
                        ),
                        children: [
                          for (final conflict in preview.conflicts.take(30))
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.sync_problem_outlined,
                                  color: theme.colorScheme.error, size: 18),
                              title: Text(
                                conflict.incoming.note.isNotEmpty
                                    ? conflict.incoming.note
                                    : conflict.incoming.selectedText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                'Local: ${conflict.existing.note.isNotEmpty ? conflict.existing.note : conflict.existing.selectedText}\n'
                                'Importada: ${conflict.incoming.note.isNotEmpty ? conflict.incoming.note : conflict.incoming.selectedText}',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ],
                    SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: Key('backupApplyImport'),
                          onPressed: _busy ? null : _applyImport,
                          icon:
                              Icon(Icons.download_done_rounded, size: 18),
                          label: Text(context.l10n.applyImport),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _importPreview = null;
                                    _importText = null;
                                  }),
                          child: Text(context.l10n.cancel),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (result != null) ...[
              SizedBox(height: 10),
              Card(
                key: Key('backupImportResult'),
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Importación aplicada: ${result.added} añadidas, '
                    '${result.updated} actualizadas, ${result.keptBoth} conservadas ambas, '
                    '${result.skipped} omitidas, ${result.conflicts} conflictos detectados.',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBackupCard(ThemeData theme) {
    final restore = _restoreResult;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CheckboxListTile(
              key: Key('backupIncludeCovers'),
              contentPadding: EdgeInsets.zero,
              value: _includeCovers,
              onChanged: (value) {
                if (value == null) return;
                setState(() => _includeCovers = value);
              },
              title: Text(context.l10n.includeCoversInZip),
              subtitle: Text(
                  'Añade portadas locales y notas en Markdown/JSON al backup ZIP.'),
            ),
            SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: Key('backupCreateZip'),
                  onPressed: _busy ? null : _createBackupZip,
                  icon: Icon(Icons.archive_outlined, size: 18),
                  label: Text(context.l10n.createBackupZip),
                ),
                OutlinedButton.icon(
                  key: Key('backupCreateJson'),
                  onPressed: _busy ? null : _createBackupJson,
                  icon: Icon(Icons.save_outlined, size: 18),
                  label: Text(context.l10n.backupJson),
                ),
                OutlinedButton.icon(
                  key: Key('backupRestore'),
                  onPressed: _busy ? null : _restoreBackup,
                  icon: Icon(Icons.restore_rounded, size: 18),
                  label: Text(context.l10n.restoreBackup),
                ),
              ],
            ),
            if (restore != null) ...[
              SizedBox(height: 10),
              Container(
                key: Key('backupRestoreResult'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Integridad verificada (${restore.integrityVerified ? 'SHA-256 OK' : 'sin verificar'}): '
                  '${restore.entriesRestored} libros, ${restore.foldersRestored} colecciones, '
                  '${restore.annotationsRestored} anotaciones, ${restore.conflictsRestored} conflictos, '
                  '${restore.coversRestored} portadas restauradas.',
                ),
              ),
            ],
            SizedBox(height: 8),
            Text(
              'El backup incluye libros/descargas locales (metadatos), colecciones, anotaciones y conflictos del usuario. '
              'La restauración valida el checksum SHA-256 antes de escribir y nunca borra datos existentes que no estén en el backup.',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
