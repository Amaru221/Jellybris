// TTS controls shared by the EPUB and PDF readers (E8-T2).

import 'package:flutter/material.dart';
import 'package:jellybris/services/tts_service.dart';

/// Speaks [text] and shows a clear message when TTS is unavailable.
Future<bool> speakTextWithFeedback(
  BuildContext context,
  TtsController controller,
  String text, {
  String title = '',
}) async {
  final value = text.trim();
  if (value.isEmpty) return false;
  await controller.initialize();
  if (!controller.supported) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'La lectura en voz alta no está disponible en esta plataforma.'),
        ),
      );
    }
    return false;
  }
  await controller.speakText(value, title: title);
  return true;
}

class TtsSegment {
  final String title;
  final Future<String> Function() loadText;

  /// Optional callback run before speaking (for example navigating to the
  /// selected EPUB chapter or PDF page so highlighting/page-turn can follow).
  final Future<void> Function()? onActivate;

  const TtsSegment({
    required this.title,
    required this.loadText,
    this.onActivate,
  });
}

Future<void> showTtsPanel(
  BuildContext context, {
  required TtsController controller,
  required List<TtsSegment> segments,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.88,
        ),
        child: TtsPanel(controller: controller, segments: segments),
      ),
    ),
  );
}

class TtsPanel extends StatefulWidget {
  final TtsController controller;
  final List<TtsSegment> segments;

  const TtsPanel({
    super.key,
    required this.controller,
    required this.segments,
  });

  @override
  State<TtsPanel> createState() => _TtsPanelState();
}

class _TtsPanelState extends State<TtsPanel> {
  int _selectedSegment = 0;
  bool _loadingText = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.segments.isNotEmpty) {
      final currentTitle = widget.controller.currentTitle;
      final index = widget.segments.indexWhere((s) => s.title == currentTitle);
      if (index >= 0) _selectedSegment = index;
    }
  }

  Future<void> _playSelected() async {
    if (widget.segments.isEmpty || _loadingText) return;
    final segment = widget.segments[_selectedSegment.clamp(0, widget.segments.length - 1)];
    await _playSegment(segment);
  }

  Future<void> _playSegment(TtsSegment segment) async {
    setState(() {
      _loadingText = true;
      _loadError = null;
    });
    try {
      final text = await segment.loadText();
      if (!mounted) return;
      if (text.trim().isEmpty) {
        setState(() {
          _loadingText = false;
          _loadError = 'No se encontró texto para leer en esta sección.';
        });
        return;
      }
      final onActivate = segment.onActivate;
      if (onActivate != null) {
        await onActivate();
      }
      if (!mounted) return;
      await widget.controller.speakText(text, title: segment.title);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingText = false;
        _loadError = 'No se pudo leer el texto: $e';
      });
      return;
    }
    if (mounted) setState(() => _loadingText = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        if (!c.supported) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.record_voice_over_outlined, size: 48),
                const SizedBox(height: 12),
                Text(
                  'Lectura en voz alta no disponible',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'La síntesis de voz del sistema no está disponible en esta plataforma o dispositivo. '
                  'Puedes seguir leyendo y usando el resto de funciones con normalidad.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cerrar'),
                ),
              ],
            ),
          );
        }

        final hasSegments = widget.segments.isNotEmpty;
        final safeIndex = hasSegments
            ? _selectedSegment.clamp(0, widget.segments.length - 1)
            : 0;
        final voicesForLanguage = c.voices
            .where((v) =>
                v.locale.toLowerCase().startsWith(
                    c.language.split('-').first.toLowerCase()))
            .toList();
        final voiceOptions =
            voicesForLanguage.isNotEmpty ? voicesForLanguage : c.voices;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            key: const Key('ttsPanel'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.record_voice_over),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Lectura en voz alta (TTS)',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Modo audiolibro: lee frases completas sin vocalizar puntos, comas, comillas ni otros signos.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              if (hasSegments) ...[
                const SizedBox(height: 10),
                Text('Capítulo / sección',
                    style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: const Key('ttsChapterSelector'),
                        value: safeIndex,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (var i = 0; i < widget.segments.length; i++)
                            DropdownMenuItem<int>(
                              value: i,
                              child: Text(
                                widget.segments[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedSegment = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      key: const Key('ttsStartButton'),
                      onPressed: _loadingText ? null : _playSelected,
                      icon: _loadingText
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.play_arrow),
                      label: const Text('Leer'),
                    ),
                  ],
                ),
              ],
              if (_loadError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _loadError!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withOpacity(0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Text(
                      _statusLabel(c),
                      key: const Key('ttsStatusLabel'),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (c.currentText.isNotEmpty &&
                        c.state != TtsPlaybackState.idle) ...[
                      const SizedBox(height: 6),
                      Text(
                        '«${c.currentText.length > 160 ? '${c.currentText.substring(0, 160)}…' : c.currentText}»',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(fontStyle: FontStyle.italic),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: [
                        IconButton(
                          key: const Key('ttsPreviousButton'),
                          tooltip: 'Fragmento anterior',
                          icon: const Icon(Icons.skip_previous),
                          onPressed: c.isActive ? c.skipPrevious : null,
                        ),
                        IconButton.filled(
                          key: const Key('ttsPlayPauseButton'),
                          tooltip: c.isSpeaking ? 'Pausar' : 'Reproducir',
                          icon: Icon(c.isSpeaking
                              ? Icons.pause
                              : Icons.play_arrow),
                          onPressed: () {
                            if (c.isActive) {
                              c.togglePlayPause();
                            } else {
                              _playSelected();
                            }
                          },
                        ),
                        IconButton(
                          key: const Key('ttsNextButton'),
                          tooltip: 'Fragmento siguiente',
                          icon: const Icon(Icons.skip_next),
                          onPressed: c.isActive ? c.skipNext : null,
                        ),
                        IconButton(
                          key: const Key('ttsStopButton'),
                          tooltip: 'Detener',
                          icon: const Icon(Icons.stop),
                          onPressed: c.isActive ? c.stop : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (c.error != null) ...[
                const SizedBox(height: 8),
                Text(
                  c.error!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              Text('Voz e idioma', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: const Key('ttsLanguageSelector'),
                      value: ttsLanguages.any((l) => l['code'] == c.language)
                          ? c.language
                          : ttsLanguages.first['code'],
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Idioma',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        for (final lang in ttsLanguages)
                          DropdownMenuItem<String>(
                            value: lang['code']!,
                            child: Text(lang['label']!),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) c.setLanguage(value);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      key: const Key('ttsVoiceSelector'),
                      value: voiceOptions.any((v) => v.name == c.selectedVoice)
                          ? c.selectedVoice
                          : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Voz',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Voz predeterminada'),
                        ),
                        for (final voice in voiceOptions)
                          DropdownMenuItem<String?>(
                            value: voice.name,
                            child: Text(voice.name,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (value) => c.setVoice(value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('Velocidad', style: theme.textTheme.labelLarge),
                  Expanded(
                    child: Slider(
                      key: const Key('ttsRateSlider'),
                      value: c.rate.clamp(ttsMinRate, ttsMaxRate),
                      min: ttsMinRate,
                      max: ttsMaxRate,
                      divisions: 15,
                      label: '${c.rate.toStringAsFixed(2)}x',
                      onChanged: (value) => c.setRate(value),
                    ),
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      '${c.rate.toStringAsFixed(2)}x',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'La lectura en voz alta usa la voz instalada en el dispositivo; '
                'el texto no se envía a Internet. Se omiten los signos de puntuación '
                'para una experiencia tipo audiolibro.',
                style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        );
      },
    );
  }

  String _statusLabel(TtsController c) {
    switch (c.state) {
      case TtsPlaybackState.speaking:
        final total = c.chunks.isEmpty ? 1 : c.chunks.length;
        final part = c.chunks.isEmpty ? 1 : c.currentIndex + 1;
        final title = c.currentTitle.isEmpty ? '' : ' · ${c.currentTitle}';
        return 'Reproduciendo $part/$total$title';
      case TtsPlaybackState.paused:
        return 'En pausa';
      case TtsPlaybackState.idle:
        return 'Listo para leer';
    }
  }
}

class TtsMiniBar extends StatelessWidget {
  final TtsController controller;
  final VoidCallback onOpenPanel;

  const TtsMiniBar({
    super.key,
    required this.controller,
    required this.onOpenPanel,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.isActive) return const SizedBox.shrink();
        final theme = Theme.of(context);
        final total = controller.chunks.length;
        final part = total == 0 ? 0 : controller.currentIndex + 1;
        final label = controller.state == TtsPlaybackState.paused
            ? 'TTS en pausa · $part/$total'
            : 'Leyendo en voz alta · $part/$total';
        return Material(
          color: theme.colorScheme.secondaryContainer,
          child: InkWell(
            key: const Key('ttsMiniBar'),
            onTap: onOpenPanel,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.record_voice_over, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      controller.currentTitle.isEmpty
                          ? label
                          : '$label · ${controller.currentTitle}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  IconButton(
                    key: const Key('ttsMiniPlayPause'),
                    tooltip: controller.isSpeaking ? 'Pausar' : 'Reproducir',
                    icon: Icon(controller.isSpeaking
                        ? Icons.pause
                        : Icons.play_arrow),
                    onPressed: controller.togglePlayPause,
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    key: const Key('ttsMiniNext'),
                    tooltip: 'Fragmento siguiente',
                    icon: const Icon(Icons.skip_next),
                    onPressed: controller.skipNext,
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    key: const Key('ttsMiniStop'),
                    tooltip: 'Detener',
                    icon: const Icon(Icons.stop),
                    onPressed: controller.stop,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
