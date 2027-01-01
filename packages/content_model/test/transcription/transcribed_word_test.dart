/// When the words of a transcript are said: which one is said at a time, and
/// that a finished state carries them.
///
/// **Seam:** `TranscribedWord`, `TranscriptionState.done`,
/// `TranscriptionBoard`.
library;

import 'package:content_model/content_model.dart';
import 'package:test/test.dart';

void main() {
  const one = TranscribedWord(start: 0, end: 3, from: Duration(seconds: 1));
  const two = TranscribedWord(start: 4, end: 7, from: Duration(seconds: 2));

  test('the word said is the last one begun', () {
    int? at(int ms) =>
        TranscribedWord.indexAt(const [one, two], Duration(milliseconds: ms));
    expect(
      [at(0), at(1000), at(1999), at(2000), at(90000)],
      [null, 0, 0, 1, 1],
    );
    expect(TranscribedWord.indexAt(const [], Duration.zero), isNull);
  });

  test('a word has an end where the recogniser tells it', () {
    const ended = TranscribedWord(
      start: 0,
      end: 3,
      from: Duration(seconds: 1),
      to: Duration(milliseconds: 1400),
    );
    expect(one.to, isNull);
    expect(ended, isNot(one));
    // It is still the word said in the pause after it.
    expect(TranscribedWord.indexAt(const [ended], const Duration(hours: 1)), 0);
  });

  test('a text still coming has its words too', () {
    final board = TranscriptionBoard();
    addTearDown(board.dispose);
    const item = (chat: CachedChatId('1'), message: 2, item: MediaItemId('a'));
    board.start(item)!.hear('one', words: const [one]);
    final state = board.stateOf(item).value;
    expect(state, const TranscriptionState.partial('one', words: [one]));
    expect(state, isNot(const TranscriptionState.partial('one')));
  });

  test('a language is the same whatever its tag is written like', () {
    const given = TranscribedLanguage('pt_BR');
    expect(given, const TranscribedLanguage('pt-br'));
    expect(given.hashCode, const TranscribedLanguage('pt-br').hashCode);
    expect(given.tag, 'pt_BR');
    expect(given.base, const TranscribedLanguage('pt'));
    expect(given, isNot(given.base));
  });

  test('a run ends with its words, and they are part of the state', () {
    final board = TranscriptionBoard();
    addTearDown(board.dispose);
    const item = (chat: CachedChatId('1'), message: 2, item: MediaItemId('a'));
    board.start(item)!.hear('one two', isFinal: true, words: const [one, two]);
    final state = board.stateOf(item).value;
    expect(state, const TranscriptionState.done('one two', words: [one, two]));
    expect(state, isNot(const TranscriptionState.done('one two')));
    expect(
      state,
      isNot(const TranscriptionState.done('one two', words: [one])),
    );
  });
}
