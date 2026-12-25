import 'dart:async';
import 'dart:developer' as dev;

import 'package:chat_scroll_view_example/src/common/storage/setting_codecs.dart';
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:flutter/foundation.dart';

/// Who sees the user's last seen time and online status.
enum LastSeenPrivacy {
  /// Everyone who shares a chat with the user.
  everybody('everybody'),

  /// Nobody: others see a coarse bucket (recently, within a week, …).
  nobody('nobody');

  const LastSeenPrivacy(this.value);

  /// The choice told as [value]; an unknown one is [everybody].
  factory LastSeenPrivacy.fromValue(String? value) {
    for (final privacy in values) {
      if (privacy.value == value) return privacy;
    }
    return everybody;
  }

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

/// Tells the server who sees the user's last seen time ([LastSeenPrivacy]):
/// the choice at hand when made, then every change, until [dispose].
///
/// The stored choice ([LastSeenPrivacy.setting]) is the user's, and the
/// server's copy follows it: a publish that fails is tried again at the
/// next start.
final class LastSeenPrivacyPublisher {
  /// Follows the choice of the first argument, telling the second (the
  /// account's presence) each one.
  LastSeenPrivacyPublisher(this._privacy, this._publish) {
    _privacy.addListener(_onChanged);
    _onChanged();
  }

  final ValueListenable<LastSeenPrivacy> _privacy;
  final Future<void> Function(LastSeenPrivacy privacy) _publish;

  void _onChanged() => unawaited(_send(_privacy.value));

  Future<void> _send(LastSeenPrivacy privacy) async {
    try {
      await _publish(privacy);
    } on Object catch (error, stackTrace) {
      dev.log(
        'The last seen privacy did not reach the server',
        name: 'presence',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Stops following the choice.
  void dispose() => _privacy.removeListener(_onChanged);
}
