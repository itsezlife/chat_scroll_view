import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

/// What a [TranscriptionContract] run needs to know about the recogniser and
/// the access rules behind a [Transcription].
final class TranscriptionHarness {
  /// A harness over [transcription], which starts with no transcript of
  /// [item] and [other] and access to both.
  const TranscriptionHarness({
    required this.transcription,
    required this.item,
    required this.other,
    required this.setAccess,
    required this.hear,
    required this.fail,
    required this.requests,
    this.close,
  });

  /// The seam under test.
  final Transcription transcription;

  /// An item with speech.
  final TranscribedItem item;

  /// Another one.
  final TranscribedItem other;

  /// Makes the host's rules answer an access for an item.
  final FutureOr<void> Function(
    TranscribedItem item,
    TranscriptionAccess access,
  )
  setAccess;

  /// Makes the recogniser answer the last request of an item with the text
  /// heard so far, or in all when `isFinal`; also after the request was
  /// dropped.
  final FutureOr<void> Function(
    TranscribedItem item,
    String text, {
    required bool isFinal,
  })
  hear;

  /// Makes the recogniser fail the last request of an item.
  final FutureOr<void> Function(
    TranscribedItem item,
    TranscriptionFailure reason,
  )
  fail;

  /// How many requests reached the recogniser.
  final int Function() requests;

  /// Releases the seam after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [Transcription] must have, as a test suite to run
/// against an implementation.
abstract final class TranscriptionContract {
  /// Runs the [Transcription] contract against the harnesses [create]
  /// returns; [create] is called once per test.
  static void run(FutureOr<TranscriptionHarness> Function() create) {
    group('Transcription contract', () {
      late TranscriptionHarness h;
      late List<TranscriptionState> seen;

      setUp(() async {
        h = await create();
        seen = [];
        final state = h.transcription.stateOf(h.item);
        void listen() => seen.add(state.value);
        state.addListener(listen);
        addTearDown(() => state.removeListener(listen));
      });
      tearDown(() async => h.close?.call());

      TranscriptionState state() => h.transcription.stateOf(h.item).value;

      test('starts at none, and asks for nothing by itself', () {
        expect(state(), TranscriptionState.none);
        expect(h.requests(), 0);
      });

      test('text heard so far replaces the text before it', () async {
        h.transcription.transcribe(h.item);
        await h.hear(h.item, 'good', isFinal: false);
        await h.hear(h.item, 'good mor', isFinal: false);
        await h.hear(h.item, 'Good morning', isFinal: true);

        expect(seen, const [
          TranscriptionState.pending,
          TranscriptionState.partial('good'),
          TranscriptionState.partial('good mor'),
          TranscriptionState.done('Good morning'),
        ]);
      });

      test('nothing recognised is done with no text', () async {
        h.transcription.transcribe(h.item);
        await h.hear(h.item, '', isFinal: true);

        expect(state(), const TranscriptionState.done(''));
      });

      test('asking while it runs, or once done, is ignored', () async {
        h.transcription
          ..transcribe(h.item)
          ..transcribe(h.item);
        await h.hear(h.item, 'a', isFinal: false);
        h.transcription.transcribe(h.item);
        expect(state(), const TranscriptionState.partial('a'));

        await h.hear(h.item, 'a b', isFinal: true);
        h.transcription.transcribe(h.item);

        expect(state(), const TranscriptionState.done('a b'));
        expect(h.requests(), 1);
      });

      test('each item has its own state', () async {
        h.transcription.transcribe(h.item);
        await h.hear(h.item, 'a', isFinal: true);

        expect(h.transcription.stateOf(h.other).value, TranscriptionState.none);
      });

      test('a failure keeps its reason, and can be asked again', () async {
        for (final reason in [
          TranscriptionFailure.unreachable,
          TranscriptionFailure.tooLong,
          TranscriptionFailure.other,
        ]) {
          h.transcription.transcribe(h.item);
          await h.fail(h.item, reason);
          expect(state(), TranscriptionState.failed(reason));
        }

        h.transcription.transcribe(h.item);

        expect(state(), TranscriptionState.pending);
        expect(h.requests(), 4);
      });

      test('without access it ends in the reason, and the recogniser is not '
          'asked', () async {
        for (final (access, reason) in [
          (TranscriptionAccess.locked, TranscriptionFailure.locked),
          (TranscriptionAccess.hidden, TranscriptionFailure.hidden),
          (TranscriptionAccess.tooLong, TranscriptionFailure.tooLong),
        ]) {
          await h.setAccess(h.item, access);
          expect(h.transcription.accessTo(h.item).value, access);
          h.transcription.transcribe(h.item);
          expect(state(), TranscriptionState.failed(reason));
        }
        expect(h.requests(), 0);

        await h.setAccess(h.item, TranscriptionAccess.allowed);
        h.transcription.transcribe(h.item);

        expect(state(), TranscriptionState.pending);
      });

      test('a cancelled request is dropped with what it heard, a late answer '
          'too', () async {
        h.transcription.transcribe(h.item);
        await h.hear(h.item, 'a', isFinal: false);
        h.transcription
          ..cancel(h.item)
          ..cancel(h.item);
        expect(state(), TranscriptionState.none);

        await h.hear(h.item, 'a b', isFinal: true);

        expect(state(), TranscriptionState.none);
      });

      test('cancelling a transcript that is done keeps it', () async {
        h.transcription.transcribe(h.item);
        await h.hear(h.item, 'a', isFinal: true);
        h.transcription.cancel(h.item);

        expect(state(), const TranscriptionState.done('a'));
      });
    });
  }
}
