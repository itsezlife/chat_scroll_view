import 'dart:async';
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';

/// What the device keeps of the packs and the content the server answered:
/// shown at once at the next launch, whatever the server does meanwhile, and
/// replaced by its answers as they come.
///
/// A copy, never the truth: a record that cannot be read starts empty, and
/// one of another account is dropped ([follow]). It holds the packs the
/// account has, up to [maxPacks] with those looked at since, and up to
/// [maxContent] pieces of content of no pack held.
final class HeldContent {
  HeldContent._(this._store, HeldContentRecord record)
    : _$record = ValueNotifier(record);

  /// Kept for the run alone: nothing is read or written.
  HeldContent.unkept() : this._(null, HeldContentRecord.empty);

  /// The key-value namespace of the record.
  static const String namespace = 'held_content';

  /// The key of the record.
  static const String key = 'record';

  /// How many packs are kept: far more than a panel shows, few enough to be
  /// read at start.
  static const int maxPacks = 100;

  /// How many pieces of content of no pack are kept.
  static const int maxContent = 500;

  /// The most text decoded in place; a longer one goes to another isolate.
  ///
  /// The first frame waits for the record: the rows it draws read what a
  /// sticker is. A quarter of a megabyte is a millisecond or two of a desktop's
  /// core, less than an isolate is worth; a full store is tens of them, beside
  /// the other stores' reads.
  static const int decodedInPlace = 256 * 1024;

  static const int _version = 1;
  static const HeldContentCodec _codec = HeldContentCodec();

  final KeyValueStore? _store;
  final ValueNotifier<HeldContentRecord> _$record;
  Future<void>? _$writing;
  bool _$disposed = false;

  /// Reads what [store] keeps. Never fails.
  static Future<HeldContent> load(KeyValueStore store) async {
    var record = HeldContentRecord.empty;
    try {
      if (await store.read(namespace, key) case StoredValue(
        version: _version,
        :final value,
      )) {
        record = value.length <= decodedInPlace
            ? _codec.decode(value)
            : await compute(_codec.decode, value, debugLabel: 'the kept packs');
      }
    } on Object catch (error, stackTrace) {
      l.w('The kept packs were not read: $error', stackTrace);
    }
    return HeldContent._(store, record);
  }

  /// What is kept now, replaced whole on each change.
  ValueListenable<HeldContentRecord> get record => _$record;

  /// Keeps the content of [account] alone from now on: that of another one is
  /// dropped.
  void follow(String account) {
    if (_$record.value.account == account) return;
    _set(HeldContentRecord(account: account));
  }

  /// The packs the account has are [ids], in the server's order.
  void keepInstalled(List<PackId> ids) {
    final record = _$record.value;
    if (listEquals(record.installed, ids)) return;
    _set(record._with(installed: ids));
  }

  /// Keeps [pack], in place of an older form of it.
  void keepPack(Pack pack) {
    final record = _$record.value;
    if (record.packs[pack.id] == pack) return;
    final packs = {...record.packs}
      ..remove(pack.id)
      ..[pack.id] = pack;
    final kept = record.installed.toSet();
    final extra = packs.length - maxPacks;
    if (extra > 0) {
      packs.keys
          .where((id) => id != pack.id && !kept.contains(id))
          .take(extra)
          .toList()
          .forEach(packs.remove);
    }
    final items = {for (final item in pack.items) item.key};
    _set(
      record._with(
        packs: packs,
        content: {
          for (final MapEntry(:key, :value) in record.content.entries)
            if (!items.contains(key)) key: value,
        },
      ),
    );
  }

  /// The server no longer has the pack [id].
  void forgetPack(PackId id) {
    final record = _$record.value;
    if (!record.packs.containsKey(id)) return;
    _set(record._with(packs: {...record.packs}..remove(id)));
  }

  /// Keeps what [content] is, what a pack held says already left out.
  void keepContent(Iterable<ContentDescriptor> content) {
    final record = _$record.value;
    final fresh = [
      for (final item in content)
        if (record.describe(item.key) != item) item,
    ];
    if (fresh.isEmpty) return;
    final kept = {...record.content};
    for (final item in fresh) {
      kept
        ..remove(item.key)
        ..[item.key] = item;
    }
    if (kept.length > maxContent) {
      kept.keys.take(kept.length - maxContent).toList().forEach(kept.remove);
    }
    _set(record._with(content: kept));
  }

  void _set(HeldContentRecord record) {
    if (_$disposed) return;
    _$record.value = record;
    if (_store case final store?) {
      // One write for all that changes in one go.
      _$writing ??= Future.microtask(() => _write(store));
    }
  }

  Future<void> _write(KeyValueStore store) async {
    HeldContentRecord? written;
    while (!identical(written, _$record.value)) {
      written = _$record.value;
      try {
        await store.write(
          namespace,
          key,
          StoredValue(_codec.encode(written), version: _version),
        );
      } on Object catch (error, stackTrace) {
        l.w('The packs were not kept: $error', stackTrace);
      }
    }
    _$writing = null;
  }

  /// Lets the listeners go. Idempotent; the last record stays readable.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$record.dispose();
  }
}

/// What [HeldContent] keeps, as a value.
@immutable
final class HeldContentRecord {
  /// The packs and the content of [account].
  HeldContentRecord({
    this.account,
    List<PackId> installed = const [],
    Map<PackId, Pack> packs = const {},
    Map<ContentKey, ContentDescriptor> content = const {},
  }) : installed = List.unmodifiable(installed),
       packs = UnmodifiableMapView(packs),
       content = UnmodifiableMapView(content);

  /// Nothing, of no account yet.
  static final HeldContentRecord empty = HeldContentRecord();

  /// Whose content it is; null before any was followed.
  final String? account;

  /// The packs the server said the account has, in its order; one may not be
  /// among [packs] yet.
  final List<PackId> installed;

  /// The packs, by id, the last learned last.
  final Map<PackId, Pack> packs;

  /// The content of no pack here, by key, the last learned last.
  final Map<ContentKey, ContentDescriptor> content;

  late final Map<ContentKey, ContentDescriptor> _$byKey = {
    ...content,
    for (final pack in packs.values)
      for (final item in pack.items) item.key: item,
  };

  /// What [key] is; null for content that is not here.
  ContentDescriptor? describe(ContentKey key) => _$byKey[key];

  /// Everything here, what a pack holds included.
  Iterable<ContentDescriptor> get descriptors => _$byKey.values;

  HeldContentRecord _with({
    List<PackId>? installed,
    Map<PackId, Pack>? packs,
    Map<ContentKey, ContentDescriptor>? content,
  }) => HeldContentRecord(
    account: account,
    installed: installed ?? this.installed,
    packs: packs ?? this.packs,
    content: content ?? this.content,
  );

  static const _packsEqual = MapEquality<PackId, Pack>();
  static const _contentEqual = MapEquality<ContentKey, ContentDescriptor>();

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is HeldContentRecord &&
          other.account == account &&
          listEquals(other.installed, installed) &&
          _packsEqual.equals(other.packs, packs) &&
          _contentEqual.equals(other.content, content);

  @override
  int get hashCode => Object.hash(
    account,
    Object.hashAll(installed),
    _packsEqual.hash(packs),
    _contentEqual.hash(content),
  );
}

/// [HeldContentRecord] ↔ its stored text.
///
/// ## Format
///
/// A JSON object:
///
/// | Field | Value |
/// | --- | --- |
/// | `account` | whose content it is; absent before any was followed |
/// | `installed` | the ids of the account's packs, in order |
/// | `packs` | a list of packs, the last learned last |
/// | `content` | the content of no pack, each as [ContentDescriptorCodec] writes it |
///
/// A pack is an object of `id`, `kind` ([PackKind.value]), `title`, `items`
/// (as `content`) and, where it has them, `cover` ([ContentKey.encoded]) and
/// `official` (`true`).
///
/// Decoding throws a [FormatException] for anything else.
final class HeldContentCodec extends Codec<HeldContentRecord, String> {
  /// Creates the codec.
  const HeldContentCodec();

  @override
  Converter<HeldContentRecord, String> get encoder =>
      const _HeldContentEncoder().fuse(json.encoder);

  @override
  Converter<String, HeldContentRecord> get decoder =>
      json.decoder.fuse(const _HeldContentDecoder());
}

const _$descriptors = ContentDescriptorCodec();

final class _HeldContentEncoder extends Converter<HeldContentRecord, Object?> {
  const _HeldContentEncoder();

  @override
  Map<String, Object?> convert(HeldContentRecord input) => {
    'account': ?input.account,
    'installed': [for (final id in input.installed) id.value],
    'packs': [for (final pack in input.packs.values) _pack(pack)],
    'content': [
      for (final item in input.content.values) _$descriptors.encode(item),
    ],
  };

  static Map<String, Object?> _pack(Pack pack) => {
    'id': pack.id.value,
    'kind': pack.kind.value,
    'title': pack.title,
    'cover': ?pack.cover?.encoded,
    if (pack.official) 'official': true,
    'items': [for (final item in pack.items) _$descriptors.encode(item)],
  };
}

final class _HeldContentDecoder extends Converter<Object?, HeldContentRecord> {
  const _HeldContentDecoder();

  @override
  HeldContentRecord convert(Object? input) => switch (input) {
    {
      'installed': final List<Object?> installed,
      'packs': final List<Object?> packs,
      'content': final List<Object?> content,
    } =>
      HeldContentRecord(
        account: switch (input['account']) {
          final String? account => account,
          _ => throw const FormatException('"account" is no text'),
        },
        installed: [
          for (final id in installed)
            switch (id) {
              final String id => PackId(id),
              _ => throw const FormatException('"installed" holds no id'),
            },
        ],
        packs: {for (final pack in packs.map(_pack)) pack.id: pack},
        content: {for (final item in _items(content)) item.key: item},
      ),
    _ => throw const FormatException('The kept content is of another shape'),
  };

  static Pack _pack(Object? json) => switch (json) {
    {
      'id': final String id,
      'kind': final String kind,
      'title': final String title,
      'items': final List<Object?> items,
    } =>
      Pack(
        id: PackId(id),
        kind: PackKind.values.firstWhere(
          (known) => known.value == kind,
          orElse: () => throw FormatException('No kind of pack is "$kind"'),
        ),
        title: title,
        cover: switch (json['cover']) {
          null => null,
          final String cover => ContentKey.tryParse(cover),
          _ => throw const FormatException('"cover" is no key'),
        },
        official: json['official'] == true,
        items: _items(items),
      ),
    _ => throw const FormatException('"packs" holds no pack'),
  };

  static List<ContentDescriptor> _items(List<Object?> items) => [
    for (final item in items)
      switch (item) {
        final Map<String, Object?> item => _$descriptors.decode(item),
        _ => throw const FormatException('A piece of content is no object'),
      },
  ];
}
