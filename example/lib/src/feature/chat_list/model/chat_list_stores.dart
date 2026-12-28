import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatSwipeAction;
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:flutter/foundation.dart' show immutable;

/// What the chat list keeps on the device, loaded (`ChatListSettings`
/// declares each).
@immutable
final class ChatListStores {
  /// The loaded settings.
  const ChatListStores({
    required this.archiveHidden,
    required this.archiveHintShown,
    required this.archiveHelpShown,
    required this.swipeAction,
  });

  /// Whether the user hid the archive row above the list.
  final StoredSetting<bool> archiveHidden;

  /// Whether the first archive's notice was shown on this device.
  final StoredSetting<bool> archiveHintShown;

  /// Whether the archive page's help sheet was shown on this device.
  final StoredSetting<bool> archiveHelpShown;

  /// The user's one swipe action; null in it takes the platform's default.
  final StoredSetting<ChatSwipeAction?> swipeAction;
}
