// Local achievements engine (Etapa 10): activity tracking, metric snapshot,
// rule evaluation, phase unlocking, ratings storage and local notification
// bookkeeping. Works fully offline; sync is handled by the controller/sync
// service on top of this engine.

import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:isar/isar.dart';
import 'package:jellybris/data/achievements_catalog.dart';
import 'package:jellybris/models/achievement.dart';
import 'package:jellybris/models/achievement_local.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/models/reading_sync_local.dart';
import 'package:jellybris/services/achievement_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String achievementFirstLaunchKey = 'achievementFirstLaunchAt';
const String achievementRatingsKey = 'achievementRatings:v1';
const String achievementAuthorCountriesKey = 'achievementAuthorCountries:v1';
const String achievementLastActivityKey = 'achievementLastActivityAt';

const int maxPinnedAchievements = 6;

class AchievementService {
  AchievementService({
    Isar? isar,
    SharedPreferences? prefs,
    DateTime Function()? clock,
    this.currentLanguage = 'es',
    this.onUnlocks,
    this.onLocalChanged,
    this.onReadingSessionClosed,
  })  : _isar = isar,
        _prefs = prefs,
        _clock = clock ?? (() => DateTime.now().toUtc());

  static AchievementService instance = AchievementService();

  Isar? _isar;
  SharedPreferences? _prefs;
  final DateTime Function() _clock;
  late AchievementRepository _repository;

  String currentLanguage;
  void Function(List<AchievementUnlockEvent> events)? onUnlocks;
  void Function()? onLocalChanged;
  void Function()? onReadingSessionClosed;

  ReadingSessionLocal? _activeSession;
  int _continuousSeconds = 0;
  bool _activeSessionOffline = false;

  bool get isAttached => _isar != null;
  bool get isReadingActive => _activeSession != null;
  String? get activeSessionItemId => _activeSession?.itemId;
  Isar? get isar => _isar;
  SharedPreferences? get prefs => _prefs;
  AchievementRepository? get repository => _isar == null ? null : _repository;

  DateTime _nowUtc() => _clock().toUtc();

  void attach(Isar isar, SharedPreferences prefs) {
    _isar = isar;
    _prefs = prefs;
    _activeSession = null;
    _continuousSeconds = 0;
    _activeSessionOffline = false;
    _repository = AchievementRepository(isar, clock: _clock);
    if (!prefs.containsKey(achievementFirstLaunchKey)) {
      unawaited(prefs.setString(
        achievementFirstLaunchKey,
        _nowUtc().toIso8601String(),
      ));
    }
    try {
      final language = PlatformDispatcher.instance.locale.languageCode;
      if (language.isNotEmpty) currentLanguage = language;
    } catch (_) {
      // Keep default language in headless/test environments.
    }
  }

  void detach() {
    _isar = null;
    _prefs = null;
    _activeSession = null;
    _continuousSeconds = 0;
    _activeSessionOffline = false;
  }

  // ---------------------------------------------------------------------------
  // Reading session lifecycle (local, offline-first)
  // ---------------------------------------------------------------------------

  Future<void> onReadingSessionStarted({
    required String itemId,
    String format = '',
    String title = '',
    bool offline = false,
  }) async {
    final isar = _isar;
    final prefs = _prefs;
    if (isar == null || prefs == null) return;
    if (_activeSession != null) return;
    final now = _nowUtc();
    final entry = await isar.entrys.where().idEqualTo(itemId).findFirst();
    final history = await _historyFor(isar, itemId);
    final resolvedFormat = format.isNotEmpty
        ? format
        : (entry == null ? '' : formatOfEntry(entry));

    // Resurrection: >= 30 days since the previous reading activity.
    final lastRaw = prefs.getString(achievementLastActivityKey);
    final lastActivity = lastRaw == null ? null : DateTime.tryParse(lastRaw);
    if (lastActivity != null &&
        now.difference(lastActivity.toUtc()).inDays >= 30) {
      await _repository.raiseCounter('resurrection', 1);
    }
    await prefs.setString(achievementLastActivityKey, now.toIso8601String());

    if (history.firstStartedAt == null) {
      history
        ..firstStartedAt = now
        ..title = entry?.title ?? title
        ..authors = List<String>.of(history.authors.isEmpty
            ? (entry?.authors ?? const [])
            : history.authors)
        ..seriesName = history.seriesName.isEmpty
            ? (entry?.seriesName ?? '')
            : history.seriesName
        ..publicationYear = history.publicationYear > 0
            ? history.publicationYear
            : _yearOf(entry)
        ..favoriteAtStart = entry?.isFavorited ?? false;
      await _captureEntryMetadata(history, entry);
      await _repository.putHistory(history);
      await _updateDaily(now, (daily) {
        daily.startedBooks += 1;
      });
    }

    final session = ReadingSessionLocal(
      id: 'sess-${now.microsecondsSinceEpoch}-${itemId.hashCode}',
      itemId: itemId,
      title: entry?.title ?? title,
      startedAt: now,
      lastHeartbeatAt: now,
      format: resolvedFormat,
    );
    _activeSession = session;
    _continuousSeconds = 0;
    _activeSessionOffline = offline;
    await _repository.putSession(session);
    await evaluate();
  }

  Future<void> onReadingSessionHeartbeat() async {
    final session = _activeSession;
    if (session == null || _isar == null) return;
    final now = _nowUtc();
    var delta = now.difference(session.lastHeartbeatAt).inSeconds;
    if (delta < 0) delta = 0;
    if (delta > 300) {
      // A long gap counts as an idle pause: cap the active delta and restart
      // the continuous streak.
      _continuousSeconds = 0;
      delta = 0;
    } else {
      _continuousSeconds += delta;
    }
    session
      ..activeSeconds += delta
      ..lastHeartbeatAt = now
      ..maxContinuousSeconds =
          session.maxContinuousSeconds > _continuousSeconds
              ? session.maxContinuousSeconds
              : _continuousSeconds;
    await _repository.putSession(session);
  }

  Future<void> onReadingSessionEnded({bool? offline}) async {
    final session = _activeSession;
    final isar = _isar;
    if (session == null || isar == null) return;
    final wasEntirelyOffline =
        _activeSessionOffline && (offline ?? true);
    final now = _nowUtc();
    var delta = now.difference(session.lastHeartbeatAt).inSeconds;
    if (delta < 0) delta = 0;
    if (delta > 300) {
      _continuousSeconds = 0;
      delta = 0;
    } else {
      _continuousSeconds += delta;
    }
    session
      ..activeSeconds += delta
      ..endedAt = now
      ..lastHeartbeatAt = now
      ..maxContinuousSeconds =
          session.maxContinuousSeconds > _continuousSeconds
              ? session.maxContinuousSeconds
              : _continuousSeconds;
    await _repository.putSession(session);

    final startLocal = session.startedAt.toLocal();
    final endLocal = now.toLocal();
    final activeEntries = await _activeBooksCount(isar);
    await _updateDaily(endLocal, (daily) {
      daily.readingSeconds += session.activeSeconds;
      daily.sessionsCount += 1;
      if (session.activeSeconds >= 20 * 60) daily.qualifiedSessions += 1;
      if (session.completedBook) daily.finishedBooks += 1;
      daily.activeBooksAtEnd = activeEntries;
      daily.maxSessionSeconds = daily.maxSessionSeconds >
              session.maxContinuousSeconds
          ? daily.maxSessionSeconds
          : session.maxContinuousSeconds;
      if (startLocal.weekday == DateTime.saturday) {
        daily.saturdaySeconds += session.activeSeconds;
      }
      if (startLocal.weekday == DateTime.sunday &&
          session.activeSeconds > 0) {
        daily.sundaySessions += 1;
      }
      if (startLocal.weekday == DateTime.monday &&
          startLocal.hour < 9 &&
          session.activeSeconds >= 15 * 60) {
        daily.mondayEarlyQualified = true;
      }
      daily.hourSlots |= _sessionHourMask(startLocal, endLocal);
      if (_sessionTouchesAfter22(startLocal, endLocal)) {
        daily.readAfter22 = true;
      }
    });
    await _repository.incrementCounter(
      'readingSecondsTotal',
      session.activeSeconds,
    );
    if (wasEntirelyOffline) {
      await _repository.incrementCounter('offlineSessions', 1);
    }
    _activeSession = null;
    _continuousSeconds = 0;
    _activeSessionOffline = false;
    await evaluate();
    onReadingSessionClosed?.call();
  }

  // ---------------------------------------------------------------------------
  // Progress / completion tracking
  // ---------------------------------------------------------------------------

  Future<void> onProgressChanged({
    required String itemId,
    required double percentage,
    bool isFinished = false,
    int currentPage = 0,
    int totalPages = 0,
    String position = '',
  }) async {
    final isar = _isar;
    if (isar == null) return;
    final now = _nowUtc();
    final entry = await isar.entrys.where().idEqualTo(itemId).findFirst();
    final history = await _historyFor(isar, itemId);
    final clamped = percentage.clamp(0.0, 100.0).toDouble();

    if (clamped > 0.01 && history.firstStartedAt == null) {
      history
        ..firstStartedAt = now
        ..title = entry?.title ?? history.title
        ..authors = List<String>.of(history.authors.isEmpty
            ? (entry?.authors ?? const [])
            : history.authors)
        ..seriesName = history.seriesName.isEmpty
            ? (entry?.seriesName ?? '')
            : history.seriesName
        ..publicationYear = history.publicationYear > 0
            ? history.publicationYear
            : _yearOf(entry)
        ..favoriteAtStart = entry?.isFavorited ?? false;
      await _updateDaily(now, (daily) {
        daily.startedBooks += 1;
      });
    }
    if (entry != null) {
      await _captureEntryMetadata(history, entry);
      if (entry.isFavorited) history.favoriteAtStart = true;
    }

    // Reset to start: implicit DNF (Sin remordimientos).
    if (history.lastProgress > 0.5 &&
        history.lastProgress < 99.5 &&
        clamped <= 0.01) {
      await _repository.raiseCounter('dnfReset', 1);
    }

    // Page delta estimation: use explicit page numbers when available
    // (PDF/CBZ/CBR), otherwise use percentage × total pages (EPUB ~300).
    double deltaPages = 0;
    if (totalPages > 0) history.totalPages = totalPages.toDouble();
    if (currentPage > 0 && history.lastPage > 0 && currentPage > history.lastPage) {
      deltaPages = (currentPage - history.lastPage).toDouble();
    } else if (clamped > history.lastProgress) {
      final effectiveTotal = history.totalPages > 0 ? history.totalPages : 300.0;
      deltaPages = (clamped - history.lastProgress) / 100.0 * effectiveTotal;
    }
    if (deltaPages > 0) {
      await _updateDaily(now, (daily) {
        daily.pagesRead += deltaPages;
      });
      final session = _activeSession;
      if (session != null) {
        session.pagesRead += deltaPages;
        await _repository.putSession(session);
      }
    }

    // Completion detection: crossing from < 100 to >= 100 (a reset to 0 and a
    // new completion counts as a reread).
    final completedNow =
        (isFinished || clamped >= 100) && history.lastProgress < 99.5;
    if (completedNow) {
      history.finishedCount += 1;
      history.finishedAtMs = [...history.finishedAtMs, now.millisecondsSinceEpoch];
      await _updateDaily(now, (daily) {
        daily.finishedBooks += 1;
      });
      final session = _activeSession;
      if (session != null) {
        session.completedBook = true;
        await _repository.putSession(session);
      }
    }

    history
      ..lastProgress = clamped
      ..lastReadAt = now
      ..lastPage = currentPage > 0 ? currentPage : history.lastPage;
    final fmt = entry == null ? '' : formatOfEntry(entry);
    if (fmt.isNotEmpty && !history.formatsSeen.contains(fmt)) {
      history.formatsSeen = [...history.formatsSeen, fmt];
    }
    await _repository.putHistory(history);
    await evaluate();
  }

  Future<void> onManualProgressChanged({
    required String itemId,
    required double previousProgress,
    required double nextProgress,
  }) async {
    final isar = _isar;
    if (isar == null) return;
    if (previousProgress > 0.5 &&
        previousProgress < 99.5 &&
        nextProgress <= 0.01) {
      await _repository.raiseCounter('dnfReset', 1);
    }
    if (nextProgress >= 100 && previousProgress < 99.5) {
      final entry = await isar.entrys.where().idEqualTo(itemId).findFirst();
      await onProgressChanged(
        itemId: itemId,
        percentage: nextProgress,
        isFinished: true,
        currentPage: entry?.pageNum ?? 0,
      );
      return;
    }
    await evaluate();
  }

  // ---------------------------------------------------------------------------
  // Events from notes, lookups, TTS, ratings, favorites, collections
  // ---------------------------------------------------------------------------

  Future<void> onAnnotationsChanged() => evaluate();

  Future<void> onDictionaryLookup() async {
    if (_isar == null) return;
    await _repository.incrementCounter('dictionaryLookups', 1);
    await evaluate();
  }

  Future<void> onWikipediaLookup() async {
    if (_isar == null) return;
    await _repository.incrementCounter('wikipediaLookups', 1);
    await evaluate();
  }

  Future<void> onTtsStarted() async {
    if (_isar == null) return;
    await _repository.incrementCounter('ttsUses', 1);
    await evaluate();
  }

  Future<void> onDownloadCompleted() async {
    if (_isar == null) return;
    await evaluate();
  }

  Future<void> onFavoriteChanged() => evaluate();

  Future<void> onCollectionsChanged() => evaluate();

  Map<String, Map<String, dynamic>> ratingsMap() {
    final prefs = _prefs;
    if (prefs == null) return <String, Map<String, dynamic>>{};
    final raw = prefs.getString(achievementRatingsKey);
    if (raw == null || raw.trim().isEmpty) return <String, Map<String, dynamic>>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, Map<String, dynamic>>{};
      final result = <String, Map<String, dynamic>>{};
      decoded.forEach((key, value) {
        if (value is Map) {
          result[key.toString()] = value.map(
            (k, v) => MapEntry(k.toString(), v),
          );
        }
      });
      return result;
    } catch (_) {
      return <String, Map<String, dynamic>>{};
    }
  }

  Future<void> onRatingChanged({
    required String itemId,
    required double rating,
  }) async {
    final prefs = _prefs;
    if (prefs == null) return;
    final map = ratingsMap();
    map[itemId] = <String, dynamic>{
      'rating': rating,
      'updatedAt': _nowUtc().toIso8601String(),
    };
    await prefs.setString(achievementRatingsKey, jsonEncode(map));
    onLocalChanged?.call();
    await evaluate();
  }

  Future<void> replaceRatingsMap(
    Map<String, Map<String, dynamic>> ratings,
  ) async {
    final prefs = _prefs;
    if (prefs == null) return;
    await prefs.setString(achievementRatingsKey, jsonEncode(ratings));
    await evaluate();
  }

  Map<String, String> authorCountriesMap() {
    final prefs = _prefs;
    if (prefs == null) return <String, String>{};
    final raw = prefs.getString(achievementAuthorCountriesKey);
    if (raw == null || raw.trim().isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return <String, String>{};
      return decoded.map((key, value) => MapEntry(key.toString(), '$value'));
    } catch (_) {
      return <String, String>{};
    }
  }

  Future<void> cacheAuthorCountry({
    required String key,
    required String country,
  }) async {
    final prefs = _prefs;
    if (prefs == null || key.trim().isEmpty || country.trim().isEmpty) return;
    final map = authorCountriesMap()..[key.trim()] = country.trim();
    await prefs.setString(achievementAuthorCountriesKey, jsonEncode(map));
  }

  Future<void> applyPluginStatistics({
    required int readingSecondsTotal,
    required int bestStreakDays,
  }) async {
    if (_isar == null) return;
    await _repository.raiseCounter(
      'seedReadingSecondsTotal',
      readingSecondsTotal,
    );
    await _repository.raiseCounter('seedBestStreakDays', bestStreakDays);
    await evaluate();
  }

  // ---------------------------------------------------------------------------
  // Evaluation
  // ---------------------------------------------------------------------------

  Future<List<AchievementUnlockEvent>> evaluate({bool silent = false}) async {
    final isar = _isar;
    if (isar == null) return const [];
    final now = _nowUtc();
    final metrics = await _buildMetrics(isar, now);
    final definitions = visibleAchievementsCatalog;
    final existingRecords = await _repository.allRecords();
    final recordsById = <String, AchievementRecord>{
      for (final record in existingRecords) record.id: record,
    };
    final events = <AchievementUnlockEvent>[];
    var changed = false;

    Future<void> evaluateDefinition(
      AchievementDefinition def,
      double value,
    ) async {
      final record = recordsById[def.id] ??
          AchievementRecord(id: def.id, updatedAt: now);
      final phases = def.phases;
      var computedCompleted = 0;
      for (final phase in phases) {
        if (value >= phase.target) computedCompleted += 1;
      }
      final previousCompleted = record.completedPhases;
      // Unlocked phases are monotonic: a synced unlock can never be reverted
      // just because the local device does not have the full history yet.
      final completed = computedCompleted > previousCompleted
          ? computedCompleted
          : previousCompleted;
      final effectiveValue = value > record.currentValue
          ? value
          : record.currentValue;
      final phaseTimes = List<int>.from(record.phaseUnlockedAtMs);
      while (phaseTimes.length < phases.length) {
        phaseTimes.add(0);
      }
      final phaseNotified = List<int>.from(record.phaseNotifiedAtMs);
      while (phaseNotified.length < phases.length) {
        phaseNotified.add(0);
      }
      final nowMs = now.millisecondsSinceEpoch;
      var recordChanged = false;
      for (var i = previousCompleted; i < completed && i < phases.length; i++) {
        if (phaseTimes[i] == 0) phaseTimes[i] = nowMs;
        if (!silent) {
          events.add(AchievementUnlockEvent(
            definition: def,
            phaseIndex: i,
            isFinal: i == phases.length - 1,
            unlockedAt: now,
          ));
        } else if (phaseNotified[i] == 0) {
          phaseNotified[i] = nowMs;
        }
        recordChanged = true;
      }
      if (effectiveValue != record.currentValue) recordChanged = true;
      record
        ..currentValue = effectiveValue
        ..completedPhases = completed
        ..phaseUnlockedAtMs = phaseTimes
        ..phaseNotifiedAtMs = phaseNotified;
      if (completed >= phases.length && record.unlockedAt == null) {
        record.unlockedAt = now;
        recordChanged = true;
      }
      if (silent && completed >= phases.length && record.notifiedAt == null) {
        record.notifiedAt = now;
      }
      if (recordChanged) {
        record
          ..dirty = true
          ..updatedAt = now;
        changed = true;
      }
      recordsById[def.id] = record;
    }

    final completable = <AchievementDefinition>[];
    for (final def in definitions) {
      if (def.id == 'completista') {
        completable.add(def);
        continue;
      }
      await evaluateDefinition(def, metrics[def.metricKey] ?? 0);
    }
    // Completista counts fully completed achievement cards (excluding itself).
    var completedCards = 0;
    for (final def in definitions) {
      if (def.id == 'completista') continue;
      final rec = recordsById[def.id];
      if (rec != null && rec.completedPhases >= def.phases.length) {
        completedCards += 1;
      }
    }
    for (final def in completable) {
      await evaluateDefinition(def, completedCards.toDouble());
    }
    // Remove records for definitions that no longer exist (safety).
    final validIds = definitions.map((def) => def.id).toSet();
    final toSave = recordsById.values
        .where((record) => validIds.contains(record.id))
        .toList(growable: false);
    if (changed) {
      await _repository.putRecords(toSave);
      onLocalChanged?.call();
    }
    if (!silent && events.isNotEmpty) {
      onUnlocks?.call(events);
    }
    return events;
  }

  Future<List<AchievementProgress>> progressList() async {
    final isar = _isar;
    if (isar == null) return const [];
    final records = await _repository.allRecords();
    final byId = {for (final record in records) record.id: record};
    final now = _nowUtc();
    final result = <AchievementProgress>[];
    for (final def in visibleAchievementsCatalog) {
      final rec = byId[def.id];
      final phaseTimes = <DateTime?>[];
      for (var i = 0; i < def.phases.length; i++) {
        final ms = rec != null && i < rec.phaseUnlockedAtMs.length
            ? rec.phaseUnlockedAtMs[i]
            : 0;
        phaseTimes.add(ms <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true));
      }
      result.add(AchievementProgress(
        definition: def,
        currentValue: rec?.currentValue ?? 0,
        completedPhases: rec?.completedPhases ?? 0,
        unlockedAt: rec?.unlockedAt,
        phaseUnlockedAt: phaseTimes,
        pinned: rec?.pinned ?? false,
        pinnedOrder: rec?.pinnedOrder ?? 0,
      ));
    }
    // Touch the future to keep `now` out of analyzer warnings when unused.
    assert(now.isUtc);
    return result;
  }

  Future<List<AchievementUnlockEvent>> pendingNotificationEvents() async {
    if (_isar == null) return const [];
    final records = await _repository.allRecords();
    final byId = {for (final record in records) record.id: record};
    final result = <AchievementUnlockEvent>[];
    for (final def in visibleAchievementsCatalog) {
      final rec = byId[def.id];
      if (rec == null) continue;
      for (var i = 0; i < rec.completedPhases && i < def.phases.length; i++) {
        final notified =
            i < rec.phaseNotifiedAtMs.length ? rec.phaseNotifiedAtMs[i] : 0;
        if (notified == 0) {
          final ms = i < rec.phaseUnlockedAtMs.length
              ? rec.phaseUnlockedAtMs[i]
              : 0;
          result.add(AchievementUnlockEvent(
            definition: def,
            phaseIndex: i,
            isFinal: i == def.phases.length - 1,
            unlockedAt: ms > 0
                ? DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true)
                : _nowUtc(),
          ));
        }
      }
    }
    return result;
  }

  Future<void> markEventNotified(AchievementUnlockEvent event) async {
    if (_isar == null) return;
    final record = await _repository.recordFor(event.definition.id);
    if (record == null) return;
    final count = event.definition.phases.length;
    final notified = List<int>.from(record.phaseNotifiedAtMs);
    while (notified.length < count) {
      notified.add(0);
    }
    if (event.phaseIndex >= 0 &&
        event.phaseIndex < count &&
        notified[event.phaseIndex] > 0) {
      return;
    }
    if (event.phaseIndex >= 0 && event.phaseIndex < count) {
      notified[event.phaseIndex] = _nowUtc().millisecondsSinceEpoch;
    }
    record.phaseNotifiedAtMs = notified;
    if (notified.every((ms) => ms > 0)) {
      record.notifiedAt = _nowUtc();
    }
    await _repository.putRecord(record);
  }

  Future<void> togglePinned(String id) async {
    if (_isar == null) return;
    final record = await _repository.recordFor(id);
    if (record == null) return;
    if (record.pinned) {
      record
        ..pinned = false
        ..pinnedOrder = 0;
    } else {
      final all = await _repository.allRecords();
      final pinnedCount = all.where((r) => r.pinned).length;
      if (pinnedCount >= maxPinnedAchievements) return;
      final maxOrder = all.fold<int>(
        0,
        (max, r) => r.pinned && r.pinnedOrder > max ? r.pinnedOrder : max,
      );
      record
        ..pinned = true
        ..pinnedOrder = maxOrder + 1;
    }
    record
      ..dirty = true
      ..updatedAt = _nowUtc();
    await _repository.putRecord(record);
    onLocalChanged?.call();
  }

  // ---------------------------------------------------------------------------
  // Synced payload helpers
  // ---------------------------------------------------------------------------

  Future<Map<String, dynamic>> buildSyncPayload() async {
    final records = await _repository.allRecords();
    final counters = await _repository.allCounters();
    final daily = await _repository.allDaily();
    final achievements = <String, dynamic>{};
    for (final record in records) {
      final def = achievementById(record.id);
      if (def == null) continue;
      achievements[record.id] = <String, dynamic>{
        'completedPhases': record.completedPhases,
        'currentValue': record.currentValue,
        'unlockedAt': record.unlockedAt?.toUtc().toIso8601String(),
        'phaseUnlockedAt': [
          for (final ms in record.phaseUnlockedAtMs)
            ms > 0
                ? DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true)
                    .toIso8601String()
                : null,
        ],
        'pinned': record.pinned,
        'pinnedOrder': record.pinnedOrder,
      };
    }
    final dailyMap = <String, dynamic>{};
    for (final day in daily) {
      dailyMap[day.dateKey] = <String, dynamic>{
        'seconds': day.readingSeconds,
        'pages': day.pagesRead,
        'sessions': day.sessionsCount,
        'qualified': day.qualifiedSessions,
        'finished': day.finishedBooks,
        'started': day.startedBooks,
        'active': day.activeBooksAtEnd,
        'after22': day.readAfter22,
        'hourSlots': day.hourSlots,
        'weekday': day.weekday,
        'maxSession': day.maxSessionSeconds,
        'saturday': day.saturdaySeconds,
        'sunday': day.sundaySessions,
        'mondayEarly': day.mondayEarlyQualified,
      };
    }
    final counterMap = <String, dynamic>{
      for (final c in counters)
        if (!c.key.startsWith('seed')) c.key: c.value,
    };
    return <String, dynamic>{
      'schemaVersion': 1,
      'kind': 'achievements',
      'scope': 'global',
      'updatedAt': _nowUtc().toIso8601String(),
      'achievements': achievements,
      'counters': counterMap,
      'daily': dailyMap,
    };
  }

  /// Applies a merged payload into local Isar (without resetting local unlocks
  /// to lower values; the caller already merged monotonically).
  Future<void> applySyncPayload(Map<String, dynamic> payload) async {
    final isar = _isar;
    if (isar == null) return;
    final now = _nowUtc();
    final ach = payload['achievements'];
    if (ach is Map) {
      for (final entry in ach.entries) {
        final def = achievementById(entry.key.toString());
        if (def == null || entry.value is! Map) continue;
        final data = (entry.value as Map).cast<String, dynamic>();
        final existing = await _repository.recordFor(def.id) ??
            AchievementRecord(id: def.id, updatedAt: now);
        final completed = (data['completedPhases'] as num?)?.toInt() ??
            existing.completedPhases;
        final incomingValue =
            (data['currentValue'] as num?)?.toDouble() ?? existing.currentValue;
        existing
          ..completedPhases =
              completed > existing.completedPhases ? completed : existing.completedPhases
          ..currentValue = incomingValue > existing.currentValue
              ? incomingValue
              : existing.currentValue
          ..unlockedAt = _parseDate(data['unlockedAt']) ?? existing.unlockedAt
          ..phaseUnlockedAtMs = _mergePhaseTimes(
            existing.phaseUnlockedAtMs,
            _parsePhaseTimes(data['phaseUnlockedAt']),
          )
          ..dirty = false
          ..lastSyncedAt = now;
        if (data['pinned'] is bool) existing.pinned = data['pinned'] as bool;
        if (data['pinnedOrder'] is num) {
          existing.pinnedOrder = (data['pinnedOrder'] as num).toInt();
        }
        await _repository.putRecord(existing);
      }
    }
    final counters = payload['counters'];
    if (counters is Map) {
      for (final entry in counters.entries) {
        final value = (entry.value as num?)?.toInt();
        if (value == null) continue;
        await _repository.raiseCounter(entry.key.toString(), value);
      }
    }
    final daily = payload['daily'];
    if (daily is Map) {
      for (final entry in daily.entries) {
        if (entry.value is! Map) continue;
        final data = (entry.value as Map).cast<String, dynamic>();
        final dateKey = entry.key.toString();
        final existing = await _repository.dailyFor(dateKey) ??
            ReadingDailyStats(dateKey: dateKey);
        existing
          ..readingSeconds = _maxInt(existing.readingSeconds, data['seconds'])
          ..pagesRead = _maxDouble(existing.pagesRead, data['pages'])
          ..sessionsCount = _maxInt(existing.sessionsCount, data['sessions'])
          ..qualifiedSessions =
              _maxInt(existing.qualifiedSessions, data['qualified'])
          ..finishedBooks = _maxInt(existing.finishedBooks, data['finished'])
          ..startedBooks = _maxInt(existing.startedBooks, data['started'])
          ..activeBooksAtEnd =
              _maxInt(existing.activeBooksAtEnd, data['active'])
          ..readAfter22 = existing.readAfter22 || data['after22'] == true
          ..hourSlots = existing.hourSlots |
              ((data['hourSlots'] as num?)?.toInt() ?? 0)
          ..weekday = existing.weekday > 0
              ? existing.weekday
              : ((data['weekday'] as num?)?.toInt() ?? 1)
          ..maxSessionSeconds =
              _maxInt(existing.maxSessionSeconds, data['maxSession'])
          ..saturdaySeconds =
              _maxInt(existing.saturdaySeconds, data['saturday'])
          ..sundaySessions =
              _maxInt(existing.sundaySessions, data['sunday'])
          ..mondayEarlyQualified = existing.mondayEarlyQualified ||
              data['mondayEarly'] == true;
        await _repository.putDaily(existing);
      }
    }
    // Re-run rules silently so progress reflects pulled data without popping
    // duplicate celebrations for already-notified items.
    await evaluate(silent: true);
  }

  Future<void> markAllSynced() async {
    if (_isar == null) return;
    final now = _nowUtc();
    final records = await _repository.allRecords();
    for (final record in records) {
      if (record.dirty) {
        record
          ..dirty = false
          ..lastSyncedAt = now;
      }
    }
    await _repository.putRecords(records);
    final counters = await _repository.allCounters();
    for (final c in counters) {
      if (c.dirty) {
        c.dirty = false;
      }
    }
    if (counters.isNotEmpty) {
      await _isar!.writeTxn(() async {
        await _isar!.achievementCounters.putAll(counters);
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  Future<BookReadingHistory> _historyFor(Isar isar, String itemId) async {
    final existing = await _repository.historyFor(itemId);
    if (existing != null) return existing;
    return BookReadingHistory(itemId: itemId);
  }

  Future<void> _captureEntryMetadata(
    BookReadingHistory history,
    Entry? entry,
  ) async {
    if (entry == null) return;
    if (entry.title.trim().isNotEmpty) history.title = entry.title.trim();
    if (entry.authors.isNotEmpty) history.authors = List<String>.of(entry.authors);
    if (entry.seriesName.trim().isNotEmpty) {
      history.seriesName = entry.seriesName.trim();
    }
    final year = _yearOf(entry);
    if (year > 0) history.publicationYear = year;
    if (entry.language.trim().isNotEmpty) {
      history.language = entry.language.trim();
    }
    final genres = <String>[
      ...entry.genres,
      ...entry.tags,
    ].map((g) => g.trim()).where((g) => g.isNotEmpty).toSet().toList();
    if (genres.isNotEmpty) {
      final merged = {...history.genresAtRead, ...genres}.toList();
      history.genresAtRead = merged;
    }
    final countries = <String>{
      ...history.authorCountries,
      ...entry.authorCountries.map((c) => c.trim()).where((c) => c.isNotEmpty),
    };
    final cached = authorCountriesMap();
    for (final id in entry.authorIds) {
      final c = cached[id];
      if (c != null && c.trim().isNotEmpty) countries.add(c.trim());
    }
    for (final name in entry.authors) {
      final c = cached[name] ?? cached[name.toLowerCase()];
      if (c != null && c.trim().isNotEmpty) countries.add(c.trim());
    }
    if (countries.isNotEmpty) {
      history.authorCountries = countries.toList();
    }
    final fmt = formatOfEntry(entry);
    if (fmt.isNotEmpty && !history.formatsSeen.contains(fmt)) {
      history.formatsSeen = [...history.formatsSeen, fmt];
    }
  }

  Future<int> _activeBooksCount(Isar isar) async {
    final entries = await isar.entrys.where().findAll();
    return entries
        .where((e) =>
            e.type != EntryType.folder && e.progress > 0 && e.progress < 100)
        .length;
  }

  Future<void> _updateDaily(
    DateTime timestamp,
    void Function(ReadingDailyStats daily) mutate,
  ) async {
    final local = timestamp.toLocal();
    final key = _dateKey(local);
    final daily = await _repository.dailyFor(key) ??
        ReadingDailyStats(dateKey: key, weekday: local.weekday);
    mutate(daily);
    await _repository.putDaily(daily);
  }

  Future<Map<String, double>> _buildMetrics(Isar isar, DateTime nowUtc) async {
    final entries = await isar.entrys.where().findAll();
    final histories = await _repository.allHistories();
    final daily = await _repository.allDaily();
    final sessions = await _repository.allSessions();
    final counters = {
      for (final c in await _repository.allCounters()) c.key: c.value,
    };
    final annotations = await isar.bookAnnotations
        .filter()
        .deletedAtIsNull()
        .findAll();
    final folders = await isar.folders.where().findAll();
    final progressRows = await isar.readingProgressLocals.where().findAll();

    // Keep today's active-books snapshot updated for Minimalista.
    final entryById = {for (final e in entries) e.id: e};
    final activeBooks = entries
        .where((e) =>
            e.type != EntryType.folder && e.progress > 0 && e.progress < 100)
        .length;
    final todayLocal = nowUtc.toLocal();
    final todayKey = _dateKey(todayLocal);
    final todayDaily = daily.where((d) => d.dateKey == todayKey).firstOrNull;
    if (todayDaily != null) {
      todayDaily.activeBooksAtEnd = activeBooks;
    } else {
      daily.add(ReadingDailyStats(
        dateKey: todayKey,
        weekday: todayLocal.weekday,
        activeBooksAtEnd: activeBooks,
      ));
    }
    final savedToday =
        await _repository.dailyFor(todayKey) ?? daily.last;
    savedToday.activeBooksAtEnd = activeBooks;
    await _repository.putDaily(savedToday);

    final historyById = {for (final h in histories) h.itemId: h};
    final finishedIds = <String>{
      for (final e in entries)
        if (e.progress >= 100 && e.type != EntryType.folder) e.id,
      for (final h in histories)
        if (h.finishedCount > 0) h.itemId,
    };

    double pagesTotal = 0;
    for (final day in daily) {
      pagesTotal += day.pagesRead;
    }

    // Streaks and daily derived metrics.
    final activeDays = daily
        .where((d) =>
            d.readingSeconds > 0 || d.pagesRead > 0 || d.sessionsCount > 0)
        .toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    var bestStreak = 0;
    var currentRun = 0;
    DateTime? previousDay;
    for (final day in activeDays) {
      final parsed = DateTime.tryParse(day.dateKey);
      if (parsed == null) continue;
      if (previousDay != null &&
          parsed.difference(previousDay).inDays == 1) {
        currentRun += 1;
      } else {
        currentRun = 1;
      }
      if (currentRun > bestStreak) bestStreak = currentRun;
      previousDay = parsed;
    }
    final streakValue = mathMax(
      bestStreak,
      mathMax(
        counters['seedBestStreakDays'] ?? 0,
        counters['bestStreakDays'] ?? 0,
      ),
    ).toDouble();

    final secondsTotal = mathMax(
      daily.fold<int>(0, (sum, d) => sum + d.readingSeconds),
      mathMax(
        counters['seedReadingSecondsTotal'] ?? 0,
        counters['readingSecondsTotal'] ?? 0,
      ),
    ).toDouble();

    double maxPagesInDay = 0;
    double maxSaturday = 0;
    int readAfter22Days = 0;
    int qualifiedSessions = 0;
    int hourMask = 0;
    var readOnSunday = 0;
    var mondayEarly = 0;
    for (final day in daily) {
      if (day.pagesRead > maxPagesInDay) maxPagesInDay = day.pagesRead;
      if (day.saturdaySeconds > maxSaturday) {
        maxSaturday = day.saturdaySeconds.toDouble();
      }
      if (day.readAfter22) readAfter22Days += 1;
      qualifiedSessions += day.qualifiedSessions;
      hourMask |= day.hourSlots;
      if (day.weekday == DateTime.sunday && day.sundaySessions > 0) {
        readOnSunday = 1;
      }
      if (day.mondayEarlyQualified) mondayEarly = 1;
    }
    // Also allow a readingSeconds-only manual daily to count for sunday flags
    // if it was recorded before this field existed.
    if (readOnSunday == 0) {
      for (final day in daily) {
        if (day.weekday == DateTime.sunday &&
            (day.sessionsCount > 0 || day.readingSeconds > 0)) {
          readOnSunday = 1;
          break;
        }
      }
    }

    var maxContinuous = 0;
    for (final s in sessions) {
      if (s.maxContinuousSeconds > maxContinuous) {
        maxContinuous = s.maxContinuousSeconds;
      }
    }
    for (final d in daily) {
      if (d.maxSessionSeconds > maxContinuous) {
        maxContinuous = d.maxSessionSeconds;
      }
    }

    // 60-pages consecutive days.
    int consecutive60 = 0;
    var run60 = 0;
    DateTime? prev60;
    final days60 = daily.where((d) => d.pagesRead >= 60).toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    for (final day in days60) {
      final parsed = DateTime.tryParse(day.dateKey);
      if (parsed == null) continue;
      if (prev60 != null && parsed.difference(prev60).inDays == 1) {
        run60 += 1;
      } else {
        run60 = 1;
      }
      if (run60 > consecutive60) consecutive60 = run60;
      prev60 = parsed;
    }

    // Completion-derived metrics.
    double longestBookPages = 0;
    var shortBookFinished = 0;
    var booksFinishedIn24h = 0;
    var booksFinishedAfter6Months = 0;
    var downloadedBooksCount = 0;
    for (final e in entries) {
      if (e.downloaded && e.type != EntryType.folder) downloadedBooksCount += 1;
    }
    final weekendCounts = <String, int>{};
    final monthCounts = <String, int>{};
    final seriesCounts = <String, int>{};
    final readGenres = <String>{};
    final authorCountries = <String>{};
    var foreignLanguage = 0;
    var doubleFormat = 0;
    var audiobooksFinished = 0;
    var comicsFinished = 0;
    var classicFinished = 0;
    var currentYearFinished = 0;
    var nonfictionFinished = 0;
    var favoriteStarted = 0;
    var rereads = 0;
    var finishedOnDec31 = 0;
    final currentYear = todayLocal.year;
    final progressById = {for (final p in progressRows) p.itemId: p};

    for (final itemId in finishedIds) {
      final entry = entryById[itemId];
      final hist = historyById[itemId];
      final histTotal = hist?.totalPages ?? 0;
      final totalPages = histTotal > 0
          ? histTotal
          : (progressById[itemId]?.totalPages ?? 0).toDouble();
      if (totalPages > longestBookPages) longestBookPages = totalPages;
      if (totalPages > 0 && totalPages < 120) shortBookFinished = 1;
      final first = hist?.firstStartedAt;
      final finishes = hist?.finishedAtMs ?? const <int>[];
      for (final ms in finishes) {
        final finish = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
        final localFinish = finish.toLocal();
        if (first != null) {
          final diff = finish.difference(first.toUtc());
          if (!diff.isNegative && diff.inHours <= 24) booksFinishedIn24h = 1;
          if (diff.inDays >= 180) booksFinishedAfter6Months = 1;
        }
        if (localFinish.month == 12 && localFinish.day == 31) {
          finishedOnDec31 = 1;
        }
        final weekendKey = _weekendKey(localFinish);
        weekendCounts[weekendKey] = (weekendCounts[weekendKey] ?? 0) + 1;
        final monthKey = '${localFinish.year}-${localFinish.month}';
        monthCounts[monthKey] = (monthCounts[monthKey] ?? 0) + 1;
      }
      if ((hist?.finishedCount ?? 0) >= 2) rereads += 1;

      final formats = <String>{
        ...(hist?.formatsSeen ?? const <String>[]),
        if (entry != null) formatOfEntry(entry),
      }..remove('');
      if (formats.length >= 2) doubleFormat = 1;
      if (formats.contains('audiobook') || entry?.type == EntryType.audiobook) {
        audiobooksFinished += 1;
      }
      if (formats.any((f) => f == 'cbz' || f == 'cbr' || f == 'comic') ||
          entry?.type == EntryType.comic) {
        comicsFinished += 1;
      }
      final year = (hist?.publicationYear ?? 0) > 0
          ? hist!.publicationYear
          : _yearOf(entry);
      if (year > 0 && currentYear - year > 50) classicFinished = 1;
      if (year == currentYear) currentYearFinished = 1;
      final genres = <String>{
        ...(hist?.genresAtRead ?? const <String>[]),
        if (entry != null) ...entry.genres,
        if (entry != null) ...entry.tags,
      }.map((g) => g.toLowerCase()).toList();
      if (genres.any(_isNonfictionGenre)) nonfictionFinished += 1;
      final series = (hist?.seriesName.isNotEmpty ?? false)
          ? hist!.seriesName
          : (entry?.seriesName ?? '');
      if (series.trim().isNotEmpty) {
        seriesCounts[series.trim()] = (seriesCounts[series.trim()] ?? 0) + 1;
      }
      readGenres.addAll(genres);
      authorCountries.addAll(hist?.authorCountries ?? const <String>[]);
      final language = (hist?.language ?? entry?.language ?? '').trim();
      if (language.isNotEmpty) {
        final base = _baseLanguage(language);
        if (base.isNotEmpty && base != _baseLanguage(currentLanguage)) {
          foreignLanguage = 1;
        }
      }
      if ((hist?.favoriteAtStart ?? false) || (entry?.isFavorited ?? false)) {
        favoriteStarted = 1;
      }
    }

    // Read genres / countries also from started-but-unfinished histories.
    for (final hist in histories) {
      if (hist.lastReadAt == null && hist.finishedCount == 0) continue;
      readGenres.addAll(hist.genresAtRead.map((g) => g.toLowerCase()));
      authorCountries.addAll(hist.authorCountries);
      if ((hist.favoriteAtStart) ||
          (entryById[hist.itemId]?.isFavorited ?? false)) {
        favoriteStarted = 1;
      }
    }

    // Double format can also be detected across entries with the same title.
    if (doubleFormat == 0) {
      final formatsByTitle = <String, Set<String>>{};
      for (final e in entries) {
        if (e.type == EntryType.folder) continue;
        final key = _normalizeTitle(e.title);
        if (key.isEmpty) continue;
        final fmt = formatOfEntry(e);
        if (fmt.isEmpty) continue;
        formatsByTitle.putIfAbsent(key, () => <String>{}).add(fmt);
      }
      if (formatsByTitle.values.any((formats) => formats.length >= 2)) {
        doubleFormat = 1;
      }
    }

    var quotesCount = 0;
    var notesCount = 0;
    for (final a in annotations) {
      if (a.deletedAt != null) continue;
      if (a.selectedText.trim().isNotEmpty &&
          (a.kind == AnnotationKind.highlight ||
              a.kind == AnnotationKind.note)) {
        quotesCount += 1;
      }
      if (a.kind == AnnotationKind.note || a.note.trim().isNotEmpty) {
        notesCount += 1;
      }
    }

    // App age.
    var appAgeDays = 0.0;
    final firstLaunchRaw = _prefs?.getString(achievementFirstLaunchKey);
    final firstLaunch = firstLaunchRaw == null
        ? null
        : DateTime.tryParse(firstLaunchRaw);
    if (firstLaunch != null) {
      final days = nowUtc.difference(firstLaunch.toUtc()).inHours / 24.0;
      if (days > 0) appAgeDays = days.floorToDouble();
    }

    // Minimalista: consecutive days ending today with 0 active books. Missing
    // days count as "no data" and stop the streak so a fresh install does not
    // unlock it immediately; today always uses the live active-books count.
    var minimalistDays = 0;
    final dailyByKey = {for (final d in daily) d.dateKey: d};
    final todayLocalDate =
        DateTime(todayLocal.year, todayLocal.month, todayLocal.day);
    for (var i = 0; i < 4000; i++) {
      final day = todayLocalDate.subtract(Duration(days: i));
      final key = _dateKey(day);
      final d = dailyByKey[key];
      if (i > 0 && d == null) break;
      final active = i == 0 ? activeBooks : d!.activeBooksAtEnd;
      if (active == 0) {
        minimalistDays += 1;
      } else {
        break;
      }
    }

    // Read on Jan 1.
    var readOnJan1 = 0;
    for (final d in daily) {
      if (d.dateKey.endsWith('-01-01') &&
          (d.readingSeconds > 0 || d.sessionsCount > 0)) {
        readOnJan1 = 1;
        break;
      }
    }

    // Palindrome check on sessions / total pages.
    var palindrome = 0;
    for (final s in sessions) {
      final pages = s.pagesRead.round();
      if (pages >= 100 && _isPalindrome(pages)) {
        palindrome = 1;
        break;
      }
    }
    if (palindrome == 0) {
      final roundedTotal = pagesTotal.round();
      if (roundedTotal >= 100 && _isPalindrome(roundedTotal)) palindrome = 1;
    }

    final ratingsCount = ratingsMap().length;
    final bestSeries = seriesCounts.values.fold<int>(
      0,
      (max, count) => count > max ? count : max,
    );
    final bestWeekend = weekendCounts.values.fold<int>(
      0,
      (max, count) => count > max ? count : max,
    );
    final bestMonth = monthCounts.values.fold<int>(
      0,
      (max, count) => count > max ? count : max,
    );

    return <String, double>{
      'bestStreakDays': streakValue,
      'booksFinished': finishedIds.length.toDouble(),
      'longestBookPages': longestBookPages,
      'shortBookFinished': shortBookFinished.toDouble(),
      'pagesTotal': pagesTotal,
      'readingSecondsTotal': secondsTotal,
      'maxPagesInDay': maxPagesInDay,
      'readIn00to04': (hourMask & _hourMask(0, 4)) != 0 ? 1 : 0,
      'readIn05to07': (hourMask & _hourMask(5, 7)) != 0 ? 1 : 0,
      'readIn07to09': (hourMask & _hourMask(7, 9)) != 0 ? 1 : 0,
      'readIn13to15': (hourMask & _hourMask(13, 15)) != 0 ? 1 : 0,
      'readIn17to20': (hourMask & _hourMask(17, 20)) != 0 ? 1 : 0,
      'readAfter22Days': readAfter22Days.toDouble(),
      'readOnSunday': readOnSunday.toDouble(),
      'mondayEarlyQualified': mondayEarly.toDouble(),
      'maxSaturdayReadingSeconds': maxSaturday,
      'qualifiedSessions': qualifiedSessions.toDouble(),
      'booksFinishedIn24h': booksFinishedIn24h.toDouble(),
      'booksFinishedInWeekend': bestWeekend.toDouble(),
      'maxContinuousSessionSeconds': maxContinuous.toDouble(),
      'maxBooksFinishedInMonth': bestMonth.toDouble(),
      'consecutiveDays60Pages': consecutive60.toDouble(),
      'booksFinishedAfter6Months': booksFinishedAfter6Months.toDouble(),
      'newGenreRead': (readGenres.length > 1 ? readGenres.length - 1 : 0)
          .toDouble(),
      'authorCountriesCount': authorCountries.length.toDouble(),
      'readInForeignLanguage': foreignLanguage.toDouble(),
      'doubleFormatRead': doubleFormat.toDouble(),
      'audiobooksFinished': audiobooksFinished.toDouble(),
      'comicsFinished': comicsFinished.toDouble(),
      'classicBookFinished': classicFinished.toDouble(),
      'currentYearBookFinished': currentYearFinished.toDouble(),
      'nonfictionFinished': nonfictionFinished.toDouble(),
      'favoriteStarted': favoriteStarted.toDouble(),
      'dnfReset': (counters['dnfReset'] ?? 0).toDouble(),
      'rereadBooks': rereads.toDouble(),
      'quotesCount': quotesCount.toDouble(),
      'ratingsCount': ratingsCount.toDouble(),
      'collectionsCount': folders.length.toDouble(),
      'seriesBooksFinished': bestSeries.toDouble(),
      'notesCount': notesCount.toDouble(),
      'resurrection': (counters['resurrection'] ?? 0).toDouble(),
      'readOnJan1': readOnJan1.toDouble(),
      'finishedOnDec31': finishedOnDec31.toDouble(),
      'appAgeDays': appAgeDays,
      'minimalistDays': minimalistDays.toDouble(),
      'caosActiveBooks': activeBooks.toDouble(),
      'palindromeCount': palindrome.toDouble(),
      'dictionaryLookups': (counters['dictionaryLookups'] ?? 0).toDouble(),
      'wikipediaLookups': (counters['wikipediaLookups'] ?? 0).toDouble(),
      'ttsUses': (counters['ttsUses'] ?? 0).toDouble(),
      'downloadedBooksCount': downloadedBooksCount.toDouble(),
      'offlineSessionsCompleted': (counters['offlineSessions'] ?? 0).toDouble(),
    };
  }

  // ---------------------------------------------------------------------------
  // Pure helpers
  // ---------------------------------------------------------------------------

  static String formatOfEntry(Entry entry) {
    if (entry.type == EntryType.audiobook) return 'audiobook';
    final path = (entry.filePath.isNotEmpty ? entry.filePath : entry.path)
        .toLowerCase();
    final dot = path.lastIndexOf('.');
    final ext = dot >= 0 ? path.substring(dot + 1) : '';
    switch (ext) {
      case 'epub':
        return 'epub';
      case 'pdf':
        return 'pdf';
      case 'cbz':
        return 'cbz';
      case 'cbr':
        return 'cbr';
      case 'mobi':
      case 'azw3':
      case 'kpf':
        return 'ebook';
      case 'mp3':
      case 'm4a':
      case 'm4b':
      case 'flac':
      case 'wav':
        return 'audiobook';
    }
    if (entry.type == EntryType.comic) return 'comic';
    if (entry.type == EntryType.book) return 'ebook';
    return '';
  }

  static int _yearOf(Entry? entry) {
    if (entry == null) return 0;
    final raw = entry.releaseDate.trim();
    if (raw.isEmpty || raw == 'null') return 0;
    final match = RegExp(r'\d{4}').firstMatch(raw);
    return match == null ? 0 : int.tryParse(match.group(0)!) ?? 0;
  }

  static String _dateKey(DateTime local) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }

  static int _hourMask(int startInclusive, int endInclusive) {
    var mask = 0;
    for (var h = startInclusive; h <= endInclusive; h++) {
      mask |= 1 << h;
    }
    return mask;
  }

  static int _sessionHourMask(DateTime startLocal, DateTime endLocal) {
    var mask = 0;
    var cursor = DateTime(
      startLocal.year,
      startLocal.month,
      startLocal.day,
      startLocal.hour,
    );
    final end = DateTime(
      endLocal.year,
      endLocal.month,
      endLocal.day,
      endLocal.hour,
    );
    var guard = 0;
    while (!cursor.isAfter(end) && guard < 24) {
      mask |= 1 << cursor.hour;
      cursor = cursor.add(const Duration(hours: 1));
      guard += 1;
    }
    if (guard == 0) mask |= 1 << startLocal.hour;
    return mask;
  }

  static bool _sessionTouchesAfter22(DateTime startLocal, DateTime endLocal) {
    if (startLocal.hour >= 22) return true;
    if (endLocal.hour >= 22) return true;
    final endMinutes = endLocal.hour * 60 + endLocal.minute;
    final startMinutes = startLocal.hour * 60 + startLocal.minute;
    return endLocal.day != startLocal.day &&
        (startMinutes >= 22 * 60 || endMinutes >= 22 * 60);
  }

  static String _weekendKey(DateTime local) {
    // Saturday and Sunday belong to the same weekend (key = date of Saturday).
    if (local.weekday == DateTime.sunday) {
      final saturday = local.subtract(const Duration(days: 1));
      return _dateKey(
        DateTime(saturday.year, saturday.month, saturday.day),
      );
    }
    return _dateKey(DateTime(local.year, local.month, local.day));
  }

  static String _normalizeTitle(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9áéíóúüñ]+', caseSensitive: false), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  static String _baseLanguage(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized.isEmpty) return '';
    final split = normalized.split(RegExp(r'[-_]'));
    return split.isEmpty ? normalized : split.first;
  }

  static bool _isNonfictionGenre(String genre) {
    const keywords = [
      'ensayo',
      'ciencia',
      'biograf',
      'memoria',
      'memoir',
      'essay',
      'science',
      'biography',
      'nonfiction',
      'non-fiction',
      'no ficción',
      'divulgación',
      'historia',
      'history',
      'filosofía',
      'philosophy',
      'política',
      'política',
      'psicología',
      'self-help',
      'autoayuda',
    ];
    final lower = genre.toLowerCase();
    return keywords.any(lower.contains);
  }

  static bool _isPalindrome(int value) {
    final s = value.toString();
    for (var i = 0; i < s.length ~/ 2; i++) {
      if (s[i] != s[s.length - 1 - i]) return false;
    }
    return true;
  }

  static int _maxInt(int current, dynamic incoming) {
    final value = (incoming as num?)?.toInt() ?? 0;
    return value > current ? value : current;
  }

  static double _maxDouble(double current, dynamic incoming) {
    final value = (incoming as num?)?.toDouble() ?? 0;
    return value > current ? value : current;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value)?.toUtc();
    }
    return null;
  }

  static List<int> _mergePhaseTimes(List<int> local, List<int> incoming) {
    final length = local.length > incoming.length ? local.length : incoming.length;
    final result = <int>[];
    for (var i = 0; i < length; i++) {
      final a = i < local.length ? local[i] : 0;
      final b = i < incoming.length ? incoming[i] : 0;
      if (a == 0) {
        result.add(b);
      } else if (b == 0) {
        result.add(a);
      } else {
        result.add(a < b ? a : b);
      }
    }
    return result;
  }

  static List<int> _parsePhaseTimes(dynamic value) {
    if (value is! List) return <int>[];
    return value.map((item) {
      if (item is String) {
        final parsed = DateTime.tryParse(item);
        return parsed?.millisecondsSinceEpoch ?? 0;
      }
      return 0;
    }).toList();
  }

  static int mathMax(int a, int b) => a > b ? a : b;
}
