// UUID helpers for local annotations.
//
// The Jellyfin plugin contract requires client-generated UUIDs (RFC 4122 v4).
// Older JellyBris builds generated "ann-..." identifiers; these helpers create
// valid UUIDs and let the sync queue migrate any legacy pending IDs before
// uploading them.

import 'dart:math';

final RegExp _uuidPattern = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

bool isValidAnnotationUuid(String value) {
  final trimmed = value.trim();
  if (!_uuidPattern.hasMatch(trimmed)) return false;
  return trimmed.toLowerCase() != '00000000-0000-0000-0000-000000000000';
}

String newAnnotationId({Random? random}) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int value) => value.toRadixString(16).padLeft(2, '0');
  final raw = bytes.map(hex).join();
  return '${raw.substring(0, 8)}-${raw.substring(8, 12)}-'
      '${raw.substring(12, 16)}-${raw.substring(16, 20)}-${raw.substring(20)}';
}
