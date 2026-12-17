// DTOs for the Jellybris plugin favorites sync API (/Jellybris/Favorites).

class FavoriteDto {
  final String userId;
  final String itemId;
  final bool isFavorite;
  final String deviceId;
  final DateTime updatedAt;
  final DateTime serverUpdatedAt;
  final int revision;

  const FavoriteDto({
    this.userId = '',
    required this.itemId,
    required this.isFavorite,
    this.deviceId = '',
    required this.updatedAt,
    DateTime? serverUpdatedAt,
    this.revision = 0,
  }) : serverUpdatedAt = serverUpdatedAt ?? updatedAt;

  factory FavoriteDto.fromJson(Map<String, dynamic> json) {
    final updatedAt = _favReqDate(json, 'updatedAt');
    return FavoriteDto(
      userId: _favOptString(json['userId']),
      itemId: _favReqString(json, 'itemId'),
      isFavorite: json['isFavorite'] == true,
      deviceId: _favOptString(json['deviceId']),
      updatedAt: updatedAt,
      serverUpdatedAt: _favOptDate(json['serverUpdatedAt']) ?? updatedAt,
      revision: _favOptInt(json['revision']),
    );
  }

  Map<String, dynamic> toRequestJson() => <String, dynamic>{
        'isFavorite': isFavorite,
        'deviceId': deviceId,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toBatchEntryJson() => <String, dynamic>{
        'itemId': itemId,
        ...toRequestJson(),
      };

  FavoriteDto copyWith({
    String? userId,
    String? itemId,
    bool? isFavorite,
    String? deviceId,
    DateTime? updatedAt,
    DateTime? serverUpdatedAt,
    int? revision,
  }) {
    return FavoriteDto(
      userId: userId ?? this.userId,
      itemId: itemId ?? this.itemId,
      isFavorite: isFavorite ?? this.isFavorite,
      deviceId: deviceId ?? this.deviceId,
      updatedAt: updatedAt ?? this.updatedAt,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      revision: revision ?? this.revision,
    );
  }
}

class FavoriteWriteResult {
  final FavoriteDto favorite;
  final bool conflict;

  const FavoriteWriteResult({
    required this.favorite,
    required this.conflict,
  });
}

class FavoriteBatchResult {
  final String itemId;
  final bool conflict;
  final FavoriteDto favorite;

  const FavoriteBatchResult({
    required this.itemId,
    required this.conflict,
    required this.favorite,
  });

  factory FavoriteBatchResult.fromJson(Map<String, dynamic> json) {
    return FavoriteBatchResult(
      itemId: _favReqString(json, 'itemId'),
      conflict: json['conflict'] == true,
      favorite: FavoriteDto.fromJson(_favAsMap(json['favorite'], 'favorite')),
    );
  }
}

class FavoriteBatchResponse {
  final int applied;
  final int conflicts;
  final List<FavoriteBatchResult> results;

  const FavoriteBatchResponse({
    this.applied = 0,
    this.conflicts = 0,
    this.results = const [],
  });

  factory FavoriteBatchResponse.fromJson(Map<String, dynamic> json) {
    final rawResults = json['results'];
    return FavoriteBatchResponse(
      applied: _favOptInt(json['applied']),
      conflicts: _favOptInt(json['conflicts']),
      results: rawResults is List
          ? rawResults
              .map((e) =>
                  FavoriteBatchResult.fromJson(_favAsMap(e, 'favoriteResult')))
              .toList(growable: false)
          : const [],
    );
  }
}

class FavoriteListResponse {
  final List<FavoriteDto> items;

  const FavoriteListResponse({this.items = const []});

  factory FavoriteListResponse.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return FavoriteListResponse(
      items: rawItems is List
          ? rawItems
              .map((e) => FavoriteDto.fromJson(_favAsMap(e, 'favorite')))
              .toList(growable: false)
          : const [],
    );
  }
}

String _favReqString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) return value;
  throw FormatException('Missing or invalid "$key"');
}

String _favOptString(Object? value, {String fallback = ''}) =>
    value is String ? value : fallback;

int _favOptInt(Object? value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

DateTime _favReqDate(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is String && value.isNotEmpty) {
    return DateTime.parse(value).toUtc();
  }
  throw FormatException('Missing or invalid date "$key"');
}

DateTime? _favOptDate(Object? value) {
  if (value == null) return null;
  if (value is String && value.isNotEmpty) {
    return DateTime.parse(value).toUtc();
  }
  throw FormatException('Invalid date: $value');
}

Map<String, dynamic> _favAsMap(Object? value, String label) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, dynamic val) => MapEntry(key.toString(), val));
  }
  throw FormatException('Expected a JSON object for $label');
}
