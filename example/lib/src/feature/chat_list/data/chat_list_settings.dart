import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatSwipeAction;
import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';

/// What the chat list keeps on the device, one choice for every account on
/// it.
abstract final class ChatListSettings {
  static const String _namespace = 'chat_list_settings';

  static const FlagCodec _shown = FlagCodec(on: 'shown', off: 'notShown');

  /// The user's one swipe action ("Swipe left in chat list").
  ///
  /// Null until the user picks one: the list then takes its platform's
  /// default (`ChatListSwipePolicy.defaultAction`), which follows whether
  /// the account has folders.
  static const SettingDeclaration<ChatSwipeAction?> swipeAction =
      SettingDeclaration(
        namespace: _namespace,
        key: 'swipe_action',
        codec: EnumNameCodec(ChatSwipeAction.values),
        fallback: null,
      );

  /// Whether the user hid the archive row above the list; pinned until
  /// then.
  static const SettingDeclaration<bool> archiveHidden = SettingDeclaration(
    namespace: _namespace,
    key: 'archive_hidden',
    codec: FlagCodec(on: 'hidden', off: 'pinned'),
    fallback: false,
  );

  /// Whether the first archive's notice was shown: the first chats the user
  /// archives get a notice without Undo that says how the archive row
  /// hides, every later archive gets the Undo.
  static const SettingDeclaration<bool> archiveHintShown = SettingDeclaration(
    namespace: _namespace,
    key: 'archive_hint_shown',
    codec: _shown,
    fallback: false,
  );

  /// Whether the archive's help sheet was shown: it opens with the archive
  /// page the first time the archive is not empty.
  static const SettingDeclaration<bool> archiveHelpShown = SettingDeclaration(
    namespace: _namespace,
    key: 'archive_help_shown',
    codec: _shown,
    fallback: false,
  );
}
