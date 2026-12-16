// Jellyfin item identifiers travel in two shapes: the library API usually
// exposes 32 hexadecimal characters (`674cc42d7d8c239714ccf21ef82cf83b`),
// while the Jellybris plugin normalizes every itemId to a canonical lowercase
// GUID with dashes (`674cc42d-7d8c-2397-14cc-f21ef82cf83b`). Local-first stores
// must use one canonical shape, otherwise the same book gets duplicate rows
// and pending counters never reach zero.

/// Returns the canonical lowercase dashed GUID form of [itemId] when it is a
/// valid 128-bit identifier. Any other value (for example the fake ids used
/// in tests) is returned trimmed and unchanged.
String canonicalItemId(String itemId) {
  final trimmed = itemId.trim();
  final compact = trimmed.replaceAll('-', '');
  if (compact.length != 32 || !RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(compact)) {
    return trimmed;
  }
  final lower = compact.toLowerCase();
  return '${lower.substring(0, 8)}-${lower.substring(8, 12)}-'
      '${lower.substring(12, 16)}-${lower.substring(16, 20)}-'
      '${lower.substring(20)}';
}

/// Whether two identifiers refer to the same item regardless of dash/case
/// formatting.
bool sameItemId(String a, String b) => canonicalItemId(a) == canonicalItemId(b);

/// Compact 32-hex form used by Jellyfin library payloads and `Entry.id`.
String compactItemId(String itemId) {
  final canonical = canonicalItemId(itemId);
  if (canonical.length == 36 && canonical.contains('-')) {
    return canonical.replaceAll('-', '');
  }
  return canonical;
}
