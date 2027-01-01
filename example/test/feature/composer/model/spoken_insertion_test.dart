/// How spoken words go into a text.
///
/// **Seam:** `SpokenInsertion.at`, a function of its arguments.
library;

import 'package:chat_scroll_view_example/src/feature/composer/model/spoken_insertion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (text, offset, words, inserted) in const [
    ('', 0, ' one two ', 'one two'),
    ('Hello', 5, 'you', ' you'),
    ('Hello ', 6, 'you', 'you'),
    ('Hello\n', 6, 'you', 'you'),
    ('Hello there', 5, 'you', ' you'),
    ('Hello there', 6, 'you', 'you '),
    ('Hello!', 5, 'you', ' you'),
    ('there', 0, 'you', 'you '),
    ('там', 0, 'ты', 'ты '),
    ('Hello', 5, '  ', ''),
  ]) {
    test('"$words" into "$text" at $offset is "$inserted"', () {
      expect(SpokenInsertion.at(text, offset, words).plain, inserted);
    });
  }
}
