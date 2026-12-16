import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/utils/xdg_paths.dart';

void main() {
  group('XDG base directories', () {
    test('honors absolute XDG_* overrides', () {
      const env = {
        'HOME': '/home/ana',
        'XDG_DATA_HOME': '/srv/data',
        'XDG_CONFIG_HOME': '/srv/config',
        'XDG_CACHE_HOME': '/srv/cache',
      };
      expect(xdgDataHome(env), '/srv/data');
      expect(xdgConfigHome(env), '/srv/config');
      expect(xdgCacheHome(env), '/srv/cache');
    });

    test('falls back to \$HOME defaults when XDG variables are missing', () {
      const env = {'HOME': '/home/ana'};
      expect(xdgDataHome(env), '/home/ana/.local/share');
      expect(xdgConfigHome(env), '/home/ana/.config');
      expect(xdgCacheHome(env), '/home/ana/.cache');
    });

    test('ignores relative XDG values and handles a missing HOME', () {
      const relative = {'HOME': '/home/ana', 'XDG_DATA_HOME': 'relative/data'};
      expect(xdgDataHome(relative), '/home/ana/.local/share');
      expect(xdgDataHome(const {}), isNull);
      expect(xdgConfigHome(const {}), isNull);
      expect(xdgCacheHome(const {}), isNull);
    });
  });

  group('XDG Documents directory', () {
    test('parses user-dirs.dirs with \$HOME expansion and quotes', () {
      const content = '''
# Written by xdg-user-dirs-update
XDG_DESKTOP_DIR="\$HOME/Escritorio"
XDG_DOCUMENTS_DIR="\$HOME/Documentos"
XDG_DOWNLOAD_DIR="\$HOME/Descargas"
''';
      expect(
        parseUserDirsDocuments(content, home: '/home/ana'),
        '/home/ana/Documentos',
      );
    });

    test('supports unquoted absolute paths and ignores comments', () {
      const content = '''
# XDG_DOCUMENTS_DIR="\$HOME/Ignored"
XDG_DOCUMENTS_DIR=/data/docs
''';
      expect(
        parseUserDirsDocuments(content, home: '/home/ana'),
        '/data/docs',
      );
    });

    test('rejects missing, relative or empty values', () {
      expect(parseUserDirsDocuments('XDG_DESKTOP_DIR="\$HOME/Desktop"',
          home: '/home/ana'), isNull);
      expect(parseUserDirsDocuments('XDG_DOCUMENTS_DIR=relative/path',
          home: '/home/ana'), isNull);
      expect(parseUserDirsDocuments('XDG_DOCUMENTS_DIR=""',
          home: '/home/ana'), isNull);
    });

    test('prefers user-dirs.dirs, then XDG_DOCUMENTS_DIR, then ~/Documents',
        () {
      const env = {
        'HOME': '/home/ana',
        'XDG_DOCUMENTS_DIR': '/data/from-env',
      };
      expect(
        xdgDocumentsDirectory(
          environment: env,
          userDirsContent: 'XDG_DOCUMENTS_DIR="\$HOME/Documentos"',
        ),
        '/home/ana/Documentos',
      );
      expect(
        xdgDocumentsDirectory(environment: env),
        '/data/from-env',
      );
      expect(
        xdgDocumentsDirectory(environment: const {'HOME': '/home/ana'}),
        '/home/ana/Documents',
      );
      expect(xdgDocumentsDirectory(environment: const {}), isNull);
    });
  });
}
