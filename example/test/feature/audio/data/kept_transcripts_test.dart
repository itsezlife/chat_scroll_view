/// The transcripts kept over a restart.
///
/// **Seam:** `KeptTranscripts` over a key-value store in memory.
library;

import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/kept_transcripts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const voice = ContentKey.document('voice');
  const heard = HeardSpeech(
    'Привет, как дела?',
    isFinal: true,
    words: [
      TranscribedWord(start: 0, end: 7, from: Duration(milliseconds: 240)),
      TranscribedWord(start: 8, end: 11, from: Duration(milliseconds: 800)),
    ],
  );
  late FakeKeyValueStore storage;
  setUp(() => storage = FakeKeyValueStore());

  Future<KeptTranscripts> launch({
    AccountCacheOwner account = AccountCacheOwner.demo,
    int most = 200,
  }) async {
    final kept = KeptTranscripts(
      storage: storage,
      account: account,
      most: most,
    );
    await kept.load();
    return kept;
  }

  test('one is there after a restart, with when its words are said', () async {
    final first = await launch();
    expect(first.of(voice), isNull);
    await first.keep(voice, heard);
    expect(first.of(voice)?.text, heard.text);

    final kept = (await launch()).of(voice);
    expect(kept?.text, heard.text);
    expect(kept?.words, heard.words);
    expect(kept?.isFinal, isTrue);
  });

  test("another account's are gone", () async {
    const other = AccountCacheOwner('backend:elsewhere', user: 7);
    await (await launch()).keep(voice, heard);
    expect((await launch()).of(voice), isNotNull);

    expect((await launch(account: other)).of(voice), isNull);
    expect((await launch()).of(voice), isNull);
  });

  test('the newest are kept, the oldest go', () async {
    final kept = await launch(most: 2);
    for (final name in ['a', 'b', 'c']) {
      await kept.keep(ContentKey.document(name), heard);
    }
    final next = await launch(most: 2);
    expect(next.of(const ContentKey.document('a')), isNull);
    expect(next.of(const ContentKey.document('b')), isNotNull);
    expect(next.of(const ContentKey.document('c')), isNotNull);
  });

  test('one kept before the read is over joins what was read', () async {
    await (await launch()).keep(voice, heard);
    final kept = KeptTranscripts(
      storage: storage,
      account: AccountCacheOwner.demo,
    );
    await kept.keep(const ContentKey.document('new'), heard);

    final next = await launch();
    expect(next.of(voice), isNotNull);
    expect(next.of(const ContentKey.document('new')), isNotNull);
  });

  test('a record that does not read leaves none', () async {
    await storage.write(
      'transcripts',
      'kept',
      const StoredValue('{"owner"', version: 1),
    );
    final kept = await launch();
    expect(kept.of(voice), isNull);
    await kept.keep(voice, heard);
    expect((await launch()).of(voice), isNotNull);
  });
}
