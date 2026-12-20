// Reusable book/comic/audiobook/collection card used by the library grid and
// collection screens.

import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:jellybris/utils/library_grid_metrics.dart';
import 'package:jellybris/widgets/book_cover.dart';

class LibraryBookCard extends StatefulWidget {
  final Entry entry;

  /// Optional custom tap handler. When omitted the card opens [InfoScreen].
  final VoidCallback? onTap;

  /// Called after returning from [InfoScreen] when the entry changed
  /// (favorite, download or progress state).
  final ValueChanged<Entry>? onEntryChanged;

  const LibraryBookCard({
    super.key,
    required this.entry,
    this.onTap,
    this.onEntryChanged,
  });

  @override
  State<LibraryBookCard> createState() => _LibraryBookCardState();
}

class _LibraryBookCardState extends State<LibraryBookCard> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  bool get _isFolder => widget.entry.type == EntryType.folder;

  String get _badge {
    if (_isFolder) return '';
    final remote = widget.entry.path.split(RegExp(r'[\\/]')).last;
    final dot = remote.lastIndexOf('.');
    if (dot > 0 && dot < remote.length - 1) {
      return remote.substring(dot + 1).toUpperCase();
    }
    switch (widget.entry.type) {
      case EntryType.audiobook:
        return 'AUDIO';
      case EntryType.comic:
        return 'COMIC';
      default:
        return '';
    }
  }

  String get _year {
    final match = RegExp(r'\b(1[5-9]\d{2}|20\d{2}|21\d{2})\b')
        .firstMatch(widget.entry.releaseDate);
    return match?.group(0) ?? '';
  }

  String get _subtitle {
    if (_isFolder) return 'Collection';
    final writer = (widget.entry.writer ?? '').trim();
    if (writer.isNotEmpty) return writer;
    if (_year.isNotEmpty) return _year;
    switch (widget.entry.type) {
      case EntryType.audiobook:
        return 'Audiobook';
      case EntryType.comic:
        return 'Comic';
      default:
        return 'Book';
    }
  }

  String get _metaLine {
    final badge = _badge;
    if (badge.isEmpty) return _subtitle;
    if (badge.toLowerCase() == _subtitle.toLowerCase()) return _subtitle;
    return '$_subtitle · $badge';
  }

  IconData get _fallbackIcon {
    switch (widget.entry.type) {
      case EntryType.audiobook:
        return Icons.headphones_rounded;
      case EntryType.comic:
        return Icons.auto_awesome_mosaic_rounded;
      case EntryType.folder:
        return Icons.folder_rounded;
      default:
        return Icons.menu_book_rounded;
    }
  }

  Widget _glassIcon(IconData icon, Color color, {String? semanticLabel}) {
    return Semantics(
      label: semanticLabel,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.56),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Icon(icon, size: 14, color: color),
      ),
    );
  }

  Future<void> _openDefault() async {
    final entry = widget.entry;
    final Entry? updatedEntry = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => InfoScreen(entry: entry),
      ),
    );
    if (updatedEntry != null && mounted) {
      setState(() {
        entry.isFavorited = updatedEntry.isFavorited;
        entry.downloaded = updatedEntry.downloaded;
        entry.progress = updatedEntry.progress;
      });
      widget.onEntryChanged?.call(updatedEntry);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final entry = widget.entry;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 180);
    final active = _hovered || _focused;
    final hasProgress = entry.progress > 0;
    final progress = (entry.progress / 100).clamp(0.0, 1.0);
    final percent = entry.progress.clamp(0, 100).round();
    final radius = BorderRadius.circular(18);
    final cardColor = theme.cardTheme.color ??
        (isDark ? const Color(0xFF1C2029) : Colors.white);
    final outlineColor = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.07);
    final hasStatusIcon = entry.isFavorited || entry.downloaded || _isFolder;

    return Semantics(
      button: true,
      label: entry.title,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: _pressed && !reduceMotion ? 0.985 : 1.0,
          duration:
              reduceMotion ? Duration.zero : const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(0, active ? -6 : 0, 0),
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(
                    cardColor,
                    theme.colorScheme.primary,
                    isDark ? 0.055 : 0.02,
                  )!,
                  cardColor,
                ],
              ),
              border: Border.all(
                color: active
                    ? theme.colorScheme.primary.withValues(alpha: 0.55)
                    : outlineColor,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDark
                        ? (active ? 0.52 : 0.30)
                        : (active ? 0.17 : 0.08),
                  ),
                  blurRadius: active ? 30 : 14,
                  offset: Offset(0, active ? 15 : 7),
                ),
                if (active)
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.16),
                    blurRadius: 26,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: radius,
                  splashColor: theme.colorScheme.primary.withValues(alpha: 0.10),
                  highlightColor: theme.colorScheme.primary.withValues(alpha: 0.05),
                  onTap: widget.onTap ?? _openDefault,
                  onHover: (value) {
                    if (_hovered != value) setState(() => _hovered = value);
                  },
                  onFocusChange: (value) {
                    if (_focused != value) setState(() => _focused = value);
                  },
                  onHighlightChanged: (value) {
                    if (_pressed != value) setState(() => _pressed = value);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AspectRatio(
                          aspectRatio: LibraryGridMetrics.coverRatio,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              AnimatedScale(
                                scale: active && !reduceMotion ? 1.022 : 1.0,
                                duration: reduceMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                                child: BookCover(
                                  imageUrl: entry.imagePath,
                                  fallbackTitle: entry.title.trim(),
                                  fallbackSubtitle: _subtitle,
                                  fallbackIcon: _fallbackIcon,
                                ),
                              ),
                              if (hasStatusIcon)
                                Positioned(
                                  top: 8,
                                  right: 8,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      if (_isFolder)
                                        _glassIcon(
                                          Icons.folder_rounded,
                                          const Color(0xFFFFC857),
                                          semanticLabel: 'Collection',
                                        ),
                                      if (_isFolder && entry.isFavorited)
                                        const SizedBox(height: 6),
                                      if (entry.isFavorited)
                                        _glassIcon(
                                          Icons.favorite_rounded,
                                          const Color(0xFFFF6B81),
                                          semanticLabel: 'Favorite',
                                        ),
                                      if ((_isFolder || entry.isFavorited) &&
                                          entry.downloaded)
                                        const SizedBox(height: 6),
                                      if (entry.downloaded)
                                        _glassIcon(
                                          Icons.offline_pin_rounded,
                                          const Color(0xFF7BE495),
                                          semanticLabel: 'Downloaded',
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: AutoSizeText(
                                      entry.title.trim(),
                                      maxLines: 2,
                                      minFontSize: 9,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.2,
                                        letterSpacing: -0.15,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _metaLine,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    if (hasProgress) ...[
                                      const SizedBox(width: 6),
                                      Text(
                                        '$percent%',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: SizedBox(
                                    height: 3.5,
                                    child: hasProgress
                                        ? Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              ColoredBox(
                                                color: theme.colorScheme.primary
                                                    .withValues(alpha: 0.16),
                                              ),
                                              FractionallySizedBox(
                                                alignment: Alignment.centerLeft,
                                                widthFactor: progress,
                                                child: const DecoratedBox(
                                                  decoration: BoxDecoration(
                                                    gradient: LinearGradient(
                                                      colors: [
                                                        Color(0xFF00A4DC),
                                                        Color(0xFFAA5CC3),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
