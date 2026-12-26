/// The recordings a web page holds.
///
/// **Seam:** `PageRecordings` over a page in memory.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/page_recordings.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/services.dart' show Uint8List;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show FetchedBytes, FetchedContent;
import 'package:mpx_player/mpx_player.dart';

void main() {
  const here = ContentKey.document('here');
  const gone = ContentKey.document('gone');
  const other = ContentKey.document('other');
  final held = Uri.parse('blob:page/1');
  late PageRecordings recordings;

  setUp(
    () => recordings =
        PageRecordings(
            read: (page) async =>
                page == held ? Uint8List.fromList([1, 2, 3]) : null,
          )
          ..keep(here, held)
          ..keep(gone, Uri.parse('blob:page/2')),
  );

  test('a recording the page holds is whole content on the device; one no page '
      'holds is not its to lend', () async {
    Future<FetchedContent?> of(ContentKey key) =>
        recordings.localContentOf(key.mediaKey);
    expect(
      await of(here),
      isA<FetchedBytes>().having((content) => content.bytes, 'bytes', [
        1,
        2,
        3,
      ]),
    );
    expect(await of(gone), isNull);
    expect(await of(other), isNull);
  });

  test('it plays from the page, everything else from where it is', () async {
    final elsewhere = PlayerSource.local(Uri.file('/voice.ogg'));
    final sources = recordings.route((_) async => [elsewhere]);
    expect(await sources(here.mediaKey), [PlayerSource.local(held)]);
    expect(await sources(other.mediaKey), [elsewhere]);
  });
}
