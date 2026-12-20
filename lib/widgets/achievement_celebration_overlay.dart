// Reddit-style achievement unlocked popup shown over the app after leaving a
// reader when a phase/achievement was completed during the reading session.
// Global host wraps the Navigator; it consumes the controller celebration
// queue one item at a time and marks each event notified when displayed.

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/services/achievement_controller.dart';
import 'package:jellybris/widgets/achievement_badge.dart';
import 'package:jellybris/widgets/rarity_frame_painter.dart';

class AchievementCelebrationHost extends StatefulWidget {
  final Widget child;
  final AchievementController? controller;

  const AchievementCelebrationHost({
    super.key,
    required this.child,
    this.controller,
  });

  @override
  State<AchievementCelebrationHost> createState() =>
      _AchievementCelebrationHostState();
}

class _AchievementCelebrationHostState
    extends State<AchievementCelebrationHost> {
  late final AchievementController _controller =
      widget.controller ?? AchievementController.instance;
  String? _shownKey;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onChanged);
    _onChanged();
  }

  @override
  void dispose() {
    _controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    final current = _controller.celebrations.isEmpty
        ? null
        : _controller.celebrations.first;
    if (current == null) {
      if (_shownKey != null) {
        setState(() => _shownKey = null);
      }
      return;
    }
    if (_shownKey != current.key) {
      setState(() => _shownKey = current.key);
    }
  }

  Future<void> _dismiss() async {
    if (_dismissing) return;
    _dismissing = true;
    try {
      await _controller.dismissCelebration();
    } finally {
      _dismissing = false;
    }
    if (mounted) _onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final current = _controller.celebrations.isEmpty
        ? null
        : _controller.celebrations.first;
    return Stack(
      children: [
        widget.child,
        if (current != null)
          Positioned(
            top: MediaQuery.of(context).padding.top + 14,
            left: 14,
            right: 14,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: AchievementUnlockedPopup(
                  key: ValueKey('celebration-${current.key}'),
                  event: current,
                  onDismiss: _dismiss,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class AchievementUnlockedPopup extends StatefulWidget {
  final AchievementUnlockEvent event;
  final VoidCallback onDismiss;
  final Duration autoDismissAfter;

  const AchievementUnlockedPopup({
    super.key,
    required this.event,
    required this.onDismiss,
    this.autoDismissAfter = const Duration(milliseconds: 3800),
  });

  @override
  State<AchievementUnlockedPopup> createState() =>
      _AchievementUnlockedPopupState();
}

class _AchievementUnlockedPopupState extends State<AchievementUnlockedPopup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _anim.forward();
    _timer = Timer(widget.autoDismissAfter, () {
      if (mounted) widget.onDismiss();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = widget.event.definition;
    final phase = def.phases[widget.event.phaseIndex];
    final rarity = phase.rarity;
    final color = rarityColor(rarity);
    final dark = rarityDarkColor(rarity);
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final title = widget.event.isFinal
        ? '¡Logro desbloqueado!'
        : '¡Fase ${widget.event.phaseIndex + 1} de ${def.phases.length} desbloqueada!';
    final description = widget.event.isFinal
        ? def.description
        : '${def.title}: ${def.description}';

    final card = Material(
      key: const Key('achievementCelebrationPopup'),
      color: Colors.transparent,
      child: InkWell(
        onTap: widget.onDismiss,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: [
                Color.lerp(theme.colorScheme.surface, color, 0.18)!,
                theme.colorScheme.surface,
              ],
            ),
            border: Border.all(color: color.withValues(alpha: 0.75), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: 22,
                spreadRadius: 1,
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            children: [
              AchievementBadge(
                definition: def,
                rarity: rarity,
                unlocked: true,
                size: 72,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      key: const Key('achievementCelebrationTitle'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      def.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      rarity.upperLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: dark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      liveRegion: true,
      label: '$title ${def.title}. ${def.description}',
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (!reduceMotion)
            Positioned.fill(
              top: -40,
              bottom: -40,
              left: -30,
              right: -30,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _anim,
                  builder: (context, _) => CustomPaint(
                    painter: _ConfettiBurstPainter(
                      progress: _anim.value,
                      color: color,
                    ),
                  ),
                ),
              ),
            ),
          AnimatedBuilder(
            animation: _anim,
            builder: (context, child) {
              final t = Curves.easeOutBack.transform(
                _anim.value.clamp(0.0, 1.0),
              );
              return reduceMotion
                  ? Opacity(opacity: _anim.value.clamp(0.0, 1.0), child: child)
                  : Transform.scale(
                      scale: 0.72 + 0.28 * t,
                      child: Opacity(
                        opacity: _anim.value.clamp(0.0, 1.0),
                        child: child,
                      ),
                    );
            },
            child: card,
          ),
        ],
      ),
    );
  }
}

class _ConfettiBurstPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _ConfettiBurstPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final center = Offset(size.width * 0.5, size.height * 0.55);
    final random = math.Random(42);
    final eased = Curves.easeOutCubic.transform(progress);
    final fade = (1 - progress).clamp(0.0, 1.0);
    for (var i = 0; i < 26; i++) {
      final angle = random.nextDouble() * math.pi * 2;
      final speed = 50 + random.nextDouble() * 90;
      final radius = speed * eased;
      final pos = center +
          Offset(math.cos(angle) * radius, math.sin(angle) * radius * 0.55 + eased * 24);
      final paint = Paint()
        ..color = (i.isEven
                ? color
                : Color.lerp(color, Colors.white, 0.6)!)
            .withValues(alpha: fade * 0.9);
      final w = 3.0 + random.nextDouble() * 4;
      final h = 2.0 + random.nextDouble() * 3;
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle + progress * 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: h),
          const Radius.circular(1),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiBurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
