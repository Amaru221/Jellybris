// Local Isar collections for the achievements system (Etapa 10): unlocked
// records, local reading activity, per-book history and monotonic counters.
// All collections live inside the active profile database so profiles remain
// isolated on the same device.

import 'package:isar/isar.dart';

part 'achievement_local.g.dart';

@Collection()
class AchievementRecord {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  String id;

  int completedPhases;
  double currentValue;
  DateTime? unlockedAt;

  /// One epoch-ms timestamp per phase (null/missing when still locked).
  List<int> phaseUnlockedAtMs;
  DateTime? notifiedAt;

  /// One epoch-ms timestamp per phase (null/missing when not yet announced).
  List<int> phaseNotifiedAtMs;

  bool pinned;
  int pinnedOrder;

  @Index()
  bool dirty;
  @Index()
  DateTime updatedAt;
  DateTime? lastSyncedAt;

  AchievementRecord({
    this.isarId = Isar.autoIncrement,
    required this.id,
    this.completedPhases = 0,
    this.currentValue = 0,
    this.unlockedAt,
    List<int> phaseUnlockedAtMs = const [],
    this.notifiedAt,
    List<int> phaseNotifiedAtMs = const [],
    this.pinned = false,
    this.pinnedOrder = 0,
    this.dirty = true,
    required this.updatedAt,
    this.lastSyncedAt,
  })  : phaseUnlockedAtMs = List<int>.of(phaseUnlockedAtMs),
        phaseNotifiedAtMs = List<int>.of(phaseNotifiedAtMs);
}

@Collection()
class ReadingSessionLocal {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  String id;

  @Index()
  String itemId;

  String title;
  DateTime startedAt;
  DateTime lastHeartbeatAt;
  DateTime? endedAt;
  int activeSeconds;
  double pagesRead;
  int maxContinuousSeconds;
  String format;
  bool completedBook;

  ReadingSessionLocal({
    this.isarId = Isar.autoIncrement,
    required this.id,
    required this.itemId,
    this.title = '',
    required this.startedAt,
    required this.lastHeartbeatAt,
    this.endedAt,
    this.activeSeconds = 0,
    this.pagesRead = 0,
    this.maxContinuousSeconds = 0,
    this.format = '',
    this.completedBook = false,
  });
}

@Collection()
class ReadingDailyStats {
  Id isarId = Isar.autoIncrement;

  /// Local date in `yyyy-MM-dd` format.
  @Index(unique: true, replace: true)
  String dateKey;

  int readingSeconds;
  double pagesRead;
  int sessionsCount;
  int qualifiedSessions;
  int finishedBooks;
  int startedBooks;
  int activeBooksAtEnd;
  bool readAfter22;
  int hourSlots;

  /// 1 = Monday ... 7 = Sunday.
  int weekday;
  int maxSessionSeconds;
  int saturdaySeconds;
  int sundaySessions;
  bool mondayEarlyQualified;

  ReadingDailyStats({
    this.isarId = Isar.autoIncrement,
    required this.dateKey,
    this.readingSeconds = 0,
    this.pagesRead = 0,
    this.sessionsCount = 0,
    this.qualifiedSessions = 0,
    this.finishedBooks = 0,
    this.startedBooks = 0,
    this.activeBooksAtEnd = 0,
    this.readAfter22 = false,
    this.hourSlots = 0,
    this.weekday = 1,
    this.maxSessionSeconds = 0,
    this.saturdaySeconds = 0,
    this.sundaySessions = 0,
    this.mondayEarlyQualified = false,
  });
}

@Collection()
class BookReadingHistory {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  String itemId;

  String title;
  List<String> authors;
  String seriesName;
  int publicationYear;
  DateTime? firstStartedAt;
  DateTime? lastReadAt;
  double lastProgress;
  int lastPage;
  double totalPages;
  int finishedCount;
  List<int> finishedAtMs;
  List<String> formatsSeen;
  List<String> genresAtRead;
  String language;
  List<String> authorCountries;
  bool favoriteAtStart;

  BookReadingHistory({
    this.isarId = Isar.autoIncrement,
    required this.itemId,
    this.title = '',
    List<String> authors = const [],
    this.seriesName = '',
    this.publicationYear = 0,
    this.firstStartedAt,
    this.lastReadAt,
    this.lastProgress = 0,
    this.lastPage = 0,
    this.totalPages = 0,
    this.finishedCount = 0,
    List<int> finishedAtMs = const [],
    List<String> formatsSeen = const [],
    List<String> genresAtRead = const [],
    this.language = '',
    List<String> authorCountries = const [],
    this.favoriteAtStart = false,
  })  : authors = List<String>.of(authors),
        finishedAtMs = List<int>.of(finishedAtMs),
        formatsSeen = List<String>.of(formatsSeen),
        genresAtRead = List<String>.of(genresAtRead),
        authorCountries = List<String>.of(authorCountries);
}

@Collection()
class AchievementCounter {
  Id isarId = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  String key;

  int value;
  @Index()
  bool dirty;
  DateTime updatedAt;

  AchievementCounter({
    this.isarId = Isar.autoIncrement,
    required this.key,
    this.value = 0,
    this.dirty = true,
    required this.updatedAt,
  });
}
