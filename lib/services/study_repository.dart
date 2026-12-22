// Offline-first repository for study flashcards and review logs.

import 'dart:convert';
import 'dart:math' as math;

import 'package:isar/isar.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/study_card.dart';
import 'package:jellybris/services/study_scheduler.dart';

class StudyDeckSummary {
  final String deckName;
  final int totalCards;
  final int dueCards;

  const StudyDeckSummary({
    required this.deckName,
    required this.totalCards,
    required this.dueCards,
  });
}

class StudyStats {
  final int totalCards;
  final int dueCards;
  final int reviewedToday;
  final int totalReviews;
  final double accuracy;

  const StudyStats({
    this.totalCards = 0,
    this.dueCards = 0,
    this.reviewedToday = 0,
    this.totalReviews = 0,
    this.accuracy = 0,
  });

  double get retentionPercent => accuracy * 100;
}

class StudyRepository {
  StudyRepository(
    this._isar, {
    DateTime Function()? clock,
    math.Random? random,
  })  : _clock = clock ?? (() => DateTime.now().toUtc()),
        _random = random ?? math.Random();

  final Isar? _isar;
  final DateTime Function() _clock;
  final math.Random _random;

  String _newId() {
    final now = _clock().microsecondsSinceEpoch;
    final rand = _random.nextInt(0x7fffffff).toRadixString(16);
    return 'card-$now-$rand';
  }

  // ---------------------------------------------------------------------------
  // CRUD
  // ---------------------------------------------------------------------------

  Future<List<StudyCard>> listCards(
    String userId, {
    String? deckName,
    bool includeSuspended = false,
  }) async {
    final cards = await _isar!.studyCards
        .filter()
        .userIdEqualTo(userId)
        .sortByDueAt()
        .findAll();
    return cards.where((card) {
      if (!includeSuspended && card.suspended) return false;
      if (deckName != null &&
          deckName.isNotEmpty &&
          card.deckName != deckName) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<StudyCard?> getCard(String id) =>
      _isar!.studyCards.where().idEqualTo(id).findFirst();

  Future<StudyCard> createCard({
    required String userId,
    required String deckName,
    required String question,
    required String answer,
    String bookId = '',
    String sourceAnnotationId = '',
    DateTime? dueAt,
  }) async {
    final now = _clock().toUtc();
    final card = StudyCard(
      id: _newId(),
      userId: userId,
      bookId: bookId,
      deckName: deckName.trim().isEmpty ? 'General' : deckName.trim(),
      question: question.trim(),
      answer: answer.trim(),
      sourceAnnotationId: sourceAnnotationId,
      dueAt: (dueAt ?? now).toUtc(),
      createdAt: now,
      updatedAt: now,
    );
    await _isar!.writeTxn(() => _isar!.studyCards.put(card));
    return card;
  }

  Future<void> updateCard(StudyCard card) async {
    card.updatedAt = _clock().toUtc();
    await _isar!.writeTxn(() => _isar!.studyCards.put(card));
  }

  Future<void> deleteCard(String id) async {
    final card = await getCard(id);
    if (card == null) return;
    await _isar!.writeTxn(() async {
      await _isar!.studyCards.delete(card.isarId);
      final logs =
          await _isar!.studyReviewLogs.filter().cardIdEqualTo(id).findAll();
      if (logs.isNotEmpty) {
        await _isar!.studyReviewLogs
            .deleteAll(logs.map((log) => log.isarId).toList());
      }
    });
  }

  Future<List<StudyDeckSummary>> deckSummaries(
    String userId, {
    DateTime? now,
  }) async {
    final reference = (now ?? _clock()).toUtc();
    final cards = await listCards(userId);
    final byDeck = <String, StudyDeckSummary>{};
    for (final card in cards) {
      final current = byDeck[card.deckName];
      final due = card.dueAt.isBefore(reference) ||
          card.dueAt.isAtSameMomentAs(reference);
      byDeck[card.deckName] = StudyDeckSummary(
        deckName: card.deckName,
        totalCards: (current?.totalCards ?? 0) + 1,
        dueCards: (current?.dueCards ?? 0) + (due ? 1 : 0),
      );
    }
    final summaries = byDeck.values.toList()
      ..sort((a, b) => a.deckName.toLowerCase().compareTo(
            b.deckName.toLowerCase(),
          ));
    return summaries;
  }

  /// Creates cards from the user's highlights and notes (bookmarks are
  /// skipped unless they contain a note). Existing cards generated from an
  /// annotation are not duplicated.
  Future<int> generateCardsFromAnnotations(
    String userId, {
    Map<String, String> bookTitlesById = const {},
  }) async {
    final annotations = await _isar!.bookAnnotations
        .filter()
        .userIdEqualTo(userId)
        .and()
        .deletedAtIsNull()
        .sortByUpdatedAt()
        .findAll();
    final existingCards =
        await _isar!.studyCards.filter().userIdEqualTo(userId).findAll();
    final existingSourceIds = existingCards
        .map((card) => card.sourceAnnotationId)
        .where((id) => id.isNotEmpty)
        .toSet();
    final now = _clock().toUtc();
    final created = <StudyCard>[];

    for (final annotation in annotations) {
      if (annotation.kind == AnnotationKind.bookmark) continue;
      final selected = annotation.selectedText.trim();
      final note = annotation.note.trim();
      if (selected.isEmpty && note.isEmpty) continue;
      if (annotation.id.isNotEmpty &&
          existingSourceIds.contains(annotation.id)) {
        continue;
      }
      final bookTitle = (bookTitlesById[annotation.itemId] ?? '').trim();
      final deck = bookTitle.isEmpty ? 'General' : bookTitle;
      final question = _questionFor(selected, note, deck);
      final answer = _answerFor(selected, note);
      final card = StudyCard(
        id: _newId(),
        userId: userId,
        bookId: annotation.itemId,
        deckName: deck,
        question: question,
        answer: answer,
        sourceAnnotationId: annotation.id,
        dueAt: now,
        createdAt: now,
        updatedAt: now,
      );
      created.add(card);
      if (annotation.id.isNotEmpty) existingSourceIds.add(annotation.id);
    }

    if (created.isNotEmpty) {
      await _isar!.writeTxn(() => _isar!.studyCards.putAll(created));
    }
    return created.length;
  }

  String _questionFor(String selected, String note, String deck) {
    if (selected.isNotEmpty) return selected;
    return deck == 'General'
        ? '¿Qué recuerdas de esta nota?'
        : '¿Qué recuerdas de "$deck"?';
  }

  String _answerFor(String selected, String note) {
    if (note.isNotEmpty) return note;
    return selected;
  }

  // ---------------------------------------------------------------------------
  // Review sessions
  // ---------------------------------------------------------------------------

  Future<List<StudyCard>> dueCards(
    String userId, {
    String? deckName,
    DateTime? now,
  }) async {
    final reference = (now ?? _clock()).toUtc();
    final cards = await listCards(userId, deckName: deckName);
    return cards
        .where((card) =>
            card.dueAt.isBefore(reference) ||
            card.dueAt.isAtSameMomentAs(reference))
        .toList();
  }

  Future<StudyCard> reviewCard({
    required String cardId,
    required StudyGrade grade,
    DateTime? now,
  }) async {
    final card = await getCard(cardId);
    if (card == null) {
      throw StateError('Study card not found: $cardId');
    }
    final reviewedAt = (now ?? _clock()).toUtc();
    final result = scheduleStudyReview(
      grade: grade,
      easeFactor: card.easeFactor,
      intervalDays: card.intervalDays,
      repetitions: card.repetitions,
      lapses: card.lapses,
      now: reviewedAt,
    );
    final updated = StudyCard(
      isarId: card.isarId,
      id: card.id,
      userId: card.userId,
      bookId: card.bookId,
      deckName: card.deckName,
      question: card.question,
      answer: card.answer,
      sourceAnnotationId: card.sourceAnnotationId,
      easeFactor: result.easeFactor,
      intervalDays: result.intervalDays,
      repetitions: result.repetitions,
      lapses: result.lapses,
      dueAt: result.dueAt,
      createdAt: card.createdAt,
      updatedAt: reviewedAt,
      lastReviewedAt: reviewedAt,
      suspended: card.suspended,
    );
    final log = StudyReviewLog(
      id: 'review-${card.id}-${reviewedAt.microsecondsSinceEpoch}',
      userId: card.userId,
      cardId: card.id,
      grade: grade.value,
      reviewedAt: reviewedAt,
      intervalDays: result.intervalDays,
    );
    await _isar!.writeTxn(() async {
      await _isar!.studyCards.put(updated);
      await _isar!.studyReviewLogs.put(log);
    });
    return updated;
  }

  Future<StudyStats> stats(String userId,
      {String? deckName, DateTime? now}) async {
    final reference = (now ?? _clock()).toUtc();
    final cards = await listCards(
      userId,
      deckName: deckName,
      includeSuspended: true,
    );
    final cardIds = cards.map((c) => c.id).toSet();
    final logs = (await _isar!.studyReviewLogs
            .filter()
            .userIdEqualTo(userId)
            .findAll())
        .where((log) => cardIds.contains(log.cardId))
        .toList();
    final startOfDay = DateTime.utc(
      reference.year,
      reference.month,
      reference.day,
    );
    final endOfDay = startOfDay.add(const Duration(days: 1));
    var due = 0;
    for (final card in cards) {
      if (!card.suspended &&
          (card.dueAt.isBefore(reference) ||
              card.dueAt.isAtSameMomentAs(reference))) {
        due++;
      }
    }
    final reviewedToday = logs
        .where((log) =>
            !log.reviewedAt.isBefore(startOfDay) &&
            log.reviewedAt.isBefore(endOfDay))
        .length;
    final successful = logs.where((log) => log.grade > 0).length;
    return StudyStats(
      totalCards: cards.length,
      dueCards: due,
      reviewedToday: reviewedToday,
      totalReviews: logs.length,
      accuracy: logs.isEmpty ? 0 : successful / logs.length,
    );
  }

  // ---------------------------------------------------------------------------
  // Export / import (optional portable deck format)
  // ---------------------------------------------------------------------------

  Future<String> exportCardsJson(String userId, {String? deckName}) async {
    final cards = await listCards(
      userId,
      deckName: deckName,
      includeSuspended: true,
    );
    final payload = <String, dynamic>{
      'format': 'jellybris-study-decks',
      'version': 1,
      'exportedAt': _clock().toUtc().toIso8601String(),
      'cards': [
        for (final card in cards)
          <String, dynamic>{
            'id': card.id,
            'bookId': card.bookId,
            'deckName': card.deckName,
            'question': card.question,
            'answer': card.answer,
            'easeFactor': card.easeFactor,
            'intervalDays': card.intervalDays,
            'repetitions': card.repetitions,
            'lapses': card.lapses,
            'dueAt': card.dueAt.toUtc().toIso8601String(),
            'createdAt': card.createdAt.toUtc().toIso8601String(),
            'updatedAt': card.updatedAt.toUtc().toIso8601String(),
            'lastReviewedAt': card.lastReviewedAt?.toUtc().toIso8601String(),
            'suspended': card.suspended,
          },
      ],
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<int> importCardsJson(String userId, String jsonText) async {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map || decoded['format'] != 'jellybris-study-decks') {
      throw const FormatException('Not a Jellybris study deck export.');
    }
    final rawCards = decoded['cards'];
    if (rawCards is! List) {
      throw const FormatException('Missing cards array.');
    }
    final existing =
        await _isar!.studyCards.filter().userIdEqualTo(userId).findAll();
    final existingIds = existing.map((c) => c.id).toSet();
    final now = _clock().toUtc();
    final toSave = <StudyCard>[];
    for (final raw in rawCards) {
      if (raw is! Map) continue;
      final question = (raw['question'] ?? '').toString().trim();
      final answer = (raw['answer'] ?? '').toString().trim();
      if (question.isEmpty || answer.isEmpty) continue;
      var id = (raw['id'] ?? '').toString();
      if (id.isEmpty || existingIds.contains(id)) {
        id = _newId();
      }
      existingIds.add(id);
      toSave.add(StudyCard(
        id: id,
        userId: userId,
        bookId: (raw['bookId'] ?? '').toString(),
        deckName: (raw['deckName'] ?? 'General').toString(),
        question: question,
        answer: answer,
        easeFactor: (raw['easeFactor'] is num)
            ? (raw['easeFactor'] as num).toDouble()
            : 2.5,
        intervalDays: (raw['intervalDays'] is num)
            ? (raw['intervalDays'] as num).toInt()
            : 0,
        repetitions: (raw['repetitions'] is num)
            ? (raw['repetitions'] as num).toInt()
            : 0,
        lapses: (raw['lapses'] is num) ? (raw['lapses'] as num).toInt() : 0,
        dueAt: _parseDate(raw['dueAt']) ?? now,
        createdAt: _parseDate(raw['createdAt']) ?? now,
        updatedAt: _parseDate(raw['updatedAt']) ?? now,
        lastReviewedAt: _parseDate(raw['lastReviewedAt']),
        suspended: raw['suspended'] == true,
      ));
    }
    if (toSave.isNotEmpty) {
      await _isar!.writeTxn(() => _isar!.studyCards.putAll(toSave));
    }
    return toSave.length;
  }

  DateTime? _parseDate(Object? value) {
    if (value is! String || value.isEmpty) return null;
    return DateTime.tryParse(value)?.toUtc();
  }
}
