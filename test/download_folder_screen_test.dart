import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/screens/download_folder_screen.dart';
import 'package:path/path.dart' as p;

void main() {
  testWidgets('DownloadFolderScreen browses folders and shows file details',
      (tester) async {
    late Directory root;
    late File audio;
    await tester.runAsync(() async {
      root = await Directory.systemTemp.createTemp('jb_folder_screen');
      final nested = Directory(p.join(root.path, '6532ce99'));
      await nested.create(recursive: true);
      audio = File(p.join(nested.path, 'La Comunidad del Anillo.m4b'));
      await audio.writeAsBytes(List<int>.filled(2048, 0));
      await File(p.join(root.path, '.refs.json')).writeAsString('{}');
    });
    addTearDown(() {
      try {
        if (root.existsSync()) root.deleteSync(recursive: true);
      } catch (_) {}
    });

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('es'),
      home: DownloadFolderScreen(rootPath: root.path),
    ));
    await tester.pump();

    expect(find.text('6532ce99'), findsOneWidget);
    expect(find.text('.refs.json'), findsNothing);
    expect(find.text(root.path), findsOneWidget);

    await tester.tap(find.text('6532ce99'));
    await tester.pump();
    expect(find.text('La Comunidad del Anillo.m4b'), findsOneWidget);
    expect(find.text('2.0 KB'), findsOneWidget);

    await tester.tap(find.text('La Comunidad del Anillo.m4b'));
    await tester.pumpAndSettle();
    expect(find.text(audio.path), findsOneWidget);
  });
}
