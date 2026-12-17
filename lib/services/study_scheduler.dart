// Spaced-repetition scheduler for study mode.
//
// Uses a compact SM-2 variant with four grades:
//   0 = Again, 1 = Hard, 2 = Good, 3 = Easy.
// The ease factor is updated with the classic SM-2 formula using qualities
// 0, 3, 4 and 5 respectively and clamped to [1.3, 3.0].
//   - Again: repetitions reset, due again in 10 minutes, lapses + 1.
//   - Hard/Good/Easy: repetitions + 1 and interval grows from 1/6 days to
//     interval * easeFactor with grade-specific multipliers.
// This is deterministic and fully offline; every review is logged so study
// statistics can be computed locally.

import 'dart:math' as math;

enum StudyGrade {
  again(0, 0),
  hard(1, 3),
  good(2, 4),
  easy(3, 5);

  const StudyGrade(this.value, this.quality);
  final int value;
  final int quality;

  static StudyGrade fromValue(int value) => StudyGrade.values.firstWhere(
        (grade) => grade.value == value,
        orElse: () => StudyGrade.good,
      );
}

class StudyScheduleResult {
  final int intervalDays;
  final double easeFactor;
  final int repetitions;
  final int lapses;
  final DateTime dueAt;

  const StudyScheduleResult({
    required this.intervalDays,
    required this.easeFactor,
    required this.repetitions,
    required this.lapses,
    required this.dueAt,
  });
}

const double studyMinEaseFactor = 1.3;
const double studyMaxEaseFactor = 3.0;

StudyScheduleResult scheduleStudyReview({
  required StudyGrade grade,
  required double easeFactor,
  required int intervalDays,
  required int repetitions,
  required int lapses,
  required DateTime now,
}) {
  final q = grade.quality;
  var newEase = easeFactor + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02));
  newEase = newEase.clamp(studyMinEaseFactor, studyMaxEaseFactor).toDouble();

  if (grade == StudyGrade.again) {
    return StudyScheduleResult(
      intervalDays: 0,
      easeFactor: newEase,
      repetitions: 0,
      lapses: lapses + 1,
      dueAt: now.toUtc().add(const Duration(minutes: 10)),
    );
  }

  final newRepetitions = repetitions + 1;
  int newInterval;
  if (newRepetitions == 1) {
    newInterval = switch (grade) {
      StudyGrade.hard => 1,
      StudyGrade.good => 1,
      StudyGrade.easy => 4,
      StudyGrade.again => 0,
    };
  } else if (newRepetitions == 2) {
    newInterval = switch (grade) {
      StudyGrade.hard => 2,
      StudyGrade.good => 6,
      StudyGrade.easy => 9,
      StudyGrade.again => 0,
    };
  } else {
    final base = math.max(1, intervalDays);
    final multiplier = switch (grade) {
      StudyGrade.hard => 0.8,
      StudyGrade.good => 1.0,
      StudyGrade.easy => 1.3,
      StudyGrade.again => 0.0,
    };
    newInterval = math.max(1, (base * newEase * multiplier).round());
  }

  return StudyScheduleResult(
    intervalDays: newInterval,
    easeFactor: newEase,
    repetitions: newRepetitions,
    lapses: lapses,
    dueAt: now.toUtc().add(Duration(days: newInterval)),
  );
}
