import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/screens/offlineBookReader.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget home) => MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
  });

  testWidgets(
      'offline reader cancels connectivity listener and notifies once online',
      (tester) async {
    final controller = StreamController<List<ConnectivityResult>>.broadcast();
    var onlineCalled = 0;

    await tester.pumpWidget(_app(OfflineBookReader(
      prefs: prefs,
      onOnline: () => onlineCalled++,
      contentLoader: () async => (<Entry>[], <Folder>[]),
      connectivityStream: controller.stream,
    )));
    await tester.pumpAndSettle();

    expect(find.text("I'm sorry but you havent downloaded any content yet."),
        findsOneWidget);
    expect(controller.hasListener, isTrue);

    controller.add(const [ConnectivityResult.wifi]);
    await tester.pump();
    expect(onlineCalled, 1);

    // Disposing the screen cancels the subscription (no leaked listener).
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(controller.hasListener, isFalse);
    expect(tester.takeException(), isNull);
    await controller.close();
  });

  testWidgets('refresh reloads content while preserving the screen state',
      (tester) async {
    final controller = StreamController<List<ConnectivityResult>>.broadcast();
    var loads = 0;
    await tester.pumpWidget(_app(OfflineBookReader(
      prefs: prefs,
      connectivityStream: controller.stream,
      connectivityChecker: () async => false,
      contentLoader: () async {
        loads++;
        return (<Entry>[], <Folder>[]);
      },
    )));
    await tester.pumpAndSettle();
    expect(loads, 1);
    final stateBefore = tester.state(find.byType(OfflineBookReader));

    await tester.tap(find.byKey(const Key('offlineRefreshButton')));
    await tester.pumpAndSettle();

    expect(loads, 2);
    expect(find.byType(OfflineBookReader), findsOneWidget);
    final stateAfter = tester.state(find.byType(OfflineBookReader));
    expect(identical(stateBefore, stateAfter), isTrue);
    expect(find.text("I'm sorry but you havent downloaded any content yet."),
        findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
  });

  testWidgets('refresh while online invokes the online transition callback',
      (tester) async {
    final controller = StreamController<List<ConnectivityResult>>.broadcast();
    var onlineCalled = 0;
    await tester.pumpWidget(_app(OfflineBookReader(
      prefs: prefs,
      onOnline: () => onlineCalled++,
      connectivityStream: controller.stream,
      connectivityChecker: () async => true,
      contentLoader: () async => (<Entry>[], <Folder>[]),
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('offlineRefreshButton')));
    await tester.pumpAndSettle();

    expect(onlineCalled, 1);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
  });
}
