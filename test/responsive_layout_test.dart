import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/book_annotation.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/providers/languageProvider.dart';
import 'package:jellybris/providers/themeProvider.dart';
import 'package:jellybris/providers/updateProvider.dart';
import 'package:jellybris/screens/homeScreen.dart';
import 'package:jellybris/screens/MainScreens/continueReadingScreen.dart';
import 'package:jellybris/screens/MainScreens/downloadsScreen.dart';
import 'package:jellybris/screens/MainScreens/settingsScreen.dart';
import 'package:jellybris/screens/loginScreen.dart';
import 'package:jellybris/services/update_installer.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:jellybris/widgets/annotations_panel.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_bootstrap.dart';

const _breakpoints = <double>[360, 768, 1280, 1920];

Future<void> _setViewSize(WidgetTester tester, double width,
    [double height = 800]) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _pumpFrames(WidgetTester tester, [int count = 6]) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Widget _localizedApp(Widget home, {double textScale = 1.0}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('es'),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: home,
  );
}

BookAnnotation _annotation(String id, {int page = 1}) {
  final now = DateTime.utc(2026, 12, 16, 10);
  return BookAnnotation(
    id: id,
    itemId: 'item-1',
    userId: 'user-1',
    kind: AnnotationKind.highlight,
    format: 'pdf',
    page: page,
    selectedText: 'Texto de muestra',
    note: 'Nota de muestra',
    color: 0xFFFFEB3B,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('E3-T4 LoginScreen at 360/768/1280/1920', () {
    for (final width in _breakpoints) {
      testWidgets('renders without overflow at ${width.toInt()} px',
          (tester) async {
        await _setViewSize(tester, width);
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(
          _localizedApp(const LoginScreen()),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('urlField')), findsOneWidget);
        expect(find.byKey(const Key('usernameField')), findsOneWidget);
        expect(find.byKey(const Key('passwordField')), findsOneWidget);
        expect(find.byKey(const Key('connectButton')), findsOneWidget);
        expect(find.byKey(const Key('offlineButton')), findsOneWidget);
      });
    }

    testWidgets('renders at 360 px with 1.3x text scale', (tester) async {
      await _setViewSize(tester, 360);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        _localizedApp(const LoginScreen(), textScale: 1.3),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('connectButton')), findsOneWidget);
    });
  });

  group('E3-T4 HomeScreen navigation', () {
    late Directory tempDir;
    late Isar isar;

    setUpAll(() async {
      await ensureIsarNativeLibrary();
      PackageInfo.setMockInitialValues(
        appName: 'Jellybris',
        packageName: 'com.amaru221.jellybris',
        version: '2.2.0',
        buildNumber: '3',
        buildSignature: '',
      );
      tempDir = await Directory.systemTemp.createTemp('jb_responsive_test');
      isar = await Isar.open(
        [EntrySchema, FolderSchema],
        directory: tempDir.path,
      );
      await isar.writeTxn(() async {
        await isar.folders.put(Folder(
          id: 'folder-1',
          name: 'Coleccion',
          image: '',
          bookIds: ['book-1'],
        ));
        await isar.entrys.put(Entry(
          id: 'book-1',
          title: 'Libro de prueba',
          description: 'Descripcion',
          imagePath: '',
          releaseDate: '2024-01-01',
          downloaded: true,
          path: 'book.epub',
          url: 'http://127.0.0.1:8096',
          tags: const [],
          rating: 8,
          progress: 10,
          pageNum: 1,
          type: EntryType.book,
          folderPath: tempDir.path,
          filePath: '${tempDir.path}/book.epub',
        ));
      });
    });

    tearDownAll(() {
      // Do not await Isar.close(): pending screen futures keep the database
      // handle alive until the test process exits.
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    Future<Widget> homeApp(bool desktop) async {
      final prefs = await SharedPreferences.getInstance();
      return MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (context) => LocaleChangeNotifier(context, prefs),
          ),
          ChangeNotifierProvider(
            create: (context) => ThemeChangeNotifier(context, prefs),
          ),
          ChangeNotifierProvider(
            create: (context) {
              final service = UpdateService();
              return UpdateChangeNotifier(
                service: service,
                installer: UpdateInstaller(service),
                prefs: prefs,
                currentVersionOverride: '2.2.0',
              );
            },
          ),
        ],
        child: _localizedApp(HomeScreen(desktopOverride: desktop)),
      );
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({
        'useSentry': true,
        'libraryPath': tempDir.path,
      });
    });

    for (final width in [360.0, 768.0]) {
      testWidgets('mobile shell navigates all tabs at ${width.toInt()} px',
          (tester) async {
        await _setViewSize(tester, width);
        await tester.pumpWidget(await homeApp(false));
        await _pumpFrames(tester);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.download).last);
        await _pumpFrames(tester, 4);
        expect(tester.takeException(), isNull);
        expect(find.byType(DownloadsScreen), findsOneWidget);

        await tester.tap(find.byIcon(Icons.book).last);
        await _pumpFrames(tester, 4);
        expect(tester.takeException(), isNull);
        expect(find.byType(ContinueReadingScreen), findsOneWidget);

        await tester.tap(find.byIcon(Icons.settings).last);
        await _pumpFrames(tester, 4);
        expect(tester.takeException(), isNull);
        expect(find.byType(SettingsScreen), findsOneWidget);
      });
    }

    testWidgets('mobile content stays above the bottom navigation bar',
        (tester) async {
      await _setViewSize(tester, 360);
      await tester.pumpWidget(await homeApp(false));
      await _pumpFrames(tester);
      expect(tester.takeException(), isNull);

      final outerScaffold =
          tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(outerScaffold.extendBody, isFalse);

      await tester.tap(find.byIcon(Icons.settings).last);
      await _pumpFrames(tester, 4);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await _pumpFrames(tester, 6);
      expect(tester.takeException(), isNull);

      final navRect =
          tester.getRect(find.byKey(const Key('mobileBottomNavigationBar')));
      final settingsBottom = tester.getRect(find.byType(SettingsScreen)).bottom;
      expect(settingsBottom, lessThanOrEqualTo(navRect.top));
      // Floating nav keeps Home/Settings away from the screen edges.
      expect(navRect.left, greaterThanOrEqualTo(12));
      expect(navRect.right, lessThanOrEqualTo(360 - 12));
      expect(
          tester.getCenter(find.byIcon(Icons.home).last).dx, greaterThan(32));
      expect(tester.getCenter(find.byIcon(Icons.settings).last).dx,
          lessThan(360 - 32));

      // Settings categories keep the screen focused on one kind of task.
      expect(find.byKey(const Key('settingsCategory-account')), findsOneWidget);
      expect(find.byKey(const Key('profilesEntry')), findsOneWidget);
      expect(find.byKey(const Key('studyModeEntry')), findsNothing);
      await tester
          .ensureVisible(find.byKey(const Key('settingsCategory-reading')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('settingsCategory-reading')));
      await _pumpFrames(tester, 3);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('studyModeEntry')), findsOneWidget);
      expect(find.byKey(const Key('profilesEntry')), findsNothing);
      await tester
          .ensureVisible(find.byKey(const Key('settingsCategory-appearance')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('settingsCategory-appearance')));
      await _pumpFrames(tester, 3);
      expect(tester.takeException(), isNull);
      expect(find.byType(DropdownButton<String>), findsWidgets);
    });

    for (final width in [1280.0, 1920.0]) {
      testWidgets('desktop sidebar navigates all tabs at ${width.toInt()} px',
          (tester) async {
        await _setViewSize(tester, width);
        await tester.pumpWidget(await homeApp(true));
        await _pumpFrames(tester);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byIcon(Icons.download_outlined).last);
        await _pumpFrames(tester, 4);
        expect(tester.takeException(), isNull);
        expect(find.byType(DownloadsScreen), findsOneWidget);

        await tester.tap(find.byIcon(Icons.auto_stories_outlined).last);
        await _pumpFrames(tester, 4);
        expect(tester.takeException(), isNull);

        expect(find.byType(ContinueReadingScreen), findsOneWidget);

        await tester.tap(find.byIcon(Icons.settings_outlined).last);
        await _pumpFrames(tester, 4);
        expect(tester.takeException(), isNull);
        expect(find.byType(SettingsScreen), findsOneWidget);
      });
    }
  });

  group('E3-T4 annotations panel in narrow and wide layouts', () {
    for (final width in [360.0, 768.0]) {
      testWidgets('bottom sheet opens, jumps and closes at ${width.toInt()} px',
          (tester) async {
        await _setViewSize(tester, width);
        BookAnnotation? jumped;
        await tester.pumpWidget(_localizedApp(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAnnotationsBottomSheet(
                  context,
                  annotations: [_annotation('a1')],
                  showPage: true,
                  sortByPage: true,
                  onJump: (annotation) => jumped = annotation,
                  onEdit: (_) {},
                  onDelete: (_) {},
                ),
                child: const Text('open notes'),
              ),
            ),
          ),
        ));
        await tester.tap(find.text('open notes'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(AnnotationsPanel), findsOneWidget);
        expect(find.text('Anotaciones (1)'), findsOneWidget);

        await tester.tap(find.byKey(const Key('annotationTile-a1')));
        await tester.pumpAndSettle();
        expect(jumped?.id, 'a1');
        expect(find.byType(AnnotationsPanel), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    for (final width in [1280.0, 1920.0]) {
      testWidgets('340 px side panel fits beside reader at ${width.toInt()} px',
          (tester) async {
        await _setViewSize(tester, width);
        await tester.pumpWidget(_localizedApp(
          Scaffold(
            body: Row(
              children: [
                const Expanded(child: ColoredBox(color: Colors.black12)),
                SizedBox(
                  width: 340,
                  child: AnnotationsPanel(
                    annotations: [_annotation('a1')],
                    showPage: true,
                    sortByPage: true,
                    onJump: (_) {},
                    onEdit: (_) {},
                    onDelete: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(AnnotationsPanel), findsOneWidget);
        expect(find.text('Anotaciones (1)'), findsOneWidget);
      });
    }
  });
}
