import 'dart:convert';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_move.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/storage/notify_settings_codec.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';

/// What the fake account's update log keeps between runs: the cursor, and
/// everything of the user's the server knows beside the messages.
///
/// The defaults are a first run's. [filters] and [contacts] are null when
/// nothing was kept of them, which is not the same as none: the log then
/// starts with its seed.
@immutable
final class SyncSourceState {
  /// The state, a first run's where nothing is given.
  const SyncSourceState({
    this.pts = 0,
    this.readMarks = const {},
    this.pinned = const [],
    this.muted = const {},
    this.markedUnread = const {},
    this.archived = const {},
    this.left = const {},
    this.cleared = const {},
    this.filters,
    this.contacts,
    this.seeded = false,
    this.told = const {},
    this.shipped = const {},
    this.notifySettings = AccountNotifySettings.standard,
  });

  /// The cursor of the newest update.
  final int pts;

  /// The id up to which the user has read each chat.
  final Map<ChatId, int> readMarks;

  /// The pinned chats, in order.
  final List<ChatId> pinned;

  /// The muted chats.
  final Set<ChatId> muted;

  /// The chats marked unread by hand.
  final Set<ChatId> markedUnread;

  /// The chats in the archive.
  final Set<ChatId> archived;

  /// The chats the user left.
  final Set<ChatId> left;

  /// The newest message of each chat the user cleared.
  final Map<ChatId, int> cleared;

  /// The user's chat filters; null when none were kept yet.
  final ChatFilters? filters;

  /// The direct chats whose other user is a contact; null when none were
  /// kept yet.
  final Set<ChatId>? contacts;

  /// Whether the demo's seed went in.
  final bool seeded;

  /// The rights in each chat as the log told them last; empty for a log an
  /// earlier build kept, which told none.
  final Map<ChatId, EncodedChatRights> told;

  /// How many messages each chat started with when the log told it last;
  /// empty for a log an earlier build kept, which did not say.
  final Map<ChatId, int> shipped;

  /// The account's notification settings.
  final AccountNotifySettings notifySettings;

  /// This state after the server made [moves], by chat: the marks go with the
  /// messages, and the cursor goes on, so a device that follows the log is
  /// behind it and reads the chats anew.
  SyncSourceState moved(Map<ChatId, ChatServerMove> moves) {
    if (moves.isEmpty) return this;
    Map<ChatId, int> movedMarks(Map<ChatId, int> marks) => {
      for (final MapEntry(key: chat, value: mark) in marks.entries)
        chat: moves[chat]?.markOf(mark) ?? mark,
    };
    return SyncSourceState(
      pts: pts + 1,
      readMarks: movedMarks(readMarks),
      pinned: pinned,
      muted: muted,
      markedUnread: markedUnread,
      archived: archived,
      left: left,
      cleared: movedMarks(cleared),
      filters: filters,
      contacts: contacts,
      seeded: seeded,
      told: told,
      shipped: shipped,
      notifySettings: notifySettings,
    );
  }
}

/// [SyncSourceState] ↔ the text the store keeps.
///
/// ## Format
///
/// One JSON object:
///
/// | Key | Value |
/// |---|---|
/// | `pts` | [SyncSourceState.pts], an int |
/// | `read` | [SyncSourceState.readMarks], an object of ints by chat id |
/// | `pinned`, `muted`, `markedUnread`, `archived`, `left`, `contacts` | lists of chat ids |
/// | `cleared` | [SyncSourceState.cleared], an object of ints by chat id |
/// | `filters` | [SyncSourceState.filters], a list of objects: `id`, `title`, `kinds` (the bits), `excludeMuted`, `excludeRead`, `excludeArchived`, and the chat ids `always`, `never`, `pinned` |
/// | `seeded` | `true` once the seed went in; left out before |
/// | `told` | [SyncSourceState.told], an object of texts by chat id |
/// | `shipped` | [SyncSourceState.shipped], an object of ints by chat id |
/// | `notify` | [SyncSourceState.notifySettings] in [NotifySettingsCodec]'s form |
///
/// All but `pts` and `read` came with later builds: one that is absent, or
/// of another type, reads as a first run's. So do notification settings that
/// do not decode, and a filter or an id that does not is left out: a piece of
/// the state is not worth losing the cursor for. Text without a `pts` and a
/// `read`, or that is no JSON, throws a [FormatException].
final class SyncSourceStateCodec extends Codec<SyncSourceState, String> {
  /// The codec.
  const SyncSourceStateCodec();

  /// The version a written value carries.
  static const int version = 1;

  @override
  Converter<SyncSourceState, String> get encoder =>
      const _Encoder().fuse(json.encoder);

  @override
  Converter<String, SyncSourceState> get decoder =>
      json.decoder.fuse(const _Decoder());
}

abstract final class _Key {
  static const String pts = 'pts';
  static const String read = 'read';
  static const String pinned = 'pinned';
  static const String muted = 'muted';
  static const String markedUnread = 'markedUnread';
  static const String archived = 'archived';
  static const String left = 'left';
  static const String cleared = 'cleared';
  static const String filters = 'filters';
  static const String contacts = 'contacts';
  static const String seeded = 'seeded';
  static const String told = 'told';
  static const String shipped = 'shipped';
  static const String notify = 'notify';
}

abstract final class _FilterKey {
  static const String id = 'id';
  static const String title = 'title';
  static const String kinds = 'kinds';
  static const String excludeMuted = 'excludeMuted';
  static const String excludeRead = 'excludeRead';
  static const String excludeArchived = 'excludeArchived';
  static const String always = 'always';
  static const String never = 'never';
  static const String pinned = 'pinned';
}

final class _Encoder extends Converter<SyncSourceState, Object?> {
  const _Encoder();

  @override
  Map<String, Object?> convert(SyncSourceState input) => {
    _Key.pts: input.pts,
    _Key.read: input.readMarks,
    _Key.pinned: input.pinned,
    _Key.muted: [...input.muted],
    _Key.markedUnread: [...input.markedUnread],
    _Key.archived: [...input.archived],
    _Key.left: [...input.left],
    _Key.cleared: input.cleared,
    if (input.filters case final filters?)
      _Key.filters: [for (final filter in filters.all) _filter(filter)],
    if (input.contacts case final contacts?) _Key.contacts: [...contacts],
    if (input.seeded) _Key.seeded: true,
    if (input.told.isNotEmpty) _Key.told: input.told,
    if (input.shipped.isNotEmpty) _Key.shipped: input.shipped,
    _Key.notify: const NotifySettingsCodec().encode(input.notifySettings),
  };

  static Map<String, Object?> _filter(ChatFilter filter) => {
    _FilterKey.id: filter.id.value,
    _FilterKey.title: filter.title,
    _FilterKey.kinds: filter.kinds.value,
    _FilterKey.excludeMuted: filter.excludeMuted,
    _FilterKey.excludeRead: filter.excludeRead,
    _FilterKey.excludeArchived: filter.excludeArchived,
    _FilterKey.always: [for (final chat in filter.always) chat.value],
    _FilterKey.never: [for (final chat in filter.never) chat.value],
    _FilterKey.pinned: [for (final chat in filter.pinned) chat.value],
  };
}

final class _Decoder extends Converter<Object?, SyncSourceState> {
  const _Decoder();

  @override
  SyncSourceState convert(Object? input) => switch (input) {
    {_Key.pts: final int pts, _Key.read: final Map<String, Object?> read} =>
      SyncSourceState(
        pts: pts,
        readMarks: _marks(read),
        pinned: _ids(input[_Key.pinned]),
        muted: {..._ids(input[_Key.muted])},
        markedUnread: {..._ids(input[_Key.markedUnread])},
        archived: {..._ids(input[_Key.archived])},
        left: {..._ids(input[_Key.left])},
        cleared: _marks(input[_Key.cleared]),
        filters: switch (input[_Key.filters]) {
          final List<Object?> kept => ChatFilters([
            for (final filter in kept) ?_filter(filter),
          ]),
          _ => null,
        },
        contacts: switch (input[_Key.contacts]) {
          final List<Object?> kept => {..._ids(kept)},
          _ => null,
        },
        seeded: input[_Key.seeded] == true,
        told: {
          if (input[_Key.told] case final Map<String, Object?> told)
            for (final MapEntry(:key, :value) in told.entries)
              if (value case final String rights)
                ChatId(key): EncodedChatRights(rights),
        },
        shipped: _marks(input[_Key.shipped]),
        notifySettings: _notify(input[_Key.notify]),
      ),
    _ => throw const FormatException(
      'The update log state needs an int "${_Key.pts}" and an object '
      '"${_Key.read}"',
    ),
  };

  static List<ChatId> _ids(Object? value) => [
    if (value case final List<Object?> ids)
      for (final id in ids.whereType<String>()) ChatId(id),
  ];

  static Map<ChatId, int> _marks(Object? value) => {
    if (value case final Map<String, Object?> marks)
      for (final MapEntry(:key, :value) in marks.entries)
        if (value case final int id) ChatId(key): id,
  };

  static ChatFilter? _filter(Object? value) => switch (value) {
    {
      _FilterKey.id: final int id,
      _FilterKey.title: final String title,
      _FilterKey.kinds: final int kinds,
      _FilterKey.excludeMuted: final bool excludeMuted,
      _FilterKey.excludeRead: final bool excludeRead,
      _FilterKey.excludeArchived: final bool excludeArchived,
      _FilterKey.always: final List<Object?> always,
      _FilterKey.never: final List<Object?> never,
      _FilterKey.pinned: final List<Object?> pinned,
    }
        when kinds & ~ChatFilterKinds.all.value == 0 =>
      ChatFilter(
        id: ChatFilterId(id),
        title: title,
        kinds: ChatFilterKinds(kinds),
        excludeMuted: excludeMuted,
        excludeRead: excludeRead,
        excludeArchived: excludeArchived,
        always: _ids(always),
        never: _ids(never),
        pinned: _ids(pinned),
      ),
    _ => null,
  };

  static AccountNotifySettings _notify(Object? value) {
    if (value case final Map<String, Object?> kept) {
      try {
        return const NotifySettingsCodec().decode(kept);
      } on FormatException catch (error) {
        l.w('The demo notification settings did not decode: $error');
      }
    }
    return AccountNotifySettings.standard;
  }
}
