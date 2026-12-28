import 'dart:async';
import 'dart:convert';

import 'package:chat_scroll_view_example/src/feature/account/data/account_cache_owner.dart';
import 'package:content_model/content_model.dart'
    show
        CachedChatId,
        KeyValueStore,
        LatestMap,
        MediaCountdown,
        OpenedMessage,
        WriteBehindRecord;
import 'package:flutter/foundation.dart';

/// The messages whose content was played once on this device and is gone.
///
/// The account's word is the message's own `contentOpened`, for every device.
/// This is the device's, until that one is here: a message played with no
/// server in reach stays over after a restart.
///
/// | What happens | In this run | At the next launch |
/// | --- | --- | --- |
/// | [count] | there until its time is over | the same |
/// | [add] | gone | gone |
/// | [settle], the account says it itself | gone | the account's to say |
/// | more than `limit` of them | all gone | the newest are gone |
/// | another account | — | none, and the record is dropped |
final class SpentContent extends ChangeNotifier {
  /// Those of [account]: nothing known yet, [load] reads what earlier runs
  /// spent. At most [limit] are kept over a restart.
  SpentContent({required AccountCacheOwner account, int limit = 500})
    : _account = account,
      _kept = LatestMap(limit: limit);

  final AccountCacheOwner _account;

  // Whom the record says, which may know the user when the account does not.
  AccountCacheOwner? _$owner;

  // Gone in this run.
  final Set<OpenedMessage> _$spent = {};

  // Opened here, and still there for some time.
  final Map<OpenedMessage, MediaCountdown> _$counting = {};

  // Those the account did not say yet.
  final LatestMap<OpenedMessage, SpentAt> _kept;

  late final WriteBehindRecord<SpentContentRecord> _record = WriteBehindRecord(
    namespace: 'spent_content',
    key: 'messages',
    version: 2,
    codec: const SpentContentCodec(),
    current: () => (
      owner: _account.withUserOf(_$owner),
      messages: [
        for (final MapEntry(:key, :value) in _kept.entries) (key, value),
      ],
    ),
    isOurs: (kept) => kept.owner.sameLogAs(_account),
    merge: _merge,
  );
  bool _$disposed = false;

  /// Reads what [storage] has, and keeps there from now on. One that cannot
  /// be read leaves what this run spent.
  Future<void> load(KeyValueStore storage) => _record.load(storage);

  void _merge(SpentContentRecord kept) {
    _$owner = kept.owner;
    _kept.addOlder([
      for (final (message, at) in kept.messages) MapEntry(message, at),
    ]);
    for (final (message, at) in kept.messages) {
      switch (at) {
        case SpentAt$Gone():
          _$counting.remove(message);
          _$spent.add(message);
        case SpentAt$End(:final countdown) when !_$spent.contains(message):
          _$counting[message] ??= countdown;
        case SpentAt$End():
          break;
      }
    }
    if (!_$disposed) notifyListeners();
  }

  /// Whether the content of the message [id] of [chat] is gone.
  bool has(CachedChatId chat, int id) => _$spent.contains((chat: chat, id: id));

  /// The time the content of the message [id] of [chat] still has, counted
  /// here since it was opened; null for one not opened here, and for one that
  /// is gone.
  MediaCountdown? countdownOf(CachedChatId chat, int id) =>
      _$counting[(chat: chat, id: id)];

  /// The content of the message [id] of [chat] was opened here and goes at the
  /// end of [countdown].
  void count(CachedChatId chat, int id, MediaCountdown countdown) {
    final message = (chat: chat, id: id);
    if (_$spent.contains(message) || _$counting[message] == countdown) return;
    _$counting[message] = countdown;
    _kept.keep(message, SpentAt.end(countdown));
    unawaited(_record.changed());
    notifyListeners();
  }

  /// The content of the message [id] of [chat] is gone.
  void add(CachedChatId chat, int id) {
    final message = (chat: chat, id: id);
    if (!_$spent.add(message)) return;
    _$counting.remove(message);
    _kept.keep(message, const SpentAt.gone());
    unawaited(_record.changed());
    notifyListeners();
  }

  /// The account itself says that the message [id] of [chat] was opened, on
  /// every device: this one need not remember it.
  void settle(CachedChatId chat, int id) {
    if (_kept.forget((chat: chat, id: id)) == null) return;
    unawaited(_record.changed());
  }

  @override
  void dispose() {
    _$disposed = true;
    super.dispose();
  }
}

/// The messages spent on the device of [AccountCacheOwner] `owner`, the
/// oldest first.
typedef SpentContentRecord = ({
  AccountCacheOwner owner,
  List<(OpenedMessage, SpentAt)> messages,
});

/// When the content of a message opened here goes.
@immutable
sealed class SpentAt {
  const SpentAt();

  /// It is gone.
  const factory SpentAt.gone() = SpentAt$Gone;

  /// It goes at the end of a countdown.
  const factory SpentAt.end(MediaCountdown countdown) = SpentAt$End;
}

/// See [SpentAt.gone].
final class SpentAt$Gone extends SpentAt {
  /// Gone.
  const SpentAt$Gone();
}

/// See [SpentAt.end].
final class SpentAt$End extends SpentAt {
  /// Goes at the end of [countdown].
  const SpentAt$End(this.countdown);

  /// The time it has.
  final MediaCountdown countdown;
}

/// [SpentContentRecord] ↔ its stored text.
///
/// A JSON object: `owner` is [AccountCacheOwner.text], `messages` a list of
/// two each, the chat's id and the message's, and of two more for one that is
/// still there: the microsecond it goes at and how many it had. Decoding throws a
/// [FormatException] for anything else.
final class SpentContentCodec extends Codec<SpentContentRecord, String> {
  /// Creates the codec.
  const SpentContentCodec();

  @override
  Converter<SpentContentRecord, String> get encoder =>
      const _SpentContentEncoder().fuse(json.encoder);

  @override
  Converter<String, SpentContentRecord> get decoder =>
      json.decoder.fuse(const _SpentContentDecoder());
}

abstract final class _Key {
  static const String owner = 'owner';
  static const String messages = 'messages';
}

final class _SpentContentEncoder
    extends Converter<SpentContentRecord, Object?> {
  const _SpentContentEncoder();

  @override
  Map<String, Object?> convert(SpentContentRecord input) => {
    _Key.owner: input.owner.text,
    _Key.messages: [
      for (final ((:chat, :id), at) in input.messages)
        [
          '$chat',
          id,
          if (at case SpentAt$End(:final countdown)) ...[
            countdown.endsAt.microsecondsSinceEpoch,
            countdown.total.inMicroseconds,
          ],
        ],
    ],
  };
}

final class _SpentContentDecoder
    extends Converter<Object?, SpentContentRecord> {
  const _SpentContentDecoder();

  @override
  SpentContentRecord convert(Object? input) => switch (input) {
    {
      _Key.owner: final String owner,
      _Key.messages: final List<Object?> messages,
    } =>
      (
        owner:
            AccountCacheOwner.tryParse(owner) ??
            (throw const FormatException('"${_Key.owner}" is no account')),
        messages: [
          for (final message in messages)
            switch (message) {
              [final String chat, final int id] => (
                (chat: CachedChatId(chat), id: id),
                const SpentAt.gone(),
              ),
              [
                final String chat,
                final int id,
                final int endsAt,
                final int total,
              ]
                  when total > 0 =>
                (
                  (chat: CachedChatId(chat), id: id),
                  SpentAt.end(
                    MediaCountdown(
                      endsAt: DateTime.fromMicrosecondsSinceEpoch(
                        endsAt,
                        isUtc: true,
                      ),
                      total: Duration(microseconds: total),
                    ),
                  ),
                ),
              _ => throw const FormatException(
                '"${_Key.messages}" holds no message',
              ),
            },
        ],
      ),
    _ => throw const FormatException('Not a record of spent messages'),
  };
}
