/// What a server's rights of a chat come to for the user, over the app's own
/// inputs: the chat's kind, the clock and the longest message.
///
/// **Seam:** `ChatRights.resolve`.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 26, 12);
  final tomorrow = DateTime.utc(2026, 12, 27, 12);
  ChatCapabilities resolve(
    ChatRights rights, {
    ChatDeliveryKind kind = ChatDeliveryKind.group,
    DateTime? at,
  }) => rights.resolve(at ?? now, kind: kind, messageLength: 100);

  test('rights that deny nothing allow everything, a message as long as the '
      'app lets it be', () {
    expect(
      resolve(const ChatRights()),
      const ChatCapabilities(limits: ChatLimits(messageLength: 100)),
    );
  });

  test("each denial is the server's, for its reason", () {
    final value = resolve(
      ChatRights(
        media: {
          MediaKind.photo: DenialReason.restricted(until: tomorrow),
          MediaKind.file: const DenialReason.everyone(),
        },
        stickers: const DenialReason.unlockable('boost'),
        slowMode: const Duration(seconds: 30),
        fileSize: 5,
        editsEveryMessage: true,
      ),
    );

    expect(value.writeAccess, const WriteAccess.canWrite());
    expect(value.sending.text, const Capability.allowed());
    expect(value.sending.media.allowed.kinds.toSet(), {
      MediaKind.video,
      MediaKind.animation,
      MediaKind.audio,
      MediaKind.voice,
      MediaKind.roundVideo,
    });
    expect(
      value.sending.media.reasonFor(MediaKind.photo),
      DenialReason.restricted(until: tomorrow.toLocal()),
    );
    expect(
      value.sending.media.reasonFor(MediaKind.file),
      const DenialReason.everyone(),
    );
    expect(
      value.sending.stickers,
      const Capability.denied(DenialReason.unlockable('boost')),
    );
    expect(
      value.slowMode,
      const SlowMode.active(interval: Duration(seconds: 30)),
    );
    expect(value.limits, const ChatLimits(messageLength: 100, fileSize: 5));
    expect(value.editing, EditingCapabilities.unrestricted);
    expect(value.brokenRules, isEmpty);
  });

  test('a restriction whose date has come denies nothing', () {
    final value = resolve(
      ChatRights(
        media: {MediaKind.photo: DenialReason.restricted(until: tomorrow)},
        stickers: DenialReason.restricted(until: tomorrow),
      ),
      at: tomorrow,
    );

    expect(value.sending, const SendingCapabilities());
    expect(value.brokenRules, isEmpty);
  });

  test('where the server does not say who writes, a channel is read and the '
      'others are written in; where it does, the kind says nothing', () {
    for (final (writes, writable) in [
      (null, {...ChatDeliveryKind.values}..remove(ChatDeliveryKind.channel)),
      (true, {...ChatDeliveryKind.values}),
      (false, <ChatDeliveryKind>{}),
    ]) {
      expect(
        {
          for (final kind in ChatDeliveryKind.values)
            if (resolve(
              ChatRights(writes: writes),
              kind: kind,
            ).writeAccess.canWrite)
              kind,
        },
        writable,
        reason: '$writes',
      );
    }
  });
}
