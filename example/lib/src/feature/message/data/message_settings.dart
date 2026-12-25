import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatEmojiPolicy$Desktop, ChatMessageThemeData;
import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';

/// How the user wants messages to look, one setting per choice.
abstract final class MessageSettings {
  static const String _namespace = 'chat_settings';

  /// Whether a message of nothing but emoji is shown large and without a
  /// bubble; on until the user turns it off.
  ///
  /// It is only one of the facts the host weighs (`LargeEmojiPolicy`): it
  /// says what the user prefers, not whether a given message qualifies.
  static const SettingDeclaration<bool> largeEmoji = SettingDeclaration(
    namespace: _namespace,
    key: 'large_emoji',
    codec: FlagCodec(on: 'on', off: 'off'),
    fallback: true,
  );

  /// How many regular emoji a message may hold and still be enlarged on
  /// desktop. The other families have no cap and never read it.
  ///
  /// Beyond the largest cap kept, "enlarged" would mean every message.
  static const SettingDeclaration<int> largeEmojiDesktopLimit =
      SettingDeclaration(
        namespace: _namespace,
        key: 'large_emoji_desktop_limit',
        codec: WholeNumberCodec(min: 1, max: 20),
        fallback: ChatEmojiPolicy$Desktop.defaultRegularLimit,
      );

  /// The steps of [largeEmojiDesktopLimit] the settings offer.
  static const List<int> largeEmojiDesktopLimitChoices = [
    1,
    2,
    3,
    5,
    8,
    10,
    20,
  ];

  /// How round a message bubble's corners are, in whole logical pixels: the
  /// message theme's own radius until the user moves it.
  static final SettingDeclaration<int> corners = SettingDeclaration(
    namespace: _namespace,
    key: 'message_corners',
    codec: const WholeNumberCodec(min: minCorners, max: maxCorners),
    fallback: ChatMessageThemeData.fallback.bubbleRadius.round(),
  );

  /// The squarest [corners] offered.
  static const int minCorners = 0;

  /// The roundest [corners] offered.
  static const int maxCorners = 17;
}
