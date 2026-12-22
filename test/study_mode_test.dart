import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/study_card.dart';
import 'package:jellybris/screens/study_screen.dart';
import 'package:jellybris/services/study_repository.dart';
import 'package:jellybris/services/study_scheduler.dart';

import 'test_bootstrap.dart';

const _user = '11111111-1111-1111-1111-111111111111';
const _book = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

BookAnnotation _annotation({
  required String id,
  required AnnotationKind kind,
  String selectedText = '',
  String note = '',
  String bookId = _book,
}) {
  final now = DateTime.utc(2026, 12, 17, 10);
  return BookAnnotation(
    id: id,
    itemId: bookId,
    userId: _user,
    kind: kind,
    format: 'epub',
    selectedText: selectedText,
    note: note,
    color: 0xFFFFEB3B,
    createdAt: now,
    updatedAt: now,
  );
}

class _FakeStudyRepository extends StudyRepository {
  _FakeStudyRepository({required this.cards}) : super(null);

  final List<StudyCard> cards;
  final List<String> reviewedIds = [];
  final List<StudyGrade> reviewedGrades = [];

  @override
  Future<List<StudyCard>> listCards(String userId,
          {String? deckName, bool includeSuspended = false}) async =>
      cards.where((c) => deckName == null || c.deckName == deckName).toList();

  @override
  Future<List<StudyDeckSummary>> deckSummaries(String userId,
      {DateTime? now}) async {
    return [
      StudyDeckSummary(
        deckName: 'Libro',
        totalCards: cards.length,
        dueCards: cards.length,
      ),
    ];
  }

  @override
  Future<StudyStats> stats(String userId,
          {String? deckName, DateTime? now}) async =>
      StudyStats(
        totalCards: cards.length,
        dueCards: cards.length,
        reviewedToday: reviewedIds.length,
        totalReviews: reviewedIds.length,
      );

  @override
  Future<List<StudyCard>> dueCards(String userId,
          {String? deckName, DateTime? now}) async =>
      cards;

  @override
  Future<StudyCard> reviewCard({
    required String cardId,
    required StudyGrade grade,
    DateTime? now,
  }) async {
    reviewedIds.add(cardId);
    reviewedGrades.add(grade);
    return cards.firstWhere((c) => c.id == cardId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Study scheduler (SM-2 variant)', () {
    final now = DateTime.utc(2026, 12, 17, 12);

    test('Again resets repetitions, logs lapse and schedules in 10 minutes',
        () {
      final result = scheduleStudyReview(
        grade: StudyGrade.again,
        easeFactor: 2.5,
        intervalDays: 12,
        repetitions: 4,
        lapses: 1,
        now: now,
      );
      expect(result.repetitions, 0);
      expect(result.intervalDays, 0);
      expect(result.lapses, 2);
      expect(result.dueAt, now.add(const Duration(minutes: 10)));
      expect(result.easeFactor, lessThan(2.5));
    });

    test('Good progresses 1 day, 6 days and then grows with ease', () {
      final first = scheduleStudyReview(
        grade: StudyGrade.good,
        easeFactor: 2.5,
        intervalDays: 0,
        repetitions: 0,
        lapses: 0,
        now: now,
      );
      expect(first.intervalDays, 1);
      expect(first.repetitions, 1);
      expect(first.dueAt, now.add(const Duration(days: 1)));

      final second = scheduleStudyReview(
        grade: StudyGrade.good,
        easeFactor: first.easeFactor,
        intervalDays: first.intervalDays,
        repetitions: first.repetitions,
        lapses: first.lapses,
        now: now,
      );
      expect(second.intervalDays, 6);
      expect(second.repetitions, 2);

      final third = scheduleStudyReview(
        grade: StudyGrade.good,
        easeFactor: second.easeFactor,
        intervalDays: second.intervalDays,
        repetitions: second.repetitions,
        lapses: second.lapses,
        now: now,
      );
      expect(third.intervalDays, greaterThan(6));
      expect(third.repetitions, 3);
    });

    test('Easy gives longer intervals than Hard and ease is clamped', () {
      final hard = scheduleStudyReview(
        grade: StudyGrade.hard,
        easeFactor: 2.5,
        intervalDays: 10,
        repetitions: 3,
        lapses: 0,
        now: now,
      );
      final easy = scheduleStudyReview(
        grade: StudyGrade.easy,
        easeFactor: 2.5,
        intervalDays: 10,
        repetitions: 3,
        lapses: 0,
        now: now,
      );
      expect(easy.intervalDays, greaterThan(hard.intervalDays));
      var low = 1.3;
      for (var i = 0; i < 10; i++) {
        low = scheduleStudyReview(
          grade: StudyGrade.again,
          easeFactor: low,
          intervalDays: 0,
          repetitions: 0,
          lapses: 0,
          now: now,
        ).easeFactor;
      }
      expect(low, studyMinEaseFactor);
    });
  });

  group('StudyRepository persistence', () {
    late Directory tempDir;
    late Isar isar;
    late DateTime now;
    late StudyRepository repository;

    setUpAll(() async {
      await ensureIsarNativeLibrary();
      tempDir = await Directory.systemTemp.createTemp('jb_study_mode');
      isar = await Isar.open(
        [BookAnnotationSchema, StudyCardSchema, StudyReviewLogSchema],
        directory: tempDir.path,
      );
    });

    tearDownAll(() async {
      await isar.close(deleteFromDisk: true);
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    setUp(() async {
      await isar.writeTxn(() async {
        await isar.studyCards.clear();
        await isar.studyReviewLogs.clear();
        await isar.bookAnnotations.clear();
      });
      now = DateTime.utc(2026, 12, 17, 10);
      repository = StudyRepository(isar, clock: () => now);
    });

    test('generates cards from highlights and notes without duplicates',
        () async {
      await isar.writeTxn(() async {
        await isar.bookAnnotations.putAll([
          _annotation(
            id: 'a1',
            kind: AnnotationKind.highlight,
            selectedText: 'La energía no se crea ni se destruye',
            note: 'Primera ley de la termodinámica',
          ),
          _annotation(id: 'a2', kind: AnnotationKind.bookmark),
          _annotation(
            id: 'a3',
            kind: AnnotationKind.note,
            note: 'Nota suelta sin texto seleccionado',
          ),
        ]);
      });

      final created = await repository.generateCardsFromAnnotations(
        _user,
        bookTitlesById: {_book: 'Física básica'},
      );
      expect(created, 2);
      expect(
        await repository.generateCardsFromAnnotations(_user),
        0,
      );
      final cards = await repository.listCards(_user);
      expect(cards, hasLength(2));
      final highlight = cards.firstWhere((c) => c.sourceAnnotationId == 'a1');
      expect(highlight.deckName, 'Física básica');
      expect(highlight.question, 'La energía no se crea ni se destruye');
      expect(highlight.answer, 'Primera ley de la termodinámica');
      final noteOnly = cards.firstWhere((c) => c.sourceAnnotationId == 'a3');
      expect(noteOnly.question, contains('Física básica'));
      expect(noteOnly.answer, 'Nota suelta sin texto seleccionado');
    });

    test('reviews cards, logs statistics and updates scheduling in Isar',
        () async {
      final card = await repository.createCard(
        userId: _user,
        deckName: 'Historia',
        question: '¿Año de la Revolución Francesa?',
        answer: '1789',
      );
      expect(await repository.dueCards(_user, now: now), hasLength(1));
      await repository.reviewCard(
        cardId: card.id,
        grade: StudyGrade.good,
        now: now,
      );
      await repository.reviewCard(
        cardId: card.id,
        grade: StudyGrade.again,
        now: now.add(const Duration(days: 1)),
      );
      final updated = await repository.getCard(card.id);
      expect(updated!.repetitions, 0);
      expect(updated.lapses, 1);
      expect(updated.easeFactor, lessThan(2.5));
      expect(
          updated.dueAt.toUtc(), now.add(const Duration(days: 1, minutes: 10)));
      final stats = await repository.stats(
        _user,
        now: now.add(const Duration(days: 1, hours: 1)),
      );
      expect(stats.totalCards, 1);
      expect(stats.totalReviews, 2);
      expect(stats.reviewedToday, 1);
      expect(stats.accuracy, closeTo(0.5, 0.001));
      final summaries = await repository.deckSummaries(
        _user,
        now: now.add(const Duration(days: 1)),
      );
      expect(summaries.single.deckName, 'Historia');
      expect(summaries.single.totalCards, 1);
      await repository.createCard(
        userId: _user,
        deckName: 'Idiomas',
        question: 'Hello',
        answer: 'Hola',
      );
      final deckStats = await repository.stats(
        _user,
        deckName: 'Idiomas',
        now: now.add(const Duration(days: 1, hours: 1)),
      );
      expect(deckStats.totalCards, 1);
      expect(deckStats.totalReviews, 0);
    });

    test('exports and imports decks as portable JSON', () async {
      await repository.createCard(
        userId: _user,
        deckName: 'Idiomas',
        question: 'Hello',
        answer: 'Hola',
      );
      final json = await repository.exportCardsJson(_user);
      expect(json, contains('jellybris-study-decks'));
      await isar.writeTxn(() => isar.studyCards.clear());
      final imported = await repository.importCardsJson(_user, json);
      expect(imported, 1);
      final cards = await repository.listCards(_user);
      expect(cards.single.question, 'Hello');
      expect(cards.single.answer, 'Hola');
      expect(
        () => repository.importCardsJson(_user, '{"format":"other"}'),
        throwsFormatException,
      );
    });
  });

  group('StudyScreen responsive review UI', () {
    StudyCard card() {
      final now = DateTime.utc(2026, 12, 17, 10);
      return StudyCard(
        id: 'c1',
        userId: _user,
        bookId: _book,
        deckName: 'Física básica',
        question: '¿Qué dice la primera ley?',
        answer: 'La energía no se crea ni se destruye.',
        dueAt: now.subtract(const Duration(hours: 1)),
        createdAt: now,
        updatedAt: now,
      );
    }

    for (final width in [360.0, 768.0, 1280.0]) {
      testWidgets(
          'shows stats, cards and completes a review at ${width.toInt()} px',
          (tester) async {
        tester.view.physicalSize = Size(width, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        final repo = _FakeStudyRepository(cards: [card()]);
        await tester.pumpWidget(MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('es'),
          home: StudyScreen(repository: repo, userId: _user),
        ));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 80));
        }
        expect(tester.takeException(), isNull);
        expect(find.text('¿Qué dice la primera ley?'), findsOneWidget);
        expect(find.byKey(const Key('studyReviewButton')), findsOneWidget);
        expect(find.byKey(const Key('studyCard-c1')), findsOneWidget);

        await tester.tap(find.byKey(const Key('studyReviewButton')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(StudyReviewScreen), findsOneWidget);
        expect(find.byKey(const Key('studyReviewQuestion')), findsOneWidget);
        await tester.tap(find.byKey(const Key('studyShowAnswerButton')));
        await tester.pump();
        expect(find.byKey(const Key('studyReviewAnswer')), findsOneWidget);
        await tester.tap(find.byKey(const Key('studyGradeGood')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('¡Sesión completada!'), findsOneWidget);
        expect(repo.reviewedIds, ['c1']);
        expect(repo.reviewedGrades, [StudyGrade.good]);
      });
    }
  });
}
