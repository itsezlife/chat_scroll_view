/// The rules of a transcript's states, for an implementation of the seam:
/// one full table of state by call.
///
/// **Seam:** `TranscriptionBoard`, `TranscriptionRun`.
library;

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const item = (chat: CachedChatId('1'), message: 2, item: MediaItemId('a'));
  const english = TranscribedLanguage('en');
  const german = TranscribedLanguage('de');
  const none = TranscriptionState.none;
  const pending = TranscriptionState.pending;
  const downloading = TranscriptionState.downloading(
    received: 1,
    total: 4,
    language: german,
  );
  const partial = TranscriptionState.partial('on');
  const done = TranscriptionState.done('one', language: english);
  const failed = TranscriptionState.failed(TranscriptionFailure.unreachable);

  late TranscriptionBoard board;
  setUp(() => board = TranscriptionBoard());
  tearDown(() => board.dispose());

  TranscriptionState state() => board.stateOf(item).value;

  /// Brings the item to [to]; its run where one runs.
  TranscriptionRun? bring(TranscriptionState to) {
    if (to == none) return null;
    if (to == done) {
      board.restore(item, 'one', language: english);
      return null;
    }
    final run = board.start(item)!;
    switch (to) {
      case TranscriptionState$Downloading():
        run.download(received: 1, total: 4, language: german);
      case TranscriptionState$Partial():
        run.hear('on');
      case TranscriptionState$Failed(:final reason):
        run.fail(reason);
      case _:
    }
    expect(state(), to);
    return run;
  }

  group('asked', () {
    for (final (from, starts, then) in [
      (none, true, pending),
      (failed, true, pending),
      (pending, false, pending),
      (downloading, false, downloading),
      (partial, false, partial),
      (done, false, done),
    ]) {
      test('at $from', () {
        bring(from);
        expect(board.start(item), starts ? isNotNull : isNull);
        expect(state(), then);
      });
    }

    for (final (from, language, starts) in [
      (none, german, true),
      (pending, german, false),
      (partial, german, false),
      (done, german, true),
      (done, english, false),
    ]) {
      test('for $language at $from', () {
        bring(from);
        expect(
          board.start(item, language: language),
          starts ? isNotNull : isNull,
        );
        expect(state(), starts ? pending : from);
      });
    }

    test('for a language, where that of the text is not known', () {
      board.restore(item, 'one');
      expect(board.start(item, language: english), isNotNull);
    });
  });

  group('the recogniser', () {
    final steps =
        <(String, void Function(TranscriptionRun), List<TranscriptionState>)>[
          // From pending, downloading and partial.
          ('waits', (run) => run.wait(), [pending, pending, partial]),
          (
            'downloads',
            (run) => run.download(received: 1, total: 4, language: german),
            [downloading, downloading, downloading],
          ),
          ('hears', (run) => run.hear('on'), [partial, partial, partial]),
          (
            'is done',
            (run) => run.hear('one', isFinal: true, language: english),
            [done, done, done],
          ),
          (
            'fails',
            (run) => run.fail(TranscriptionFailure.unreachable),
            [failed, failed, failed],
          ),
        ];
    for (final (name, step, then) in steps) {
      for (final (index, from) in [pending, downloading, partial].indexed) {
        test('$name at $from', () {
          step(bring(from)!);
          expect(state(), then[index]);
        });
      }
    }

    test('says nothing more once it is cancelled, or over', () {
      for (final end in <void Function(TranscriptionRun)>[
        (_) => board.cancel(item),
        (run) => run.fail(TranscriptionFailure.other),
      ]) {
        final run = board.start(item)!;
        end(run);
        final then = state();
        run
          ..wait()
          ..download(received: 1, total: 2)
          ..hear('late', isFinal: true);
        expect(state(), then);
      }
    });
  });

  group('heard again in another language', () {
    test('the new text takes the place of the one before', () {
      bring(done);
      board.start(item, language: german)!
        ..hear('ei')
        ..hear('eins', isFinal: true, language: german);
      expect(state(), const TranscriptionState.done('eins', language: german));
    });

    test('cancelled, the one before is back', () {
      bring(done);
      board.start(item, language: german)!.hear('ei');
      expect(board.cancel(item), isTrue);
      expect(state(), done);
    });

    test('failed, it says why, and asked again the one before is back', () {
      bring(done);
      board
          .start(item, language: german)!
          .fail(TranscriptionFailure.modelMissing, language: german);
      expect(
        state(),
        const TranscriptionState.failed(
          TranscriptionFailure.modelMissing,
          language: german,
        ),
      );
      expect(board.start(item), isNull, reason: 'nothing is asked for');
      expect(state(), done);
    });

    test('refused, the same', () {
      bring(done);
      board.refuse(item, TranscriptionFailure.locked);
      expect(state(), done, reason: 'nothing was asked for');
      board.refuse(item, TranscriptionFailure.locked, asked: german);
      expect(
        state(),
        const TranscriptionState.failed(TranscriptionFailure.locked),
      );
      board.refuse(item, TranscriptionFailure.locked);
      expect(state(), done, reason: 'what is there needs no access');
    });
  });

  test('who may have an item is asked once, and again when the rules change; '
      'without an answer it stays', () {
    var asked = 0;
    TranscriptionAccess now() {
      asked++;
      return TranscriptionAccess.locked;
    }

    final access = board.accessTo(item, now);
    expect(board.accessTo(item, now), same(access));
    expect((access.value, asked), (TranscriptionAccess.locked, 1));

    board.readAccess((_) => TranscriptionAccess.allowed);
    expect(access.value, TranscriptionAccess.allowed);
    board.readAccess((_) => null);
    expect(access.value, TranscriptionAccess.allowed);
  });
}
