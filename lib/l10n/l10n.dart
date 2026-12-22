import 'package:flutter/widgets.dart';
import 'package:jellybris/l10n/app_localizations.dart';

export 'package:jellybris/l10n/app_localizations.dart';

extension L10nBuildContext on BuildContext {
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ?? lookupAppLocalizations(const Locale('en'));
}
