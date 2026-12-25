import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';

/// Who sees the user's last seen time and online status.
enum LastSeenPrivacy {
  /// Everyone who shares a chat with the user.
  everybody('everybody'),

  /// Nobody: others see a coarse bucket (recently, within a week, …).
  nobody('nobody');

  const LastSeenPrivacy(this.value);

  /// The wire form.
  final String value;

  /// The user's "Last seen & online" setting.
  static const SettingDeclaration<LastSeenPrivacy> setting = SettingDeclaration(
    namespace: 'presence_settings',
    key: 'last_seen_privacy',
    codec: EnumNameCodec(LastSeenPrivacy.values),
    fallback: LastSeenPrivacy.everybody,
  );
}
