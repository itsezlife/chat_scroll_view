/// The text a chat's summary carries of the user's rights in it.
///
/// **Seam:** `ChatRightsCodec`.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_rights_codec.dart';
import 'package:content_model/content_model.dart' show EncodedChatRights;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every right is read back as it was written', () {
    for (final (rights, text) in [
      (const ChatRights(), '{}'),
      (const ChatRights.removed(), '{"member":false}'),
      (
        const ChatRights(writes: true, fileSize: 5, editsEveryMessage: true),
        '{"writes":true,"fileSize":5,"editsEveryMessage":true}',
      ),
      (
        ChatRights(
          media: {
            MediaKind.photo: DenialReason.restricted(until: DateTime.utc(2027)),
          },
          stickers: const DenialReason.unlockable('boost'),
        ),
        '{"media":{"photo":{"is":"restricted","until":1798761600000000}},'
            '"stickers":{"is":"unlockable","tag":"boost"}}',
      ),
    ]) {
      expect(ChatRightsCodec.textOf(rights), text);
      expect(ChatRightsCodec.ofText(EncodedChatRights(text)), rights);
    }
  });

  test('equal rights are equal text, whatever order their media came in', () {
    const file = DenialReason.everyone();
    const photo = DenialReason.restricted();
    expect(
      ChatRightsCodec.textOf(
        const ChatRights(media: {MediaKind.file: file, MediaKind.photo: photo}),
      ),
      ChatRightsCodec.textOf(
        const ChatRights(media: {MediaKind.photo: photo, MediaKind.file: file}),
      ),
    );
  });

  test('text that says no rights throws a FormatException', () {
    for (final text in ['', 'no', '[]', '3', 'null']) {
      expect(
        () => ChatRightsCodec.ofText(EncodedChatRights(text)),
        throwsFormatException,
        reason: text,
      );
    }
  });
}
