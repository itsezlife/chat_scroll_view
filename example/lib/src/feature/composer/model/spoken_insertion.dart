import 'package:content_model/content_model.dart' show RichText;

/// Spoken words as they go into a text.
abstract final class SpokenInsertion {
  static final RegExp _blank = RegExp(r'\s');
  static final RegExp _word = RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// What to insert into [text] at [offset] for [words]: they stand apart from
  /// the words before and after them.
  static RichText at(String text, int offset, String words) {
    final said = words.trim();
    if (said.isEmpty) return RichText.empty;
    final before = text.substring(0, offset);
    final after = text.substring(offset);
    final leads =
        before.isNotEmpty && !_blank.hasMatch(before[before.length - 1]);
    final trails = after.isNotEmpty && after.startsWith(_word);
    return RichText.plain('${leads ? ' ' : ''}$said${trails ? ' ' : ''}');
  }
}
