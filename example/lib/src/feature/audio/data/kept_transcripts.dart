import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/speech_recogniser.dart';
import 'package:content_model/content_model.dart'
    show ContentKey, KeyValueStore, StoredValue, TranscribedWord;
import 'package:l/l.dart';

/// The transcripts asked for on this device, over a restart: one paid for is
/// not asked for again.
///
/// Each is of a recording, not of a message: the same voice forwarded has
/// its words already. They are the device's, so the account's server and its
/// cache know nothing of them, and few enough for one record; another
/// account's are dropped.
///
/// | Record field | |
/// | --- | --- |
/// | `owner` | the account ([AccountCacheOwner.text]) |
/// | `kept` | oldest first: `key` ([ContentKey.encoded]), `text`, `words` (start, end and milliseconds of each, in one list) |
final class KeptTranscripts {
  /// Those of [account], kept in [storage]: the [most] newest.
  KeptTranscripts({
    required KeyValueStore storage,
    required AccountCacheOwner account,
    this.most = 200,
  }) : _storage = storage,
       _account = account;

  static const String _namespace = 'transcripts';
  static const String _name = 'kept';
  static const int _version = 1;

  final KeyValueStore _storage;
  final AccountCacheOwner _account;

  /// How many are kept.
  final int most;

  // Oldest first.
  final Map<ContentKey, HeardSpeech> _$kept = {};
  AccountCacheOwner? _$owner;
  Future<void>? _$loading;
  Future<void> _$writing = Future.value();
  bool _$isLoaded = false;

  /// Whether what was kept is read.
  bool get isLoaded => _$isLoaded;

  /// Reads what was kept, once. One that cannot be read leaves none.
  Future<void> load() => _$loading ??= _load();

  /// What was heard in the recording [key]; null when it was not asked for,
  /// or is not read yet.
  HeardSpeech? of(ContentKey key) => _$kept[key];

  /// Keeps what was heard in [key]; done once it is stored. One that cannot
  /// be stored is there until the app closes.
  Future<void> keep(ContentKey key, HeardSpeech heard) async {
    await load();
    _$kept
      ..remove(key)
      ..[key] = heard;
    while (_$kept.length > most) {
      _$kept.remove(_$kept.keys.first);
    }
    await (_$writing = _$writing.then((_) => _write()));
  }

  Future<void> _load() async {
    try {
      final stored = await _storage.read(_namespace, _name);
      if (stored != null && stored.version == _version) {
        final (owner, kept) = _decode(stored.value);
        if (owner != null && owner.sameLogAs(_account)) {
          _$owner = owner;
          _$kept.addAll(kept);
        } else {
          await _storage.remove(_namespace, _name);
        }
      }
    } on Object catch (error, stackTrace) {
      // The text of the record is speech: only what kind of failure it was.
      l.w('The transcripts did not read: ${error.runtimeType}', stackTrace);
    }
    _$isLoaded = true;
  }

  Future<void> _write() async {
    try {
      await _storage.write(
        _namespace,
        _name,
        StoredValue(_encode(), version: _version),
      );
    } on Object catch (error, stackTrace) {
      l.w('A transcript was not kept: ${error.runtimeType}', stackTrace);
    }
  }

  String _encode() => jsonEncode({
    'owner': _account.withUserOf(_$owner).text,
    'kept': [
      for (final MapEntry(:key, :value) in _$kept.entries)
        {
          'key': key.encoded,
          'text': value.text,
          'words': [
            for (final word in value.words) ...[
              word.start,
              word.end,
              word.from.inMilliseconds,
            ],
          ],
        },
    ],
  });

  static (AccountCacheOwner?, Map<ContentKey, HeardSpeech>) _decode(
    String record,
  ) => switch (jsonDecode(record)) {
    {'owner': final String owner, 'kept': final List<Object?> kept} => (
      AccountCacheOwner.tryParse(owner),
      {
        for (final one in kept)
          if (one case {
            'key': final String encoded,
            'text': final String text,
            'words': final List<Object?> words,
          })
            ?ContentKey.tryParse(encoded): HeardSpeech(
              text,
              isFinal: true,
              words: _wordsOf(words.cast<int>(), text.length),
            ),
      },
    ),
    _ => throw const FormatException('Not a record of transcripts'),
  };

  static List<TranscribedWord> _wordsOf(List<int> numbers, int length) => [
    for (var i = 0; i + 2 < numbers.length; i += 3)
      if (numbers[i] >= 0 && numbers[i + 1] <= length)
        TranscribedWord(
          start: numbers[i],
          end: numbers[i + 1],
          from: Duration(milliseconds: numbers[i + 2]),
        ),
  ];
}
