// Visual keyboard shortcut reference shared by the EPUB, PDF and CBZ/CBR
// readers (E3-T1).

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/l10n/l10n.dart';

class ShortcutHelpEntry {
  final String keys;
  final String action;

  const ShortcutHelpEntry({required this.keys, required this.action});
}

Future<void> showKeyboardShortcutsDialog(
  BuildContext context, {
  required String title,
  required List<ShortcutHelpEntry> entries,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(Icons.keyboard_outlined),
      title: Text(title),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(minWidth: 130),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final key in entry.keys.split(' / '))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 7, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Theme.of(dialogContext)
                                      .colorScheme
                                      .surfaceContainerHighest
                                      .withValues(alpha: 0.7),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: Theme.of(dialogContext)
                                        .colorScheme
                                        .outlineVariant,
                                  ),
                                ),
                                child: Text(
                                  key.trim(),
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text(entry.action),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(context.l10n.actionClose),
        ),
      ],
    ),
  );
}
