// Local Isar models for the study mode (flashcards + spaced repetition).

import 'package:isar/isar.dart';

part 'study_card.g.dart';

@Collection()
class StudyCard {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  String id;

  @Index()
  String userId;

  @Index()
  String bookId;

  @Index()
  String deckName;

  String question;
  String answer;

  /// Source annotation id when the card was generated from an annotation.
  String sourceAnnotationId;

  /// SM-2 scheduling state.
  double easeFactor;
  int intervalDays;
  int repetitions;
  int lapses;

  @Index()
  DateTime dueAt;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime? lastReviewedAt;
  bool suspended;

  StudyCard({
    this.isarId = Isar.autoIncrement,
    required this.id,
    required this.userId,
    this.bookId = '',
    required this.deckName,
    required this.question,
    required this.answer,
    this.sourceAnnotationId = '',
    this.easeFactor = 2.5,
    this.intervalDays = 0,
    this.repetitions = 0,
    this.lapses = 0,
    required this.dueAt,
    required this.createdAt,
    required this.updatedAt,
    this.lastReviewedAt,
    this.suspended = false,
  });
}

@Collection()
class StudyReviewLog {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  String id;

  @Index()
  String userId;

  @Index()
  String cardId;

  /// 0 = again, 1 = hard, 2 = good, 3 = easy.
  int grade;

  @Index()
  DateTime reviewedAt;

  int intervalDays;

  StudyReviewLog({
    this.isarId = Isar.autoIncrement,
    required this.id,
    required this.userId,
    required this.cardId,
    required this.grade,
    required this.reviewedAt,
    required this.intervalDays,
  });
}
