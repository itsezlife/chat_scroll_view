import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/foundation.dart';

/// The text of a chat's [ComposerSession] as its recording touches it.
@immutable
final class ComposerRecordInput implements ChatRecordInput {
  /// The text of the session.
  const ComposerRecordInput(this._session);

  final ComposerSession _session;

  @override
  bool get hasFocus => _session.composer.hasFocus;

  @override
  bool get isKeyboardUp => _session.keyboardUp;

  @override
  bool get dropsText => _session.composer.holdsInput;
  @override
  set dropsText(bool value) => _session.composer.holdsInput = value;

  @override
  void takeFocus({required bool raisesKeyboard}) => raisesKeyboard
      ? _session.composer.requestKeyboard()
      : _session.composer.requestFocus(raisesKeyboard: false);

  @override
  void releaseFocus() => _session.composer.unfocus();

  @override
  void showKeyboard() => _session.composer.requestKeyboard();

  @override
  bool operator ==(Object other) =>
      other is ComposerRecordInput && identical(other._session, _session);

  @override
  int get hashCode => identityHashCode(_session);
}
