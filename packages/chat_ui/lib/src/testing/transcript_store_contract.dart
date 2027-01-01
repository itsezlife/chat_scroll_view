import 'dart:async';

import 'package:chat_ui/src/transcription/transcript_store.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SpeechPlace;

/// The behaviour every [TranscriptStore] must have, as a test suite to run
/// against an implementation.
abstract final class TranscriptStoreContract {
  /// Runs the [TranscriptStore] contract against the empty store [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<TranscriptStore> Function() create) {
    group('TranscriptStore contract', () {
      const a = ContentKey.document('a');
      const b = ContentKey.document('b');
      late TranscriptStore store;
      setUp(() async => store = await create());

      test('has nothing of a recording it was not given', () async {
        expect(await store.read(a), isNull);
      });

      test('gives all of what it kept, each recording its own', () async {
        const full = KeptTranscript(
          'one two',
          words: [
            TranscribedWord(
              start: 0,
              end: 3,
              from: Duration(milliseconds: 100),
              to: Duration(milliseconds: 400),
            ),
            TranscribedWord(
              start: 4,
              end: 7,
              from: Duration(milliseconds: 500),
            ),
          ],
          language: TranscribedLanguage('pt-BR'),
          place: SpeechPlace.device,
          writer: 'model-1',
        );
        const empty = KeptTranscript('');
        await store.keep(a, full);
        await store.keep(b, empty);

        expect(await store.read(a), full);
        expect(await store.read(b), empty);
      });

      test('a later one takes the place of an earlier one', () async {
        await store.keep(a, const KeptTranscript('once'));
        await store.keep(a, const KeptTranscript('again'));

        expect(await store.read(a), const KeptTranscript('again'));
      });
    });
  }
}
