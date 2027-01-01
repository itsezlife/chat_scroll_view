import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' show FakeRecordSession;

/// What a recogniser does at a moment of the bench.
typedef LiveTextStep = ({
  Duration at,
  void Function(FakeRecordSession session) does,
});

/// A recording that is written down at the pace of a real recogniser: a word
/// is there a third of a second after it was said, may still change, and
/// stands 2.3 seconds after.
abstract final class LiveTextScript {
  static const Duration _heardAfter = Duration(milliseconds: 350);
  static const Duration _standsAfter = Duration(milliseconds: 2300);

  /// What is said, each word with the second it ends at; before the bar what
  /// it is first heard as.
  static const List<(double, String)> _spoken = [
    (0.6, 'The'),
    (0.9, 'boat'),
    (1.3, 'leaves'),
    (1.5, 'at'),
    (1.9, 'ten|ten,'),
    (2.6, 'so'),
    (2.8, 'we'),
    (3.1, 'meat|meet'),
    (3.3, 'by'),
    (3.5, 'the'),
    (4.0, 'harbor|harbour'),
    (4.5, 'half'),
    (4.7, 'an'),
    (5.1, 'our|hour'),
    (5.7, 'before.'),
    (6.8, 'Bring'),
    (7.0, 'a'),
    (7.4, 'warm'),
    (7.9, 'jacket,'),
    (8.4, 'the'),
    (8.8, 'win|wind'),
    (9.0, 'is'),
    (9.4, 'strong'),
    (9.7, 'out'),
    (10.1, 'there,'),
    (10.6, 'and'),
    (10.9, 'something'),
    (11.1, 'to'),
    (11.4, 'eat|eat:'),
    (11.9, 'the'),
    (12.3, 'trip'),
    (12.6, 'takes'),
    (13.0, 'four'),
    (13.4, 'hours'),
    (13.7, 'and'),
    (13.9, 'there'),
    (14.1, 'is'),
    (14.4, 'nothing'),
    (14.6, 'on'),
    (14.9, 'bored|board.'),
  ];

  /// The end of the last word.
  static const Duration length = Duration(seconds: 16);

  /// The steps of it, the language heard after the third word.
  static List<LiveTextStep> get steps {
    final moments = <Duration>{
      for (final (end, _) in _spoken) ...[
        _seconds(end) + _heardAfter,
        _seconds(end) + _standsAfter,
      ],
    }.toList()..sort();
    return [
      for (final at in moments)
        (at: at, does: (session) => session.hear(_textAt(at))),
      (
        at: _seconds(_spoken[2].$1) + _heardAfter,
        does: (session) => session.tellSpeech(
          (speech) =>
              speech.copyWith(language: () => const SpokenLanguage('en')),
        ),
      ),
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  static Duration _seconds(double seconds) =>
      Duration(microseconds: (seconds * 1e6).round());

  static SpokenText _textAt(Duration at) {
    var start = Duration.zero;
    final words = <SpokenWord>[];
    for (final (end, word) in _spoken) {
      if (_seconds(end) + _heardAfter > at) break;
      final forms = word.split('|');
      final stands = _seconds(end) + _standsAfter <= at;
      words.add(
        SpokenWord(
          '${words.isEmpty ? '' : ' '}${stands ? forms.last : forms.first}',
          start: start,
          end: _seconds(end),
        ),
      );
      start = _seconds(end);
    }
    return SpokenText(words);
  }
}
