import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_rights.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';

/// What the user may do in a group of the in-process server with a kind of
/// its rights.
abstract final class SeedCapabilities {
  /// Those of [rights] at [now], a dated ban ending a day after it.
  static ChatCapabilities of(
    ChatServerRights rights,
    DateTime now, {
    int messageLength = AppConfig.defaultMessageLengthMax,
  }) =>
      ChatServerRights.of(
        rights,
        bannedUntil: now.add(const Duration(days: 1)),
      ).resolve(
        now,
        kind: ChatDeliveryKind.group,
        messageLength: messageLength,
        slowMode: rights.waitOn(const ChatServerTerms()),
      );
}
