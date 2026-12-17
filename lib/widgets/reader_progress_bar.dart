import 'package:flutter/material.dart';

/// Thin determinate reading-progress line intended for the bottom of a
/// reader's [AppBar]. It spans the full width of the navigation bar.
class ReaderProgressBar extends StatelessWidget implements PreferredSizeWidget {
  final double? value;

  /// When true the bar is shown as an indeterminate loader while the book
  /// content is loading; once loaded it returns to the normal progress mode.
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = (value ?? 0).isNaN
        ? 0.0
        : (value ?? 0).clamp(0.0, 1.0).toDouble();
    return SizedBox(
      width: double.infinity,
      height: height,
      child: LinearProgressIndicator(
        key: const Key('readerProgressBar'),
        value: loading ? null : progress,
        minHeight: height,
        color: color ?? theme.colorScheme.primary,
        backgroundColor: backgroundColor ??
            theme.colorScheme.primary.withOpacity(0.18),
        semanticsLabel: loading ? 'Cargando libro' : 'Progreso de lectura',
        semanticsValue: loading ? null : '${(progress * 100).round()}%',
      ),
    );
  }
}
