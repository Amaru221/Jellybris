// Achievements showcase embedded in the reading statistics screen. It works
// offline and independently of the plugin statistics loader.

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/data/achievements_catalog.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/screens/achievements_screen.dart';
import 'package:jellybris/services/achievement_controller.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/widgets/achievement_badge.dart';
import 'package:jellybris/widgets/achievement_card.dart';
import 'package:jellybris/widgets/rarity_frame_painter.dart';

class AchievementsShowcase extends StatefulWidget {
  final AchievementController? controller;

  const AchievementsShowcase({super.key, this.controller});

  @override
  State<AchievementsShowcase> createState() => _AchievementsShowcaseState();
}

class _AchievementsShowcaseState extends State<AchievementsShowcase> {
  late final AchievementController _controller =
      widget.controller ?? AchievementController.instance;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = visibleAchievementsCatalog.length;
    final unlocked = _controller.unlockedCount;
    final slots = _controller.showcase;
    final sync = _controller.syncState;

    return Card(
      key: const Key('achievementsShowcase'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.emoji_events_rounded,
                    size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Expositor de logros',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '$unlocked de $total logros',
                  key: const Key('achievementShowcaseSummary'),
                  style: theme.textTheme.labelLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : unlocked / total,
                minHeight: 7,
              ),
            ),
            if (sync.isDegraded) ...[
              const SizedBox(height: 6),
              Text(
                'Sincronización no disponible: los logros se guardan en local.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final columns = width >= 720 ? 6 : (width >= 440 ? 3 : 2);
                const spacing = 8.0;
                final slotWidth =
                    (width - spacing * (columns - 1)) / columns;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (var i = 0; i < maxPinnedAchievements; i++)
                      SizedBox(
                        width: slotWidth,
                        child: i < slots.length
                            ? _ShowcaseSlot(
                                progress: slots[i],
                                onTap: () => showAchievementDetail(
                                  context,
                                  slots[i],
                                  onTogglePin: () => _controller
                                      .togglePinned(slots[i].definition.id),
                                ),
                              )
                            : const _EmptyShowcaseSlot(),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                key: const Key('achievementsShowAll'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AchievementsScreen(
                      controller: widget.controller,
                    ),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                label: const Text('Ver todos los logros'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShowcaseSlot extends StatelessWidget {
  final AchievementProgress progress;
  final VoidCallback onTap;

  const _ShowcaseSlot({required this.progress, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = progress.definition;
    final rarity = progress.activeRarity;
    return InkWell(
      key: Key('achievementShowcaseSlot-${def.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AchievementBadge(
              definition: def,
              rarity: rarity,
              unlocked: progress.unlocked,
              size: 64,
            ),
            const SizedBox(height: 6),
            Text(
              def.title,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              progress.counterText,
              style: theme.textTheme.labelSmall?.copyWith(
                color: rarityColor(rarity),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyShowcaseSlot extends StatelessWidget {
  const _EmptyShowcaseSlot();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: border, width: 1.5),
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.35),
            ),
            child: Icon(
              Icons.lock_outline_rounded,
              size: 22,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Vacío',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
