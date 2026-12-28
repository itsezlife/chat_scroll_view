/// Where a player reads the voices, music and round videos of messages: the
/// account's server, by what the message says each is.
///
/// **Seam:** `MessageSoundFiles` over a server's files a test gives.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/message_sound_files.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;
import 'package:mpx_player/mpx_player.dart';

MediaItem _item(String id, MediaItemKind kind, {String? mimeType}) => MediaItem(
  id: MediaItemId('m.$id'),
  kind: kind,
  descriptor: ContentDescriptor(
    key: ContentKey.document(id),
    mediaForm: MediaForm.unknown,
    mimeType: mimeType,
  ),
);

PlayerSource _at(String place) => PlayerSource.local(Uri.file('/$place'));

void main() {
  late List<ContentDescriptor> asked;
  late MessageSoundFiles files;
  late PlayerSourcesOf sourcesOf;

  Future<List<PlayerSource>> of(String id) async =>
      sourcesOf(ContentKey.document(id).mediaKey);

  setUp(() {
    asked = [];
    files = MessageSoundFiles(
      sourcesOf: (content) {
        asked.add(content);
        return [_at('server')];
      },
    );
    sourcesOf = files.route((_) => [_at('elsewhere')]);
  });

  test('a message\'s voice plays from the server, by the type it was sent '
      'as', () async {
    files.know(_item('a', MediaItemKind.audio, mimeType: 'audio/flac'));

    expect(await of('a'), [_at('server')]);
    expect(asked.single.mimeType, 'audio/flac');
  });

  test('one sent without a type is what its kind is recorded as', () async {
    files
      ..know(_item('v', MediaItemKind.voice))
      ..know(_item('r', MediaItemKind.round));

    await of('v');
    await of('r');
    expect(asked.map((content) => content.mimeType), [
      'audio/ogg',
      'video/mp4',
    ]);
  });

  test('what no message showed, and what the server cannot stream, is asked '
      'elsewhere', () async {
    expect(await of('other'), [_at('elsewhere')]);
    expect(await sourcesOf(const MediaKey.remote('take:x')), [
      _at('elsewhere'),
    ]);

    final none = MessageSoundFiles(sourcesOf: (_) => const [])
      ..know(_item('v', MediaItemKind.voice));
    expect(
      await none.route((_) => [_at('elsewhere')])(
        const ContentKey.document('v').mediaKey,
      ),
      [_at('elsewhere')],
    );
  });
}
