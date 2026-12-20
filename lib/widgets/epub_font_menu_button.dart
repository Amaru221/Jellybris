import 'package:material_ui/material_ui.dart';
import 'package:jellybris/utils/epub_font_options.dart';

/// Reader toolbar menu to choose the EPUB font family, including the option
/// to keep the font bundled by the book itself.
class EpubFontMenuButton extends StatelessWidget {
  final EpubFontOption selected;
  final ValueChanged<EpubFontOption> onSelected;
  final bool compact;

  const EpubFontMenuButton({
    super.key,
    required this.selected,
    required this.onSelected,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      key: const Key('epubFontMenuButton'),
      tooltip: 'Fuente',
      icon: const Icon(Icons.text_fields),
      padding: compact ? EdgeInsets.zero : const EdgeInsets.all(8),
      iconSize: compact ? 22 : 24,
      initialValue: selected.id,
      onSelected: (id) => onSelected(epubFontOptionById(id)),
      itemBuilder: (context) => [
        for (final option in epubFontOptions)
          PopupMenuItem<String>(
            key: Key('epubFontOption-${option.id}'),
            value: option.id,
            child: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: option.id == selected.id
                      ? const Icon(Icons.check, size: 18)
                      : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    option.label,
                    style: TextStyle(
                      fontFamily: option.previewFamily,
                      fontFamilyFallback: option.fallbackFamilies,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Aa',
                  style: TextStyle(
                    fontFamily: option.previewFamily,
                    fontFamilyFallback: option.fallbackFamilies,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
