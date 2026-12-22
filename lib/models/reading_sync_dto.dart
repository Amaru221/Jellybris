// DTOs for the Jellybris Jellyfin plugin reading sync API (Etapa 6 / E6-T6):
// reading progress, client data blobs, reading sessions and statistics.

class ReadingProgressDto {
  final String userId;
  final String itemId;
  final double percentage;
  final String position;
  final bool isFinished;
  final int currentPage;
  final int totalPages;
  final int chapterIndex;
  final String chapterTitle;
  final int pageInChapter;
  final int totalPagesInChapter;
  final String deviceId;
  final DateTime? lastReadAt;
  final DateTime updatedAt;
  final int revision;

  const ReadingProgressDto({
    this.userId = '',
    required this.itemId,
    this.percentage = 0,
    this.position = '',
    this.isFinished = false,
    this.currentPage = 0,
    this.totalPages = 0,
    this.chapterIndex = 0,
    this.chapterTitle = '',
    this.pageInChapter = 0,
    this.totalPagesInChapter = 0,
    this.deviceId = '',
    this.lastReadAt,
    required this.updatedAt,
    this.revision = 0,
  });

  factory ReadingProgressDto.fromJson(Map<String, dynamic> json) {
    return ReadingProgressDto(
      userId: _optString(json['userId']),
      itemId: _reqString(json, 'itemId'),
      percentage: _optDouble(json['percentage']),
      position: _optString(json['position']),
      isFinished: json['isFinished'] == true,
      currentPage: _optInt(json['currentPage']),
      totalPages: _optInt(json['totalPages']),
      chapterIndex: _optInt(json['chapterIndex']),
      chapterTitle: _optString(json['chapterTitle']),
      pageInChapter: _optInt(json['pageInChapter']),
      totalPagesInChapter: _optInt(json['totalPagesInChapter']),
      deviceId: _optString(json['deviceId']),
      lastReadAt: _optDate(json['lastReadAt']),
      updatedAt: _reqDate(json, 'updatedAt'),
      revision: _optInt(json['revision']),
    );
  }

  Map<String, dynamic> toRequestJson() => <String, dynamic>{
        'percentage': percentage,
        'position': position,
        'isFinished': isFinished,
        'currentPage': currentPage,
        'totalPages': totalPages,
        'chapterIndex': chapterIndex,
        'chapterTitle': chapterTitle,
        'pageInChapter': pageInChapter,
        'totalPagesInChapter': totalPagesInChapter,
        'deviceId': deviceId,
        if (lastReadAt != null)
          'lastReadAt': lastReadAt!.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toBatchEntryJson() => <String, dynamic>{
        'itemId': itemId,
        ...toRequestJson(),
      };

  ReadingProgressDto copyWith({
    String? userId,
    String? itemId,
    double? percentage,
    String? position,
    bool? isFinished,
    int? currentPage,
    int? totalPages,
    int? chapterIndex,
    String? chapterTitle,
    int? pageInChapter,
    int? totalPagesInChapter,
    String? deviceId,
    DateTime? lastReadAt,
    bool clearLastReadAt = false,
    DateTime? updatedAt,
    int? revision,
  }) {
    return ReadingProgressDto(
      userId: userId ?? this.userId,
      itemId: itemId ?? this.itemId,
      percentage: percentage ?? this.percentage,
      position: position ?? this.position,
      isFinished: isFinished ?? this.isFinished,
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterTitle: chapterTitle ?? this.chapterTitle,
      pageInChapter: pageInChapter ?? this.pageInChapter,
      totalPagesInChapter: totalPagesInChapter ?? this.totalPagesInChapter,
      deviceId: deviceId ?? this.deviceId,
      lastReadAt: clearLastReadAt ? null : (lastReadAt ?? this.lastReadAt),
      updatedAt: updatedAt ?? this.updatedAt,
      revision: revision ?? this.revision,
    );
  }
}

class ReadingProgressListResponse {
  final List<ReadingProgressDto> items;

  const ReadingProgressListResponse({this.items = const []});

  factory ReadingProgressListResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return ReadingProgressListResponse(
      items: rawItems is List
          ? rawItems
              .map((e) => ReadingProgressDto.fromJson(_asMap(e, 'progress')))
              .toList(growable: false)
          : const [],
    );
  }
}

class ReadingProgressWriteResult {
  final ReadingProgressDto progress;
  final bool conflict;

  const ReadingProgressWriteResult({
    required this.progress,
    required this.conflict,
  });
}

class ReadingProgressBatchResult {
  final String itemId;
  final bool conflict;
  final ReadingProgressDto progress;

  const ReadingProgressBatchResult({
    required this.itemId,
    required this.conflict,
    required this.progress,
  });

  factory ReadingProgressBatchResult.fromJson(Map<String, dynamic> json) {
    return ReadingProgressBatchResult(
      itemId: _reqString(json, 'itemId'),
      conflict: json['conflict'] == true,
      progress: ReadingProgressDto.fromJson(
        _asMap(json['progress'], 'progress'),
      ),
    );
  }
}

class ReadingProgressBatchResponse {
  final int applied;
  final int conflicts;
  final List<ReadingProgressBatchResult> results;

  const ReadingProgressBatchResponse({
    required this.applied,
    required this.conflicts,
    required this.results,
  });

  factory ReadingProgressBatchResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    if (rawResults is! List) {
      throw const FormatException('results must be a list');
    }
    return ReadingProgressBatchResponse(
      applied: _optInt(json['applied']),
      conflicts: _optInt(json['conflicts']),
      results: rawResults
          .map((e) => ReadingProgressBatchResult.fromJson(_asMap(e, 'result')))
          .toList(growable: false),
    );
  }
}

class ClientDataBlobDto {
  final String userId;
  final String itemId;
  final Object? data;
  final String deviceId;
  final DateTime updatedAt;
  final DateTime serverUpdatedAt;
  final int revision;

  const ClientDataBlobDto({
    this.userId = '',
    required this.itemId,
    required this.data,
    this.deviceId = '',
    required this.updatedAt,
    required this.serverUpdatedAt,
    this.revision = 0,
  });

  factory ClientDataBlobDto.fromJson(Map<String, dynamic> json) {
    return ClientDataBlobDto(
      userId: _optString(json['userId']),
      itemId: _reqString(json, 'itemId'),
      data: json['data'],
      deviceId: _optString(json['deviceId']),
      updatedAt: _reqDate(json, 'updatedAt'),
      serverUpdatedAt: _reqDate(json, 'serverUpdatedAt'),
      revision: _optInt(json['revision']),
    );
  }

  Map<String, dynamic> toRequestJson() => <String, dynamic>{
        'data': data,
        'deviceId': deviceId,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toBatchEntryJson() => <String, dynamic>{
        'itemId': itemId,
        ...toRequestJson(),
      };

  ClientDataBlobDto copyWith({
    String? userId,
    String? itemId,
    Object? data,
    bool replaceData = false,
    String? deviceId,
    DateTime? updatedAt,
    DateTime? serverUpdatedAt,
    int? revision,
  }) {
    return ClientDataBlobDto(
      userId: userId ?? this.userId,
      itemId: itemId ?? this.itemId,
      data: replaceData ? data : (data ?? this.data),
      deviceId: deviceId ?? this.deviceId,
      updatedAt: updatedAt ?? this.updatedAt,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      revision: revision ?? this.revision,
    );
  }
}

class ClientDataBlobWriteResult {
  final ClientDataBlobDto blob;
  final bool conflict;

  const ClientDataBlobWriteResult({
    required this.blob,
    required this.conflict,
  });
}

class ClientDataBlobBatchResult {
  final String itemId;
  final bool conflict;
  final ClientDataBlobDto blob;

  const ClientDataBlobBatchResult({
    required this.itemId,
    required this.conflict,
    required this.blob,
  });

  factory ClientDataBlobBatchResult.fromJson(Map<String, dynamic> json) {
    return ClientDataBlobBatchResult(
      itemId: _reqString(json, 'itemId'),
      conflict: json['conflict'] == true,
      blob: ClientDataBlobDto.fromJson(_asMap(json['blob'], 'blob')),
    );
  }
}

class ClientDataBlobBatchResponse {
  final int applied;
  final int conflicts;
  final List<ClientDataBlobBatchResult> results;

  const ClientDataBlobBatchResponse({
    required this.applied,
    required this.conflicts,
    required this.results,
  });

  factory ClientDataBlobBatchResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    if (rawResults is! List) {
      throw const FormatException('results must be a list');
    }
    return ClientDataBlobBatchResponse(
      applied: _optInt(json['applied']),
      conflicts: _optInt(json['conflicts']),
      results: rawResults
          .map((e) => ClientDataBlobBatchResult.fromJson(_asMap(e, 'result')))
          .toList(growable: false),
    );
  }
}

class SyncStateDto {
  final int dataEpoch;
  final DateTime? wipedAt;

  const SyncStateDto({this.dataEpoch = 0, this.wipedAt});

  factory SyncStateDto.fromJson(Map<String, dynamic> json) {
    return SyncStateDto(
      dataEpoch: _optInt(json['dataEpoch'] ?? json['DataEpoch']),
      wipedAt: _optDate(json['wipedAt'] ?? json['WipedAt']),
    );
  }
}

class ReadingSessionDto {
  final String sessionId;
  final String userId;
  final String itemId;
  final String deviceId;
  final DateTime startedAt;
  final DateTime lastActivityAt;
  final DateTime? endedAt;
  final int durationSeconds;
  final String status;

  const ReadingSessionDto({
    required this.sessionId,
    this.userId = '',
    required this.itemId,
    this.deviceId = '',
    required this.startedAt,
    required this.lastActivityAt,
    this.endedAt,
    this.durationSeconds = 0,
    required this.status,
  });

  bool get isActive => status == 'active';

  factory ReadingSessionDto.fromJson(Map<String, dynamic> json) {
    return ReadingSessionDto(
      sessionId: _reqString(json, 'sessionId'),
      userId: _optString(json['userId']),
      itemId: _reqString(json, 'itemId'),
      deviceId: _optString(json['deviceId']),
      startedAt: _reqDate(json, 'startedAt'),
      lastActivityAt: _reqDate(json, 'lastActivityAt'),
      endedAt: _optDate(json['endedAt']),
      durationSeconds: _optInt(json['durationSeconds']),
      status: _optString(json['status'], fallback: 'active'),
    );
  }
}

class ReadingSessionHeartbeatResult {
  final ReadingSessionDto session;
  final bool closed;

  const ReadingSessionHeartbeatResult({
    required this.session,
    required this.closed,
  });
}

class DailyReadingStatisticsDto {
  final DateTime date;
  final int readingSeconds;
  final int sessions;

  const DailyReadingStatisticsDto({
    required this.date,
    required this.readingSeconds,
    required this.sessions,
  });

  factory DailyReadingStatisticsDto.fromJson(Map<String, dynamic> json) {
    return DailyReadingStatisticsDto(
      date: _reqDate(json, 'date'),
      readingSeconds: _optInt(json['readingSeconds']),
      sessions: _optInt(json['sessions']),
    );
  }
}

class BookReadingTimeDto {
  final String itemId;
  final int readingSeconds;
  final int sessions;

  const BookReadingTimeDto({
    required this.itemId,
    required this.readingSeconds,
    required this.sessions,
  });

  factory BookReadingTimeDto.fromJson(Map<String, dynamic> json) {
    return BookReadingTimeDto(
      itemId: _reqString(json, 'itemId'),
      readingSeconds: _optInt(json['readingSeconds']),
      sessions: _optInt(json['sessions']),
    );
  }
}

class ReadingStatisticsDto {
  final int totalReadingSeconds;
  final int totalSessions;
  final int booksFinished;
  final int activeDays;
  final double dailyAverageSeconds;
  final int currentStreakDays;
  final int longestStreakDays;
  final List<DailyReadingStatisticsDto> last30Days;
  final List<BookReadingTimeDto> timePerBook;

  const ReadingStatisticsDto({
    this.totalReadingSeconds = 0,
    this.totalSessions = 0,
    this.booksFinished = 0,
    this.activeDays = 0,
    this.dailyAverageSeconds = 0,
    this.currentStreakDays = 0,
    this.longestStreakDays = 0,
    this.last30Days = const [],
    this.timePerBook = const [],
  });

  factory ReadingStatisticsDto.fromJson(Map<String, dynamic> json) {
    final rawDays = json['last30Days'];
    final rawBooks = json['timePerBook'];
    return ReadingStatisticsDto(
      totalReadingSeconds: _optInt(json['totalReadingSeconds']),
      totalSessions: _optInt(json['totalSessions']),
      booksFinished: _optInt(json['booksFinished']),
      activeDays: _optInt(json['activeDays']),
      dailyAverageSeconds: _optDouble(json['dailyAverageSeconds']),
      currentStreakDays: _optInt(json['currentStreakDays']),
      longestStreakDays: _optInt(json['longestStreakDays']),
      last30Days: rawDays is List
          ? rawDays
              .map((e) => DailyReadingStatisticsDto.fromJson(_asMap(e, 'day')))
              .toList(growable: false)
          : const [],
      timePerBook: rawBooks is List
          ? rawBooks
              .map((e) => BookReadingTimeDto.fromJson(_asMap(e, 'book')))
              .toList(growable: false)
          : const [],
    );
  }
}

String _reqString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Missing or invalid "$key"');
}

String _optString(Object? value, {String fallback = ''}) =>
    value is String ? value : fallback;

int _optInt(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

double _optDouble(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0;
  return 0;
}

DateTime _reqDate(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) {
    if (value.length == 10 && !value.contains('T')) {
      return DateTime.parse('${value}T00:00:00.000Z').toUtc();
    }
    return DateTime.parse(value).toUtc();
  }
  throw FormatException('Missing or invalid date "$key"');
}

DateTime? _optDate(Object? value) {
  if (value == null) return null;
  if (value is String && value.isNotEmpty) {
    if (value.length == 10 && !value.contains('T')) {
      return DateTime.parse('${value}T00:00:00.000Z').toUtc();
    }
    return DateTime.parse(value).toUtc();
  }
  throw FormatException('Invalid date: $value');
}

Map<String, dynamic> _asMap(Object? value, String label) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, dynamic val) => MapEntry(key.toString(), val));
  }
  throw FormatException('Expected a JSON object for $label');
}
