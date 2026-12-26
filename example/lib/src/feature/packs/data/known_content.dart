import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/created_stickers.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundle_fetcher.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/held_content.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle;
import 'package:l/l.dart';
import 'package:mpx_core/mpx_core.dart' show ContentFetcher;

/// The stickers over an empty page: where things are waited for (`empty`),
/// and where a search found none (`notFound`).
typedef NoticeStickers = ({ContentKey empty, ContentKey notFound});

/// What the app knows of a piece of content by its key, one answer for every
/// reader (the pipeline, the panel's recents, the message rules, the chat
/// list's previews): what the device holds of the account's packs, the
/// bundled files beside them ([add]), the corpus, the clips the GIF provider
/// listed this session and the stickers the user made.
///
/// What is not here is asked of the account's server ([resolve]) and kept:
/// [describe] answers it from then on, and [changes] tells.
final class KnownContent implements ContentResolver {
  /// What is in [held], the [corpus] and [giphy], with [items] beside them
  /// and the stickers of [kept]. The server is there once [follow]ed.
  KnownContent({
    HeldContent? held,
    CorpusStickerPack corpus = CorpusStickerPack.none,
    GiphyContent? giphy,
    Iterable<BundledItem> items = const [],
    KeptEdits? kept,
  }) : _held = held ?? HeldContent.unkept(),
       _corpus = corpus,
       _giphy = giphy,
       _kept = kept {
    add(items);
  }

  final HeldContent _held;
  final CorpusStickerPack _corpus;
  final GiphyContent? _giphy;
  final KeptEdits? _kept;
  final Map<ContentKey, BundledItem> _$added = {};

  AccountLibrary? _$server;
  ValueListenable<bool>? _$reachable;
  // Asked for and not answered: asked again once the server is reached.
  final Set<ContentKey> _$missed = {};

  // Which custom emoji stands for an emoji, for the record it was made of.
  (HeldContentRecord, Map<String, ContentKey>)? _$animated;

  /// Tells that something was learned: a reader that showed a key nobody
  /// described looks again.
  Listenable get changes => _held.record;

  /// Knows [items], files of the app bundle that are in no pack, from now on.
  void add(Iterable<BundledItem> items) {
    for (final item in items) {
      _$added[item.key] = item;
    }
  }

  /// Asks [server] for what is not here from now on, and holds the content of
  /// [account] alone. What it did not answer is asked again when [reachable]
  /// turns true.
  void follow(
    AccountLibrary server, {
    required String account,
    ValueListenable<bool>? reachable,
  }) {
    _held.follow(account);
    _$server = server;
    _$reachable?.removeListener(_askAgain);
    _$reachable = reachable?..addListener(_askAgain);
  }

  void _askAgain() {
    if (_$missed.isEmpty || !(_$reachable?.value ?? false)) return;
    resolve(_$missed.toList()).then<void>(
      (_) {},
      onError: (Object error) => l.w('Content was not resolved: $error'),
    );
  }

  /// What [key] is; a [DescribeContent].
  ContentDescriptor? describe(ContentKey key) =>
      _$added[key]?.descriptor ??
      _held.record.value.describe(key) ??
      _corpus.of(key)?.descriptor ??
      _giphy?.descriptorOf(key) ??
      switch (_kept) {
        final kept? => CreatedStickers.describe(kept.value, key),
        null => null,
      };

  /// What each of [keys] is: from here, or asked of the server and kept. One
  /// nobody knows is left out; a server that is not reached fails the call.
  @override
  Future<Map<ContentKey, ContentDescriptor>> resolve(
    Iterable<ContentKey> keys,
  ) async {
    final found = <ContentKey, ContentDescriptor>{};
    final wanted = <ContentKey>[];
    for (final key in keys) {
      if (describe(key) case final descriptor?) {
        found[key] = descriptor;
      } else if (key is ContentKey$Document) {
        wanted.add(key);
      }
    }
    _$missed.removeAll(found.keys);
    if (wanted.isEmpty) return found;
    final server = _$server;
    if (server == null) throw const AccountLibraryUnreachable();
    _$missed.addAll(wanted);
    final answered = await server.contents.resolve(wanted);
    _$missed.removeAll(wanted);
    _held.keepContent(answered.values);
    return found..addAll(answered);
  }

  /// How [key] reads in a text: an emoji as itself, a custom one as the emoji
  /// it stands for; null for content that is no emoji, or is not known.
  String? textOf(ContentKey key) => switch (key) {
    ContentKey$Unicode(:final sequence) => sequence,
    _ => switch (describe(key)) {
      ContentDescriptor(semanticKind: SemanticKind.customEmoji, :final emoji) =>
        emoji,
      _ => null,
    },
  };

  /// The moving picture of the unicode emoji [key]: the custom emoji of the
  /// account's own packs that stands for it; null where none does.
  ContentKey? animatedOf(ContentKey key) => switch (key) {
    ContentKey$Unicode(:final sequence) =>
      _animated[_withoutSelector(sequence)],
    _ => null,
  };

  Map<String, ContentKey> get _animated {
    final record = _held.record.value;
    if (_$animated case (final of, final byEmoji) when identical(of, record)) {
      return byEmoji;
    }
    final byEmoji = <String, ContentKey>{};
    for (final pack in _accountPacks(PackKind.emoji)) {
      for (final item in pack.items) {
        if (item.emoji case final emoji?) {
          byEmoji.putIfAbsent(_withoutSelector(emoji), () => item.key);
        }
      }
    }
    _$animated = (record, byEmoji);
    return byEmoji;
  }

  Iterable<Pack> _accountPacks(PackKind kind) {
    final HeldContentRecord(:installed, :packs) = _held.record.value;
    return [
      for (final id in installed) ?packs[id],
    ].where((pack) => pack.kind == kind);
  }

  // The same emoji is written with the presentation selector and without.
  static String _withoutSelector(String sequence) =>
      sequence.replaceAll('\uFE0F', '');

  /// The stickers over an empty page: the last of the account's first sticker
  /// pack where things are waited for, its first where a search found none.
  /// Null while the device holds no such pack.
  NoticeStickers? get noticeStickers {
    for (final pack in _accountPacks(PackKind.stickers)) {
      if (pack.items case [final first, ...]) {
        return (empty: pack.items.last.key, notFound: first.key);
      }
    }
    return null;
  }

  /// Everything known without asking anyone, for the asset pipeline.
  Iterable<ContentDescriptor> get descriptors => [
    ..._held.record.value.descriptors,
    for (final item in _$added.values) item.descriptor,
    ..._corpus.descriptors,
    ...?_kept?.value.stickers.map(CreatedStickers.descriptorOf),
  ];

  /// Where the app bundle holds the file of [key]; null for content that is
  /// not in it.
  Future<String?> fileOf(ContentKey key) async =>
      _$added[key]?.assetPath ?? await _$server?.fileOf(key);

  /// Reads each item's file from its own place, the bundled ones from
  /// [bundle].
  ContentFetcher fetcher(AssetBundle bundle) {
    final bundled = _corpus.fetcher(
      otherwise: BundleFetcher(bundle, pathOf: fileOf),
    );
    return _giphy?.fetcher(otherwise: bundled) ?? bundled;
  }

  /// Stops following the server. Idempotent; what is known stays readable.
  void dispose() {
    _$reachable?.removeListener(_askAgain);
    _$reachable = null;
  }
}
