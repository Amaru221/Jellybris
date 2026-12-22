// Main shell: a Windows-style left navigation sidebar on desktop and the
// original bottom navigation bar on phones/tablets.

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_nav_bar/google_nav_bar.dart';
import 'package:jellybris/l10n/l10n.dart';
import 'package:jellybris/screens/MainScreens/continueReadingScreen.dart';
import 'package:jellybris/screens/MainScreens/downloadsScreen.dart';
import 'package:jellybris/screens/MainScreens/mainMenu.dart';
import 'package:jellybris/screens/MainScreens/searchScreen.dart';
import 'package:jellybris/screens/MainScreens/settingsScreen.dart';
import 'package:jellybris/utils/app_paths.dart';
import 'package:jellybris/widgets/sync_reset_prompt_host.dart';
import 'package:window_manager/legacy.dart';

class HomeScreen extends StatefulWidget {
  /// Optional override for the desktop/mobile shell choice, used by
  /// responsive widget tests (E3-T4). Production code leaves it null.
  final bool? desktopOverride;

  const HomeScreen({super.key, this.desktopOverride});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  List<Widget> get _screens => [
        MainMenu(onNavigate: _navigateTo),
        const DownloadsScreen(),
        const ContinueReadingScreen(),
        const SettingsScreen(),
      ];

  void _navigateTo(int index) {
    if (!mounted) return;
    setState(() => _selectedIndex = index);
  }

  Future<void> _openSearch() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const SearchScreen()),
    );
  }

  Future<void> _toggleFullscreen() async {
    if (!isDesktopPlatform) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
  }

  @override
  Widget build(BuildContext context) {
    return SyncResetPromptHost(child: _buildShell(context));
  }

  Widget _buildShell(BuildContext context) {
    if (widget.desktopOverride ?? isDesktopPlatform) {
      return CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.f11): _toggleFullscreen,
          const SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _openSearch,
          const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
              _navigateTo(0),
          const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
              _navigateTo(1),
          const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
              _navigateTo(2),
          const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
              _navigateTo(3),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            body: Row(
              children: [
                _DesktopSidebar(
                  selectedIndex: _selectedIndex,
                  onSelect: _navigateTo,
                  onSearch: _openSearch,
                  onToggleFullscreen: _toggleFullscreen,
                ),
                Expanded(
                  child: _screens[_selectedIndex],
                ),
              ],
            ),
          ),
        ),
      );
    }

    final compactNav = MediaQuery.sizeOf(context).width < 420;
    return Scaffold(
      resizeToAvoidBottomInset: true,
      // The main content must stay above the bottom navigation bar. With
      // extendBody enabled the body paints underneath the bar (and rounded
      // corners), hiding the last rows of Library and Settings on phones.
      extendBody: false,
      body: _screens[_selectedIndex],
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Container(
            key: const Key('mobileBottomNavigationBar'),
            height: 68,
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compactNav ? 2.0 : 12.0,
              ),
              child: GNav(
                rippleColor: Theme.of(context).colorScheme.secondary,
                hoverColor: Theme.of(context).colorScheme.secondary,
                activeColor: Colors.white,
                tabBorderRadius: 16,
                tabBackgroundGradient: LinearGradient(
                  colors: [
                    const Color(0xFFAA5CC3).withValues(alpha: 0.75),
                    const Color(0xFF00A4DC).withValues(alpha: 0.75),
                  ],
                ),
                tabActiveBorder: Theme.of(context).brightness == Brightness.dark
                    ? Border.all(color: Colors.transparent, width: 0)
                    : Border.all(color: Colors.white, width: 1),
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                tabMargin: const EdgeInsets.symmetric(horizontal: 2),
                haptic: true,
                textSize: compactNav ? 11 : null,
                iconSize: compactNav ? 21 : 24,
                gap: compactNav ? 2 : 8,
                padding: EdgeInsets.symmetric(
                  horizontal: compactNav ? 2 : 20,
                  vertical: 8,
                ),
                duration: const Duration(milliseconds: 600),
                tabBackgroundColor: Theme.of(context).primaryColor,
                color: Colors.white,
                tabs: [
                  GButton(
                    icon: Icons.home,
                    text: AppLocalizations.of(context)?.home ?? 'Home',
                  ),
                  GButton(
                    icon: Icons.download,
                    text:
                        AppLocalizations.of(context)?.downloads ?? 'Downloads',
                  ),
                  GButton(
                    icon: Icons.book,
                    text: AppLocalizations.of(context)?.reading ?? 'Reading',
                  ),
                  GButton(
                    icon: Icons.settings,
                    text: AppLocalizations.of(context)?.settings ?? 'Settings',
                  ),
                ],
                selectedIndex: _selectedIndex,
                onTabChange: _navigateTo,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onSearch;
  final VoidCallback onToggleFullscreen;

  const _DesktopSidebar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onSearch,
    required this.onToggleFullscreen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = AppLocalizations.of(context);
    final expanded = MediaQuery.of(context).size.width >= 1080;
    final width = expanded ? 228.0 : 78.0;
    final isDark = theme.brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF151821) : Colors.white;

    final items = [
      (Icons.collections_bookmark_outlined, loc?.library ?? 'Library', 0),
      (Icons.download_outlined, loc?.downloads ?? 'Downloads', 1),
      (
        Icons.auto_stories_outlined,
        loc?.continueReading ?? 'Continue Reading',
        2
      ),
      (Icons.settings_outlined, loc?.settings ?? 'Settings', 3),
    ];

    return Container(
      width: width,
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          right: BorderSide(
              color: theme.dividerTheme.color ?? const Color(0xFF2A2F3A)),
        ),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment:
              expanded ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                  expanded ? 18 : 0, 18, expanded ? 12 : 0, 14),
              child: expanded
                  ? Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset('assets/images/logo_512.png',
                              width: 36, height: 36),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Jellybris',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                            Text(
                              'for Windows',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : Tooltip(
                      message: 'Jellybris',
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset('assets/images/logo_512.png',
                            width: 36, height: 36),
                      ),
                    ),
            ),
            if (expanded)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Material(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: isDark ? 0.45 : 1),
                  borderRadius: BorderRadius.circular(10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onSearch,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 9),
                      child: Row(
                        children: [
                          Icon(Icons.search,
                              size: 19,
                              color: theme.colorScheme.onSurfaceVariant),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              loc?.search ?? 'Search',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ),
                          Text(
                            'Ctrl K',
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: IconButton(
                  tooltip: '${loc?.search ?? 'Search'} (Ctrl+K)',
                  icon: const Icon(Icons.search),
                  onPressed: onSearch,
                ),
              ),
            const SizedBox(height: 14),
            for (final item in items)
              _SidebarItem(
                icon: item.$1,
                label: item.$2,
                selected: selectedIndex == item.$3,
                expanded: expanded,
                onTap: () => onSelect(item.$3),
              ),
            const Spacer(),
            if (expanded)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 12, 4),
                child: Text(
                  'F11  Full screen',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            Padding(
              padding: EdgeInsets.only(bottom: 10, right: expanded ? 0 : 0),
              child: expanded
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        tooltip: 'Full screen (F11)',
                        icon: const Icon(Icons.fullscreen),
                        onPressed: onToggleFullscreen,
                      ),
                    )
                  : IconButton(
                      tooltip: 'Full screen (F11)',
                      icon: const Icon(Icons.fullscreen),
                      onPressed: onToggleFullscreen,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedBg = theme.colorScheme.primary.withValues(alpha: 0.14);
    final selectedFg = theme.colorScheme.primary;
    final child = Material(
      color: selected ? selectedBg : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Padding(
          padding:
              EdgeInsets.symmetric(horizontal: expanded ? 12 : 0, vertical: 11),
          child: Row(
            mainAxisAlignment:
                expanded ? MainAxisAlignment.start : MainAxisAlignment.center,
            children: [
              Icon(icon,
                  size: 21,
                  color: selected
                      ? selectedFg
                      : theme.colorScheme.onSurfaceVariant),
              if (expanded) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color:
                          selected ? selectedFg : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding:
          EdgeInsets.symmetric(horizontal: expanded ? 12 : 12, vertical: 3),
      child: expanded ? child : Tooltip(message: label, child: child),
    );
  }
}
