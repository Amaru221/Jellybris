// The purpose of this file is to provide an audio picker for the user to select
// an audio file to play along side the book they are reading.
//
// E3-T3: adapts to desktop (centered dialog with a constrained list) and
// mobile (modal bottom sheet / full screen list).

import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/widgets/roundedImageWithShadow.dart';

/// Width threshold from which the picker is shown as a centered dialog.
const double audioPickerDialogBreakpoint = 720;

/// Opens the audio picker adaptively: centered dialog on wide screens and a
/// modal bottom sheet on narrow/mobile screens. Returns the selected file path.
Future<String?> showAudioPicker(BuildContext context) {
  final wide = MediaQuery.sizeOf(context).width >= audioPickerDialogBreakpoint;
  if (wide) {
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => Dialog(
        key: const Key('audioPickerDialog'),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 560),
          child: SizedBox(
            height: 520,
            child: AudioPicker(
              embedded: true,
              onClose: () => Navigator.of(dialogContext).pop(),
            ),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (sheetContext) => FractionallySizedBox(
      heightFactor: 0.78,
      child: AudioPicker(
        embedded: true,
        onClose: () => Navigator.of(sheetContext).pop(),
      ),
    ),
  );
}

class AudioPicker extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onClose;

  const AudioPicker({super.key, this.embedded = false, this.onClose});

  @override
  _AudioPickerState createState() => _AudioPickerState();
}

class _AudioPickerState extends State<AudioPicker> {
  Future<List<Entry>> getAudioFiles() async {
    final isar = Isar.getInstance();
    if (isar == null) return [];
    return isar.entrys
        .filter()
        .typeEqualTo(EntryType.audiobook)
        .and()
        .downloadedEqualTo(true)
        .findAll();
  }

  void _close() {
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Widget _buildBody(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return FutureBuilder<List<Entry>>(
      future: getAudioFiles(),
      builder: (BuildContext context, AsyncSnapshot<List<Entry>> snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                '${loc?.error ?? 'Error'}: ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final files = snapshot.data!;
        if (files.isEmpty) {
          return Center(
            key: const Key('audioPickerEmpty'),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.library_music_outlined,
                    size: 56,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    loc?.noAudiobooksDownloaded ??
                        'No Audiobooks Downloaded',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    loc?.pleaseDownloadAudiobookFirst ??
                        'Please download an audiobook first',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _close,
                    child: Text(loc?.ok ?? 'Ok'),
                  ),
                ],
              ),
            ),
          );
        }
        final isWide = MediaQuery.sizeOf(context).width >= 600;
        return ListView.separated(
          key: const Key('audioPickerList'),
          padding: EdgeInsets.symmetric(
            horizontal: isWide ? 16 : 8,
            vertical: 8,
          ),
          itemCount: files.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (BuildContext context, int index) {
            final file = files[index];
            return ListTile(
              key: Key('audioPickerItem-$index'),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: isWide ? 8 : 4),
              leading: SizedBox(
                width: 44,
                height: 60,
                child: RoundedImageWithShadow(
                  imageUrl: file.imagePath,
                  ratio: 0.72,
                  radius: 5,
                ),
              ),
              title: Text(
                file.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.of(context).pop(file.filePath),
            );
          },
        );
      },
    );
  }

  Widget _buildContent(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final title = loc?.selectAudioFile ?? 'Select Audio File';
    if (!widget.embedded) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: _buildBody(context),
        ),
      );
    }
    return Material(
      key: const Key('audioPickerEmbedded'),
      color: Theme.of(context).colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close),
                  onPressed: _close,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _buildBody(context)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _buildContent(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppLocalizations.of(context)?.selectAudioFile ??
              'Select Audio File',
        ),
      ),
      body: _buildContent(context),
    );
  }
}
