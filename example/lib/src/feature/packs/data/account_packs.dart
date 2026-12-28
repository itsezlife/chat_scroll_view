import 'package:chat_scroll_view_example/src/backend/account_library.dart';
import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/held_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/shipped_packs_seed.dart';
import 'package:collection/collection.dart' show IterableExtension;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';

/// How far the account's packs are from the server.
///
/// No screen watches it: `InstalledPacksSource` reads it to say what stands in
/// for a pack that is not here yet, so it is a repository's, not a
/// controller's.
@immutable
sealed class AccountPacksState {
  const AccountPacksState();

  /// Asked for, or about to be, and not answered this launch.
  const factory AccountPacksState.loading() = AccountPacksState$Loading;

  /// The server answered.
  const factory AccountPacksState.loaded() = AccountPacksState$Loaded;

  /// The server did not answer, or not for every pack.
  const factory AccountPacksState.failed(Object error) =
      AccountPacksState$Failed;
}

/// See [AccountPacksState.loading].
final class AccountPacksState$Loading extends AccountPacksState {
  /// The packs are on their way.
  const AccountPacksState$Loading();
}

/// See [AccountPacksState.loaded].
final class AccountPacksState$Loaded extends AccountPacksState {
  /// The packs are the server's.
  const AccountPacksState$Loaded();
}

/// See [AccountPacksState.failed].
final class AccountPacksState$Failed extends AccountPacksState {
  /// The packs were not answered, for [error].
  const AccountPacksState$Failed(this.error);

  /// What went wrong.
  final Object error;

  @override
  bool operator ==(Object other) =>
      other is AccountPacksState$Failed && other.error == error;

  @override
  int get hashCode => error.hashCode;
}

/// The packs the app shows, each from the nearest place that has it: the
/// local corpus, the device's copy ([HeldContent]), the server.
///
/// [open] is what the first frame may wait for, the device alone; [load]
/// asks the server, installs the packs new to the user's library and brings
/// the copies up to date. A server that does not answer takes nothing away:
/// [state] says so, and [load] asks again: once the server is
/// reachable, and as the panel opens ([retryFailed]); what the server refused
/// as the panel opens alone.
final class AccountPacks {
  /// The packs of [server], for the user whose packs are in [library].
  ///
  /// [seed] remembers what was installed once, so a pack the user removed
  /// stays removed. [reachable] turning true asks again for what failed.
  AccountPacks({
    required AccountLibrary server,
    required HeldContent held,
    required ContentLibrary library,
    required ShippedPacksSeed seed,
    CorpusStickerPack corpus = CorpusStickerPack.none,
    ValueListenable<bool>? reachable,
  }) : _server = server,
       _held = held,
       _library = library,
       _seed = seed,
       _corpus = corpus {
    _returns = ServerReturnWatch(reachable, _askAgain);
  }

  final AccountLibrary _server;
  final HeldContent _held;
  final ContentLibrary _library;
  final ShippedPacksSeed _seed;
  final CorpusStickerPack _corpus;
  late final ServerReturnWatch _returns;

  /// Any pack by its id: what is on the device at once, any other from the
  /// server; a refresh asks the server.
  late final PackSource source = CachingPackSource(_fetch);

  final ValueNotifier<AccountPacksState> _$state = ValueNotifier(
    const AccountPacksState.loading(),
  );
  Future<void>? _$loading;
  bool _$disposed = false;

  /// Where [load] stands.
  ValueListenable<AccountPacksState> get state => _$state;

  bool _isHere(PackId id) =>
      _corpus.packOf(id) != null || _held.record.value.packs.containsKey(id);

  Future<Pack?> _fetch(PackId id) async {
    if (_corpus.packOf(id) case final pack?) return pack;
    // A pack found already is asked about for a newer form of it.
    switch (source.peek(id)) {
      case PackLookup$Found():
        break;
      case _:
        if (_held.record.value.packs[id] case final pack?) return pack;
    }
    switch (await _server.packs.lookup(id, refresh: true)) {
      case PackLookup$Found(:final pack):
        _held.keepPack(pack);
        return pack;
      case PackLookup$NotFound():
        _held.forgetPack(id);
        return null;
      case PackLookup$Failed(:final error, :final stackTrace):
        Error.throwWithStackTrace(error, stackTrace ?? StackTrace.current);
      case PackLookup$Idle() || PackLookup$Loading():
        // The library was let go with the lookup in flight.
        throw const AccountLibraryUnreachable();
    }
  }

  Iterable<PackId> get _installed =>
      PackKind.values.expand((kind) => _library.installedPacks(kind).value);

  /// Installs the corpus and finds the user's packs that are on the device,
  /// so the panel's first open has them.
  Future<void> open() async {
    await _seed.install(_library, [
      for (final pack in _corpus.packs)
        (id: pack.packId, kind: PackKind.stickers),
    ]);
    await _installed.where(_isHere).map(source.lookup).toList().wait;
  }

  /// Asks the server which packs the account has and what each holds; one
  /// request at a time. Never fails: [state] tells.
  Future<void> load() =>
      _$loading ??= _load().whenComplete(() => _$loading = null);

  Future<void> _load() async {
    if (_$disposed) return;
    switch (_$state.value) {
      case AccountPacksState$Loaded():
        break;
      case AccountPacksState$Loading() || AccountPacksState$Failed():
        _$state.value = const AccountPacksState.loading();
    }
    try {
      while (await _server.installed.loadPacks()) {}
    } on Object catch (error, stackTrace) {
      _fail(error, stackTrace);
      return;
    }
    if (_$disposed) return;
    final ids = [
      for (final Collection(:id) in _server.installed.collections.value)
        if (id case CollectionId$Set(:final id)) PackId(id),
    ];
    _held.keepInstalled(ids);
    // The user's own too: one added from a sheet is brought up to date with
    // the rest.
    final wanted = {
      ...ids,
      for (final id in _installed)
        if (_corpus.packOf(id) == null) id,
    }.toList();
    final answers = await [
      for (final id in wanted) source.lookup(id, refresh: true),
    ].wait;
    if (_$disposed) return;
    await _install([
      for (final (index, answer) in answers.indexed.take(ids.length))
        if (answer case PackLookup$Found(:final pack))
          (id: ids[index], kind: pack.kind),
    ]);
    if (_$disposed) return;
    final failed = answers.whereType<PackLookup$Failed>();
    // One not reached is worth asking again, whatever another was refused for.
    final told =
        failed.firstWhereOrNull(
          (answer) => switch (answer.error) {
            AccountLibraryUnreachable() => true,
            _ => false,
          },
        ) ??
        failed.firstOrNull;
    switch (told) {
      case PackLookup$Failed(:final error, :final stackTrace):
        _fail(error, stackTrace);
      case null:
        _$state.value = const AccountPacksState.loaded();
    }
  }

  // Installing puts a pack first; on a device whose only packs are the
  // corpus, the account's follow it.
  Future<void> _install(List<ShippedPack> packs) async {
    final before = {
      for (final kind in PackKind.values)
        kind: _library.installedPacks(kind).value,
    };
    await _seed.install(_library, packs);
    if (_$disposed) return;
    for (final MapEntry(key: kind, value: corpus) in before.entries) {
      final now = _library.installedPacks(kind).value;
      if (corpus.isEmpty || corpus.length == now.length) continue;
      if (corpus.every((id) => _corpus.packOf(id) != null)) {
        _library.apply(
          LibraryEdit.reorderPacks(kind, [
            ...corpus,
            ...now.where((id) => !corpus.contains(id)),
          ]),
        );
      }
    }
  }

  void _fail(Object error, StackTrace? stackTrace) {
    if (_$disposed) return;
    l.w('The account\'s packs were not loaded: $error', stackTrace);
    _$state.value = AccountPacksState.failed(error);
  }

  void _askAgain() {
    if (_$state.value case AccountPacksState$Failed(
      error: AccountLibraryUnreachable(),
    )) {
      retryFailed();
    }
  }

  /// [load] again where the last one failed, refused or not; nothing
  /// otherwise.
  void retryFailed() {
    if (_$disposed) return;
    if (_$state.value case AccountPacksState$Failed()) load().ignore();
  }

  /// Stops asking and frees the [source]; the server and the stores are their
  /// makers'. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _returns.dispose();
    source.dispose();
    _$state.dispose();
  }
}
