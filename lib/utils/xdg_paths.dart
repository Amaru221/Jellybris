// XDG base directory helpers for Linux (E5-T4).
//
// Mirrors the rules used by path_provider_linux / xdg-user-dirs while staying
// pure and testable with an injected environment:
//   - XDG_DATA_HOME   defaults to $HOME/.local/share
//   - XDG_CONFIG_HOME defaults to $HOME/.config
//   - XDG_CACHE_HOME  defaults to $HOME/.cache
//   - Documents folder comes from ~/.config/user-dirs.dirs (XDG_DOCUMENTS_DIR)
//     and falls back to $HOME/Documents.

import 'package:path/path.dart' as p;

String? _nonEmpty(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String? xdgDataHome(Map<String, String> environment) {
  final explicit = _nonEmpty(environment['XDG_DATA_HOME']);
  if (explicit != null && p.posix.isAbsolute(explicit)) return explicit;
  final home = _nonEmpty(environment['HOME']);
  return home == null ? null : p.posix.join(home, '.local', 'share');
}

String? xdgConfigHome(Map<String, String> environment) {
  final explicit = _nonEmpty(environment['XDG_CONFIG_HOME']);
  if (explicit != null && p.posix.isAbsolute(explicit)) return explicit;
  final home = _nonEmpty(environment['HOME']);
  return home == null ? null : p.posix.join(home, '.config');
}

String? xdgCacheHome(Map<String, String> environment) {
  final explicit = _nonEmpty(environment['XDG_CACHE_HOME']);
  if (explicit != null && p.posix.isAbsolute(explicit)) return explicit;
  final home = _nonEmpty(environment['HOME']);
  return home == null ? null : p.posix.join(home, '.cache');
}

/// Parses `XDG_DOCUMENTS_DIR` from the contents of `user-dirs.dirs`.
/// Supports quoted/unquoted values and the `$HOME` prefix.
String? parseUserDirsDocuments(String content, {String? home}) {
  final pattern = RegExp(r'^\s*XDG_DOCUMENTS_DIR\s*=\s*(.+?)\s*$');
  for (final rawLine in content.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final match = pattern.firstMatch(line);
    if (match == null) continue;
    var value = match.group(1)!.trim();
    if (value.length >= 2 &&
        ((value.startsWith('"') && value.endsWith('"')) ||
            (value.startsWith("'") && value.endsWith("'")))) {
      value = value.substring(1, value.length - 1);
    }
    if (home != null) {
      value = value.replaceAll(r'$HOME', home);
    }
    value = value.replaceAll(r'\"', '"').trim();
    if (value.isEmpty || !p.posix.isAbsolute(value)) return null;
    return value;
  }
  return null;
}

/// Resolves the user's Documents directory on Linux using XDG conventions.
String? xdgDocumentsDirectory({
  required Map<String, String> environment,
  String? userDirsContent,
}) {
  final home = _nonEmpty(environment['HOME']);
  if (userDirsContent != null) {
    final fromFile = parseUserDirsDocuments(userDirsContent, home: home);
    if (fromFile != null) return fromFile;
  }
  final explicit = _nonEmpty(environment['XDG_DOCUMENTS_DIR']);
  if (explicit != null && p.posix.isAbsolute(explicit)) return explicit;
  return home == null ? null : p.posix.join(home, 'Documents');
}
