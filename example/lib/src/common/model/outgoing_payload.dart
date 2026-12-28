import 'dart:convert';
import 'dart:typed_data';

import 'package:chat_capabilities/chat_capabilities.dart' show CapabilityAction;
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:content_assets/content_assets.dart'
    show ContentDescriptorMedia, MediaKeyContent;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:meta/meta.dart';
import 'package:mpx_core/mpx_core.dart';

/// The app's message model as the outbox keeps it in a publish job: who
/// sends, the markdown body as the composer encoded it, and the rest of the
/// message the bubbles read (its [linkPreview] and [invertMedia]).
///
/// Typed through and through: the wire form of the link preview fields
/// (`LinkPreviewWire`'s) is the codec's and the boundaries' ([extras],
/// [OutgoingPayload.fromWire]), never a map held here.
///
/// A media send's body is its caption; [items] say what each item is, so
/// the row shows it as media before the server has it, after a restart
/// too. The items' bytes are the job's.
@immutable
final class OutgoingPayload {
  /// A payload of [body] from [sender], with its [linkPreview],
  /// [invertMedia] and [items], stamped [sentAt].
  const OutgoingPayload({
    required this.sender,
    required this.body,
    this.linkPreview,
    this.invertMedia = false,
    this.items = const [],
    this.sentAt,
  });

  /// A payload whose link preview fields come in their wire form
  /// ([extras], a message map in `LinkPreviewWire`'s form), as the chat's
  /// screen and the server hand them; other keys of the map are not the
  /// payload's.
  factory OutgoingPayload.fromWire({
    required String sender,
    required String body,
    Map<String, Object?> extras = const {},
    List<OutgoingMediaItem> items = const [],
    DateTime? sentAt,
  }) => OutgoingPayload(
    sender: sender,
    body: body,
    linkPreview: LinkPreviewWire.readLinkPreview(extras),
    invertMedia: LinkPreviewWire.readInvertMedia(extras),
    items: items,
    sentAt: sentAt,
  );

  /// Who sends it: the signed-in user.
  final String sender;

  /// The markdown body, as stored.
  final String body;

  /// The message's link preview, if it has one.
  final MessageLinkPreview? linkPreview;

  /// Whether the message puts its media above its text.
  final bool invertMedia;

  /// The link preview fields in their wire form, for a row's payload and
  /// the server: empty when there is nothing to say.
  Map<String, Object?> get extras {
    final wire = <String, Object?>{};
    LinkPreviewWire.write(
      wire,
      linkPreview: linkPreview,
      invertMedia: invertMedia,
    );
    return wire;
  }

  /// What each media item of the message is, in the send's order.
  final List<OutgoingMediaItem> items;

  /// The right a send of it asks for: its first item's kind's own, or text's.
  CapabilityAction get action => switch (items.firstOrNull?.kind) {
    null => CapabilityAction.sendText,
    MediaItemKind.video => CapabilityAction.sendVideo,
    MediaItemKind.animation => CapabilityAction.sendAnimation,
    MediaItemKind.file => CapabilityAction.sendFile,
    MediaItemKind.audio => CapabilityAction.sendAudio,
    MediaItemKind.voice => CapabilityAction.sendVoice,
    MediaItemKind.round => CapabilityAction.sendRoundVideo,
    _ => CapabilityAction.sendPhoto,
  };

  /// The time the row shows until the server stores the message: the
  /// server's clock as the device reckoned it at the send
  /// (`OutgoingClock.stamp`), in UTC. Kept with the message, so a row put
  /// back after a restart shows the time it was sent, not the restart's.
  /// Null for a payload written before stamps were kept.
  final DateTime? sentAt;

  /// This payload with [body] in place of its own: an edit made before the
  /// message went to the server, which its send carries.
  OutgoingPayload withBody(String body) => OutgoingPayload(
    sender: sender,
    body: body,
    linkPreview: linkPreview,
    invertMedia: invertMedia,
    items: items,
    sentAt: sentAt,
  );

  /// This payload with [items] in place of its own.
  OutgoingPayload withItems(List<OutgoingMediaItem> items) => OutgoingPayload(
    sender: sender,
    body: body,
    linkPreview: linkPreview,
    invertMedia: invertMedia,
    items: items,
    sentAt: sentAt,
  );

  @override
  bool operator ==(Object other) =>
      other is OutgoingPayload &&
      other.sender == sender &&
      other.body == body &&
      other.linkPreview == linkPreview &&
      other.invertMedia == invertMedia &&
      listEquals(other.items, items) &&
      other.sentAt == sentAt;

  @override
  int get hashCode => Object.hash(
    sender,
    body,
    linkPreview,
    invertMedia,
    Object.hashAll(items),
    sentAt,
  );

  // The body is user content: it stays out of logs.
  @override
  String toString() =>
      'OutgoingPayload(${body.length} chars, '
      'link preview ${linkPreview != null}, ${items.length} items)';
}

/// What one media item of an outgoing message is, as the picker knew it:
/// enough for the row to show it as media until the server has it.
@immutable
final class OutgoingMediaItem {
  /// The item cached and uploaded under [mediaKey] (a key
  /// `OutgoingMedia.mint` gave), shown as [kind], its picture from
  /// [source].
  const OutgoingMediaItem({
    required this.mediaKey,
    required this.kind,
    this.width,
    this.height,
    this.byteSize,
    this.duration,
    this.fileName,
    this.mimeType,
    this.source,
    this.form,
    this.isMade = false,
    this.spoiler = false,
    this.preview,
    this.audio,
    this.lifetime = MediaLifetime.none,
  });

  /// The local content key a send item's [mediaKey] is cached under: the
  /// content key the media key names (`content_assets`' mapping), so a
  /// cell reading the row's item tracks the upload of that very key. A key
  /// of an earlier build of the app, which names no content key, keeps its
  /// old form.
  static ContentKey localKeyOf(MediaKey mediaKey) =>
      mediaKey.contentKey ??
      ContentKey.document('$localPrefix${mediaKey.encoded}');

  /// What the keys minted on this device start with.
  static const String localPrefix = 'local:';

  /// The thumbnail reference an outgoing item's descriptor carries: the
  /// cell asks the thumbnail part only of a descriptor that names one, and
  /// a video's cell has no other picture until its content plays.
  static const String thumbnailRef = 'outgoing';

  /// The key the item's upload is tracked and its picture cached under.
  final MediaKey mediaKey;

  /// What the item is shown as.
  final MediaItemKind kind;

  /// The pixel width, when known.
  final int? width;

  /// The pixel height, when known.
  final int? height;

  /// The file's size in bytes, when known.
  final int? byteSize;

  /// The running time, when known.
  final Duration? duration;

  /// The file's name. User content: never logged.
  final String? fileName;

  /// The file's MIME type, where what plays it is chosen by it (a sound, a round
  /// video); null for any other item.
  final String? mimeType;

  /// Where the item's picture comes from; null where nothing on the device
  /// holds it (a web blob).
  final OutgoingSource? source;

  /// What the item's content is as a picture when [kind] does not say it: a
  /// photo or video sent as a file is a file row whose square draws its
  /// picture, which only a picture's form decodes. Null takes [kind]'s form.
  final MediaForm? form;

  /// Whether the publish job makes another file of the item than it was picked
  /// as, applying an edit: its row shows how far that is. A video with a chosen
  /// quality alone is told by nothing else ([source] is the original).
  final bool isMade;

  /// Whether the item is hidden behind a spoiler until revealed.
  final bool spoiler;

  /// The item's small preview (`MiniThumbnail.encode`'s form: a PNG at most
  /// 40 px on its long edge, a few hundred bytes to a few KB), made from its
  /// thumbnail when it was sent; null until then, and for an item with no
  /// picture. The message keeps it, as a server keeps a photo's stripped
  /// thumbnail, so the item's cell draws its blur on the first frame after
  /// a restart without reading its source or the preview store.
  final Uint8List? preview;

  /// What only a sound has: a voice's waveform, a track's title, performer and
  /// cover. The message keeps it, so its row is drawn without the file; null
  /// where it is not known.
  final AudioDetails? audio;

  /// How long the item is there once it was opened: a voice, a round video, a
  /// photo or a video opened once, or a picture that stays some seconds.
  final MediaLifetime lifetime;

  /// This item with [preview] as its small preview (none for null).
  OutgoingMediaItem withPreview(Uint8List? preview) =>
      _with(source: source, preview: preview, spoiler: spoiler);

  /// This item with [source] as its source.
  OutgoingMediaItem withSource(OutgoingSource source) =>
      _with(source: source, preview: preview, spoiler: spoiler);

  /// This item behind a spoiler, or not.
  OutgoingMediaItem withSpoiler({required bool spoiler}) =>
      _with(source: source, preview: preview, spoiler: spoiler);

  OutgoingMediaItem _with({
    required OutgoingSource? source,
    required Uint8List? preview,
    required bool spoiler,
  }) => OutgoingMediaItem(
    mediaKey: mediaKey,
    kind: kind,
    width: width,
    height: height,
    byteSize: byteSize,
    duration: duration,
    fileName: fileName,
    mimeType: mimeType,
    source: source,
    form: form,
    isMade: isMade,
    spoiler: spoiler,
    preview: preview,
    audio: audio,
    lifetime: lifetime,
  );

  /// The item as the chat's media cells take it, as [id] and under
  /// [localKey] (the outbox's).
  MediaItem toMediaItem({
    required MediaItemId id,
    required ContentKey localKey,
  }) => MediaItem(
    id: id,
    kind: kind,
    descriptor: _describedAs(localKey),
    spoiler: spoiler,
    audio: audio,
    lifetime: lifetime,
  );

  /// What the item is under its own key, as the app's asset pipeline must
  /// know it: no resolver describes an outgoing key, so without it the
  /// cell's picture fails before any fetch. Null for a key with no content
  /// key (never one `OutgoingMedia.mint` gives).
  MediaDescriptor? get mediaDescriptor => switch (mediaKey.contentKey) {
    final key? => _describedAs(key).mediaDescriptor,
    null => null,
  };

  // What the item's content is as a picture: [form], else its kind's.
  MediaForm get _mediaForm =>
      form ??
      switch (kind) {
        MediaItemKind.video => MediaForm.video,
        MediaItemKind.animation => MediaForm.animatedImage,
        MediaItemKind.photo => MediaForm.still,
        MediaItemKind.file => MediaForm.unknown,
        // `MediaItemKind` is an open set: a custom kind, which the app's
        // picker never makes, has no form of its own.
        MediaItemKind() => MediaForm.unknown,
      };

  ContentDescriptor _describedAs(ContentKey localKey) => ContentDescriptor(
    key: localKey,
    mediaForm: _mediaForm,
    // A video that is an animation plays without sound, over and over.
    semanticKind:
        kind == MediaItemKind.animation && _mediaForm == MediaForm.video
        ? SemanticKind.gif
        : SemanticKind.unknown,
    animated: kind == MediaItemKind.animation,
    size: switch ((width, height)) {
      (final w?, final h?) when w > 0 && h > 0 => ContentSize(w, h),
      _ => null,
    },
    byteSize: byteSize,
    duration: duration,
    fileName: fileName,
    mimeType: mimeType,
    // Only a picture has one: a file row draws a square for a descriptor
    // that names a thumbnail, which a document that is no picture would
    // leave empty in place of its icon.
    thumbnail: switch ((source, _mediaForm)) {
      (null, _) ||
      (_, MediaForm.unknown) ||
      (OutgoingSource$Edited(cover: null), _) => null,
      _ => const ThumbnailRef(thumbnailRef),
    },
    preview: switch (preview) {
      final bytes? => ContentPreview.raster(bytes),
      null => null,
    },
  );

  @override
  bool operator ==(Object other) =>
      other is OutgoingMediaItem &&
      other.mediaKey == mediaKey &&
      other.kind == kind &&
      other.width == width &&
      other.height == height &&
      other.byteSize == byteSize &&
      other.duration == duration &&
      other.fileName == fileName &&
      other.mimeType == mimeType &&
      other.source == source &&
      other.form == form &&
      other.isMade == isMade &&
      other.spoiler == spoiler &&
      other.audio == audio &&
      other.lifetime == lifetime &&
      _sameBytes(other.preview, preview);

  @override
  int get hashCode => Object.hash(
    mediaKey,
    kind,
    width,
    height,
    byteSize,
    duration,
    fileName,
    mimeType,
    source,
    form,
    isMade,
    spoiler,
    preview?.length,
    audio,
    lifetime,
  );

  static bool _sameBytes(Uint8List? a, Uint8List? b) => switch ((a, b)) {
    (null, null) => true,
    (final a?, final b?) => listEquals(a, b),
    _ => false,
  };

  @override
  String toString() => 'OutgoingMediaItem(${mediaKey.encoded}, ${kind.value})';
}

/// [OutgoingPayload] to the bytes a publish job journals, and back.
///
/// ## Format
///
/// UTF-8 JSON, one object:
///
/// | Key | Value |
/// |---|---|
/// | `v` | the format version, `1` |
/// | `sender` | [OutgoingPayload.sender], a string |
/// | `body` | [OutgoingPayload.body], a string |
/// | `extras` | [OutgoingPayload.linkPreview] and [OutgoingPayload.invertMedia] in `LinkPreviewWire`'s form, an object; left out when both say nothing |
/// | `items` | [OutgoingPayload.items], a list of objects; left out when empty, and read as none when absent |
/// | `at` | [OutgoingPayload.sentAt], microseconds since the epoch, UTC; left out when null, and read as null when absent |
///
/// Each item is an object as [OutgoingMediaItemCodec] writes it.
///
/// The bytes outlive the app (the transfer journal keeps them across a
/// restart), so a decode of another version, of a value of the wrong type
/// or of a missing field throws a [FormatException] naming it: the outbox
/// then reads the message as undecodable.
final class OutgoingPayloadCodec$Json
    extends OutgoingPayloadCodec<OutgoingPayload> {
  /// The codec.
  const OutgoingPayloadCodec$Json();

  /// The version every payload written carries.
  static const int version = 1;

  @override
  Converter<OutgoingPayload, Uint8List> get encoder => const _Encoder()
      .fuse(json.encoder)
      .fuse(utf8.encoder)
      .cast<OutgoingPayload, Uint8List>();

  @override
  Converter<Uint8List, OutgoingPayload> get decoder => json
      .fuse(utf8)
      .decoder
      .fuse(const _Decoder())
      .cast<Uint8List, OutgoingPayload>();
}

abstract final class _Key {
  static const String version = 'v';
  static const String sender = 'sender';
  static const String body = 'body';
  static const String extras = 'extras';
  static const String items = 'items';
  static const String sentAt = 'at';
}

final class _Encoder extends Converter<OutgoingPayload, Object?> {
  const _Encoder();

  @override
  Map<String, Object?> convert(OutgoingPayload input) => {
    _Key.version: OutgoingPayloadCodec$Json.version,
    _Key.sender: input.sender,
    _Key.body: input.body,
    if (input.extras case final extras when extras.isNotEmpty)
      _Key.extras: extras,
    if (input.items.isNotEmpty)
      _Key.items: [
        for (final item in input.items)
          const OutgoingMediaItemCodec().encode(item),
      ],
    if (input.sentAt case final at?)
      _Key.sentAt: at.toUtc().microsecondsSinceEpoch,
  };
}

final class _Decoder extends Converter<Object?, OutgoingPayload> {
  const _Decoder();

  @override
  OutgoingPayload convert(Object? input) {
    final map = switch (input) {
      final Map<String, Object?> map => map,
      _ => throw const FormatException('A payload is a JSON object'),
    };
    if (map[_Key.version] != OutgoingPayloadCodec$Json.version) {
      throw FormatException(
        'Unknown payload version "${_Key.version}": ${map[_Key.version]}',
      );
    }
    return OutgoingPayload.fromWire(
      sender: _string(map, _Key.sender),
      body: _string(map, _Key.body),
      extras: switch (map[_Key.extras]) {
        null => const {},
        final Map<String, Object?> extras => extras,
        _ => throw const FormatException(
          'Payload field "${_Key.extras}" is not an object',
        ),
      },
      items: switch (map[_Key.items]) {
        null => const [],
        final List<Object?> items => [
          for (final (index, item) in items.indexed) _item(item, index),
        ],
        _ => throw const FormatException(
          'Payload field "${_Key.items}" is not a list',
        ),
      },
      sentAt: switch (map[_Key.sentAt]) {
        null => null,
        final int micros => DateTime.fromMicrosecondsSinceEpoch(
          micros,
          isUtc: true,
        ),
        _ => throw const FormatException(
          'Payload field "${_Key.sentAt}" is not an integer',
        ),
      },
    );
  }

  // An item's own error names its index in the list.
  static OutgoingMediaItem _item(Object? value, int index) {
    final map = switch (value) {
      final Map<String, Object?> map => map,
      _ => throw FormatException('Payload item $index is not an object'),
    };
    try {
      return const OutgoingMediaItemCodec().decode(map);
    } on FormatException catch (error) {
      throw FormatException('Payload item $index: ${error.message}');
    }
  }

  static String _string(Map<String, Object?> map, String key) =>
      switch (map[key]) {
        final String value => value,
        null => throw FormatException('Payload field "$key" is missing'),
        _ => throw FormatException('Payload field "$key" is not a string'),
      };
}

/// [OutgoingMediaItem] to the JSON object a payload, and the in-process server's
/// copy of a sent message, keep it in, and back.
///
/// ## Format
///
/// | Key | Value |
/// |---|---|
/// | `key` | [OutgoingMediaItem.mediaKey]'s stable form, a string |
/// | `kind` | [OutgoingMediaItem.kind]'s value, a string |
/// | `w`, `h` | the pixel size, integers; each left out when unknown |
/// | `bytes` | the byte size, an integer; left out when unknown |
/// | `ms` | the duration in milliseconds, an integer; left out when unknown |
/// | `name` | the file name, a string; left out when unknown |
/// | `mime` | [OutgoingMediaItem.mimeType], a string; left out when unknown |
/// | `source` | [OutgoingSource.encoded], a string; left out when none |
/// | `form` | [OutgoingMediaItem.form]'s `MediaForm` name, a string; left out when none |
/// | `made` | [OutgoingMediaItem.isMade], a bool; left out when false |
/// | `spoiler` | [OutgoingMediaItem.spoiler], a bool; left out when false |
/// | `waveform` | a voice's, its packed bytes in base64; left out when unknown |
/// | `title`, `performer`, `cover` | a track's tags, strings (the cover its content key's encoded form); each left out when it has none |
/// | `lifetime` | [OutgoingMediaItem.lifetime]: `"once"`, or seconds above zero; left out for an item that stays |
/// | `preview` | [OutgoingMediaItem.preview], base64, a string; left out when none |
///
/// A missing field, or a value of the wrong type, throws a
/// [FormatException] naming the field. An item kept before `preview`, `made`,
/// `spoiler` or `mime` was written reads as one without.
final class OutgoingMediaItemCodec
    extends Codec<OutgoingMediaItem, Map<String, Object?>> {
  /// The codec.
  const OutgoingMediaItemCodec();

  @override
  Converter<OutgoingMediaItem, Map<String, Object?>> get encoder =>
      const _ItemEncoder();

  @override
  Converter<Map<String, Object?>, OutgoingMediaItem> get decoder =>
      const _ItemDecoder();
}

abstract final class _ItemKey {
  static const String key = 'key';
  static const String kind = 'kind';
  static const String width = 'w';
  static const String height = 'h';
  static const String byteSize = 'bytes';
  static const String duration = 'ms';
  static const String name = 'name';
  static const String mimeType = 'mime';
  static const String source = 'source';
  static const String form = 'form';
  static const String made = 'made';
  static const String spoiler = 'spoiler';
  static const String preview = 'preview';
  static const String waveform = 'waveform';
  static const String title = 'title';
  static const String performer = 'performer';
  static const String cover = 'cover';
  static const String lifetime = 'lifetime';

  /// The [lifetime] of an item that is there for one play.
  static const String once = 'once';
}

final class _ItemEncoder
    extends Converter<OutgoingMediaItem, Map<String, Object?>> {
  const _ItemEncoder();

  @override
  Map<String, Object?> convert(OutgoingMediaItem input) => {
    _ItemKey.key: input.mediaKey.encoded,
    _ItemKey.kind: input.kind.value,
    _ItemKey.width: ?input.width,
    _ItemKey.height: ?input.height,
    _ItemKey.byteSize: ?input.byteSize,
    _ItemKey.duration: ?input.duration?.inMilliseconds,
    _ItemKey.name: ?input.fileName,
    _ItemKey.mimeType: ?input.mimeType,
    _ItemKey.source: ?input.source?.encoded,
    _ItemKey.form: ?input.form?.name,
    if (input.isMade) _ItemKey.made: true,
    if (input.spoiler) _ItemKey.spoiler: true,
    if (input.preview case final bytes?) _ItemKey.preview: base64Encode(bytes),
    ...switch (input.audio) {
      AudioDetails$Voice(:final waveform) => {
        _ItemKey.waveform: base64Encode(waveform.bytes),
      },
      AudioDetails$Track(:final title, :final performer, :final cover) => {
        _ItemKey.title: ?title,
        _ItemKey.performer: ?performer,
        _ItemKey.cover: ?cover?.encoded,
      },
      null => const {},
    },
    _ItemKey.lifetime: ?switch (input.lifetime) {
      MediaLifetime$None() => null,
      MediaLifetime$Once() => _ItemKey.once,
      MediaLifetime$Seconds(:final seconds) => seconds,
    },
  };
}

final class _ItemDecoder
    extends Converter<Map<String, Object?>, OutgoingMediaItem> {
  const _ItemDecoder();

  @override
  OutgoingMediaItem convert(Map<String, Object?> input) {
    String text(String key) => switch (input[key]) {
      final String value => value,
      null => throw FormatException('Item has no "$key"'),
      _ => throw FormatException('Item "$key" is not a string'),
    };
    int? integer(String key) => switch (input[key]) {
      null => null,
      final int value => value,
      _ => throw FormatException('Item "$key" is not an int'),
    };
    String? optionalText(String key) => switch (input[key]) {
      null => null,
      final String value => value,
      _ => throw FormatException('Item "$key" is not a string'),
    };
    // Each kind of sound has its own details, and no other item any.
    AudioDetails? audioOf(MediaItemKind kind) => switch (kind) {
      MediaItemKind.voice => switch (optionalText(_ItemKey.waveform)) {
        final bytes? => _parsed(
          () => AudioDetails.voice(Waveform(base64Decode(bytes))),
          _ItemKey.waveform,
        ),
        null => null,
      },
      MediaItemKind.audio => switch ((
        optionalText(_ItemKey.title),
        optionalText(_ItemKey.performer),
        optionalText(_ItemKey.cover),
      )) {
        (null, null, null) => null,
        (final title, final performer, final cover) => AudioDetails.track(
          title: title,
          performer: performer,
          cover: switch (cover) {
            final key? => _parsed(() => ContentKey.parse(key), _ItemKey.cover),
            null => null,
          },
        ),
      },
      _ => null,
    };
    final kind = MediaItemKind.fromValue(text(_ItemKey.kind));
    return OutgoingMediaItem(
      mediaKey: _parsed(() => MediaKey.parse(text(_ItemKey.key)), _ItemKey.key),
      kind: kind,
      width: integer(_ItemKey.width),
      height: integer(_ItemKey.height),
      byteSize: integer(_ItemKey.byteSize),
      duration: switch (integer(_ItemKey.duration)) {
        final ms? => Duration(milliseconds: ms),
        null => null,
      },
      fileName: optionalText(_ItemKey.name),
      mimeType: optionalText(_ItemKey.mimeType),
      source: switch (optionalText(_ItemKey.source)) {
        final source? => _parsed(
          () => OutgoingSource.parse(source),
          _ItemKey.source,
        ),
        null => null,
      },
      form: switch (optionalText(_ItemKey.form)) {
        final name? => _parsed(
          () =>
              MediaForm.values.asNameMap()[name] ??
              (throw FormatException('Unknown form', name)),
          _ItemKey.form,
        ),
        null => null,
      },
      isMade: switch (input[_ItemKey.made]) {
        null => false,
        final bool value => value,
        _ => throw const FormatException(
          'Item "${_ItemKey.made}" is not a bool',
        ),
      },
      spoiler: switch (input[_ItemKey.spoiler]) {
        null => false,
        final bool value => value,
        _ => throw const FormatException(
          'Item "${_ItemKey.spoiler}" is not a bool',
        ),
      },
      preview: switch (optionalText(_ItemKey.preview)) {
        final encoded? => _parsed(
          () => base64Decode(encoded),
          _ItemKey.preview,
        ),
        null => null,
      },
      audio: audioOf(kind),
      lifetime: switch (input[_ItemKey.lifetime]) {
        null => MediaLifetime.none,
        _ItemKey.once => MediaLifetime.once,
        final int seconds when seconds > 0 => MediaLifetime.seconds(seconds),
        _ => throw const FormatException(
          'Item "${_ItemKey.lifetime}" is neither "once" nor seconds',
        ),
      },
    );
  }

  // A value whose own parse fails names the field it was read from.
  static T _parsed<T>(T Function() parse, String key) {
    try {
      return parse();
    } on FormatException catch (error) {
      throw FormatException('Item "$key" is not readable: ${error.message}');
    }
  }
}
