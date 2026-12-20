import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/widgets/annotation_editor_dialog.dart';
import 'package:jellybris/l10n/app_localizations.dart';

void main() {
  Future<AnnotationDraft?> openDialog(
    WidgetTester tester, {
    required String title,
    int initialColor = 0xFFFFEB3B,
    String initialNote = '',
    bool showColors = true,
    bool requireNote = false,
    String previewText = '',
  }) async {
    AnnotationDraft? result;
    var opened = false;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                opened = true;
                result = await showAnnotationEditorDialog(
                  context,
                  title: title,
                  initialColor: initialColor,
                  initialNote: initialNote,
                  showColors: showColors,
                  requireNote: requireNote,
                  previewText: previewText,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    return result;
  }

  testWidgets('creates a highlight with the selected color and note',
      (tester) async {
    await openDialog(
      tester,
      title: 'Nueva anotación',
      previewText: 'texto seleccionado',
    );

    expect(find.text('Nueva anotación'), findsOneWidget);
    expect(find.textContaining('texto seleccionado'), findsOneWidget);

    final green = kAnnotationColors[1];
    await tester.tap(find.byKey(Key('annotationColor-$green')));
    await tester.pump();
    await tester.enterText(
        find.byKey(const Key('annotationNoteField')), 'mi nota');
    await tester.tap(find.byKey(const Key('annotationSaveButton')));
    await tester.pumpAndSettle();

    // The dialog is closed after saving.
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('note can be required before saving', (tester) async {
    await openDialog(
      tester,
      title: 'Nueva nota',
      showColors: false,
      requireNote: true,
    );
    expect(find.text('Color'), findsNothing);

    final saveFinder = find.byKey(const Key('annotationSaveButton'));
    var button = tester.widget<FilledButton>(saveFinder);
    expect(button.onPressed, isNull);

    await tester.enterText(
        find.byKey(const Key('annotationNoteField')), 'contenido');
    await tester.pump();
    button = tester.widget<FilledButton>(saveFinder);
    expect(button.onPressed, isNotNull);

    await tester.tap(saveFinder);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('editing pre-fills the note and color and returns the draft',
      (tester) async {
    AnnotationDraft? captured;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                captured = await showAnnotationEditorDialog(
                  context,
                  title: 'Editar anotación',
                  initialColor: kAnnotationColors[2],
                  initialNote: 'nota original',
                  previewText: 'fragmento',
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(
        find.byKey(const Key('annotationNoteField')));
    expect(field.controller!.text, 'nota original');

    await tester.enterText(
        find.byKey(const Key('annotationNoteField')), 'nota editada');
    await tester.tap(find.byKey(const Key('annotationSaveButton')));
    await tester.pumpAndSettle();

    expect(captured, isNotNull);
    expect(captured!.note, 'nota editada');
    expect(captured!.color, kAnnotationColors[2]);
  });

  testWidgets('editor dialog has a wide, comfortable multiline note field',
      (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openDialog(
      tester,
      title: 'Nueva anotación',
      previewText: 'Un texto seleccionado de ejemplo',
    );
    expect(find.byKey(const Key('annotationEditorDialog')), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    final dialogSize =
        tester.getSize(find.byKey(const Key('annotationEditorDialog')));
    expect(dialogSize.width, greaterThanOrEqualTo(480));

    final field = tester.widget<TextField>(
      find.byKey(const Key('annotationNoteField')),
    );
    expect(field.minLines, greaterThanOrEqualTo(5));
    expect(field.maxLines, greaterThanOrEqualTo(8));
    expect(field.keyboardType, TextInputType.multiline);
  });

  testWidgets('cancel returns null', (tester) async {
    AnnotationDraft? captured = const AnnotationDraft(color: 0, note: 'old');
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () async {
                captured = await showAnnotationEditorDialog(
                  context,
                  title: 'Nueva anotación',
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(captured, isNull);
  });
}
