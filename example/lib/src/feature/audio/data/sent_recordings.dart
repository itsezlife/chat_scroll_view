import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/audio/platform/recorded_files.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_content_source.dart';
import 'package:content_assets/content_assets.dart' show MediaKeyContent;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show FetchedContent, MediaKey;
import 'package:mpx_player/mpx_player.dart';

/// What this device knows of the user's own recordings: where the page holds
/// one, and how loud a voice was and what may be opened only once, which the
/// messages of earlier builds do not say.
///
/// It tells its listeners when what earlier runs sent is read.
final class SentRecordings extends ChangeNotifier
    implements LocalContentSource {
  /// Nothing known yet; [load] reads what earlier runs sent. [read] reads the
  /// page's own object a recording is in; null for one that is gone.
  SentRecordings({Future<Uint8List?> Function(Uri page)? read})
    : _read = read ?? $recordingBytes;

  final Future<Uint8List?> Function(Uri page) _read;

  /// How many recordings are remembered; the oldest makes room.
  static const int limit = 500;

  static const String _namespace = 'sent_recordings';
  static const String _name = 'recordings';
  static const int _version = 1;

  final Map<String, Uri> _$pages = {};

  // By the content's key, the oldest first.
  final Map<String, _Recording> _$known = {};
  final Expando<MediaItem> _$described = Expando('described');
  KeyValueStore? _$storage;
  Future<void> _$writing = Future.value();
  bool _$dirty = false;
  bool _$disposed = false;

  /// Reads what [storage] has, and keeps there from now on.
  Future<void> load(KeyValueStore storage) async {
    try {
      final stored = await storage.read(_namespace, _name);
      if (_$disposed) return;
      if (stored?.version == _version) {
        final here = Map.of(_$known);
        _$known
          ..clear()
          ..addAll(_decode(stored!.value))
          ..addAll(here);
      }
    } on Exception {
      if (_$disposed) return;
      // What this run sends is known all the same.
    }
    _$storage = storage;
    _write();
    notifyListeners();
  }

  /// Keeps what the recording [item] is, by its content's key. [page] is the
  /// page's own object that holds it, where it is no file.
  void keep(MediaItem item, {Uri? page}) {
    final key = item.descriptor.key.encoded;
    if (page != null) _$pages[key] = page;
    _$known
      ..remove(key)
      ..[key] = (
        waveform: switch (item.audio) {
          AudioDetails$Voice(:final waveform) => waveform,
          _ => null,
        },
        isOnce: item.lifetime == MediaLifetime.once,
      );
    if (_$known.length > limit) _$known.remove(_$known.keys.first);
    _write();
  }

  /// [items] with what is known of the recordings among them; the same list
  /// when nothing is.
  List<MediaItem> described(List<MediaItem> items) {
    if (_$known.isEmpty) return items;
    if (!items.any(_isKnown)) return items;
    return [
      for (final item in items)
        _isKnown(item) ? _$described[item] ??= _describe(item) : item,
    ];
  }

  /// The recordings the page holds, everything else as [otherwise] says.
  PlayerSourcesOf route(PlayerSourcesOf otherwise) =>
      (key) => switch (_$pages[key.contentKey?.encoded]) {
        final page? => Future.value([PlayerSource.local(page)]),
        null => otherwise(key),
      };

  /// The recording [key] names, where the page holds it: a recording in a
  /// file is the outgoing media's to lend.
  @override
  Future<FetchedContent?> localContentOf(MediaKey key) async =>
      switch (_$pages[key.contentKey?.encoded]) {
        final page? => switch (await _read(page)) {
          final bytes? => FetchedContent.bytes(bytes),
          null => null,
        },
        null => null,
      };

  bool _isKnown(MediaItem item) =>
      (item.kind == MediaItemKind.voice || item.kind == MediaItemKind.round) &&
      _$known.containsKey(item.descriptor.key.encoded);

  MediaItem _describe(MediaItem item) {
    final (:waveform, :isOnce) = _$known[item.descriptor.key.encoded]!;
    return MediaItem(
      id: item.id,
      kind: item.kind,
      descriptor: item.descriptor,
      spoiler: item.spoiler,
      audio: waveform == null ? item.audio : AudioDetails.voice(waveform),
      lifetime: isOnce ? MediaLifetime.once : item.lifetime,
    );
  }

  void _write() {
    _$dirty = true;
    _$writing = _$writing.then((_) async {
      final storage = _$storage;
      if (!_$dirty || storage == null) return;
      _$dirty = false;
      try {
        await storage.write(
          _namespace,
          _name,
          StoredValue(_encode(), version: _version),
        );
      } on Exception {
        // The next change writes it all.
      }
    });
  }

  String _encode() => jsonEncode({
    for (final MapEntry(:key, value: (:waveform, :isOnce)) in _$known.entries)
      key: [
        if (waveform == null) '' else base64Encode(waveform.bytes),
        if (isOnce) 1,
      ],
  });

  static Map<String, _Recording> _decode(String text) {
    try {
      return {
        for (final MapEntry(:key, :value)
            in (jsonDecode(text) as Map<String, Object?>).entries)
          if (value case [final String waveform, ...final rest])
            key: (
              waveform: waveform.isEmpty
                  ? null
                  : Waveform(base64Decode(waveform)),
              isOnce: rest.isNotEmpty,
            ),
      };
    } on Object {
      return const {};
    }
  }

  @override
  void dispose() {
    _$disposed = true;
    super.dispose();
  }
}

typedef _Recording = ({Waveform? waveform, bool isOnce});
