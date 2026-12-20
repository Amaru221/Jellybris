// Shared dialog for creating and editing local annotations (highlights, notes
// and highlighted areas) across the EPUB, PDF and CBZ/CBR readers.

import 'dart:math' as math;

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
    barrierDismissible: true,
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
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = math.min(540.0, screen.width - 32);
    final trimmedPreview = widget.previewText.trim();
    final preview = trimmedPreview.length > 360
        ? '${trimmedPreview.substring(0, 360)}…'
        : trimmedPreview;
    final canSave =
        !widget.requireNote || _noteController.text.trim().isNotEmpty;

    return Dialog(
      key: const Key('annotationEditorDialog'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: theme.colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: screen.height * 0.84,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer
                          .withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      widget.requireNote
                          ? Icons.edit_note_rounded
                          : Icons.border_color_rounded,
                      size: 20,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              if (preview.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: theme.colorScheme.outlineVariant
                          .withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.format_quote_rounded,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          preview,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontStyle: FontStyle.italic,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (widget.showColors) ...[
                const SizedBox(height: 16),
                Text(
                  context.l10n.color,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    for (final color in kAnnotationColors)
                      Semantics(
                        button: true,
                        selected: _selectedColor == color,
                        label: 'Color',
                        child: InkWell(
                          key: Key('annotationColor-$color'),
                          customBorder: const CircleBorder(),
                          onTap: () => setState(() => _selectedColor = color),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _selectedColor == color
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.outlineVariant,
                                width: _selectedColor == color ? 3 : 1.2,
                              ),
                              boxShadow: _selectedColor == color
                                  ? [
                                      BoxShadow(
                                        color: Color(color).withValues(alpha: 0.5),
                                        blurRadius: 8,
                                        spreadRadius: 1,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: _selectedColor == color
                                ? Icon(
                                    Icons.check_rounded,
                                    size: 20,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.75),
                                  )
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                key: const Key('annotationNoteField'),
                controller: _noteController,
                autofocus: true,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                minLines: 5,
                maxLines: 9,
                style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText:
                      widget.requireNote ? 'Nota' : 'Nota (opcional)',
                  hintText: widget.requireNote
                      ? 'Escribe tu nota…'
                      : 'Añade un comentario a esta anotación…',
                  alignLabelWithHint: true,
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.35),
                  contentPadding: const EdgeInsets.all(14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: theme.colorScheme.outlineVariant,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: theme.colorScheme.primary,
                      width: 1.8,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    key: const Key('annotationCancelButton'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.l10n.cancel),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    key: const Key('annotationSaveButton'),
                    onPressed: canSave
                        ? () => Navigator.of(context).pop(AnnotationDraft(
                              color: _selectedColor,
                              note: _noteController.text.trim(),
                            ))
                        : null,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(context.l10n.actionSave),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
