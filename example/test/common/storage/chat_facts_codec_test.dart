/// The text a device keeps of what the server said of a chat.
///
/// **Seam:** `ChatFactsCodec`.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_document.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_facts.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_facts_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

// Devices hold this text: it decodes for good. The build that wrote it kept
// the slow mode among the rights.
const _earlier =
    '{"rights":{"writes":false,'
    '"media":{"photo":{"is":"restricted","until":1798761600000000},'
    '"voice":{"is":"restricted"},"file":{"is":"everyone"},'
    '"animation":{"is":"other","tag":"host"}},'
    '"stickers":{"is":"unlockable","tag":"boost"},'
    '"slowMode":30000,"fileSize":5,"editsEveryMessage":true},'
    '"members":12,"documents":{"notes":{"key":"document:d1",'
    '"name":"notes.txt","mimeType":"text/plain","byteSize":74}}}';

void main() {
  const codec = ChatFactsCodec();

  final facts = ChatFacts(
    rights: ChatRights(
      writes: false,
      media: {
        MediaKind.photo: DenialReason.restricted(until: DateTime.utc(2027)),
        MediaKind.voice: const DenialReason.restricted(),
        MediaKind.file: const DenialReason.everyone(),
        MediaKind.animation: const DenialReason.other('host'),
      },
      stickers: const DenialReason.unlockable('boost'),
      fileSize: 5,
      editsEveryMessage: true,
    ),
    slowMode: const Duration(seconds: 30),
    memberCount: 12,
    documents: const {
      'notes': ChatDocument(
        key: ContentKey.document('d1'),
        name: 'notes.txt',
        mimeType: 'text/plain',
        byteSize: 74,
      ),
    },
  );

  test('writes a text and reads it back', () {
    expect(codec.decode(codec.encode(facts)), facts);
    expect(
      codec.encode(const ChatFacts(slowMode: Duration(seconds: 30))),
      '{"slowMode":30000}',
    );
  });

  test('reads what an earlier build kept', () {
    expect(codec.decode(_earlier), facts);
  });

  test('what the server did not say is left out', () {
    const nothing = ChatFacts();
    expect(codec.encode(nothing), '{}');
    expect(codec.decode('{}'), nothing);
    // Rights that deny nothing are said all the same.
    const said = ChatFacts(rights: ChatRights());
    expect(codec.encode(said), '{"rights":{}}');
    expect(codec.decode('{"rights":{}}'), said);
  });

  test('a kind of media this build does not know is passed over, and a '
      'reason it does not know still denies', () {
    final read = codec.decode(
      '{"rights":{"media":{"hologram":{"is":"everyone"},'
      '"photo":{"is":"later"}}}}',
    );

    expect(read.rights?.media, {
      MediaKind.photo: const DenialReason.restricted(),
    });
  });

  test('text that holds no facts throws a FormatException', () {
    for (final text in ['', 'no', '[]', '{"rights":3}']) {
      expect(() => codec.decode(text), throwsFormatException, reason: text);
    }
  });
}
