import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_packs.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/unsent_messages.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;

void main() {
  const chat = ChatId('c1');
  const failed = OutgoingStatus.failed(
    OutgoingFailure.denied(CapabilityAction.sendText),
  );

  late UnsentMessages unsent;
  late int changes;

  setUp(() {
    unsent = UnsentMessages(describe: BundledPacks.describe);
    changes = 0;
    unsent.changes.addListener(() => changes++);
  });

  // The message [id] at [position] as the outbox tells it, one item in it
  // when [kind] is given.
  OutgoingMessage message(
    String id,
    OutgoingStatus status, {
    int position = 1,
    MediaItemKind? kind,
    String? fileName,
  }) => OutgoingMessage(
    chatId: chat,
    clientMessageId: ClientMessageId(id),
    position: position,
    status: status,
    payload: const OutgoingPayloadCodec$Json().encode(
      OutgoingPayload(
        sender: 'Me',
        body: 'body $id',
        sentAt: DateTime.utc(2026),
        items: [
          if (kind != null)
            OutgoingMediaItem(
              mediaKey: MediaKey.remote('key-$id'),
              kind: kind,
              fileName: fileName,
            ),
        ],
      ),
    ),
    items: [
      if (kind != null)
        OutgoingItem(
          id: MediaItemId('$id:0'),
          localKey: ContentKey.document('local-$id'),
        ),
    ],
  );

  test("a chat's top is its newest unsent message, and a failed one gives "
      'the chat its mark', () {
    unsent.show([
      message('a', failed, position: 7),
      message('b', const OutgoingStatus.uploading(), position: 8),
    ]);

    expect(unsent.tops[chat]?.id, 8);
    expect(unsent.tops[chat]?.outgoing, isTrue);
    expect(unsent.statusOf(chat), failed);
    expect(changes, 1);
  });

  test('a sent or cancelled message leaves, and the chat remembers which '
      'the last one was', () {
    unsent
      ..show([message('a', const OutgoingStatus.uploading())])
      ..show([message('a', const OutgoingStatus.sent())]);
    expect(unsent.tops, isEmpty);
    expect(unsent.statusOf(chat), isNull);
    expect(unsent.lastWasSent(chat), isTrue);

    unsent
      ..show([message('b', const OutgoingStatus.uploading())])
      ..show(const []);
    expect(unsent.tops, isEmpty);
    expect(unsent.statusOf(chat), isNull);
    expect(unsent.lastWasSent(chat), isFalse);
  });

  test('a message never unsent this run changes nothing as it is sent', () {
    unsent.show([message('a', const OutgoingStatus.sent())]);

    expect(changes, 0);
    expect(unsent.lastWasSent(chat), isFalse);
  });

  test('media going up is told by the kind of its first item; an audio file '
      'by its name', () {
    for (final (kind, name, action) in [
      (MediaItemKind.photo, null, SendActionKind.uploadingPhoto),
      (MediaItemKind.video, null, SendActionKind.uploadingVideo),
      (MediaItemKind.animation, null, SendActionKind.uploadingVideo),
      (MediaItemKind.file, 'song.MP3', SendActionKind.uploadingAudio),
      (MediaItemKind.file, 'notes.txt', SendActionKind.uploadingFile),
    ]) {
      unsent.show([
        message(
          'a',
          const OutgoingStatus.uploading(),
          kind: kind,
          fileName: name,
        ),
      ]);
      expect(unsent.uploadingKinds, {chat: action}, reason: '$kind $name');
    }

    unsent.show([message('a', failed, kind: MediaItemKind.photo)]);
    expect(unsent.uploadingKinds, isEmpty);
  });

  test('messages not placed yet (an earlier run\'s) show the last sent, and '
      'their chat still has something to send', () {
    unsent.show([
      message('a', const OutgoingStatus.publishing(), position: 0),
      message('b', const OutgoingStatus.publishing(), position: 0),
    ]);
    expect(unsent.tops[chat]?.preview.text.plain, 'body b');
    expect(unsent.sendingChats, [chat]);

    unsent.show([message('a', failed, position: 0)]);
    expect(unsent.sendingChats, isEmpty);
  });

  test('the same messages again tell nothing', () {
    unsent
      ..show([message('a', const OutgoingStatus.publishing())])
      ..show([message('a', const OutgoingStatus.publishing())]);
    expect(changes, 1);
  });

  test('a change after the end is not told', () {
    unsent
      ..dispose()
      ..show([message('a', const OutgoingStatus.uploading())]);
  });
}
