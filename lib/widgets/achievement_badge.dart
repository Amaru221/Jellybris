// Achievement medallion: artwork clipped to the rarity geometry, rarity frame
// overlay (heraldic / radiant / crystal / arcane), locked grayscale/dashed
// state, effects and placeholder when no art exists.

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/widgets/rarity_frame_painter.dart';

class AchievementBadge extends StatelessWidget {
  final AchievementDefinition definition;
  final AchievementRarity? rarity;
  final bool unlocked;
  final double size;
  final bool showFrame;

  const AchievementBadge({
    super.key,
    required this.definition,
    this.rarity,
    this.unlocked = false,
    this.size = 96,
    this.showFrame = true,
  });

  @override
  Widget build(BuildContext context) {
    final tier = rarity ?? definition.activeRarityOrFirst;
    final animate = unlocked &&
        showFrame &&
        !MediaQuery.of(context).disableAnimations &&
        TickerMode.valuesOf(context).enabled;
    if (!animate) {
      return _buildBadge(context, tier, 0, false);
    }
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: AchievementFrameClock.instance,
        builder: (context, _) => _buildBadge(
          context,
          tier,
          AchievementFrameClock.instance.seconds,
          true,
        ),
      ),
    );
  }

  Widget _buildBadge(
    BuildContext context,
    AchievementRarity tier,
    double time,
    bool animate,
  ) {
    final innerSize = showFrame ? size * 0.78 : size;
    final icon = definition.icon;
    final locked = !unlocked;

    Widget art;
    if (icon.trim().isEmpty) {
      art = _PlaceholderArt(
        size: innerSize,
        color: rarityColor(tier),
      );
    } else {
      art = ClipPath(
        clipper: RarityShapeClipper(tier),
        child: Image.asset(
          icon,
          width: innerSize,
          height: innerSize,
          cacheWidth: (innerSize * 3).round(),
          cacheHeight: (innerSize * 3).round(),
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) => _PlaceholderArt(
            size: innerSize,
            color: rarityColor(tier),
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          LockedGrayscale(
            locked: locked,
            opacity: 0.42,
            child: SizedBox(
              width: innerSize,
              height: innerSize,
              child: art,
            ),
          ),
          if (showFrame)
            Positioned.fill(
              child: CustomPaint(
                painter: RarityFramePainter(
                  rarity: tier,
                  locked: locked,
                  time: time,
                  animate: animate,
                ),
              ),
            ),
          if (locked && showFrame)
            Positioned(
              right: size * 0.16,
              bottom: size * 0.14,
              child: Container(
                padding: EdgeInsets.all(size * 0.035),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surface
                      .withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey.shade500, width: 1),
                ),
                child: Icon(
                  Icons.lock_rounded,
                  size: size * 0.16,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

extension on AchievementDefinition {
  AchievementRarity get activeRarityOrFirst =>
      phases.isEmpty ? AchievementRarity.common : phases.first.rarity;
}

class _PlaceholderArt extends StatelessWidget {
  final double size;
  final Color color;

  const _PlaceholderArt({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.32),
            color.withValues(alpha: 0.1),
            theme.colorScheme.surfaceContainerHighest,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.emoji_events_rounded,
          size: size * 0.48,
          color: color.withValues(alpha: 0.9),
        ),
      ),
    );
  }
}
