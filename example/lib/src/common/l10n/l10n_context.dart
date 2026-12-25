import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:flutter/widgets.dart';

/// The app's texts from a widget's context.
extension L10nContext on BuildContext {
  /// The app's texts in the language around this context, which rebuilds
  /// when it changes.
  AppLocalizations get l10n => AppLocalizations.of(this);
}
