// Isar access layer for the achievements system (Etapa 10).
// All data lives in the active profile database.

import 'package:isar/isar.dart';
import 'package:jellybris/models/achievement_local.dart';

class AchievementRepository {
  AchievementRepository(this._isar, {DateTime Function()? clock})
      : _clock = clock ?? (() => DateTime.now().toUtc());

  final Isar _isar;
  final DateTime Function() _clock;

  DateTime get now => _clock();

  // --- Achievement records -------------------------------------------------

  Future<List<AchievementRecord>> allRecords() =>
      _isar.achievementRecords.where().findAll();

  Future<AchievementRecord?> recordFor(String id) => _isar.achievementRecords
      .where()
      .idEqualTo(id)
      .findFirst();

  Future<void> putRecord(AchievementRecord record) async {
    await _isar.writeTxn(() async {
      await _isar.achievementRecords.put(record);
    });
  }

  Future<void> putRecords(Iterable<AchievementRecord> records) async {
    final list = records.toList();
    if (list.isEmpty) return;
    await _isar.writeTxn(() async {
      await _isar.achievementRecords.putAll(list);
    });
  }

  // --- Local reading sessions ----------------------------------------------

  Future<void> putSession(ReadingSessionLocal session) async {
    await _isar.writeTxn(() async {
      await _isar.readingSessionLocals.put(session);
    });
  }

  Future<List<ReadingSessionLocal>> allSessions() =>
      _isar.readingSessionLocals.where().findAll();

  // --- Daily stats ---------------------------------------------------------

  Future<List<ReadingDailyStats>> allDaily() =>
      _isar.readingDailyStats.where().findAll();

  Future<ReadingDailyStats?> dailyFor(String dateKey) => _isar.readingDailyStats
      .where()
      .dateKeyEqualTo(dateKey)
      .findFirst();

  Future<void> putDaily(ReadingDailyStats stats) async {
    await _isar.writeTxn(() async {
      await _isar.readingDailyStats.put(stats);
    });
  }

  // --- Per-book history ----------------------------------------------------

  Future<List<BookReadingHistory>> allHistories() =>
      _isar.bookReadingHistorys.where().findAll();

  Future<BookReadingHistory?> historyFor(String itemId) =>
      _isar.bookReadingHistorys.where().itemIdEqualTo(itemId).findFirst();

  Future<void> putHistory(BookReadingHistory history) async {
    await _isar.writeTxn(() async {
      await _isar.bookReadingHistorys.put(history);
    });
  }

  // --- Monotonic counters --------------------------------------------------

  Future<List<AchievementCounter>> allCounters() =>
      _isar.achievementCounters.where().findAll();

  Future<AchievementCounter?> counter(String key) =>
      _isar.achievementCounters.where().keyEqualTo(key).findFirst();

  Future<int> counterValue(String key) async =>
      (await counter(key))?.value ?? 0;

  /// Sets [key] to [value] only when it is strictly greater than the stored
  /// value (counters are monotonic across sessions/devices).
  Future<int> raiseCounter(String key, int value) async {
    final existing = await counter(key);
    if (existing != null && existing.value >= value) return existing.value;
    final row = existing ?? AchievementCounter(key: key, updatedAt: now);
    row
      ..value = value
      ..dirty = true
      ..updatedAt = now;
    await _isar.writeTxn(() async {
      await _isar.achievementCounters.put(row);
    });
    return value;
  }

  Future<int> incrementCounter(String key, int delta) async {
    final existing = await counter(key);
    final next = (existing?.value ?? 0) + delta;
    final row = existing ?? AchievementCounter(key: key, updatedAt: now);
    row
      ..value = next
      ..dirty = true
      ..updatedAt = now;
    await _isar.writeTxn(() async {
      await _isar.achievementCounters.put(row);
    });
    return next;
  }

  Future<void> setCounterValue(String key, int value,
      {bool dirty = true}) async {
    final existing = await counter(key);
    final row = existing ?? AchievementCounter(key: key, updatedAt: now);
    row
      ..value = value
      ..dirty = dirty
      ..updatedAt = now;
    await _isar.writeTxn(() async {
      await _isar.achievementCounters.put(row);
    });
  }

  /// Clears only achievement system tables (used by tests and profile reset).
  Future<void> clearAll() async {
    await _isar.writeTxn(() async {
      await _isar.achievementRecords.clear();
      await _isar.readingSessionLocals.clear();
      await _isar.readingDailyStats.clear();
      await _isar.bookReadingHistorys.clear();
      await _isar.achievementCounters.clear();
    });
  }
}
