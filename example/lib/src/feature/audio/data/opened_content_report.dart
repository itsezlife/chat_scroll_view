import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/opened_content_server.dart';
import 'package:chat_scroll_view_example/src/common/util/server_return_watch.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:l/l.dart';

/// Tells the server which voices and round videos the user opened: the ids
/// are kept on the device first, and forgotten once it answered.
///
/// | The server | The ids |
/// | --- | --- |
/// | takes them | forgotten |
/// | is not reached | kept, over a restart too, and sent as it is back |
/// | refuses them | forgotten: it would say the same again |
///
/// One call is out at a time, of one chat and at most [maxBatch] ids; what is
/// opened meanwhile goes in the next one.
final class OpenedContentReport implements ContentOpenedReport {
  /// The report of [account] to [server], kept in [storage]; [reachable]
  /// turning true sends what waits. Nothing is sent, and [opened] waits,
  /// until [load] read what an earlier run left.
  ///
  /// [serverIdsOf] names messages as the server does, where a chat's rows
  /// have ids of their own.
  OpenedContentReport({
    required OpenedContentServer server,
    required ValueListenable<bool> reachable,
    required KeyValueStore storage,
    required String account,
    Set<int> Function(CachedChatId chat, Set<int> messages)? serverIdsOf,
  }) : _server = server,
       _storage = storage,
       _account = account,
       _serverIdsOf = serverIdsOf {
    _returns = ServerReturnWatch(reachable, _send);
  }

  /// How many messages one call names.
  static const int maxBatch = 100;

  static const String _namespace = 'opened_content';
  static const String _name = 'messages';
  static const int _version = 1;
  static const _codec = OpenedContentCodec();

  final OpenedContentServer _server;
  final KeyValueStore _storage;
  final String _account;
  final Set<int> Function(CachedChatId chat, Set<int> messages)? _serverIdsOf;
  late final ServerReturnWatch _returns;

  final Completer<void> _$loaded = Completer();

  // Told, and not kept yet.
  final Map<CachedChatId, List<Set<int>>> _$coming = {};
  Map<CachedChatId, Set<int>> _$waiting = {};
  Future<void> _$writing = Future.value();
  bool _$sending = false;
  bool _$again = false;
  bool _$disposed = false;

  /// Reads what an earlier run left, and sends it. What another account left,
  /// or what does not read, is let go. Called once.
  Future<void> load() async {
    try {
      if (await _storage.read(_namespace, _name) case StoredValue(
        :final value,
        version: _version,
      )) {
        final kept = _codec.decode(value);
        if (kept.account == _account) _$waiting = kept.chats;
      }
    } on Exception catch (error, stackTrace) {
      l.w('What was opened was not read: $error', stackTrace);
    }
    _$loaded.complete();
    _send();
  }

  @override
  Future<void> opened(CachedChatId chat, Set<int> messages) async {
    final ids = _serverIdsOf?.call(chat, messages) ?? messages;
    final coming = _$coming[chat] ??= [];
    coming.add(ids);
    try {
      await _$loaded.future;
      await _change((waiting) => (waiting[chat] ??= {}).addAll(ids));
    } finally {
      coming.remove(ids);
    }
    _send();
  }

  /// Whether the server is still to be told of [message] of [chat], or it is
  /// not known yet: what earlier runs left is not read.
  bool waits(CachedChatId chat, int message) {
    if (!_$loaded.isCompleted) return true;
    final ids = _serverIdsOf?.call(chat, {message}) ?? {message};
    return (_$waiting[chat]?.containsAll(ids) ?? false) ||
        (_$coming[chat]?.any((coming) => coming.containsAll(ids)) ?? false);
  }

  // Writes what waits as [change] leaves it, and only then takes it: one
  // change after another, each over what the one before it kept.
  Future<void> _change(void Function(Map<CachedChatId, Set<int>>) change) {
    final changed = _$writing.then((_) async {
      final next = {
        for (final MapEntry(:key, :value) in _$waiting.entries) key: {...value},
      };
      change(next);
      next.removeWhere((_, ids) => ids.isEmpty);
      if (next.isEmpty) {
        await _storage.remove(_namespace, _name);
      } else {
        await _storage.write(
          _namespace,
          _name,
          StoredValue(
            _codec.encode((account: _account, chats: next)),
            version: _version,
          ),
        );
      }
      _$waiting = next;
    });
    _$writing = changed.then((_) {}, onError: (Object _) {});
    return changed;
  }

  // Asked while a call is out, it goes round once more: the link may have
  // come back behind that call's failure.
  void _send() {
    _$again = true;
    if (_$sending || !_$loaded.isCompleted) return;
    _$sending = true;
    unawaited(_sendAll().whenComplete(() => _$sending = false));
  }

  Future<void> _sendAll() async {
    while (_$again && !_$disposed) {
      _$again = false;
      while (_$waiting.isNotEmpty && !_$disposed) {
        if (!await _sendBatch()) break;
      }
    }
  }

  // Whether the server answered, and its answer is kept.
  Future<bool> _sendBatch() async {
    final MapEntry(key: chat, value: ids) = _$waiting.entries.first;
    final batch = {...ids.take(maxBatch)};
    try {
      await _server.open(chat, batch);
    } on OpenedContentUnreachable {
      return false;
    } on Object catch (error, stackTrace) {
      l.w('The server refused what was opened: $error', stackTrace);
    }
    try {
      await _change((waiting) => waiting[chat]?.removeAll(batch));
      return true;
    } on Exception catch (error, stackTrace) {
      // Told again later, which changes nothing.
      l.w('What was opened was not forgotten: $error', stackTrace);
      return false;
    }
  }

  /// Stops sending; what waits is the next run's. Idempotent.
  void dispose() {
    _$disposed = true;
    _returns.dispose();
  }
}

/// Which messages, by the server's ids, `account` is still to tell of.
typedef OpenedContentRecord = ({
  String account,
  Map<CachedChatId, Set<int>> chats,
});

/// [OpenedContentRecord] ↔ its stored text.
///
/// ## Format
///
/// A JSON object:
///
/// | Field | Value |
/// | --- | --- |
/// | `account` | whose messages they are |
/// | `chats` | an object: a chat's id to the list of its messages' ids |
///
/// Decoding throws a [FormatException] naming the field for anything else.
final class OpenedContentCodec extends Codec<OpenedContentRecord, String> {
  /// Creates the codec.
  const OpenedContentCodec();

  @override
  Converter<OpenedContentRecord, String> get encoder =>
      const _OpenedContentEncoder().fuse(json.encoder);

  @override
  Converter<String, OpenedContentRecord> get decoder =>
      json.decoder.fuse(const _OpenedContentDecoder());
}

abstract final class _Key {
  static const String account = 'account';
  static const String chats = 'chats';
}

final class _OpenedContentEncoder
    extends Converter<OpenedContentRecord, Object?> {
  const _OpenedContentEncoder();

  @override
  Map<String, Object?> convert(OpenedContentRecord input) => {
    _Key.account: input.account,
    _Key.chats: {
      for (final MapEntry(:key, :value) in input.chats.entries)
        '$key': [...value],
    },
  };
}

final class _OpenedContentDecoder
    extends Converter<Object?, OpenedContentRecord> {
  const _OpenedContentDecoder();

  @override
  OpenedContentRecord convert(Object? input) {
    final map = switch (input) {
      final Map<String, Object?> map => map,
      _ => throw const FormatException('What was opened is not an object'),
    };
    return (
      account: switch (map[_Key.account]) {
        final String account => account,
        _ => throw const FormatException('"${_Key.account}" is no text'),
      },
      chats: switch (map[_Key.chats]) {
        final Map<String, Object?> chats => {
          for (final MapEntry(:key, :value) in chats.entries)
            CachedChatId(key): _ids(value),
        },
        _ => throw const FormatException('"${_Key.chats}" is no object'),
      },
    );
  }

  static Set<int> _ids(Object? value) => switch (value) {
    final List<Object?> ids => {
      for (final id in ids)
        switch (id) {
          final int id => id,
          _ => throw const FormatException('"${_Key.chats}" holds no id'),
        },
    },
    _ => throw const FormatException('"${_Key.chats}" holds no list'),
  };
}
