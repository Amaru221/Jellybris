import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Thin reading-progress line intended for the bottom of a reader's [AppBar].
/// It spans the full width of the navigation bar. While [loading] is true it
/// shows a clearly visible sweeping loader moving horizontally across the bar.
class ReaderProgressBar extends StatefulWidget implements PreferredSizeWidget {
  final double? value;

  /// When true the bar is shown as an indeterminate sweeping loader while the
  /// book content is loading; once loaded it returns to the normal progress mode.
  final bool loading;
  final Color? color;
  final Color? backgroundColor;
  final double height;

  const ReaderProgressBar({
    super.key,
    required this.value,
    this.loading = false,
    this.color,
    this.backgroundColor,
    this.height = 3,
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  State<ReaderProgressBar> createState() => _ReaderProgressBarState();
}

class _ReaderProgressBarState extends State<ReaderProgressBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.loading) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant ReaderProgressBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.loading && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = (widget.value ?? 0).isNaN
        ? 0.0
        : (widget.value ?? 0).clamp(0.0, 1.0).toDouble();
    final trackColor =
        widget.backgroundColor ?? theme.colorScheme.primary.withValues(alpha: 0.18);
    final barColor = widget.color ?? theme.colorScheme.primary;

    if (widget.loading) {
      return SizedBox(
        key: const Key('readerProgressBar'),
        width: double.infinity,
        height: widget.height,
        child: Semantics(
          label: 'Cargando libro',
          child: ClipRect(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final trackWidth = constraints.maxWidth;
                final sweepWidth =
                    math.min(220.0, math.max(32.0, trackWidth * 0.34));
                return AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t =
                        Curves.easeInOutCubic.transform(_controller.value);
                    final left = -sweepWidth + (trackWidth + sweepWidth) * t;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: trackColor),
                        Positioned(
                          key: const Key('readerProgressBarSweep'),
                          left: left,
                          top: 0,
                          bottom: 0,
                          width: sweepWidth,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  barColor.withValues(alpha: 0.0),
                                  barColor,
                                  barColor.withValues(alpha: 0.0),
                                ],
                                stops: const [0.0, 0.5, 1.0],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: LinearProgressIndicator(
        key: const Key('readerProgressBar'),
        value: progress,
        minHeight: widget.height,
        color: barColor,
        backgroundColor: trackColor,
        semanticsLabel: 'Progreso de lectura',
        semanticsValue: '${(progress * 100).round()}%',
      ),
    );
  }
}
