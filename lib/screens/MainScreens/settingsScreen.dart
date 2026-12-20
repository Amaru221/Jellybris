// Settings: account, appearance, language, reading direction, library folder,
// privacy and about information.

import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart' as p_info;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tentacle/tentacle.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/providers/languageProvider.dart';
import 'package:jellybris/providers/themeProvider.dart';
import 'package:jellybris/providers/updateProvider.dart';
import 'package:jellybris/screens/annotation_backup_screen.dart';
import 'package:jellybris/screens/annotation_conflicts_screen.dart';
import 'package:jellybris/screens/annotations_search_screen.dart';
import 'package:jellybris/screens/profiles_screen.dart';
import 'package:jellybris/screens/reading_statistics_screen.dart';
import 'package:jellybris/screens/study_screen.dart';
import 'package:jellybris/screens/sync_diagnostics_screen.dart';
import 'package:jellybris/services/reader_settings_controller.dart';
import 'package:jellybris/services/reading_lookup_service.dart';
import 'package:jellybris/services/reading_sync_controller.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/services/shared_download_cache.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/utils/page_transition.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/updateDialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SharedPreferences? prefs;
  String version = '';
  String username = '';
  String server = '';
  String libraryPath = '';
  Uint8List? _profileImage;
  int _conflictCount = 0;
  LookupSettings _lookupSettings = const LookupSettings();

  static const Map<String, String> _languageNames = {
    'ar': 'العربية',
    'bg': 'Български',
    'ca': 'Català',
    'cs': 'Čeština',
    'da': 'Dansk',
    'de': 'Deutsch',
    'el': 'Ελληνικά',
    'en': 'English',
    'es': 'Español',
    'eu': 'Euskara',
    'fi': 'Suomi',
    'fr': 'Français',
    'he': 'עברית',
    'hr': 'Hrvatski',
    'hu': 'Magyar',
    'id': 'Bahasa Indonesia',
    'it': 'Italiano',
    'ja': '日本語',
    'ko': '한국어',
    'nb': 'Norsk bokmål',
    'nl': 'Nederlands',
    'nn': 'Norsk nynorsk',
    'pl': 'Polski',
    'pt': 'Português',
    'pt_BR': 'Português (Brasil)',
    'ro': 'Română',
    'ru': 'Русский',
    'sk': 'Slovenčina',
    'sl': 'Slovenščina',
    'sq': 'Shqip',
    'sv': 'Svenska',
    'ta': 'தமிழ்',
    'tr': 'Türkçe',
    'uk': 'Українська',
    'vi': 'Tiếng Việt',
    'zh': '中文',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final info = await p_info.PackageInfo.fromPlatform();
    final path = await SharedDownloadCache.instance.rootDirectory();
    if (!mounted) return;
    setState(() {
      prefs = p;
      version = info.version;
      username = p.getString('username') ?? '';
      server = p.getString('server') ?? '';
      libraryPath = path;
      _lookupSettings = LookupSettings.fromPreferences(p);
    });
    _loadProfilePicture(p);
    unawaited(_loadConflictCount());
  }

  Future<void> _loadConflictCount() async {
    final count = await loadAnnotationConflictCount();
    if (mounted) setState(() => _conflictCount = count);
  }

  Future<void> _loadProfilePicture(SharedPreferences prefs) async {
    final server = prefs.getString('server') ?? '';
    final userId = prefs.getString('UserId') ?? '';
    final token = SessionStore.tokenFromPreferences(prefs);
    if (server.isEmpty || userId.isEmpty) return;
    try {
      final info = await p_info.PackageInfo.fromPlatform();
      final api = Tentacle(basePathOverride: server).getImageApi();
      final response = await api.getUserImage(
        userId: userId,
        headers: {
          'Accept': 'image/*',
          'Authorization':
              'MediaBrowser Client="Jellybris", Device="${prefs.getString('device') ?? 'Windows PC'}", DeviceId="${prefs.getString('deviceId') ?? 'Jellybris-Windows'}", Version="${info.version}", Token="$token"',
        },
      );
      if (response.statusCode == 200 &&
          response.data != null &&
          response.data!.isNotEmpty &&
          mounted) {
        setState(() => _profileImage = response.data);
      }
    } catch (e) {
      logger.w('Could not load profile picture: $e');
    }
  }

  Future<void> _pickLibraryFolder() async {
    final selected = await getDirectoryPath(
      initialDirectory: libraryPath.isNotEmpty ? libraryPath : null,
      confirmButtonText: 'Use this folder',
    );
    if (selected == null || !mounted) return;
    try {
      await SharedDownloadCache.instance.setRootDirectory(selected);
      localPath = selected;
      if (mounted) {
        setState(() => libraryPath = selected);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_st(
              context,
              'Carpeta compartida actualizada. Las descargas existentes no se mueven.',
              'Shared folder updated. Existing downloads are not moved.',
            )),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not use that folder: $e')),
        );
      }
    }
  }

  Future<void> _launch(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      logger.w('Could not launch $url: $e');
    }
  }

  Future<void> _checkForUpdates() async {
    final updater = Provider.of<UpdateChangeNotifier>(context, listen: false);
    final available = await updater.check(manual: true);
    if (!mounted) return;
    if (updater.phase == UpdatePhase.error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(updater.error ?? 'Could not check for updates.')),
      );
      return;
    }
    if (available) {
      await showUpdateAvailableDialog(context, updater);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'You are on the latest version (${updater.currentVersion}).'),
        ),
      );
    }
  }

  String _st(BuildContext context, String es, String en) =>
      Localizations.localeOf(context).languageCode.toLowerCase() == 'es'
          ? es
          : en;

  String _selectedCategory = 'account';

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final themeNotifier = Provider.of<ThemeChangeNotifier>(context);
    final localeNotifier =
        Provider.of<LocaleChangeNotifier>(context, listen: false);
    final updater = Provider.of<UpdateChangeNotifier>(context);
    final theme = Theme.of(context);
    final compact = MediaQuery.sizeOf(context).width < 520;

    final categories = <({
      String id,
      IconData icon,
      String label,
      String description,
    })>[
      (
        id: 'account',
        icon: Icons.manage_accounts_rounded,
        label: _st(context, 'Cuenta', 'Account'),
        description: _st(
          context,
          'Tu sesión, perfiles del dispositivo y cambio rápido de cuenta.',
          'Your session, device profiles and quick account switching.',
        ),
      ),
      (
        id: 'reading',
        icon: Icons.auto_stories_rounded,
        label: _st(context, 'Lectura', 'Reading'),
        description: _st(
          context,
          'Sincronización de lectura, ajustes del lector, modo estudio y ayudas al leer.',
          'Reading sync, reader settings, study mode and reading aids.',
        ),
      ),
      (
        id: 'annotations',
        icon: Icons.bookmarks_rounded,
        label: _st(context, 'Anotaciones', 'Annotations'),
        description: _st(
          context,
          'Conflictos, búsqueda global, importación/exportación y diagnóstico de sincronización.',
          'Conflicts, global search, import/export and sync diagnostics.',
        ),
      ),
      (
        id: 'appearance',
        icon: Icons.palette_rounded,
        label: _st(context, 'Apariencia', 'Appearance'),
        description: _st(
          context,
          'Tema, idioma y dirección de lectura para cómics y PDF.',
          'Theme, language and reading direction for comics and PDF.',
        ),
      ),
      (
        id: 'system',
        icon: Icons.tune_rounded,
        label: _st(context, 'Sistema', 'System'),
        description: _st(
          context,
          'Carpeta compartida de descargas, privacidad, actualizaciones y acerca de Jellybris.',
          'Shared download folder, privacy, updates and about Jellybris.',
        ),
      ),
    ];
    final current = categories.firstWhere(
      (category) => category.id == _selectedCategory,
      orElse: () => categories.first,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          loc?.settings ?? 'Settings',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: prefs == null
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: ListView(
                  padding: EdgeInsets.all(compact ? 12 : 24),
                  children: [
                    _buildCategorySelector(theme, categories),
                    const SizedBox(height: 18),
                    _buildCategoryHeader(theme, current.icon, current.label,
                        current.description),
                    const SizedBox(height: 14),
                    ..._buildCategoryContent(
                      context,
                      theme,
                      loc,
                      themeNotifier,
                      localeNotifier,
                      updater,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildCategorySelector(
    ThemeData theme,
    List<({String id, IconData icon, String label, String description})>
        categories,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          for (final category in categories) ...[
            _buildCategoryChip(theme, isDark, category),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryChip(
    ThemeData theme,
    bool isDark,
    ({String id, IconData icon, String label, String description}) category,
  ) {
    final selected = category.id == _selectedCategory;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('settingsCategory-${category.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _selectedCategory = category.id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? theme.colorScheme.primary
                : (isDark
                    ? Colors.white.withOpacity(0.06)
                    : Colors.black.withOpacity(0.045)),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? theme.colorScheme.primary
                  : (isDark
                      ? Colors.white.withOpacity(0.08)
                      : Colors.black.withOpacity(0.06)),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                category.icon,
                size: 17,
                color: selected
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 7),
              Text(
                category.label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryHeader(
    ThemeData theme,
    IconData icon,
    String title,
    String description,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withOpacity(0.14),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: theme.colorScheme.primary, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildCategoryContent(
    BuildContext context,
    ThemeData theme,
    AppLocalizations? loc,
    ThemeChangeNotifier themeNotifier,
    LocaleChangeNotifier localeNotifier,
    UpdateChangeNotifier updater,
  ) {
    switch (_selectedCategory) {
      case 'account':
        return [
          _accountCard(theme),
          const SizedBox(height: 12),
          _profilesCard(theme),
        ];
      case 'reading':
        return [
          _readingSyncCard(theme),
          const SizedBox(height: 12),
          _readerSettingsSyncCard(theme),
          const SizedBox(height: 12),
          _studyModeCard(theme),
          const SizedBox(height: 12),
          _readingAidsCard(theme),
        ];
      case 'annotations':
        return [
          _annotationConflictsCard(theme),
          const SizedBox(height: 12),
          _annotationSearchCard(theme),
          const SizedBox(height: 12),
          _annotationBackupCard(theme),
          const SizedBox(height: 12),
          _syncDiagnosticsCard(theme),
        ];
      case 'appearance':
        return [
          _buildAppearanceCard(theme, loc, themeNotifier, localeNotifier),
        ];
      case 'system':
      default:
        return [
          _buildDownloadFolderCard(theme),
          const SizedBox(height: 24),
          _sectionTitle(_st(context, 'Privacidad', 'Privacy'), theme),
          Card(
            child: _settingsDropdownTile(
              leading: Icons.bug_report_outlined,
              title: loc?.useSentry ?? 'Send anonymous crash reports',
              subtitle: _st(context, 'Se aplica al reiniciar Jellybris',
                  'Takes effect after restarting Jellybris'),
              trailing: DropdownButton<String>(
                value:
                    (prefs!.getBool('useSentry') ?? false) ? 'true' : 'false',
                isDense: true,
                isExpanded: MediaQuery.sizeOf(context).width < 520,
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(
                      value: 'false', child: Text(loc?.no ?? 'No')),
                  DropdownMenuItem(
                      value: 'true', child: Text(loc?.yes ?? 'Yes')),
                ],
                onChanged: (value) {
                  prefs!.setBool('useSentry', value == 'true');
                  setState(() {});
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionTitle(_st(context, 'Actualizaciones', 'Updates'), theme),
          _updateCard(updater, theme),
          const SizedBox(height: 24),
          _sectionTitle(_st(context, 'Acerca de', 'About'), theme),
          _buildAboutCard(theme, loc),
        ];
    }
  }

  Widget _buildAppearanceCard(
    ThemeData theme,
    AppLocalizations? loc,
    ThemeChangeNotifier themeNotifier,
    LocaleChangeNotifier localeNotifier,
  ) {
    return Card(
      child: Column(
        children: [
          _settingsDropdownTile(
            leading: Icons.color_lens_outlined,
            title: loc?.theme ?? 'Theme',
            subtitle: _st(context, 'Tema claro, oscuro, AMOLED o del sistema',
                'Light, dark, AMOLED or system theme'),
            trailing: DropdownButton<String>(
              value: themeNotifier.themeName,
              isDense: true,
              isExpanded: MediaQuery.sizeOf(context).width < 520,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(
                    value: 'system', child: Text(loc?.systemTheme ?? 'System')),
                DropdownMenuItem(
                    value: 'light', child: Text(loc?.lightTheme ?? 'Light')),
                DropdownMenuItem(
                    value: 'dark', child: Text(loc?.darkTheme ?? 'Dark')),
                DropdownMenuItem(
                    value: 'amoled', child: Text(loc?.amoledTheme ?? 'Amoled')),
              ],
              onChanged: (value) {
                if (value != null) themeNotifier.setTheme = value;
              },
            ),
          ),
          const Divider(height: 1),
          _settingsDropdownTile(
            leading: Icons.language,
            title: loc?.language ?? 'Language',
            subtitle:
                _st(context, 'Idioma de la interfaz', 'Interface language'),
            trailing: DropdownButton<String>(
              value: _localeValue(localeNotifier),
              isDense: true,
              isExpanded: MediaQuery.sizeOf(context).width < 520,
              underline: const SizedBox.shrink(),
              menuMaxHeight: 420,
              items: _languageItems(loc),
              onChanged: (value) {
                if (value != null) localeNotifier.setLocale = value;
              },
            ),
          ),
          const Divider(height: 1),
          _settingsDropdownTile(
            leading: Icons.format_textdirection_l_to_r,
            title: loc?.readingDirection ?? 'Reading direction',
            subtitle: _st(context, 'Para lectores de cómics (CBZ/CBR) y PDF',
                'Used by comic (CBZ/CBR) and PDF readers'),
            trailing: DropdownButton<String>(
              value:
                  (prefs!.getString('readingDirection') ?? 'LTR').toUpperCase(),
              isDense: true,
              isExpanded: MediaQuery.sizeOf(context).width < 520,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(
                    value: 'LTR', child: Text(loc?.ltr ?? 'Left to right')),
                DropdownMenuItem(
                    value: 'RTL', child: Text(loc?.rtl ?? 'Right to left')),
                DropdownMenuItem(
                    value: 'VERTICAL',
                    child: Text(loc?.vertical ?? 'Vertical')),
              ],
              onChanged: (value) {
                if (value == null) return;
                prefs!.setString('readingDirection', value);
                setState(() {});
                unawaited(ReaderSettingsController.instance
                    .markLocalSettingsChanged(prefs));
              },
            ),
          ),
          const Divider(height: 1),
          _settingsDropdownTile(
            leading: Icons.auto_stories_outlined,
            title: loc?.pageTransition ?? 'Page transition',
            subtitle: loc?.pageTransitionSubtitle ??
                _st(
                  context,
                  'Efecto al pasar página en los lectores CBZ/CBR, PDF y EPUB',
                  'Effect when turning pages in CBZ/CBR, PDF and EPUB readers',
                ),
            trailing: DropdownButton<String>(
              key: const Key('pageTransitionDropdown'),
              value: pageTransitionModeValue(
                parsePageTransitionMode(
                  prefs!.getString(pageTransitionPreference),
                ),
              ),
              isDense: true,
              isExpanded: MediaQuery.sizeOf(context).width < 520,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(
                  value: pageTransitionModeValue(
                      PageTransitionMode.disabled),
                  child: Text(loc?.pageTransitionDisabled ?? 'Disabled'),
                ),
                DropdownMenuItem(
                  value:
                      pageTransitionModeValue(PageTransitionMode.slide),
                  child: Text(loc?.pageTransitionSlide ?? 'Slide'),
                ),
                DropdownMenuItem(
                  value:
                      pageTransitionModeValue(PageTransitionMode.pageTurn),
                  child: Text(loc?.pageTransitionTurn ?? '3D page turn'),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;
                unawaited(savePageTransitionMode(
                  prefs!,
                  parsePageTransitionMode(value),
                ).then((_) {
                  if (mounted) setState(() {});
                }));
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadFolderCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.folder_shared_outlined,
                    color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _st(context, 'Carpeta compartida de descargas',
                            'Shared download folder'),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      SelectableText(
                        libraryPath,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _pickLibraryFolder,
                  icon:
                      const Icon(Icons.drive_folder_upload_outlined, size: 18),
                  label: Text(_st(context, 'Cambiar', 'Change')),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _st(
                context,
                'Los libros descargados se guardan una sola vez y se comparten entre perfiles del dispositivo; cada perfil mantiene su propio progreso, anotaciones y estado de descarga.',
                'Downloaded books are stored once and shared between profiles on this device; each profile keeps its own progress, annotations and download state.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAboutCard(ThemeData theme, AppLocalizations? loc) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Image.asset('assets/images/logo_512.png',
                    width: 44, height: 44),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Jellybris',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${loc?.version ?? 'Version: '}$version',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Jellybris is a native Windows adaptation of JellyBook, the open-source book and comic reader for Jellyfin. Created by Amaru221. MIT License.',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      _launch('https://github.com/JellyBookOrg/JellyBook'),
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Original JellyBook (MIT)'),
                ),
                TextButton.icon(
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: 'Jellybris',
                    applicationVersion: version,
                    applicationIcon: Image.asset(
                      'assets/images/logo_512.png',
                      width: 64,
                      height: 64,
                    ),
                    applicationLegalese:
                        'MIT License. Jellybris by Amaru221. Based on JellyBook (MIT).',
                  ),
                  icon: const Icon(Icons.description_outlined, size: 16),
                  label: Text(loc?.licenses ?? 'Licenses'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _updateCard(UpdateChangeNotifier updater, ThemeData theme) {
    final release = updater.latestRelease;
    final busy = updater.isChecking || updater.isDownloading;
    final available = updater.hasUpdate;
    final current =
        updater.currentVersion.isEmpty ? version : updater.currentVersion;

    String subtitle;
    switch (updater.phase) {
      case UpdatePhase.checking:
        subtitle = 'Checking GitHub for a new release…';
        break;
      case UpdatePhase.downloading:
        subtitle = updater.statusMessage ?? 'Downloading the update…';
        break;
      case UpdatePhase.available:
        subtitle =
            'Version ${release?.displayVersion ?? ''} is available (installed: $current).';
        break;
      case UpdatePhase.upToDate:
        subtitle = 'You are on the latest version ($current).';
        break;
      case UpdatePhase.error:
        subtitle = updater.error ?? 'Could not check for updates.';
        break;
      case UpdatePhase.idle:
        subtitle =
            'Installed version: $current. Updates are delivered from GitHub Releases.';
        break;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.system_update_alt,
                    color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Jellybris updates',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: updater.phase == UpdatePhase.error
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: busy ? null : _checkForUpdates,
                  icon: updater.isChecking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 18),
                  label: const Text('Check for updates'),
                ),
              ],
            ),
            if (available && release != null) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: updater.isDownloading
                        ? null
                        : () => showUpdateAvailableDialog(context, updater),
                    icon: const Icon(Icons.system_update_alt, size: 18),
                    label: Text('Update to ${release.displayVersion}'),
                  ),
                  TextButton.icon(
                    onPressed: () => updater.openReleasePage(),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('View release on GitHub'),
                  ),
                  if (updater.assetName != null)
                    Text(
                      updater.assetName!,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                ],
              ),
              if (updater.isDownloading) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value:
                      updater.totalBytes > 0 ? updater.downloadProgress : null,
                ),
                const SizedBox(height: 6),
                Text(
                  updater.totalBytes > 0
                      ? '${(updater.downloadProgress * 100).round()}% downloaded'
                      : 'Downloading…',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
              if (!updater.isDownloading &&
                  updater.statusMessage != null &&
                  updater.statusMessage!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  updater.statusMessage!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.primary),
                ),
              ],
              if (updater.error != null && updater.error!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  updater.error!,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.error),
                ),
              ],
            ],
            const Divider(height: 26),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.notifications_outlined),
              title: const Text('Notify me when a new version is available'),
              subtitle: const Text(
                  'Shown when Jellybris starts; you can also check here at any time.'),
              value: updater.notifyOnStartup,
              onChanged: (value) => updater.notifyOnStartup = value,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, ThemeData theme) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(
          title.toUpperCase(),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      );

  String _localeValue(LocaleChangeNotifier notifier) {
    final saved = prefs!.getString('localeString');
    if (notifier.locale == null || saved == null || saved.isEmpty)
      return 'system';
    return saved;
  }

  List<DropdownMenuItem<String>> _languageItems(AppLocalizations? loc) {
    final items = <DropdownMenuItem<String>>[
      DropdownMenuItem(
          value: 'system', child: Text(loc?.systemTheme ?? 'System default')),
    ];
    final locales = AppLocalizations.supportedLocales
        .where((l) => l.languageCode != 'en' || l.countryCode == null)
        .toList()
      ..sort((a, b) => a.toString().compareTo(b.toString()));
    final seen = <String>{};
    for (final locale in locales) {
      final value = locale.toString();
      if (value == 'en_pirate' || value == 'zh_CHT') continue;
      if (!seen.add(value)) continue;
      final label =
          _languageNames[value] ?? _languageNames[locale.languageCode] ?? value;
      items.add(DropdownMenuItem(
        value: value,
        child: Text('$label  (${locale.languageCode})'),
      ));
    }
    return items;
  }

  Widget _settingsDropdownTile({
    required IconData leading,
    required String title,
    String? subtitle,
    required Widget trailing,
  }) {
    final theme = Theme.of(context);
    final compact = MediaQuery.sizeOf(context).width < 520;
    final titleWidget = Text(
      title,
      softWrap: true,
      style: theme.textTheme.bodyLarge?.copyWith(
        fontSize: compact ? 15 : 16,
        fontWeight: FontWeight.w600,
      ),
    );
    final subtitleWidget = subtitle == null
        ? null
        : Text(
            subtitle,
            softWrap: true,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          );
    if (!compact) {
      return ListTile(
        leading: Icon(leading),
        title: titleWidget,
        subtitle: subtitleWidget,
        trailing: trailing,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(leading, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    titleWidget,
                    if (subtitleWidget != null) ...[
                      const SizedBox(height: 2),
                      subtitleWidget,
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 34),
            child: SizedBox(
                width: double.infinity,
                child: Align(alignment: Alignment.centerLeft, child: trailing)),
          ),
        ],
      ),
    );
  }

  Widget _readingSyncCard(ThemeData theme) {
    return AnimatedBuilder(
      animation: ReadingSyncController.instance,
      builder: (context, _) {
        final state = ReadingSyncController.instance.uiState;
        final compact = MediaQuery.sizeOf(context).width < 420;
        final String subtitle;
        if (state.isPluginUnavailable) {
          subtitle =
              'Plugin Jellybris no disponible. El progreso se guarda en local.';
        } else if (state.pendingCount > 0) {
          subtitle = '${state.pendingCount} cambios pendientes de sincronizar.';
        } else if (state.phase == ReadingSyncPhase.synced) {
          subtitle = 'Progreso sincronizado con Jellyfin.';
        } else {
          subtitle =
              'Sincroniza tu progreso entre dispositivos y consulta tus estadísticas de lectura.';
        }
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('readingStatisticsEntry'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const ReadingStatisticsScreen(),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    state.isPluginUnavailable
                        ? Icons.cloud_off_outlined
                        : Icons.sync_rounded,
                    color: state.isPluginUnavailable
                        ? Colors.orange.shade800
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Progreso y estadísticas de lectura',
                          softWrap: true,
                          style: TextStyle(
                            fontSize: compact ? 14 : 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          softWrap: true,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: compact ? 12 : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _syncDiagnosticsCard(ThemeData theme) {
    final compact = MediaQuery.sizeOf(context).width < 420;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('syncDiagnosticsEntry'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const SyncDiagnosticsScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.health_and_safety_outlined,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Diagnóstico de sincronización',
                      softWrap: true,
                      style: TextStyle(
                        fontSize: compact ? 14 : 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Salud de la sincronización, pendientes por libro, conflictos, errores y causas accionables.',
                      softWrap: true,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: compact ? 12 : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _updateLookupSettings(LookupSettings next) async {
    setState(() => _lookupSettings = next);
    final p = prefs;
    if (p != null) {
      await next.saveToPreferences(p);
    }
  }

  Widget _readingAidsCard(ThemeData theme) {
    final compact = MediaQuery.sizeOf(context).width < 420;
    return Card(
      key: const Key('readingAidsCard'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_stories_outlined,
                    color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Ayudas a la lectura',
                    style: TextStyle(
                      fontSize: compact ? 14 : 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Diccionario, traducción y Wikipedia usan servicios externos (solo se envía el texto seleccionado). '
              'La lectura en voz alta usa la voz del dispositivo y funciona sin conexión.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const Divider(height: 18),
            SwitchListTile(
              key: const Key('settingsLookupExternalSwitch'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.public),
              title: const Text('Servicios externos'),
              subtitle: const Text(
                  'Diccionario, traducción y Wikipedia al seleccionar texto'),
              value: _lookupSettings.externalServicesEnabled,
              onChanged: (value) => _updateLookupSettings(
                  _lookupSettings.copyWith(externalServicesEnabled: value)),
            ),
            SwitchListTile(
              key: const Key('settingsLookupCacheSwitch'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.save_outlined),
              title: const Text('Caché de consultas'),
              subtitle: const Text(
                  'Guarda los últimos resultados para reabrirlos sin conexión'),
              value: _lookupSettings.cacheEnabled,
              onChanged: (value) => _updateLookupSettings(
                  _lookupSettings.copyWith(cacheEnabled: value)),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _lookupLanguageDropdown(
                  key: const Key('settingsLookupDictionaryLanguage'),
                  label: 'Diccionario',
                  value: _lookupSettings.dictionaryLanguage,
                  onChanged: (v) => _updateLookupSettings(
                      _lookupSettings.copyWith(dictionaryLanguage: v)),
                ),
                _lookupLanguageDropdown(
                  key: const Key('settingsLookupTranslationSource'),
                  label: 'Traducir desde',
                  value: _lookupSettings.translationSource,
                  onChanged: (v) => _updateLookupSettings(
                      _lookupSettings.copyWith(translationSource: v)),
                ),
                _lookupLanguageDropdown(
                  key: const Key('settingsLookupTranslationTarget'),
                  label: 'Traducir a',
                  value: _lookupSettings.translationTarget,
                  onChanged: (v) => _updateLookupSettings(
                      _lookupSettings.copyWith(translationTarget: v)),
                ),
                _lookupLanguageDropdown(
                  key: const Key('settingsLookupWikipediaLanguage'),
                  label: 'Wikipedia',
                  value: _lookupSettings.wikipediaLanguage,
                  onChanged: (v) => _updateLookupSettings(
                      _lookupSettings.copyWith(wikipediaLanguage: v)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _lookupLanguageDropdown({
    Key? key,
    required String label,
    required String value,
    required ValueChanged<String> onChanged,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 160),
      child: DropdownButtonFormField<String>(
        key: key,
        value: lookupLanguages.any((l) => l['code'] == value)
            ? value
            : lookupLanguages.first['code'],
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          isDense: true,
          border: const OutlineInputBorder(),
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
      ),
    );
  }

  Widget _readerSettingsSyncCard(ThemeData theme) {
    return AnimatedBuilder(
      animation: ReaderSettingsController.instance,
      builder: (context, _) {
        final controller = ReaderSettingsController.instance;
        final state = controller.uiState;
        final compact = MediaQuery.sizeOf(context).width < 420;
        String subtitle;
        if (state.isPluginUnavailable) {
          subtitle =
              'Plugin no disponible. Los ajustes del lector se guardan en local.';
        } else if (state.phase == ReaderSettingsSyncPhase.synced) {
          subtitle =
              'Fuente, colores, vista, dirección y velocidad sincronizados.';
        } else if (state.errorMessage != null) {
          subtitle = state.errorMessage!;
        } else {
          subtitle =
              'Sincroniza fuente y tamaño, colores, vista de página, dirección de lectura y velocidad de audio.';
        }
        return Card(
          key: const Key('readerSettingsSyncCard'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      state.isPluginUnavailable
                          ? Icons.cloud_off_outlined
                          : Icons.tune_rounded,
                      color: state.isPluginUnavailable
                          ? Colors.orange.shade800
                          : theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ajustes del lector',
                            softWrap: true,
                            style: TextStyle(
                              fontSize: compact ? 14 : 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            softWrap: true,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: compact ? 12 : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    key: const Key('readerSettingsSyncNow'),
                    onPressed: state.isSyncing
                        ? null
                        : () => unawaited(controller.syncNow()),
                    icon: state.isSyncing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync_rounded, size: 18),
                    label: Text(
                      state.isSyncing
                          ? 'Sincronizando…'
                          : 'Sincronizar ajustes',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _annotationConflictsCard(ThemeData theme) {
    final compact = MediaQuery.sizeOf(context).width < 420;
    final subtitle = _conflictCount > 0
        ? '$_conflictCount conflicto${_conflictCount == 1 ? '' : 's'} pendiente${_conflictCount == 1 ? '' : 's'} de resolver.'
        : 'No hay conflictos pendientes.';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('annotationConflictsEntry'),
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(
                builder: (_) => const AnnotationConflictsScreen()),
          );
          await _loadConflictCount();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                Icons.sync_problem_outlined,
                color: _conflictCount > 0
                    ? theme.colorScheme.error
                    : theme.colorScheme.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Conflictos de anotaciones',
                      softWrap: true,
                      style: TextStyle(
                        fontSize: compact ? 14 : 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      softWrap: true,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: compact ? 12 : null,
                      ),
                    ),
                  ],
                ),
              ),
              if (_conflictCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$_conflictCount',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 2),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _annotationSearchCard(ThemeData theme) {
    final compact = MediaQuery.sizeOf(context).width < 420;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('annotationSearchEntry'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AnnotationsSearchScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.search_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Búsqueda global de anotaciones',
                      softWrap: true,
                      style: TextStyle(
                        fontSize: compact ? 14 : 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Busca notas, subrayados y marcadores de todos tus libros.',
                      softWrap: true,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: compact ? 12 : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profilesCard(ThemeData theme) {
    final compact = MediaQuery.sizeOf(context).width < 420;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('profilesEntry'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ProfilesScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.switch_account_rounded,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Perfiles y cambio de cuenta',
                      softWrap: true,
                      style: TextStyle(
                        fontSize: compact ? 14 : 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Cambia entre cuentas guardadas sin cerrar sesión; cada perfil tiene datos y descargas aislados.',
                      softWrap: true,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: compact ? 12 : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _studyModeCard(ThemeData theme) {
    final compact = MediaQuery.sizeOf(context).width < 420;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('studyModeEntry'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const StudyScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.school_rounded, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Modo estudio (flashcards)',
                      softWrap: true,
                      style: TextStyle(
                        fontSize: compact ? 14 : 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Crea mazos desde tus anotaciones, repasa con repetición espaciada y consulta tus estadísticas.',
                      softWrap: true,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: compact ? 12 : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _annotationBackupCard(ThemeData theme) {
    final compact = MediaQuery.sizeOf(context).width < 420;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('annotationBackupEntry'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AnnotationBackupScreen()),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.import_export_rounded,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Exportar, importar y backup',
                      softWrap: true,
                      style: TextStyle(
                        fontSize: compact ? 14 : 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Exporta anotaciones (JSON/Markdown/CSV), importa con vista previa y crea o restaura backups.',
                      softWrap: true,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: compact ? 12 : null,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _accountCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: theme.colorScheme.primary.withOpacity(0.15),
              backgroundImage:
                  _profileImage != null ? MemoryImage(_profileImage!) : null,
              child: _profileImage == null
                  ? const Icon(Icons.person, size: 32)
                  : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    username.isEmpty ? 'Jellyfin account' : username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    server,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.14),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, color: Colors.green, size: 9),
                  SizedBox(width: 6),
                  Text('Connected',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
