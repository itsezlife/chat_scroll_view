import 'dart:convert';

/// A flag ↔ one of two words, [on] and [off].
///
/// Decoding any other text throws a [FormatException].
final class FlagCodec extends Codec<bool, String> {
  /// The codec writing true as [on] and false as [off].
  const FlagCodec({required this.on, required this.off});

  /// The text of true.
  final String on;

  /// The text of false.
  final String off;

  @override
  Converter<bool, String> get encoder => _FlagEncoder(this);

  @override
  Converter<String, bool> get decoder => _FlagDecoder(this);
}

final class _FlagEncoder extends Converter<bool, String> {
  const _FlagEncoder(this._words);

  final FlagCodec _words;

  @override
  String convert(bool input) => input ? _words.on : _words.off;
}

final class _FlagDecoder extends Converter<String, bool> {
  const _FlagDecoder(this._words);

  final FlagCodec _words;

  @override
  bool convert(String input) {
    if (input == _words.on) return true;
    if (input == _words.off) return false;
    throw FormatException('Expected "${_words.on}" or "${_words.off}"', input);
  }
}

/// An enum value ↔ its name.
///
/// The names are what is stored: renaming a value of such an enum drops the
/// choices already made. Decoding a name of no value throws a
/// [FormatException].
final class EnumNameCodec<E extends Enum> extends Codec<E, String> {
  /// The codec of the enum whose values are [values].
  const EnumNameCodec(this.values);

  /// Every value of the enum.
  final List<E> values;

  @override
  Converter<E, String> get encoder => _EnumNameEncoder<E>();

  @override
  Converter<String, E> get decoder => _EnumNameDecoder<E>(values);
}

final class _EnumNameEncoder<E extends Enum> extends Converter<E, String> {
  const _EnumNameEncoder();

  @override
  String convert(E input) => input.name;
}

final class _EnumNameDecoder<E extends Enum> extends Converter<String, E> {
  const _EnumNameDecoder(this._values);

  final List<E> _values;

  @override
  E convert(String input) =>
      _values.asNameMap()[input] ??
      (throw FormatException('Not a name of $E', input));
}

/// A whole number from [min] to [max] ↔ its decimal text.
///
/// Encoding a number outside the range throws a [RangeError]. Decoding one
/// throws a [FormatException], as any other text does: it is not clamped,
/// for it was never a choice this codec wrote.
final class WholeNumberCodec extends Codec<int, String> {
  /// The codec of the numbers from [min] to [max].
  const WholeNumberCodec({required this.min, required this.max});

  /// The smallest number.
  final int min;

  /// The largest number.
  final int max;

  @override
  Converter<int, String> get encoder => _WholeNumberEncoder(this);

  @override
  Converter<String, int> get decoder => _WholeNumberDecoder(this);
}

final class _WholeNumberEncoder extends Converter<int, String> {
  const _WholeNumberEncoder(this._range);

  final WholeNumberCodec _range;

  @override
  String convert(int input) =>
      '${RangeError.checkValueInInterval(input, _range.min, _range.max)}';
}

final class _WholeNumberDecoder extends Converter<String, int> {
  const _WholeNumberDecoder(this._range);

  final WholeNumberCodec _range;

  @override
  int convert(String input) => switch (int.tryParse(input)) {
    final number? when number >= _range.min && number <= _range.max => number,
    _ => throw FormatException(
      'Expected a whole number from ${_range.min} to ${_range.max}',
      input,
    ),
  };
}
