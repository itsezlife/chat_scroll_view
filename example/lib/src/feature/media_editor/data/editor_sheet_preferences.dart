import 'package:content_model/content_model.dart';
import 'package:listen/listen.dart';

/// The app's preferences with the page shown left out: the content sheet of
/// the media editor opens on what was asked for, and the chat's panel stays
/// on its own page.
final class EditorSheetPreferences implements PreferenceStore {
  /// The preferences of the sheet over the app's.
  EditorSheetPreferences(this._app);

  final PreferenceStore _app;

  @override
  String? selectedPageId;

  @override
  Future<void> setSelectedPageId(String? id) async => selectedPageId = id;

  @override
  Listenable get changes => _app.changes;

  @override
  ContentKey$Unicode? preferredVariant(ContentKey$Unicode base) =>
      _app.preferredVariant(base);

  @override
  Future<void> setPreferredVariant(
    ContentKey$Unicode base,
    ContentKey$Unicode? variant,
  ) => _app.setPreferredVariant(base, variant);

  @override
  EmojiModifiers? get defaultVariant => _app.defaultVariant;

  @override
  Future<void> setDefaultVariant(EmojiModifiers modifiers) =>
      _app.setDefaultVariant(modifiers);

  @override
  bool get dockPreferred => _app.dockPreferred;

  @override
  Future<void> setDockPreferred({required bool preferred}) =>
      _app.setDockPreferred(preferred: preferred);

  // The app's to dispose.
  @override
  void dispose() {}
}
