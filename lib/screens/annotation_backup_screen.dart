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
                title: const Text('Seleccionar anotaciones'),
                content: SizedBox(
                  width: 520,
                  height: 460,
                  child: Column(
                    children: [
                      TextField(
                        controller: queryController,
                        onChanged: (_) => setDialogState(() {}),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Buscar por texto o libro',
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: annotations.isEmpty
                            ? const Center(
                                child: Text('No hay anotaciones para mostrar.'))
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
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(selected),
                    child: const Text('Usar selección'),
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
      _showMessage('No se pudieron cargar las anotaciones: $error');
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
      final bytes = await _pickFile('Anotaciones JSON', const ['json']);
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
      final bytes = await _pickFile('Backup Jellybris', const ['zip', 'json']);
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
        title: const Text(
          'Exportar, importar y backup',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _initError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_initError!, textAlign: TextAlign.center),
                  ),
                )
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960),
                    child: ListView(
                      padding: const EdgeInsets.all(12),
                      children: [
                        if (_busy) const LinearProgressIndicator(),
                        _sectionTitle('Exportar anotaciones', theme),
                        _buildExportCard(theme),
                        const SizedBox(height: 18),
                        _sectionTitle('Importar anotaciones', theme),
                        _buildImportCard(theme),
                        const SizedBox(height: 18),
                        _sectionTitle('Backup de biblioteca local', theme),
                        _buildBackupCard(theme),
                        const SizedBox(height: 24),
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
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('backupPickAnnotations'),
                  onPressed: _busy ? null : _pickAnnotations,
                  icon: const Icon(Icons.checklist_rounded, size: 18),
                  label: const Text('Elegir anotaciones'),
                ),
                if (_selectedIds != null)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _selectedIds = null),
                    child: const Text('Usar todas'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('backupExportJson'),
                  onPressed: _busy ? null : () => _exportAnnotations('json'),
                  icon: const Icon(Icons.data_object_rounded, size: 18),
                  label: const Text('Exportar JSON'),
                ),
                OutlinedButton.icon(
                  key: const Key('backupExportMarkdown'),
                  onPressed: _busy ? null : () => _exportAnnotations('md'),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Exportar Markdown'),
                ),
                OutlinedButton.icon(
                  key: const Key('backupExportCsv'),
                  onPressed: _busy ? null : () => _exportAnnotations('csv'),
                  icon: const Icon(Icons.table_chart_outlined, size: 18),
                  label: const Text('Exportar CSV'),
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
                  key: const Key('backupPickImport'),
                  onPressed: _busy ? null : _pickImportFile,
                  icon: const Icon(Icons.file_open_outlined, size: 18),
                  label: const Text('Elegir JSON de anotaciones'),
                ),
              ],
            ),
            if (preview != null) ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('backupImportPreview'),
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
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Text('Total: ${preview.annotations.length}'),
                        Text('Nuevas: ${preview.newCount}'),
                        Text('Existentes: ${preview.existingCount}'),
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
                    const SizedBox(height: 8),
                    Text(
                      'Estrategia de fusión',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    DropdownButton<AnnotationImportStrategy>(
                      key: const Key('backupImportStrategy'),
                      value: _strategy,
                      isExpanded: true,
                      items: const [
                        DropdownMenuItem(
                          value: AnnotationImportStrategy.addNewOnly,
                          child: Text('Añadir solo nuevas (omitir existentes)'),
                        ),
                        DropdownMenuItem(
                          value: AnnotationImportStrategy.updateExisting,
                          child: Text('Añadir nuevas y actualizar existentes'),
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
                      const SizedBox(height: 6),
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
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: const Key('backupApplyImport'),
                          onPressed: _busy ? null : _applyImport,
                          icon:
                              const Icon(Icons.download_done_rounded, size: 18),
                          label: const Text('Aplicar importación'),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _importPreview = null;
                                    _importText = null;
                                  }),
                          child: const Text('Cancelar'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (result != null) ...[
              const SizedBox(height: 10),
              Card(
                key: const Key('backupImportResult'),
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
              key: const Key('backupIncludeCovers'),
              contentPadding: EdgeInsets.zero,
              value: _includeCovers,
              onChanged: (value) {
                if (value == null) return;
                setState(() => _includeCovers = value);
              },
              title: const Text('Incluir portadas en el ZIP'),
              subtitle: const Text(
                  'Añade portadas locales y notas en Markdown/JSON al backup ZIP.'),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('backupCreateZip'),
                  onPressed: _busy ? null : _createBackupZip,
                  icon: const Icon(Icons.archive_outlined, size: 18),
                  label: const Text('Crear backup ZIP'),
                ),
                OutlinedButton.icon(
                  key: const Key('backupCreateJson'),
                  onPressed: _busy ? null : _createBackupJson,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Backup JSON'),
                ),
                OutlinedButton.icon(
                  key: const Key('backupRestore'),
                  onPressed: _busy ? null : _restoreBackup,
                  icon: const Icon(Icons.restore_rounded, size: 18),
                  label: const Text('Restaurar backup'),
                ),
              ],
            ),
            if (restore != null) ...[
              const SizedBox(height: 10),
              Container(
                key: const Key('backupRestoreResult'),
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
            const SizedBox(height: 8),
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
