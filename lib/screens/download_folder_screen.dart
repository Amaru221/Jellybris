// In-app browser for the downloads folder. Android/iOS store downloads inside
// the app sandbox, so `xdg-open`/explorer cannot launch them; this screen lets
// the user inspect the same folder structure and copy file paths.

import 'dart:io';

import 'package:jellybris/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

class DownloadFolderScreen extends StatefulWidget {
  final String rootPath;

  const DownloadFolderScreen({super.key, required this.rootPath});

  @override
  State<DownloadFolderScreen> createState() => _DownloadFolderScreenState();
}

class _DownloadFolderScreenState extends State<DownloadFolderScreen> {
  late String _currentPath;
  bool _loading = true;
  String? _error;
  List<_FolderItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _currentPath = widget.rootPath;
    _load();
  }

  bool get _atRoot =>
      p.equals(p.normalize(_currentPath), p.normalize(widget.rootPath));

  void _load() {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final dir = Directory(_currentPath);
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      final items = <_FolderItem>[];
      for (final entity in dir.listSync(followLinks: false)) {
        final name = p.basename(entity.path);
        if (name.startsWith('.')) continue;
        if (entity is Directory) {
          items.add(_FolderItem(entity: entity, name: name, isDirectory: true));
        } else if (entity is File) {
          var size = 0;
          try {
            size = entity.lengthSync();
          } catch (_) {}
          items.add(_FolderItem(
            entity: entity,
            name: name,
            isDirectory: false,
            size: size,
          ));
        }
      }
      items.sort((a, b) {
        if (a.isDirectory != b.isDirectory) return a.isDirectory ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _goBack() {
    if (_atRoot) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _currentPath = p.dirname(_currentPath));
    _load();
  }

  Future<void> _openItem(_FolderItem item) async {
    if (item.isDirectory) {
      setState(() => _currentPath = item.entity.path);
      _load();
      return;
    }
    if (!mounted) return;
    final loc = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(item.name, overflow: TextOverflow.ellipsis),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_formatBytes(item.size)),
            const SizedBox(height: 10),
            SelectableText(item.entity.path),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(loc?.ok ?? 'OK'),
          ),
        ],
      ),
    );
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    final kb = bytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
    final gb = mb / 1024;
    return '${gb.toStringAsFixed(2)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: _goBack,
        ),
        title: Text(loc?.downloads ?? 'Downloads'),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              border: Border(
                bottom: BorderSide(color: theme.dividerColor),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.folder_outlined,
                    size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    _currentPath,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      )
                    : _items.isEmpty
                        ? Center(
                            child: Text(
                              'Carpeta vacía',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: _items.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1, indent: 64),
                            itemBuilder: (context, index) {
                              final item = _items[index];
                              return ListTile(
                                leading: Icon(
                                  item.isDirectory
                                      ? Icons.folder_rounded
                                      : Icons.insert_drive_file_outlined,
                                  color: item.isDirectory
                                      ? theme.colorScheme.primary
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                                title: Text(
                                  item.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: item.isDirectory
                                    ? null
                                    : Text(_formatBytes(item.size)),
                                trailing: item.isDirectory
                                    ? const Icon(Icons.chevron_right_rounded)
                                    : null,
                                onTap: () => _openItem(item),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

class _FolderItem {
  final FileSystemEntity entity;
  final String name;
  final bool isDirectory;
  final int size;

  const _FolderItem({
    required this.entity,
    required this.name,
    required this.isDirectory,
    this.size = 0,
  });
}
