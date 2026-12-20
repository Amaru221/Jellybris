// Achievement card (medallion + title + rarity chips + phases + counter/bar)
// and detail dialog shared by the showcase and the full achievements screen.

import 'package:material_ui/material_ui.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/widgets/achievement_badge.dart';
import 'package:jellybris/widgets/rarity_frame_painter.dart';

String _formatUnlockDate(DateTime? date) {
  if (date == null) return '';
  final local = date.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}

class AchievementCard extends StatelessWidget {
  final AchievementProgress progress;
  final VoidCallback? onTap;
  final VoidCallback? onTogglePin;
  final bool compact;

  const AchievementCard({
    super.key,
    required this.progress,
    this.onTap,
    this.onTogglePin,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = progress.definition;
    final unlocked = progress.unlocked;
    final rarity = progress.activeRarity;
    final color = rarityColor(rarity);
    final badgeSize = compact ? 72.0 : 96.0;

    return Semantics(
      button: onTap != null,
      label:
          '${def.title}, rareza ${rarity.label}, ${unlocked ? 'desbloqueado' : 'bloqueado'}, '
          'progreso ${progress.counterText}, fase ${progress.activePhaseIndex + 1} de ${progress.totalPhases}',
      child: Card(
        key: Key('achievementCard-${def.id}'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(compact ? 10 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AchievementBadge(
                      definition: def,
                      rarity: rarity,
                      unlocked: unlocked,
                      size: badgeSize,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            def.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            def.description,
                            maxLines: compact ? 2 : 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _RarityChip(rarity: rarity),
                              if (progress.totalPhases > 1)
                                _InfoChip(
                                  label:
                                      'Fase ${progress.activePhaseIndex + 1}/${progress.totalPhases}',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (onTogglePin != null)
                      IconButton(
                        key: Key('achievementPin-${def.id}'),
                        tooltip: progress.pinned
                            ? 'Quitar del expositor'
                            : 'Fijar en el expositor',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          progress.pinned
                              ? Icons.push_pin_rounded
                              : Icons.push_pin_outlined,
                          size: 18,
                        ),
                        onPressed: unlocked ? onTogglePin : null,
                      ),
                  ],
                ),
                if (progress.totalPhases > 1) ...[
                  const SizedBox(height: 10),
                  _PhaseTrack(progress: progress),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          key: Key('achievementProgress-${def.id}'),
                          value: progress.progressFraction,
                          minHeight: 7,
                          color: unlocked ? color : color.withValues(alpha: 0.8),
                          backgroundColor: theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      progress.counterText,
                      key: Key('achievementCounter-${def.id}'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: unlocked ? color : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RarityChip extends StatelessWidget {
  final AchievementRarity rarity;

  const _RarityChip({required this.rarity});

  @override
  Widget build(BuildContext context) {
    final color = rarityColor(rarity);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Text(
        rarity.upperLabel,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: color,
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;

  const _InfoChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _PhaseTrack extends StatelessWidget {
  final AchievementProgress progress;

  const _PhaseTrack({required this.progress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = progress.definition;
    return Row(
      children: [
        for (var i = 0; i < def.phases.length; i++) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 2,
                color: i <= progress.completedPhases
                    ? rarityColor(def.phases[i - 1].rarity)
                    : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.2),
              ),
            ),
          _PhaseSlot(
            key: Key('achievementPhase-${def.id}-$i'),
            index: i,
            progress: progress,
          ),
        ],
      ],
    );
  }
}

class _PhaseSlot extends StatelessWidget {
  final int index;
  final AchievementProgress progress;

  const _PhaseSlot({super.key, required this.index, required this.progress});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = progress.definition;
    final phase = def.phases[index];
    final done = index < progress.completedPhases;
    final active = index == progress.activePhaseIndex;
    final color = rarityColor(phase.rarity);
    final locked = !done && !active;
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? color.withValues(alpha: 0.22)
            : active
                ? color.withValues(alpha: 0.12)
                : Colors.transparent,
        border: Border.all(
          color: locked
              ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.35)
              : color,
          width: active ? 2 : 1.2,
        ),
      ),
      child: Icon(
        done
            ? Icons.check_rounded
            : locked
                ? Icons.lock_rounded
                : Icons.star_rounded,
        size: 14,
        color: locked
            ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45)
            : color,
      ),
    );
  }
}

Future<void> showAchievementDetail(
  BuildContext context,
  AchievementProgress progress, {
  Future<void> Function()? onTogglePin,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _AchievementDetailDialog(
      progress: progress,
      onTogglePin: onTogglePin,
    ),
  );
}

class _AchievementDetailDialog extends StatelessWidget {
  final AchievementProgress progress;
  final Future<void> Function()? onTogglePin;

  const _AchievementDetailDialog({required this.progress, this.onTogglePin});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final def = progress.definition;
    final rarity = progress.activeRarity;
    final color = rarityColor(rarity);
    final unlocked = progress.unlocked;
    return Dialog(
      key: Key('achievementDetail-${def.id}'),
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AchievementBadge(
                    definition: def,
                    rarity: rarity,
                    unlocked: unlocked,
                    size: 112,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          def.title,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          def.description,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _RarityChip(rarity: rarity),
                            _InfoChip(label: def.category.label),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress.progressFraction,
                        minHeight: 9,
                        color: color,
                        backgroundColor: theme.colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    progress.counterText,
                    style: theme.textTheme.labelLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                unlocked
                    ? 'Desbloqueado el ${_formatUnlockDate(progress.unlockedAt)}'
                    : 'Fase ${progress.activePhaseIndex + 1} de ${progress.totalPhases}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: unlocked ? color : theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (progress.totalPhases > 1) ...[
                const SizedBox(height: 14),
                Text(
                  'FASES',
                  style: theme.textTheme.labelMedium?.copyWith(
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w800,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                for (var i = 0; i < def.phases.length; i++)
                  _PhaseRow(progress: progress, index: i),
              ],
              if (onTogglePin != null && unlocked) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    key: Key('achievementDetailPin-${def.id}'),
                    onPressed: () async {
                      await onTogglePin!();
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    icon: Icon(
                      progress.pinned
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      size: 18,
                    ),
                    label: Text(
                      progress.pinned
                          ? 'Quitar del expositor'
                          : 'Fijar en el expositor',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PhaseRow extends StatelessWidget {
  final AchievementProgress progress;
  final int index;

  const _PhaseRow({required this.progress, required this.index});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = progress.definition.phases[index];
    final done = index < progress.completedPhases;
    final active = index == progress.activePhaseIndex;
    final locked = !done && !active;
    final color = rarityColor(phase.rarity);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            done
                ? Icons.check_circle_rounded
                : locked
                    ? Icons.lock_rounded
                    : Icons.radio_button_checked_rounded,
            size: 18,
            color: locked
                ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45)
                : color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Fase ${index + 1}: ${phase.target} · ${phase.rarity.label}',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                color: locked
                    ? theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.55)
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
