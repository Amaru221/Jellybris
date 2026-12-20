// Shared dialog for creating and editing local annotations (highlights, notes
// and highlighted areas) across the EPUB, PDF and CBZ/CBR readers.

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/l10n/l10n.dart';

const List<int> kAnnotationColors = [
  0xFFFFEB3B, // yellow
  0xFFA5D6A7, // green
  0xFF90CAF9, // blue
  0xFFF48FB1, // pink
];

class AnnotationDraft {
  final int color;
  final String note;

  const AnnotationDraft({required this.color, required this.note});
}

/// Shows the annotation editor and returns the chosen color/note, or null if
/// the user cancels. When [requireNote] is true the save button stays
/// disabled until the note has non-whitespace text.
Future<AnnotationDraft?> showAnnotationEditorDialog(
  BuildContext context, {
  required String title,
  int initialColor = 0xFFFFEB3B,
  String initialNote = '',
  bool showColors = true,
  bool requireNote = false,
  String previewText = '',
}) {
  return showDialog<AnnotationDraft>(
    context: context,
    builder: (_) => _AnnotationEditorDialog(
      title: title,
      initialColor: initialColor,
      initialNote: initialNote,
      showColors: showColors,
      requireNote: requireNote,
      previewText: previewText,
    ),
  );
}

class _AnnotationEditorDialog extends StatefulWidget {
  final String title;
  final int initialColor;
  final String initialNote;
  final bool showColors;
  final bool requireNote;
  final String previewText;

  const _AnnotationEditorDialog({
    required this.title,
    required this.initialColor,
    required this.initialNote,
    required this.showColors,
    required this.requireNote,
    required this.previewText,
  });

  @override
  State<_AnnotationEditorDialog> createState() => _AnnotationEditorDialogState();
}

class _AnnotationEditorDialogState extends State<_AnnotationEditorDialog> {
  late final TextEditingController _noteController;
  late int _selectedColor;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(text: widget.initialNote);
    _selectedColor = widget.initialColor;
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final trimmedPreview = widget.previewText.trim();
    final preview = trimmedPreview.length > 400
        ? '${trimmedPreview.substring(0, 400)}…'
        : trimmedPreview;
    final canSave =
        !widget.requireNote || _noteController.text.trim().isNotEmpty;

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (preview.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '«$preview»',
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
              SizedBox(height: 14),
            ],
            if (widget.showColors) ...[
              Text(context.l10n.color,
                  style: TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(height: 8),
              Row(
                children: [
                  for (final color in kAnnotationColors)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Semantics(
                        button: true,
                        selected: _selectedColor == color,
                        label: 'Color',
                        child: InkWell(
                          key: Key('annotationColor-$color'),
                          customBorder: CircleBorder(),
                          onTap: () => setState(() => _selectedColor = color),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _selectedColor == color
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: 14),
            ],
            TextField(
              key: Key('annotationNoteField'),
              controller: _noteController,
              autofocus: true,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: widget.requireNote ? 'Nota' : 'Nota (opcional)',
                border: OutlineInputBorder(),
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
          key: Key('annotationSaveButton'),
          onPressed: canSave
              ? () => Navigator.of(context).pop(AnnotationDraft(
                    color: _selectedColor,
                    note: _noteController.text.trim(),
                  ))
              : null,
          child: Text(context.l10n.actionSave),
        ),
      ],
    );
  }
}
