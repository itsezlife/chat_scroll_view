import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/sent_media_finish.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_text_emoji.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/app_editor_skin.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_content_popup.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_content_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_emoji_panel.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_emoji_popup.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/sent_media_skin.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeAlert;
import 'package:flutter/widgets.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:panel_shell/panel_shell.dart' show ContentPicked;

/// The editor's surfaces as this app draws them: in popups over the button
/// that asked on a desktop, in sheets and in the keyboard's place elsewhere.
final class EditorSurfaces$Screen implements EditorSurfaces {
  /// The surfaces over the content of [dependencies].
  const EditorSurfaces$Screen(this.dependencies);

  /// The chat's content and the editor's stores.
  final EditorDependencies dependencies;

  static bool get _isDesktop =>
      switch (EditEnvironment.forPlatform().platform) {
        EditPlatform.macOS || EditPlatform.desktop => true,
        EditPlatform.android || EditPlatform.iOS || EditPlatform.web => false,
      };

  @override
  Future<ContentPicked?> pickContent(
    BuildContext context, {
    required EditContentKind kind,
    Rect? anchor,
  }) => switch (anchor) {
    final anchor? when _isDesktop => EditorContentPopup.show(
      context,
      content: dependencies.panel,
      kind: kind,
      anchor: anchor,
    ),
    _ => EditorContentSheet.show(
      context,
      content: dependencies.panel,
      kind: kind,
    ),
  };

  @override
  EditorTextEmoji textEmoji() => _isDesktop
      ? EditorEmojiPopup(dependencies.panel)
      : EditorEmojiPanel(dependencies.panel);

  @override
  EditorSkin skin(BuildContext context) => AppEditorSkin.of(context);

  @override
  EditorSkin sentSkin(
    BuildContext context, {
    required SentMediaFinish finish,
    required String label,
  }) => SentMediaSkin(skin(context), finish: finish, label: label);

  @override
  Future<bool> confirmDiscard(BuildContext context, EditDiscardReason reason) =>
      AppEditorSkin.confirmDiscard(context, reason);

  @override
  Future<bool> askAnotherPhoto(BuildContext context) async =>
      await ChromeAlert.show(
        context,
        title: context.l10n.editorOpenFailedPhoto,
        confirm: context.l10n.editorPickAnother,
        cancel: context.l10n.editorCancel,
        destructive: false,
      ) ??
      false;

  @override
  Future<void> tell(BuildContext context, String title, [String? message]) =>
      ChromeAlert.open<void>(
        context,
        barrierLabel: context.l10n.editorColourClose,
        builder: (context) => ChromeAlert(
          title: title,
          message: message,
          cancel: context.l10n.editorColourClose,
          onAnswer: (_) => Navigator.of(context).pop(),
        ),
      );
}
