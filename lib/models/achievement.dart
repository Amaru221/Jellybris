// Static definitions and runtime view models for the achievements system
// (Etapa 10). The catalogue itself lives in
// `lib/data/achievements_catalog.dart`; this file contains the models shared
// by the service, the Isar records and the UI.

enum AchievementCategory {
  streaks,
  volume,
  pagesTime,
  schedule,
  speed,
  exploration,
  organization,
  events,
  tools;

  String get label {
    switch (this) {
      case AchievementCategory.streaks:
        return 'Rachas y constancia';
      case AchievementCategory.volume:
        return 'Volumen y libros terminados';
      case AchievementCategory.pagesTime:
        return 'Páginas y tiempo acumulado';
      case AchievementCategory.schedule:
        return 'Horarios y ritmos';
      case AchievementCategory.speed:
        return 'Velocidad y maratones';
      case AchievementCategory.exploration:
        return 'Exploración, géneros y formatos';
      case AchievementCategory.organization:
        return 'Hábitos de librería y organización';
      case AchievementCategory.events:
        return 'Eventos, resiliencia y secretos';
      case AchievementCategory.tools:
        return 'Herramientas de lectura';
    }
  }
}

enum AchievementRarity {
  common,
  uncommon,
  rare,
  epic,
  legendary;

  String get label {
    switch (this) {
      case AchievementRarity.common:
        return 'Común';
      case AchievementRarity.uncommon:
        return 'Poco común';
      case AchievementRarity.rare:
        return 'Raro';
      case AchievementRarity.epic:
        return 'Épico';
      case AchievementRarity.legendary:
        return 'Legendario';
    }
  }

  String get upperLabel => label.toUpperCase();

  String get frameVariant {
    switch (this) {
      case AchievementRarity.common:
        return 'circle';
      case AchievementRarity.uncommon:
        return 'bevel';
      case AchievementRarity.rare:
        return 'octagon';
      case AchievementRarity.epic:
        return 'shield';
      case AchievementRarity.legendary:
        return 'laurel';
    }
  }
}

class AchievementPhase {
  final int target;
  final AchievementRarity rarity;

  const AchievementPhase({required this.target, required this.rarity});

  Map<String, dynamic> toJson() => <String, dynamic>{
        'target': target,
        'rarity': rarity.name,
        'frameVariant': rarity.frameVariant,
      };
}

class AchievementDefinition {
  final String id;
  final String title;
  final String description;
  final AchievementCategory category;
  final String icon;
  final String metricKey;
  final List<AchievementPhase> phases;

  const AchievementDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.icon,
    required this.metricKey,
    required this.phases,
  });

  AchievementRarity get rarity => phases.last.rarity;

  String get frameVariant => rarity.frameVariant;

  bool get isMultiPhase => phases.length > 1;

  Map<String, dynamic> toJson({
    bool unlocked = false,
    String? unlockedAt,
  }) =>
      <String, dynamic>{
        'id': id,
        'title': title,
        'description': description,
        'category': category.name,
        'icon': icon.isEmpty ? '' : icon,
        'rarity': rarity.name,
        'frameVariant': frameVariant,
        'unlocked': unlocked,
        'unlockedAt': unlockedAt,
        'phases': phases.map((phase) => phase.toJson()).toList(growable: false),
      };
}

/// Runtime progress for one achievement, independent of Isar storage.
class AchievementProgress {
  final AchievementDefinition definition;
  final double currentValue;
  final int completedPhases;
  final DateTime? unlockedAt;
  final List<DateTime?> phaseUnlockedAt;
  final bool pinned;
  final int pinnedOrder;

  const AchievementProgress({
    required this.definition,
    this.currentValue = 0,
    this.completedPhases = 0,
    this.unlockedAt,
    this.phaseUnlockedAt = const [],
    this.pinned = false,
    this.pinnedOrder = 0,
  });

  int get totalPhases => definition.phases.length;

  bool get unlocked =>
      totalPhases > 0 && completedPhases >= totalPhases;

  DateTime? phaseUnlocked(int index) =>
      index >= 0 && index < phaseUnlockedAt.length
          ? phaseUnlockedAt[index]
          : null;

  bool isPhaseUnlocked(int index) => index < completedPhases;

  /// Index of the phase currently shown in the counter/progress bar. When the
  /// achievement is complete, the last phase stays selected (full bar).
  int get activePhaseIndex {
    if (totalPhases == 0) return 0;
    if (completedPhases >= totalPhases) return totalPhases - 1;
    return completedPhases;
  }

  AchievementPhase get activePhase =>
      definition.phases[activePhaseIndex.clamp(0, totalPhases - 1)];

  /// Rarity of the active/current phase (used for the medallion frame).
  AchievementRarity get activeRarity => activePhase.rarity;

  double get phaseValue {
    final target = activePhase.target;
    if (target <= 0) return currentValue;
    return currentValue.clamp(0, target).toDouble();
  }

  int get counterValue => phaseValue.floor();

  int get counterTarget => activePhase.target;

  String get counterText => '$counterValue de $counterTarget';

  double get progressFraction {
    final target = activePhase.target;
    if (target <= 0) return unlocked ? 1 : 0;
    return (currentValue / target).clamp(0.0, 1.0).toDouble();
  }

  int get overallPercent {
    if (unlocked) return 100;
    final target = activePhase.target;
    if (target <= 0) return 0;
    return (progressFraction * 100).round();
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        ...definition.toJson(
          unlocked: unlocked,
          unlockedAt: unlockedAt?.toUtc().toIso8601String(),
        ),
        'progress': {
          'value': currentValue,
          'completedPhases': completedPhases,
          'activePhase': activePhaseIndex + 1,
          'phaseValue': counterValue,
          'phaseTarget': counterTarget,
          'fraction': progressFraction,
          'unlocked': unlocked,
        },
        'pinned': pinned,
      };
}

class AchievementUnlockEvent {
  final AchievementDefinition definition;
  final int phaseIndex;
  final bool isFinal;
  final DateTime unlockedAt;

  const AchievementUnlockEvent({
    required this.definition,
    required this.phaseIndex,
    required this.isFinal,
    required this.unlockedAt,
  });

  String get key => '${definition.id}:$phaseIndex';
}
