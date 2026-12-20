import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/widgets/shortcuts_help_dialog.dart';
import 'package:jellybris/l10n/app_localizations.dart';

void main() {
  testWidgets('shortcuts help dialog lists keys and actions', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('es'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showKeyboardShortcutsDialog(
                context,
                title: 'Atajos de teclado · EPUB',
                entries: const [
                  ShortcutHelpEntry(keys: '← / →', action: 'Página anterior / siguiente'),
                  ShortcutHelpEntry(keys: 'F11', action: 'Pantalla completa'),
                  ShortcutHelpEntry(keys: 'N', action: 'Añadir nota'),
                ],
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Atajos de teclado · EPUB'), findsOneWidget);
    // '← / →' is rendered as two key chips.
    expect(find.text('←'), findsOneWidget);
    expect(find.text('→'), findsOneWidget);
    expect(find.text('F11'), findsOneWidget);
    expect(find.text('Página anterior / siguiente'), findsOneWidget);
    expect(find.text('Añadir nota'), findsOneWidget);

    await tester.tap(find.text('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Atajos de teclado · EPUB'), findsNothing);
  });
}
