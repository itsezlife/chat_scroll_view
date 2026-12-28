import 'dart:async';
import 'dart:convert';

import 'package:chat_ui/chat_ui.dart'
    show PlayerBarHintRecord, ViewOnceHintStore, ViewOnceKind;
import 'package:content_model/content_model.dart'
    show KeyValueStore, WriteBehindRecord;
import 'package:mpx_core/mpx_core.dart' show RecordHint;

/// How often the hints about sound were shown, over a restart: those of the
/// record button, the one that an item plays once, and the player bar's to
/// hold its speed button.
///
/// The first frame does not wait for them: until they are read they count as
/// this run showed them, and then the higher count of the two holds. They are
/// the device's, whoever uses it.
final class HintCounts implements ViewOnceHintStore {
  /// Counts not read yet; [load] reads them.
  HintCounts();

  final Map<String, int> _$counts = {};
  late final WriteBehindRecord<Map<String, int>> _record = WriteBehindRecord(
    namespace: 'hint_counts',
    key: 'counts',
    version: 1,
    codec: const HintCountsCodec(),
    current: () => _$counts,
    merge: (kept) => kept.forEach((hint, times) {
      if (times > _of(hint)) _$counts[hint] = times;
    }),
  );

  /// Reads what [storage] has, and keeps there from now on.
  Future<void> load(KeyValueStore storage) => _record.load(storage);

  int _of(String hint) => _$counts[hint] ?? 0;

  void _keep(Map<String, int> counts) {
    _$counts.addAll(counts);
    unawaited(_record.changed());
  }

  /// How often [hint] of the record button was shown.
  int ofRecording(RecordHint hint) => _of(_nameOf(hint));

  /// Keeps that [hint] of the record button was shown [times] times.
  void keepRecording(RecordHint hint, int times) =>
      _keep({_nameOf(hint): times});

  static String _nameOf(RecordHint hint) => 'record.${hint.name}';

  @override
  int timesOf({required ViewOnceKind kind, required bool isIncoming}) =>
      _of(_onceName(kind: kind, isIncoming: isIncoming));

  @override
  void shown({required ViewOnceKind kind, required bool isIncoming}) {
    final name = _onceName(kind: kind, isIncoming: isIncoming);
    _keep({name: _of(name) + 1});
  }

  static String _onceName({
    required ViewOnceKind kind,
    required bool isIncoming,
  }) => 'once.${kind.name}.${isIncoming ? 'in' : 'out'}';

  /// What the user has seen of the player bar's hint.
  PlayerBarHintRecord get playerBar =>
      PlayerBarHintRecord(taps: _of('bar.taps'), shown: _of('bar.shown'));
  set playerBar(PlayerBarHintRecord value) =>
      _keep({'bar.taps': value.taps, 'bar.shown': value.shown});
}

/// Counts by the hint's name ↔ their stored text, a JSON object. Decoding
/// throws a [FormatException] for anything else.
final class HintCountsCodec extends Codec<Map<String, int>, String> {
  /// Creates the codec.
  const HintCountsCodec();

  @override
  Converter<Map<String, int>, String> get encoder =>
      const _HintCountsEncoder().fuse(json.encoder);

  @override
  Converter<String, Map<String, int>> get decoder =>
      json.decoder.fuse(const _HintCountsDecoder());
}

final class _HintCountsEncoder extends Converter<Map<String, int>, Object?> {
  const _HintCountsEncoder();

  @override
  Object? convert(Map<String, int> input) => input;
}

final class _HintCountsDecoder extends Converter<Object?, Map<String, int>> {
  const _HintCountsDecoder();

  @override
  Map<String, int> convert(Object? input) => switch (input) {
    final Map<String, Object?> counts => {
      for (final MapEntry(:key, :value) in counts.entries)
        key: switch (value) {
          final int times => times,
          _ => throw const FormatException('A hint has no count'),
        },
    },
    _ => throw const FormatException('Not a record of hints'),
  };
}
