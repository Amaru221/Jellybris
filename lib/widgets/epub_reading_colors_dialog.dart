import 'package:flutter/material.dart';
import 'package:jellybris/utils/epub_reader_colors.dart';

/// Toolbar button that opens the EPUB reading-colors dialog.
class EpubColorsButton extends StatelessWidget {
  final EpubReaderColors current;
  final ValueChanged<EpubReaderColors> onSelected;
  final bool compact;

  const EpubColorsButton({
    super.key,
    required this.current,
    required this.onSelected,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('epubColorsButton'),
      tooltip: 'Colores de lectura',
      icon: const Icon(Icons.palette_outlined),
      iconSize: compact ? 22 : null,
      padding: compact ? EdgeInsets.zero : null,
      constraints: compact
          ? const BoxConstraints(minWidth: 40, minHeight: 44)
          : null,
      onPressed: () async {
        final result = await showEpubReaderColorsDialog(
          context,
          current: current,
          appIsDark: Theme.of(context).brightness == Brightness.dark,
        );
        if (result != null) onSelected(result);
      },
    );
  }
}

Future<EpubReaderColors?> showEpubReaderColorsDialog(
  BuildContext context, {
  required EpubReaderColors current,
  required bool appIsDark,
}) {
  return showDialog<EpubReaderColors>(
    context: context,
    builder: (dialogContext) => _EpubReaderColorsDialog(
      current: current,
      appIsDark: appIsDark,
    ),
  );
}

class _EpubReaderColorsDialog extends StatefulWidget {
  final EpubReaderColors current;
  final bool appIsDark;

  const _EpubReaderColorsDialog({
    required this.current,
    required this.appIsDark,
  });

  @override
  State<_EpubReaderColorsDialog> createState() =>
      _EpubReaderColorsDialogState();
}

class _EpubReaderColorsDialogState extends State<_EpubReaderColorsDialog> {
  late bool _followApp;
  late int _background;
  late int _foreground;

  int get _appBackground =>
      const EpubReaderColors.followApp().effectiveBackground(widget.appIsDark);

  int get _appForeground =>
      const EpubReaderColors.followApp().effectiveForeground(widget.appIsDark);

  @override
  void initState() {
    super.initState();
    _followApp = widget.current.followsApp;
    _background = widget.current.effectiveBackground(widget.appIsDark);
    _foreground = widget.current.effectiveForeground(widget.appIsDark);
  }

  void _selectAppTheme() {
    setState(() {
      _followApp = true;
      _background = _appBackground;
      _foreground = _appForeground;
    });
  }

  void _selectPreset(EpubColorPreset preset) {
    setState(() {
      _followApp = false;
      _background = preset.background;
      _foreground = preset.foreground;
    });
  }

  void _selectBackground(int color) {
    setState(() {
      _followApp = false;
      _background = color;
    });
  }

  void _selectForeground(int color) {
    setState(() {
      _followApp = false;
      _foreground = color;
    });
  }

  void _apply() {
    final result = _followApp
        ? const EpubReaderColors.followApp()
        : EpubReaderColors(background: _background, foreground: _foreground);
    Navigator.of(context).pop(result);
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _presetChip({
    required Key key,
    required bool selected,
    required String label,
    required Widget avatar,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      key: key,
      selected: selected,
      avatar: avatar,
      label: Text(label),
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _colorSwatch({
    required Key key,
    required EpubColorSwatch swatch,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final checkColor =
        isDarkEpubColor(swatch.color) ? Colors.white : Colors.black87;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: Tooltip(
        message: swatch.label,
        child: Semantics(
          button: true,
          selected: selected,
          label: swatch.label,
          child: InkWell(
            key: key,
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Color(swatch.color),
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).colorScheme.outlineVariant,
                  width: selected ? 3 : 1,
                ),
              ),
              child: selected
                  ? Icon(Icons.check, size: 18, color: checkColor)
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final previewBackground = Color(_background);
    final previewForeground = Color(_foreground);

    return AlertDialog(
      key: const Key('epubColorsDialog'),
      icon: const Icon(Icons.palette_outlined),
      title: const Text('Colores de lectura'),
      content: SizedBox(
        width: 520,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.6,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              _sectionTitle('Temas de lectura'),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _presetChip(
                    key: const Key('epubColorPreset-app'),
                    selected: _followApp,
                    label: 'Tema de la app',
                    avatar: Icon(
                      Icons.brightness_auto_outlined,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    onTap: _selectAppTheme,
                  ),
                  for (final preset in epubColorPresets)
                    _presetChip(
                      key: Key('epubColorPreset-${preset.id}'),
                      selected: !_followApp &&
                          _background == preset.background &&
                          _foreground == preset.foreground,
                      label: preset.label,
                      avatar: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Color(preset.background),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Color(preset.foreground),
                            width: 3,
                          ),
                        ),
                      ),
                      onTap: () => _selectPreset(preset),
                    ),
                ],
              ),
              _sectionTitle('Color de fondo'),
              Wrap(
                children: [
                  for (final swatch in epubBackgroundSwatches)
                    _colorSwatch(
                      key: Key('epubBgColor-${swatch.color}'),
                      swatch: swatch,
                      selected: !_followApp && _background == swatch.color,
                      onTap: () => _selectBackground(swatch.color),
                    ),
                ],
              ),
              _sectionTitle('Color de texto'),
              Wrap(
                children: [
                  for (final swatch in epubTextSwatches)
                    _colorSwatch(
                      key: Key('epubFgColor-${swatch.color}'),
                      swatch: swatch,
                      selected: !_followApp && _foreground == swatch.color,
                      onTap: () => _selectForeground(swatch.color),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                key: const Key('epubReaderColorsPreview'),
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: previewBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Text(
                  'Aa · Así se verá tu lectura.',
                  style: TextStyle(
                    color: previewForeground,
                    fontSize: 16,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('epubColorsCancel'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('epubColorsApply'),
          onPressed: _apply,
          child: const Text('Aplicar'),
        ),
      ],
    );
  }
}
