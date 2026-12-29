import 'package:flutter/widgets.dart';
import 'package:vegan_app/services/language_service.dart';

import 'generated/app_localizations.dart';

export 'generated/app_localizations.dart';

/// The app's texts, in its current language, outside of widgets (services,
/// notifications, models). In a widget: `context.l10n`.
AppLocalizations get l10n => lookupAppLocalizations(LanguageService.current);

extension AppTexts on BuildContext {
  /// The app's texts. Rebuilds the widget when the language changes, which
  /// the global [l10n] doesn't.
  AppLocalizations get l10n =>
      Localizations.of<AppLocalizations>(this, AppLocalizations) ??
      lookupAppLocalizations(LanguageService.current);
}
