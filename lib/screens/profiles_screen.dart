// Profile switcher: change between saved Jellyfin accounts on this device
// without signing out, add another profile or remove one.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:jellybris/providers/languageProvider.dart';
import 'package:jellybris/providers/themeProvider.dart';
import 'package:jellybris/screens/homeScreen.dart';
import 'package:jellybris/screens/loginScreen.dart';
import 'package:jellybris/services/annotation_sync_controller.dart';
import 'package:jellybris/services/profile_manager.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _pText(BuildContext context, String es, String en) =>
    Localizations.localeOf(context).languageCode.toLowerCase() == 'es'
        ? es
        : en;

class ProfilesScreen extends StatefulWidget {
  const ProfilesScreen({super.key});

  @override
  State<ProfilesScreen> createState() => _ProfilesScreenState();
}

class _ProfilesScreenState extends State<ProfilesScreen> {
  List<ProfileRecord> _profiles = [];
  String? _activeId;
  bool _busy = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final prefs = await SharedPreferences.getInstance();
    final dataDir = await getAppDataDirectory();
    try {
      await ProfileManager.instance.initialize(
        baseDataDir: dataDir.path,
        prefs: prefs,
      );
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _profiles = ProfileManager.instance.profiles;
      _activeId = ProfileManager.instance.activeProfileId;
      _loading = false;
    });
  }

  Future<void> _switchTo(ProfileRecord profile) async {
    if (_busy || profile.id == _activeId) return;
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final dataDir = await getAppDataDirectory();
      await ProfileManager.instance.switchToProfile(
        profileId: profile.id,
        baseDataDir: dataDir.path,
        prefs: prefs,
      );
      if (!mounted) return;
      final themeNotifier =
          Provider.of<ThemeChangeNotifier>(context, listen: false);
      themeNotifier.setTheme = prefs.getString('theme') ?? 'system';
      final localeNotifier =
          Provider.of<LocaleChangeNotifier>(context, listen: false);
      localeNotifier.setLocale = prefs.getString('localeString') ?? 'system';
      unawaited(AnnotationSyncController.instance.onLogin());
      unawaited(ReadingSyncController.instance.onLogin());
      unawaited(ReaderSettingsController.instance.onLogin());
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _addProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (mounted) await _reload();
  }

  Future<void> _renameProfile(ProfileRecord profile) async {
    final controller = TextEditingController(text: profile.displayName);
    final label = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_pText(context, 'Renombrar perfil', 'Rename profile')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: _pText(context, 'Nombre', 'Name'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(_pText(context, 'Cancelar', 'Cancel')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: Text(_pText(context, 'Guardar', 'Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (label == null || label.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await ProfileManager.instance.renameProfile(
      profileId: profile.id,
      label: label,
      prefs: prefs,
    );
    await _reload();
  }

  Future<void> _removeProfile(ProfileRecord profile) async {
    if (profile.id == _activeId) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_pText(context, 'Quitar perfil', 'Remove profile')),
        content: Text(_pText(
          context,
          '¿Quitar el perfil "${profile.displayName}" de este dispositivo? Se borrarán sus datos locales y ajustes.',
          'Remove "${profile.displayName}" from this device? Its local data and settings will be deleted.',
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(_pText(context, 'Cancelar', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(_pText(context, 'Quitar', 'Remove')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final prefs = await SharedPreferences.getInstance();
    final dataDir = await getAppDataDirectory();
    try {
      await ProfileManager.instance.removeProfile(
        profileId: profile.id,
        baseDataDir: dataDir.path,
        prefs: prefs,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_pText(context, 'Perfiles', 'Profiles')),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      _pText(
                        context,
                        'Cambia de cuenta al instante. Cada perfil tiene su propia biblioteca, descargas, progreso, anotaciones, tarjetas de estudio y ajustes.',
                        'Switch accounts instantly. Each profile keeps its own library, downloads, progress, annotations, study cards and settings.',
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final profile in _profiles) ...[
                      _profileTile(theme, profile),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      key: const Key('addProfileButton'),
                      onPressed: _busy ? null : _addProfile,
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: Text(_pText(context, 'Añadir otro perfil',
                          'Add another profile')),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _profileTile(ThemeData theme, ProfileRecord profile) {
    final active = profile.id == _activeId;
    final initial = profile.displayName.trim().isEmpty
        ? '?'
        : profile.displayName.trim()[0].toUpperCase();
    return Card(
      key: ValueKey('profileTile-${profile.id}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: active || _busy ? null : () => _switchTo(profile),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor:
                    theme.colorScheme.primary.withOpacity(active ? 0.22 : 0.12),
                child: Text(
                  initial,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            profile.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (active) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color:
                                  theme.colorScheme.primary.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _pText(context, 'Activo', 'Active'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${profile.username} · ${profile.server}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (_busy && !active)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                PopupMenuButton<String>(
                  tooltip: _pText(context, 'Opciones', 'Options'),
                  onSelected: (value) {
                    if (value == 'switch') unawaited(_switchTo(profile));
                    if (value == 'rename') unawaited(_renameProfile(profile));
                    if (value == 'remove') unawaited(_removeProfile(profile));
                  },
                  itemBuilder: (context) => [
                    if (!active)
                      PopupMenuItem(
                        value: 'switch',
                        child: Text(_pText(context, 'Cambiar a este perfil',
                            'Switch to this profile')),
                      ),
                    PopupMenuItem(
                      value: 'rename',
                      child: Text(_pText(context, 'Renombrar', 'Rename')),
                    ),
                    if (!active)
                      PopupMenuItem(
                        value: 'remove',
                        child: Text(
                            _pText(context, 'Quitar perfil', 'Remove profile')),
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
