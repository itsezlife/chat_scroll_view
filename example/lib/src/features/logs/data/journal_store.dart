/// Where the diagnostics journal keeps its lines between runs.
library;

import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/features/logs/data/environment_specific/journal_store.dart'
    as environment_specific;

/// The lines of the diagnostics journal, oldest first, kept where they
/// survive the process (a file) or only for this run (memory).
///
/// [append] is synchronous on purpose: the journal writes a warning or an
/// error before the call that reported it returns, so a kill a moment later
/// still finds it on disk. An asynchronous write could still be queued when
/// the process dies.
abstract interface class JournalStore {
  /// A store on disk under [directory], holding about [capBytes] of lines,
  /// or one in memory on the web and when [directory] is null.
  static Future<JournalStore> open({
    required String? directory,
    required int capBytes,
  }) => environment_specific.$openJournalStore(
    directory: directory,
    capBytes: capBytes,
  );

  /// Whether the lines outlive the process.
  bool get isPersistent;

  /// Every line kept, oldest first.
  Future<List<String>> read();

  /// Adds [lines] after the last one, dropping the oldest past the store's
  /// cap. Throws when the write fails.
  void append(List<String> lines);

  /// Releases the store; nothing is appended after.
  Future<void> close();
}

/// A [JournalStore] in memory: the web's, and the tests', which open a
/// second journal over the same store to stand for a restart.
final class MemoryJournalStore implements JournalStore {
  /// An empty store.
  MemoryJournalStore();

  final List<String> _lines = [];

  /// The lines appended so far, oldest first.
  List<String> get lines => List.unmodifiable(_lines);

  @override
  bool get isPersistent => false;

  @override
  Future<List<String>> read() async => List.of(_lines);

  @override
  void append(List<String> lines) => _lines.addAll(lines);

  @override
  Future<void> close() async {}
}

/// A [JournalStore] whose store is still opening: the journal is made over
/// it at once, so the app's start does not wait for a file to open.
///
/// Lines appended before [opening] lands wait in memory and go to the store
/// in one append as it lands; after that every call goes straight to it.
/// [read] and [close] wait for it. A store that fails to open leaves a
/// [MemoryJournalStore] in its place for this run ([onFallback] is told
/// why): the logs are a tool, and a full disk must not stop the app.
///
/// The price: a kill in the moment before the store lands loses the lines
/// waiting for it, warnings included, which a store already open would have
/// written at once.
final class PendingJournalStore implements JournalStore {
  /// A store standing in for [opening] until it lands.
  PendingJournalStore(
    Future<JournalStore> opening, {
    required void Function(Object error, StackTrace stackTrace) onFallback,
  }) {
    ready = opening.then<JournalStore>(
      (store) => store,
      onError: (Object error, StackTrace stackTrace) {
        onFallback(error, stackTrace);
        return MemoryJournalStore();
      },
    )..then(_land);
  }

  /// The store once open (or the memory one in its place); never fails.
  late final Future<JournalStore> ready;

  JournalStore? _$store;
  final List<String> _$waiting = [];
  bool _$closed = false;

  /// How many lines [_land] handed the store: this run's, which [read]
  /// leaves out, or a journal restoring would take them for the previous
  /// run's.
  int _$landed = 0;

  void _land(JournalStore store) {
    _$store = store;
    if (_$waiting.isEmpty || _$closed) return;
    final lines = List.of(_$waiting);
    _$waiting.clear();
    _$landed = lines.length;
    store.append(lines);
  }

  /// Persistent until known otherwise: the store asked for is a file
  /// wherever the platform names a folder.
  @override
  bool get isPersistent => _$store?.isPersistent ?? true;

  /// What the store kept before this run: the lines it held when it
  /// landed, without those that waited for it.
  @override
  Future<List<String>> read() async {
    final lines = await (await ready).read();
    return lines.sublist(0, math.max(0, lines.length - _$landed));
  }

  @override
  void append(List<String> lines) {
    switch (_$store) {
      case final store?:
        store.append(lines);
      case null:
        _$waiting.addAll(lines);
    }
  }

  @override
  Future<void> close() async {
    _$closed = true;
    final store = await ready;
    if (_$waiting.isNotEmpty) {
      store.append(List.of(_$waiting));
      _$waiting.clear();
    }
    await store.close();
  }
}
