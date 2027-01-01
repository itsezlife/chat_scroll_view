import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:chat_ui/chat_ui.dart' show KeptTranscript, TranscriptStore;
import 'package:content_model/content_model.dart'
    show
        ContentKey,
        KeyValueStore,
        LatestMap,
        TranscribedLanguage,
        TranscribedWord,
        WriteBehindRecord;
import 'package:mpx_core/mpx_core.dart' show SpeechPlace;

/// The transcripts asked for on this device, over a restart: one that was heard
/// is not heard again, wherever and by whom it was.
///
/// Each is of a recording, not of a message: the same voice forwarded has
/// its words already. They are the device's, so the account's server and its
/// cache know nothing of them, and few enough for one record; another
/// account's are dropped.
final class KeptTranscripts implements TranscriptStore {
  /// Those of [account], kept in [storage]: the [most] newest.
  KeptTranscripts({
    required KeyValueStore storage,
    required AccountCacheOwner account,
    int most = 200,
  }) : _storage = storage,
       _account = account,
       _kept = LatestMap(limit: most);

  final KeyValueStore _storage;
  final AccountCacheOwner _account;
  final LatestMap<ContentKey, KeptTranscript> _kept;
  AccountCacheOwner? _$owner;
  Future<void>? _$loading;
  bool _$isLoaded = false;

  late final WriteBehindRecord<KeptTranscriptsRecord> _record =
      WriteBehindRecord(
        namespace: 'transcripts',
        key: 'kept',
        version: 1,
        holdsUserText: true,
        codec: const KeptTranscriptsCodec(),
        current: () => (
          owner: _account.withUserOf(_$owner),
          kept: Map.fromEntries(_kept.entries),
        ),
        isOurs: (record) => record.owner.sameLogAs(_account),
        merge: (record) {
          _$owner = record.owner;
          _kept.addOlder(record.kept.entries);
        },
      );

  /// Whether what was kept is read.
  bool get isLoaded => _$isLoaded;

  /// Reads what was kept, once. One that cannot be read leaves none.
  Future<void> load() => _$loading ??= _record
      .load(_storage)
      .whenComplete(() => _$isLoaded = true);

  /// What was heard in the recording [key], or null: at once after [load], and
  /// once that is done before it.
  @override
  FutureOr<KeptTranscript?> read(ContentKey key) =>
      _$isLoaded ? _kept[key] : load().then((_) => _kept[key]);

  /// Keeps what was heard in [key]; done once it is stored. One that cannot
  /// be stored is there until the app closes.
  @override
  Future<void> keep(ContentKey key, KeptTranscript transcript) async {
    await load();
    _kept.keep(key, transcript);
    await _record.changed();
  }
}

/// The transcripts of the account `owner`, the oldest first.
typedef KeptTranscriptsRecord = ({
  AccountCacheOwner owner,
  Map<ContentKey, KeptTranscript> kept,
});

/// [KeptTranscriptsRecord] ↔ its stored text.
///
/// A JSON object:
///
/// | Field | |
/// | --- | --- |
/// | `owner` | the account ([AccountCacheOwner.text]) |
/// | `kept` | the transcripts, oldest first |
///
/// A transcript:
///
/// | Field | |
/// | --- | --- |
/// | `key` | the recording ([ContentKey.encoded]) |
/// | `text` | the text |
/// | `words` | start, end and milliseconds of each word, in one list |
/// | `ends` | the milliseconds each word is over at, or null; left out when no word has one |
/// | `language` | its tag; left out when it is not known |
/// | `place` | [SpeechPlace.name]; left out when it is not known |
/// | `writer` | [KeptTranscript.writer]; left out when it is not known |
///
/// The first three are all an earlier build wrote, and all it reads: the rest
/// came without a new version, so records pass between the two both ways.
///
/// A transcript that does not read is left out; decoding throws a
/// [FormatException] for a text that is no such record.
final class KeptTranscriptsCodec extends Codec<KeptTranscriptsRecord, String> {
  /// Creates the codec.
  const KeptTranscriptsCodec();

  @override
  Converter<KeptTranscriptsRecord, String> get encoder =>
      const _KeptTranscriptsEncoder().fuse(json.encoder);

  @override
  Converter<String, KeptTranscriptsRecord> get decoder =>
      json.decoder.fuse(const _KeptTranscriptsDecoder());
}

abstract final class _Key {
  static const String owner = 'owner';
  static const String kept = 'kept';
  static const String key = 'key';
  static const String text = 'text';
  static const String words = 'words';
  static const String ends = 'ends';
  static const String language = 'language';
  static const String place = 'place';
  static const String writer = 'writer';
}

final class _KeptTranscriptsEncoder
    extends Converter<KeptTranscriptsRecord, Object?> {
  const _KeptTranscriptsEncoder();

  @override
  Map<String, Object?> convert(KeptTranscriptsRecord input) => {
    _Key.owner: input.owner.text,
    _Key.kept: [
      for (final MapEntry(:key, :value) in input.kept.entries)
        {
          _Key.key: key.encoded,
          _Key.text: value.text,
          _Key.words: [
            for (final word in value.words) ...[
              word.start,
              word.end,
              word.from.inMilliseconds,
            ],
          ],
          if (value.words.any((word) => word.to != null))
            _Key.ends: [
              for (final word in value.words) word.to?.inMilliseconds,
            ],
          _Key.language: ?value.language?.tag,
          _Key.place: ?value.place?.name,
          _Key.writer: ?value.writer,
        },
    ],
  };
}

final class _KeptTranscriptsDecoder
    extends Converter<Object?, KeptTranscriptsRecord> {
  const _KeptTranscriptsDecoder();

  @override
  KeptTranscriptsRecord convert(Object? input) => switch (input) {
    {_Key.owner: final String owner, _Key.kept: final List<Object?> kept} => (
      owner:
          AccountCacheOwner.tryParse(owner) ??
          (throw const FormatException('Transcripts of no account')),
      kept: {
        for (final one in kept)
          if (one case {
            _Key.key: final String encoded,
            _Key.text: final String text,
            _Key.words: final List<Object?> words,
          })
            ?ContentKey.tryParse(encoded): KeptTranscript(
              text,
              words: _wordsOf(
                [...words.whereType<int>()],
                text.length,
                ends: switch (one[_Key.ends]) {
                  final List<Object?> ends => ends,
                  _ => const [],
                },
              ),
              language: switch (one[_Key.language]) {
                final String tag => TranscribedLanguage(tag),
                _ => null,
              },
              place: switch (one[_Key.place]) {
                final String name => SpeechPlace.values.asNameMap()[name],
                _ => null,
              },
              writer: switch (one[_Key.writer]) {
                final String writer => writer,
                _ => null,
              },
            ),
      },
    ),
    _ => throw const FormatException('Not a record of transcripts'),
  };

  static List<TranscribedWord> _wordsOf(
    List<int> numbers,
    int length, {
    required List<Object?> ends,
  }) => [
    for (var i = 0; i + 2 < numbers.length; i += 3)
      if (numbers[i] >= 0 && numbers[i + 1] <= length)
        TranscribedWord(
          start: numbers[i],
          end: numbers[i + 1],
          from: Duration(milliseconds: numbers[i + 2]),
          to: switch (ends.elementAtOrNull(i ~/ 3)) {
            final int end => Duration(milliseconds: end),
            _ => null,
          },
        ),
  ];
}
