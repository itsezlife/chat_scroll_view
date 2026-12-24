/// The demo's edit model: what a pending edit makes a message, and what it
/// goes back to, as the outbox's `ChatEdits` journals it.
///
/// ## Format
///
/// UTF-8 JSON, one object:
///
/// | Key | Type | Meaning |
/// | --- | --- | --- |
/// | `body` | string | [DemoMessageEdit.body] |
/// | `editedAt` | int or absent | [DemoMessageEdit.editedAt], microseconds since the epoch, UTC; absent for a message never edited |
/// | `media` | list or absent | [DemoMessageEdit.media], an object per item; absent for null |
///
/// Each item:
///
/// | Key | Type | Meaning |
/// | --- | --- | --- |
/// | `item` | object | [DemoEditItem.shown], as `MediaItemCodec` writes it |
/// | `outgoing` | object or absent | [DemoEditItem.outgoing], as `DemoOutgoingItemCodec` writes it |
/// | `upload` | object or absent | [DemoEditItem.upload] |
///
/// An upload:
///
/// | Key | Type | Meaning |
/// | --- | --- | --- |
/// | `from` | string | `prepare`, `prepared` or `remote`: the `PublishSource` |
/// | `input`, `intent` | objects | `prepare` only: `PreparationInputCodec`'s and `PreparationIntentCodec`'s forms |
/// | `file` | object | `prepared` only: `PreparedMediaCodec`'s form |
/// | `fingerprint` | string or absent | [DemoEditUpload.fingerprint] |
///
/// The decoder throws a [FormatException] naming the field for a missing
/// or mistyped one, and for bytes that are no JSON object.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_payload.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

/// A message as an edit makes it (or as the server holds it, for an edit's
/// base): its markdown [body], its [media] and when it was last edited, null
/// for a message never edited (its "edited" mark is off).
@immutable
final class DemoMessageEdit {
  /// An edit to [body] and [media], at [editedAt].
  const DemoMessageEdit({required this.body, this.editedAt, this.media});

  /// The markdown body.
  final String body;

  /// When it was last edited; null for never.
  final DateTime? editedAt;

  /// The message's media, in its order; null for an edit journaled before
  /// edits knew the media, which leaves it as it is.
  final List<DemoEditItem>? media;

  /// The items this edit brings to the server.
  Iterable<DemoEditItem> get uploads =>
      (media ?? const []).where((item) => item.upload != null);

  /// The media keys of the user's own items among [media].
  Set<MediaKey> get outgoingKeys => {
    for (final item in media ?? const <DemoEditItem>[])
      ?item.outgoing?.mediaKey,
  };

  /// What a row showing [row] shows of this version: each item as this
  /// version has it, in the row's place. An item the row no longer has was
  /// taken out meanwhile and stays out, unless this version added it to
  /// [base].
  List<MediaItem> mediaOver(List<MediaItem> row, {DemoMessageEdit? base}) {
    final media = this.media;
    if (media == null) return row;
    final byId = {for (final item in media) item.shown.id: item.shown};
    final there = {for (final item in row) item.id};
    final before = switch (base?.media) {
      final items? => {for (final item in items) item.shown.id},
      null => null,
    };
    return [
      for (final item in row) ?byId[item.id],
      if (before != null)
        for (final item in media)
          if (!there.contains(item.shown.id) && !before.contains(item.shown.id))
            item.shown,
    ];
  }

  /// [row] with the spoilers this version has otherwise than [base], and
  /// nothing else of it: what an edit that brings no media does to a row.
  List<MediaItem> spoilersOver(
    List<MediaItem> row, {
    required DemoMessageEdit base,
  }) {
    final before = {
      for (final item in base.media ?? const <DemoEditItem>[])
        item.shown.id: item.shown.spoiler,
    };
    final changed = {
      for (final item in media ?? const <DemoEditItem>[])
        if (before[item.shown.id] case final was?
            when was != item.shown.spoiler)
          item.shown.id: item.shown.spoiler,
    };
    return [
      for (final item in row)
        switch (changed[item.id]) {
          final spoiler? => DemoEditItem.hiding(item, spoiler: spoiler),
          null => item,
        },
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is DemoMessageEdit &&
      other.body == body &&
      other.editedAt == editedAt &&
      listEquals(other.media, media);

  @override
  int get hashCode =>
      Object.hash(body, editedAt, Object.hashAll(media ?? const []));

  // The body is the user's content.
  @override
  String toString() =>
      'DemoMessageEdit(${body.length} chars, ${media?.length} items)';
}

/// One media item of a message under an edit.
@immutable
final class DemoEditItem {
  /// An item the row shows as [shown].
  const DemoEditItem({required this.shown, this.outgoing, this.upload});

  /// The item as the message's cells take it.
  final MediaItem shown;

  /// What the server keeps of the item, when the user sent it.
  final DemoOutgoingItem? outgoing;

  /// Where its bytes come from, for an item the edit brings; null for one
  /// the server has.
  final DemoEditUpload? upload;

  /// This item behind a spoiler, or not.
  DemoEditItem withSpoiler({required bool spoiler}) => DemoEditItem(
    shown: hiding(shown, spoiler: spoiler),
    outgoing: outgoing?.withSpoiler(spoiler: spoiler),
    upload: upload,
  );

  /// [item] behind a spoiler, or not.
  static MediaItem hiding(MediaItem item, {required bool spoiler}) => MediaItem(
    id: item.id,
    descriptor: item.descriptor,
    kind: item.kind,
    spoiler: spoiler,
  );

  @override
  bool operator ==(Object other) =>
      other is DemoEditItem &&
      other.shown == shown &&
      other.outgoing == outgoing &&
      other.upload == upload;

  @override
  int get hashCode => Object.hash(shown, outgoing, upload);

  @override
  String toString() => 'DemoEditItem($shown, upload: ${upload != null})';
}

/// Where the bytes of an item an edit brings come from. Kept with the edit,
/// so another edit made after a restart can bring the item again.
@immutable
final class DemoEditUpload {
  /// Uploaded from [source], known to the reuse table by [fingerprint].
  const DemoEditUpload(this.source, {this.fingerprint});

  /// What the publish job takes the item from.
  final PublishSource source;

  /// See `OutgoingSendItem.fingerprint`.
  final String? fingerprint;

  @override
  bool operator ==(Object other) =>
      other is DemoEditUpload &&
      other.source == source &&
      other.fingerprint == fingerprint;

  @override
  int get hashCode => Object.hash(source, fingerprint);

  // A source names a path of the user's.
  @override
  String toString() => 'DemoEditUpload(${source.runtimeType})';
}

/// [DemoMessageEdit] to the bytes `ChatEdits` journals, and back; see the
/// library docs for the format.
final class DemoMessageEditCodec extends OutgoingPayloadCodec<DemoMessageEdit> {
  /// The codec.
  const DemoMessageEditCodec();

  @override
  Converter<DemoMessageEdit, Uint8List> get encoder => const _Encoder();

  @override
  Converter<Uint8List, DemoMessageEdit> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String body = 'body';
  static const String editedAt = 'editedAt';
  static const String media = 'media';
  static const String item = 'item';
  static const String outgoing = 'outgoing';
  static const String upload = 'upload';
  static const String from = 'from';
  static const String input = 'input';
  static const String intent = 'intent';
  static const String file = 'file';
  static const String fingerprint = 'fingerprint';
}

abstract final class _From {
  static const String prepare = 'prepare';
  static const String prepared = 'prepared';
  static const String remote = 'remote';
}

final class _Encoder extends Converter<DemoMessageEdit, Uint8List> {
  const _Encoder();

  @override
  Uint8List convert(DemoMessageEdit input) => utf8.encode(
    jsonEncode({
      _Key.body: input.body,
      if (input.editedAt case final at?)
        _Key.editedAt: at.toUtc().microsecondsSinceEpoch,
      if (input.media case final media?)
        _Key.media: [for (final item in media) _item(item)],
    }),
  );

  static Map<String, Object?> _item(DemoEditItem input) => {
    _Key.item: const MediaItemCodec().encode(input.shown),
    if (input.outgoing case final outgoing?)
      _Key.outgoing: const DemoOutgoingItemCodec().encode(outgoing),
    if (input.upload case final upload?) _Key.upload: _upload(upload),
  };

  static Map<String, Object?> _upload(DemoEditUpload input) => {
    ...switch (input.source) {
      PublishSource$Prepare(:final input, :final intent) => {
        _Key.from: _From.prepare,
        _Key.input: const PreparationInputCodec().encode(input),
        _Key.intent: const PreparationIntentCodec().encode(intent),
      },
      PublishSource$Prepared(:final media) => {
        _Key.from: _From.prepared,
        _Key.file: const PreparedMediaCodec().encode(media),
      },
      PublishSource$Remote() => {_Key.from: _From.remote},
    },
    _Key.fingerprint: ?input.fingerprint,
  };
}

final class _Decoder extends Converter<Uint8List, DemoMessageEdit> {
  const _Decoder();

  @override
  DemoMessageEdit convert(Uint8List input) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(input));
    } on FormatException catch (error) {
      throw FormatException('A message edit is not UTF-8 JSON', error.source);
    }
    final json = switch (decoded) {
      final Map<String, Object?> map => map,
      _ => throw const FormatException('A message edit is a JSON object'),
    };
    return DemoMessageEdit(
      body: _text(json, _Key.body),
      editedAt: switch (json[_Key.editedAt]) {
        null => null,
        final int micros => DateTime.fromMicrosecondsSinceEpoch(
          micros,
          isUtc: true,
        ),
        final value => throw FormatException(
          'A message edit\'s "${_Key.editedAt}" is an int',
          value,
        ),
      },
      media: switch (json[_Key.media]) {
        null => null,
        final List<Object?> items => [
          for (final item in items)
            switch (item) {
              final Map<String, Object?> item => _item(item),
              _ => throw const FormatException(
                'A message edit\'s "${_Key.media}" holds objects',
              ),
            },
        ],
        final value => throw FormatException(
          'A message edit\'s "${_Key.media}" is a list',
          value,
        ),
      },
    );
  }

  static DemoEditItem _item(Map<String, Object?> json) => DemoEditItem(
    shown: _nested(json, _Key.item, const MediaItemCodec()),
    outgoing: json.containsKey(_Key.outgoing)
        ? _nested(json, _Key.outgoing, const DemoOutgoingItemCodec())
        : null,
    upload: switch (json[_Key.upload]) {
      null => null,
      final Map<String, Object?> upload => _upload(upload),
      _ => throw const FormatException(
        'A message edit\'s "${_Key.upload}" is an object',
      ),
    },
  );

  static DemoEditUpload _upload(Map<String, Object?> json) => DemoEditUpload(
    switch (_text(json, _Key.from)) {
      _From.prepare => PublishSource.prepare(
        _nested(json, _Key.input, const PreparationInputCodec()),
        _nested(json, _Key.intent, const PreparationIntentCodec()),
      ),
      _From.prepared => PublishSource.prepared(
        _nested(json, _Key.file, const PreparedMediaCodec()),
      ),
      _From.remote => const PublishSource.remote(),
      final from => throw FormatException(
        'A message edit\'s "${_Key.from}" is not known',
        from,
      ),
    },
    fingerprint: json.containsKey(_Key.fingerprint)
        ? _text(json, _Key.fingerprint)
        : null,
  );

  static String _text(Map<String, Object?> json, String key) =>
      switch (json[key]) {
        final String text => text,
        final value => throw FormatException(
          'A message edit needs a string "$key"',
          value,
        ),
      };

  static T _nested<T>(
    Map<String, Object?> json,
    String key,
    Codec<T, Map<String, Object?>> codec,
  ) {
    final value = switch (json[key]) {
      final Map<String, Object?> value => value,
      _ => throw FormatException('A message edit needs an object "$key"'),
    };
    try {
      return codec.decode(value);
    } on FormatException catch (error) {
      throw FormatException('A message edit\'s "$key": ${error.message}');
    }
  }
}
