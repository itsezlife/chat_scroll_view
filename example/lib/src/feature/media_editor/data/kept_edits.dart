import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;

import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

/// A picture made in the media editor and kept by the app.
@immutable
final class KeptPicture {
  /// The picture in [file], [width] by [height] pixels.
  const KeptPicture({
    required this.file,
    required this.width,
    required this.height,
    this.color,
    this.animation,
  });

  /// Its file in the edits' folder. Every edit writes a file of a new name,
  /// so one name is one picture.
  final EditFile file;

  /// Its width in pixels.
  final int width;

  /// Its height in pixels.
  final int height;

  /// Its average colour, for a picture that stands behind something.
  final Color? color;

  /// The file of the animation it is when it moves, a video with transparency
  /// of the same size; [file] is its still then.
  final EditFile? animation;

  /// Its files.
  Iterable<EditFile> get files => [file, ?animation];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeptPicture &&
          other.file == file &&
          other.width == width &&
          other.height == height &&
          other.color == color &&
          other.animation == animation;

  @override
  int get hashCode => Object.hash(file, width, height, color, animation);
}

/// What the user made for the app itself: the pictures no message carries.
@immutable
final class KeptEditsRecord {
  /// Creates the record.
  const KeptEditsRecord({
    this.avatar,
    this.wallpaper,
    this.stickers = const [],
  });

  /// The user's profile picture; null without one.
  final KeptPicture? avatar;

  /// The picture behind the chats; null for the app's own wallpaper.
  final KeptPicture? wallpaper;

  /// The stickers the user made, the newest first.
  final List<KeptPicture> stickers;

  /// The files of every picture.
  Set<EditFile> get files => {
    ...?avatar?.files,
    ...?wallpaper?.files,
    for (final sticker in stickers) ...sticker.files,
  };

  /// This record with another [avatar].
  KeptEditsRecord withAvatar(KeptPicture? avatar) =>
      KeptEditsRecord(avatar: avatar, wallpaper: wallpaper, stickers: stickers);

  /// This record with another [wallpaper].
  KeptEditsRecord withWallpaper(KeptPicture? wallpaper) =>
      KeptEditsRecord(avatar: avatar, wallpaper: wallpaper, stickers: stickers);

  /// This record with [sticker] added.
  KeptEditsRecord withSticker(KeptPicture sticker) => KeptEditsRecord(
    avatar: avatar,
    wallpaper: wallpaper,
    stickers: [sticker, ...stickers],
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is KeptEditsRecord &&
          other.avatar == avatar &&
          other.wallpaper == wallpaper &&
          listEquals(other.stickers, stickers);

  @override
  int get hashCode => Object.hash(avatar, wallpaper, Object.hashAll(stickers));
}

/// [KeptEditsRecord] ↔ its stored text.
///
/// ## Format
///
/// A JSON object:
///
/// | Field | Value |
/// | --- | --- |
/// | `avatar` | a picture; absent without one |
/// | `wallpaper` | a picture with its `color`; absent for the app's own |
/// | `stickers` | a list of pictures, the newest first |
///
/// A picture is an object of `file` (a name in the edits' folder), `width` and
/// `height` (whole pixels, at least 1) and, where it has them, `color` (opaque,
/// `rrggbb`) and `animation` (the name of the file it moves in).
///
/// Decoding throws a [FormatException] that names the field which is missing
/// or of another type.
final class KeptEditsCodec extends Codec<KeptEditsRecord, String> {
  /// Creates the codec.
  const KeptEditsCodec();

  @override
  Converter<KeptEditsRecord, String> get encoder =>
      const _KeptEditsEncoder().fuse(json.encoder);

  @override
  Converter<String, KeptEditsRecord> get decoder =>
      json.decoder.fuse(const _KeptEditsDecoder());
}

abstract final class _Key {
  static const String avatar = 'avatar';
  static const String wallpaper = 'wallpaper';
  static const String stickers = 'stickers';
  static const String file = 'file';
  static const String width = 'width';
  static const String height = 'height';
  static const String color = 'color';
  static const String animation = 'animation';
}

final class _KeptEditsEncoder extends Converter<KeptEditsRecord, Object?> {
  const _KeptEditsEncoder();

  @override
  Map<String, Object?> convert(KeptEditsRecord input) => {
    if (input.avatar case final avatar?) _Key.avatar: _picture(avatar),
    if (input.wallpaper case final wallpaper?)
      _Key.wallpaper: _picture(wallpaper),
    _Key.stickers: [for (final sticker in input.stickers) _picture(sticker)],
  };

  static Map<String, Object?> _picture(KeptPicture picture) => {
    _Key.file: picture.file.name,
    _Key.width: picture.width,
    _Key.height: picture.height,
    if (picture.color case final color?)
      _Key.color: (color.toARGB32() & 0xFFFFFF)
          .toRadixString(16)
          .padLeft(6, '0'),
    if (picture.animation case final animation?) _Key.animation: animation.name,
  };
}

final class _KeptEditsDecoder extends Converter<Object?, KeptEditsRecord> {
  const _KeptEditsDecoder();

  static final RegExp _hex = RegExp(r'^[0-9a-f]{6}$');

  @override
  KeptEditsRecord convert(Object? input) {
    final fields = switch (input) {
      final Map<String, Object?> fields => fields,
      _ => throw const FormatException('The kept edits are not an object'),
    };
    final wallpaper = switch (fields[_Key.wallpaper]) {
      null => null,
      final stored => _picture(stored, _Key.wallpaper),
    };
    if (wallpaper != null && wallpaper.color == null) {
      throw const FormatException('"wallpaper.color" is missing');
    }
    return KeptEditsRecord(
      avatar: switch (fields[_Key.avatar]) {
        null => null,
        final stored => _picture(stored, _Key.avatar),
      },
      wallpaper: wallpaper,
      stickers: switch (fields[_Key.stickers]) {
        final List<Object?> stored => [
          for (final sticker in stored) _picture(sticker, _Key.stickers),
        ],
        _ => throw const FormatException('"stickers" is not a list'),
      },
    );
  }

  static KeptPicture _picture(Object? json, String field) {
    if (json is! Map<String, Object?>) {
      throw FormatException('"$field" is not a picture');
    }
    int side(String key) => switch (json[key]) {
      final int side when side > 0 => side,
      _ => throw FormatException('"$field.$key" is no size'),
    };
    EditFile fileIn(String key) => switch (json[key]) {
      final String name when name.isNotEmpty => EditFile(name),
      _ => throw FormatException('"$field.$key" is no name'),
    };
    return KeptPicture(
      file: fileIn(_Key.file),
      animation: switch (json[_Key.animation]) {
        null => null,
        _ => fileIn(_Key.animation),
      },
      width: side(_Key.width),
      height: side(_Key.height),
      color: switch (json[_Key.color]) {
        null => null,
        final String hex when _hex.hasMatch(hex) => Color(
          0xFF000000 | int.parse(hex, radix: 16),
        ),
        _ => throw FormatException('"$field.color" is no colour'),
      },
    );
  }
}

/// The app's [KeptEditsRecord]: its value now, and its one stored record.
///
/// A change is stored before it shows, so what the app draws after a restart
/// is what it drew before. A picture let go of keeps its file until the next
/// start's sweep, as something may still draw it.
final class KeptEdits implements ValueListenable<KeptEditsRecord> {
  KeptEdits._(this._storage, KeptEditsRecord? record)
    : _isRead = record != null,
      _record = ValueNotifier(record ?? const KeptEditsRecord());

  /// The key-value namespace of the record.
  static const String namespace = 'kept_edits';

  /// The key of the record.
  static const String key = 'record';

  /// Where a record that could not be read lies once another was stored.
  static const String unreadKey = 'unread';

  /// The schema version of the record.
  static const int version = 1;

  final KeyValueStore _storage;
  final ValueNotifier<KeptEditsRecord> _record;
  Future<void> _$tail = Future.value();
  bool _isRead;
  bool _isDisposed = false;

  /// Reads the record from [storage]. One that cannot be read shows as
  /// nothing kept; its files stay, as [files] fails then and from then on:
  /// the first change puts it aside as it is.
  static Future<KeptEdits> load(KeyValueStore storage) async {
    KeptEditsRecord? record;
    try {
      record = await _read(storage);
    } on Object catch (error, stackTrace) {
      dev.log(
        'Reading the kept edits failed',
        name: namespace,
        error: error,
        stackTrace: stackTrace,
      );
    }
    return KeptEdits._(storage, record);
  }

  static Future<KeptEditsRecord> _read(KeyValueStore storage) async =>
      switch (await storage.read(namespace, key)) {
        null => const KeptEditsRecord(),
        StoredValue(version: version, :final value) =>
          const KeptEditsCodec().decode(value),
        StoredValue(:final version) => throw FormatException(
          'The kept edits are of version $version',
        ),
      };

  @override
  KeptEditsRecord get value => _record.value;

  @override
  void addListener(VoidCallback listener) => _record.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _record.removeListener(listener);

  /// Every file that is kept, for the sweep. Fails when the record or an
  /// earlier one cannot be read: what it names is not known, so nothing may be
  /// deleted.
  Future<Set<EditFile>> files() async {
    if (await _storage.read(namespace, unreadKey) != null) {
      throw const FormatException('Earlier kept edits could not be read');
    }
    return {...(await _read(_storage)).files, ...value.files};
  }

  /// Stores what [change] makes of the record, then shows it. Fails, with
  /// nothing changed, when it cannot be stored. Changes go one after another.
  Future<void> update(KeptEditsRecord Function(KeptEditsRecord) change) {
    final updated = _$tail.then((_) async {
      if (!_isRead) await _readAgain();
      final next = change(value);
      if (next == value) return;
      await _storage.write(
        namespace,
        key,
        StoredValue(const KeptEditsCodec().encode(next), version: version),
      );
      if (!_isDisposed) _record.value = next;
    });
    _$tail = updated.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return updated;
  }

  // Before the first write: what could not be read at the start is not written
  // over. Fails while the storage does.
  Future<void> _readAgain() async {
    try {
      final record = await _read(_storage);
      if (!_isDisposed) _record.value = record;
    } on FormatException {
      final stored = await _storage.read(namespace, key);
      if (stored != null && await _storage.read(namespace, unreadKey) == null) {
        await _storage.write(namespace, unreadKey, stored);
      }
    }
    _isRead = true;
  }

  /// Ends the notifications.
  void dispose() {
    _isDisposed = true;
    _record.dispose();
  }
}
