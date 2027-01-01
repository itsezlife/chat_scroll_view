/// The transcripts kept over a restart.
///
/// **Seam:** `KeptTranscripts` over a key-value store in memory.
library;

import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/kept_transcripts.dart';
import 'package:chat_ui/chat_ui.dart' show KeptTranscript, TranscriptStore;
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SpeechPlace;

/// The kept transcripts of a run that ends after each call.
final class _Restarted implements TranscriptStore {
  const _Restarted(this._launch);

  final Future<KeptTranscripts> Function() _launch;

  @override
  Future<KeptTranscript?> read(ContentKey key) async =>
      (await _launch()).read(key);

  @override
  Future<void> keep(ContentKey key, KeptTranscript transcript) async =>
      (await _launch()).keep(key, transcript);
}

void main() {
  const voice = ContentKey.document('voice');
  const heard = KeptTranscript(
    'Привет, как дела?',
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

  TranscriptStoreContract.run(launch);

  group('after a restart', () {
    // Each read is of another launch: what was written is read back.
    TranscriptStoreContract.run(() => _Restarted(launch));
  });

  test('one is there after a restart, with when its words are said', () async {
    final first = await launch();
    expect(await first.read(voice), isNull);
    await first.keep(voice, heard);
    expect(await first.read(voice), heard);

    final kept = await (await launch()).read(voice);
    expect(kept, heard);
  });

  test(
    'what an earlier build kept is read, and it reads what this one keeps',
    () async {
      await storage.write(
        'transcripts',
        'kept',
        StoredValue(
          '{"owner":"${AccountCacheOwner.demo.text}","kept":[{"key":"${voice.encoded}",'
          '"text":"Привет, как дела?","words":[0,7,240,8,11,800]}]}',
          version: 1,
        ),
      );
      final kept = await launch();
      expect(await kept.read(voice), heard);

      await kept.keep(
        const ContentKey.document('new'),
        const KeptTranscript(
          'new',
          words: [
            TranscribedWord(
              start: 0,
              end: 3,
              from: Duration.zero,
              to: Duration(seconds: 1),
            ),
          ],
          language: TranscribedLanguage('en'),
          place: SpeechPlace.device,
          writer: 'model-1',
        ),
      );
      final stored = await storage.read('transcripts', 'kept');
      expect(stored?.version, 1);
      // All an earlier build asks of a transcript is where it was.
      expect(jsonDecode(stored!.value), {
        'owner': AccountCacheOwner.demo.text,
        'kept': [
          {
            'key': voice.encoded,
            'text': 'Привет, как дела?',
            'words': [0, 7, 240, 8, 11, 800],
          },
          {
            'key': const ContentKey.document('new').encoded,
            'text': 'new',
            'words': [0, 3, 0],
            'ends': [1000],
            'language': 'en',
            'place': 'device',
            'writer': 'model-1',
          },
        ],
      });
    },
  );

  test('a field that does not read leaves its transcript without it', () async {
    await storage.write(
      'transcripts',
      'kept',
      StoredValue(
        '{"owner":"${AccountCacheOwner.demo.text}","kept":[{"key":"${voice.encoded}",'
        '"text":"one","words":[0,3,0],"ends":["x"],"language":7,'
        '"place":"elsewhere","writer":null}]}',
        version: 1,
      ),
    );
    expect(
      await (await launch()).read(voice),
      const KeptTranscript(
        'one',
        words: [TranscribedWord(start: 0, end: 3, from: Duration.zero)],
      ),
    );
  });

  test(
    'one read before the record is waits for it, and is at once after',
    () async {
      await (await launch()).keep(voice, heard);
      final kept = KeptTranscripts(
        storage: storage,
        account: AccountCacheOwner.demo,
      );
      final early = kept.read(voice);
      expect(early, isA<Future<KeptTranscript?>>());
      expect(await early, heard);
      expect(kept.read(voice), heard);
    },
  );

  test("another account's are gone", () async {
    const other = AccountCacheOwner('backend:elsewhere', user: 7);
    await (await launch()).keep(voice, heard);
    expect(await (await launch()).read(voice), isNotNull);

    expect(await (await launch(account: other)).read(voice), isNull);
    expect(await (await launch()).read(voice), isNull);
  });

  test('the newest are kept, the oldest go', () async {
    final kept = await launch(most: 2);
    for (final name in ['a', 'b', 'c']) {
      await kept.keep(ContentKey.document(name), heard);
    }
    final next = await launch(most: 2);
    expect(await next.read(const ContentKey.document('a')), isNull);
    expect(await next.read(const ContentKey.document('b')), isNotNull);
    expect(await next.read(const ContentKey.document('c')), isNotNull);
  });

  test('one kept before the read is over joins what was read', () async {
    await (await launch()).keep(voice, heard);
    final kept = KeptTranscripts(
      storage: storage,
      account: AccountCacheOwner.demo,
    );
    await kept.keep(const ContentKey.document('new'), heard);

    final next = await launch();
    expect(await next.read(voice), isNotNull);
    expect(await next.read(const ContentKey.document('new')), isNotNull);
  });

  test('a record that does not read leaves none', () async {
    await storage.write(
      'transcripts',
      'kept',
      const StoredValue('{"owner"', version: 1),
    );
    final kept = await launch();
    expect(await kept.read(voice), isNull);
    await kept.keep(voice, heard);
    expect(await (await launch()).read(voice), isNotNull);
  });
}
