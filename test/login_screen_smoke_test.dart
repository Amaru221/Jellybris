import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/screens/loginScreen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Login screen renders Jellybris branding and login controls',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('es'),
      home: const LoginScreen(),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Jellybris'), findsWidgets);
    expect(find.byKey(const Key('urlField')), findsOneWidget);
    expect(find.byKey(const Key('usernameField')), findsOneWidget);
    expect(find.byKey(const Key('passwordField')), findsOneWidget);
    expect(find.byKey(const Key('connectButton')), findsOneWidget);
    expect(find.byKey(const Key('offlineButton')), findsOneWidget);
    expect(find.textContaining('Jellyfin'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
