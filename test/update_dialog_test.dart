import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/providers/updateProvider.dart';
import 'package:jellybris/services/update_installer.dart';
import 'package:jellybris/services/update_service.dart';
import 'package:jellybris/widgets/updateDialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DialogFakeInstaller extends UpdateInstaller {
  _DialogFakeInstaller(super.service);

  int installCalls = 0;

  @override
  bool canAutoInstall(AppRelease release) => true;

  @override
  ReleaseAsset? assetFor(AppRelease release) => release.assets.isEmpty
      ? null
      : const ReleaseAsset(
          name: 'Jellybris-Windows-x64.zip',
          downloadUrl: 'https://example.com/win.zip',
        );

  @override
  Future<UpdateInstallResult> install(
    AppRelease release, {
    void Function(int received, int total)? onProgress,
    void Function(String stage)? onStage,
  }) async {
    installCalls++;
    onStage?.call('Downloading Jellybris-Windows-x64.zip…');
    onProgress?.call(50, 100);
    await Future<void>.delayed(Duration.zero);
    onProgress?.call(100, 100);
    return UpdateInstallResult.started;
  }

  @override
  Future<void> openReleasePage(AppRelease release) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late HttpServer server;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response.headers.contentType = ContentType.json;
      if (request.uri.path == '/repos/Amaru221/Jellybris/releases/latest') {
        request.response.write(jsonEncode({
          'tag_name': 'v2.1.0',
          'name': 'Jellybris v2.1.0',
          'body': '## What is new\n- Faster EPUB reader\n- Bug fixes',
          'html_url':
              'https://github.com/Amaru221/Jellybris/releases/tag/v2.1.0',
          'published_at': '2026-12-15T12:00:00Z',
          'prerelease': false,
          'assets': [
            {
              'name': 'Jellybris-Windows-x64.zip',
              'browser_download_url': 'https://example.com/win.zip',
              'size': 100,
            },
          ],
        }));
      } else {
        request.response.statusCode = 404;
        request.response.write('{"message":"Not Found"}');
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  Widget appFor(UpdateChangeNotifier controller) {
    return MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showUpdateAvailableDialog(
                context,
                controller,
                atStartup: true,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('update dialog shows version, notes and installs on demand',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = UpdateService(apiBaseUrl: 'http://127.0.0.1:${server.port}');
    final installer = _DialogFakeInstaller(service);
    final controller = UpdateChangeNotifier(
      service: service,
      installer: installer,
      prefs: prefs,
      currentVersionOverride: '2.0.0',
    );
    final available =
        await tester.runAsync(() => controller.check(manual: true));
    expect(available, isTrue);

    await tester.pumpWidget(appFor(controller));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('New version available'), findsOneWidget);
    expect(
        find.text(
            'Jellybris v2.1.0 is available. You have v2.0.0.'),
        findsOneWidget);
    expect(find.textContaining('Faster EPUB reader'), findsOneWidget);
    expect(find.text('Skip this version'), findsOneWidget);
    expect(find.text('Update now'), findsOneWidget);

    await tester.tap(find.text('Update now'));
    await tester.pumpAndSettle();

    expect(installer.installCalls, 1);
    expect(find.textContaining('Android installer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('skip this version closes the dialog and persists the version',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final service = UpdateService(apiBaseUrl: 'http://127.0.0.1:${server.port}');
    final controller = UpdateChangeNotifier(
      service: service,
      installer: _DialogFakeInstaller(service),
      prefs: prefs,
      currentVersionOverride: '2.0.0',
    );
    await tester.runAsync(() => controller.check(manual: true));

    await tester.pumpWidget(appFor(controller));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Skip this version'));
    await tester.pumpAndSettle();

    expect(find.text('New version available'), findsNothing);
    expect(controller.skippedVersion, '2.1.0');
    expect(controller.shouldPromptOnStartup(), isFalse);
    expect(tester.takeException(), isNull);
  });
}
