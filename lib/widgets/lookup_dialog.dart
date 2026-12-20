// Dictionary / translation / Wikipedia dialog for selected text (E8-T3).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/reading_lookup_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> showLookupDialog(
  BuildContext context, {
  required LookupAction action,
  required String query,
  ReadingLookupService? service,
  LookupSettings? settings,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => LookupDialog(
      action: action,
      query: query,
      service: service,
      settings: settings,
    ),
  );
}

class LookupDialog extends StatefulWidget {
  final LookupAction action;
  final String query;
  final ReadingLookupService? service;
  final LookupSettings? settings;

  const LookupDialog({
    super.key,
    required this.action,
    required this.query,
    this.service,
    this.settings,
  });

  @override
  State<LookupDialog> createState() => _LookupDialogState();
}

class _LookupDialogState extends State<LookupDialog> {
  late final ReadingLookupService _service =
      widget.service ?? ReadingLookupService();
  LookupSettings _settings = const LookupSettings();
  bool _loading = true;
  LookupResult? _result;
  String? _error;
  bool _offline = false;
  bool _disabled = false;

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    if (widget.settings != null) {
      _settings = widget.settings!;
    } else {
      try {
        final prefs = await SharedPreferences.getInstance();
        _settings = LookupSettings.fromPreferences(prefs);
      } catch (_) {}
    }
    if (_settings.externalServicesEnabled) {
      await _run();
    } else {
      if (mounted) {
        setState(() {
          _loading = false;
          _disabled = true;
          _error =
              'Los servicios externos están desactivados. Actívalos para usar el diccionario, la traducción o Wikipedia.';
        });
      }
    }
  }

  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _settings.saveToPreferences(prefs);
    } catch (_) {}
  }

  Future<void> _updateSettings(LookupSettings next) async {
    setState(() {
      _settings = next;
      _result = null;
      _error = null;
      _offline = false;
      _disabled = false;
    });
    await _saveSettings();
    if (next.externalServicesEnabled) {
      await _run();
    } else {
      setState(() {
        _loading = false;
        _disabled = true;
        _error =
            'Los servicios externos están desactivados. Actívalos para usar el diccionario, la traducción o Wikipedia.';
      });
    }
  }

  Future<void> _run() async {
    if (!_settings.externalServicesEnabled) return;
    setState(() {
      _loading = true;
      _error = null;
      _offline = false;
      _disabled = false;
    });
    try {
      final result =
          await _service.execute(widget.action, widget.query, _settings);
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
      try {
        if (widget.action == LookupAction.define) {
          unawaited(AchievementService.instance.onDictionaryLookup());
        } else if (widget.action == LookupAction.wikipedia) {
          unawaited(AchievementService.instance.onWikipediaLookup());
        }
      } catch (_) {}
    } on LookupException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
        _offline = e.offline;
        _disabled = e.disabled;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'No se pudo completar la consulta: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final preview = widget.query.length > 180
        ? '${widget.query.substring(0, 180)}…'
        : widget.query;
    return Dialog(
      key: const Key('lookupDialog'),
      insetPadding: EdgeInsets.symmetric(
        horizontal: width < 480 ? 12 : 32,
        vertical: 24,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
              child: Row(
                children: [
                  Icon(_actionIcon(widget.action)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${widget.action.dialogTitle} · ${widget.action.label}',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '«$preview»',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontStyle: FontStyle.italic),
                    ),
                    const SizedBox(height: 12),
                    _buildLanguageControls(theme),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        FilledButton.icon(
                          key: const Key('lookupSearchButton'),
                          onPressed: _loading || !_settings.externalServicesEnabled
                              ? null
                              : _run,
                          icon: const Icon(Icons.search, size: 18),
                          label: Text(_result == null ? 'Buscar' : 'Buscar de nuevo'),
                        ),
                        const Spacer(),
                        if (_result != null && _result!.fromCache)
                          Chip(
                            avatar: const Icon(Icons.save_outlined, size: 16),
                            label: const Text('Caché'),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildResult(theme),
                    const SizedBox(height: 12),
                    _buildPrivacyBox(theme),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _actionIcon(LookupAction action) {
    switch (action) {
      case LookupAction.define:
        return Icons.menu_book_outlined;
      case LookupAction.translate:
        return Icons.translate;
      case LookupAction.wikipedia:
        return Icons.public;
    }
  }

  Widget _buildLanguageControls(ThemeData theme) {
    Widget dropdown({
      Key? key,
      required String label,
      required String value,
      required ValueChanged<String> onChanged,
    }) {
      return DropdownButtonFormField<String>(
        key: key,
        value: lookupLanguages.any((l) => l['code'] == value)
            ? value
            : lookupLanguages.first['code'],
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          for (final lang in lookupLanguages)
            DropdownMenuItem<String>(
              value: lang['code']!,
              child: Text(lang['label']!),
            ),
        ],
        onChanged: (v) {
          if (v != null) onChanged(v);
        },
      );
    }

    if (widget.action == LookupAction.translate) {
      return Row(
        children: [
          Expanded(
            child: dropdown(
              key: const Key('lookupSourceLanguage'),
              label: 'Origen',
              value: _settings.translationSource,
              onChanged: (v) =>
                  _updateSettings(_settings.copyWith(translationSource: v)),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.arrow_forward),
          ),
          Expanded(
            child: dropdown(
              key: const Key('lookupTargetLanguage'),
              label: 'Destino',
              value: _settings.translationTarget,
              onChanged: (v) =>
                  _updateSettings(_settings.copyWith(translationTarget: v)),
            ),
          ),
        ],
      );
    }
    if (widget.action == LookupAction.define) {
      return dropdown(
        key: const Key('lookupDictionaryLanguage'),
        label: 'Idioma del diccionario',
        value: _settings.dictionaryLanguage,
        onChanged: (v) =>
            _updateSettings(_settings.copyWith(dictionaryLanguage: v)),
      );
    }
    return dropdown(
      key: const Key('lookupWikipediaLanguage'),
      label: 'Idioma de Wikipedia',
      value: _settings.wikipediaLanguage,
      onChanged: (v) =>
          _updateSettings(_settings.copyWith(wikipediaLanguage: v)),
    );
  }

  Widget _buildResult(ThemeData theme) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Column(
        key: const Key('lookupError'),
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            _disabled
                ? Icons.privacy_tip_outlined
                : _offline
                    ? Icons.cloud_off_outlined
                    : Icons.error_outline,
            size: 40,
            color: _disabled
                ? theme.colorScheme.primary
                : theme.colorScheme.error,
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (_disabled)
                FilledButton.icon(
                  key: const Key('lookupEnableExternal'),
                  onPressed: () => _updateSettings(
                      _settings.copyWith(externalServicesEnabled: true)),
                  icon: const Icon(Icons.public, size: 18),
                  label: const Text('Activar servicios externos'),
                )
              else
                OutlinedButton.icon(
                  key: const Key('lookupRetryButton'),
                  onPressed: _run,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Reintentar'),
                ),
            ],
          ),
        ],
      );
    }
    final result = _result;
    if (result == null) return const SizedBox.shrink();
    if (widget.action == LookupAction.translate) {
      return Column(
        key: const Key('lookupTranslationResult'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (result.title != null)
            Text(result.title!,
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 6),
          SelectableText(
            result.translation ?? '',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                Clipboard.setData(
                    ClipboardData(text: result.translation ?? ''));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Traducción copiada')),
                );
              },
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copiar'),
            ),
          ),
          for (final entry in result.entries) ...[
            const Divider(),
            Text(entry.heading, style: theme.textTheme.labelMedium),
            const SizedBox(height: 2),
            Text(entry.body, style: theme.textTheme.bodyMedium),
          ],
        ],
      );
    }
    if (widget.action == LookupAction.wikipedia) {
      return Column(
        key: const Key('lookupWikipediaResult'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            result.title ?? '',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          if (result.subtitle != null && result.subtitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(result.subtitle!,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 10),
          SelectableText(result.extract ?? ''),
          if (result.articleUrl != null && result.articleUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                key: const Key('lookupOpenWikipedia'),
                onPressed: () async {
                  final uri = Uri.tryParse(result.articleUrl!);
                  if (uri == null) return;
                  try {
                    await launchUrl(uri,
                        mode: LaunchMode.externalApplication);
                  } catch (_) {}
                },
                icon: const Icon(Icons.open_in_browser, size: 18),
                label: const Text('Abrir en el navegador'),
              ),
            ),
          ],
        ],
      );
    }
    return Column(
      key: const Key('lookupDefinitionResult'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                result.title ?? widget.query,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            if (result.subtitle != null && result.subtitle!.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(result.subtitle!,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < result.entries.length; i++) ...[
          if (i > 0) const Divider(height: 16),
          Text(
            '${i + 1}. ${result.entries[i].heading}',
            style: theme.textTheme.labelLarge
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 2),
          SelectableText(result.entries[i].body),
          if (result.entries[i].example != null &&
              result.entries[i].example!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '«${result.entries[i].example!}»',
              style: theme.textTheme.bodySmall
                  ?.copyWith(fontStyle: FontStyle.italic),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildPrivacyBox(ThemeData theme) {
    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.45),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Solo se envía el texto seleccionado al servicio externo correspondiente '
            '(diccionario, traducción o Wikipedia). Si desactivas los servicios externos, '
            'estas acciones no harán ninguna petición de red.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          SwitchListTile(
            key: const Key('lookupExternalSwitch'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Servicios externos'),
            value: _settings.externalServicesEnabled,
            onChanged: (value) => _updateSettings(
                _settings.copyWith(externalServicesEnabled: value)),
          ),
          SwitchListTile(
            key: const Key('lookupCacheSwitch'),
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: const Text('Guardar resultados en caché'),
            value: _settings.cacheEnabled,
            onChanged: (value) =>
                _updateSettings(_settings.copyWith(cacheEnabled: value)),
          ),
        ],
        ),
      ),
    );
  }
}
