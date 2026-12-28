import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_transport.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_library_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_message_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_presence_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_settings_dto.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/dto/backend_sync_dto.dart';
import 'package:json_annotation/json_annotation.dart'
    show CheckedFromJsonException;
import 'package:l/l.dart';

/// The backend's calls, one method each, and the only thing that talks to
/// it: the wire's names and JSON stop here, and what is answered is a DTO.
/// `BackendAdapter` makes the domain of one, `BackendRequestAdapter` the
/// other way.
///
/// Ids and times are the wire's. Every call acts as the signed-in user, and
/// throws one failure, [BackendFailure]: an answer of the wrong shape is
/// [BackendFailure$Malformed], whatever its decoding threw.
final class BackendClient {
  /// The client over [transport].
  const BackendClient(this._transport);

  final BackendTransport _transport;

  // --- The session ---------------------------------------------------------

  /// Whether a session is signed in.
  bool get signedIn => _transport.signedIn;

  /// Signs in anonymously; the session is kept from then on.
  Future<void> signInAnonymously() => _transport.signInAnonymously();

  /// Binds the session to the demo user [asUser], or to a new guest without
  /// one (`join_demo`). Refused with `user_taken` when another device holds
  /// that user.
  Future<BackendJoinDto> join({int? asUser}) =>
      _rpcObject('join_demo', {'p_as_user': ?asUser}, BackendJoinDto.fromJson);

  // --- Account sync --------------------------------------------------------

  /// The user's present state (`get_state`).
  Future<BackendStateDto> state() =>
      _function('get_state', const {}, BackendStateDto.fromJson);

  /// The user's log after [pts] (`get_difference`), too long when more than
  /// [totalLimit] rows (1 or more) follow.
  Future<BackendDifferenceDto> difference(int pts, {int? totalLimit}) =>
      _function('get_difference', {
        'pts': pts,
        'total_limit': ?totalLimit,
      }, BackendDifferenceDto.fromJson);

  /// A page of the chat list (`load_dialogs`).
  Future<BackendDialogsDto> dialogs({required int limit, String? pageToken}) =>
      _function('load_dialogs', {
        'limit': limit,
        'page_token': ?pageToken,
      }, BackendDialogsDto.fromJson);

  /// The most chats one [peerDialogs] takes.
  static const int peerDialogsLimit = 100;

  /// The entries of the chats [chatIds], [peerDialogsLimit] at most, that
  /// the user is in (`get_peer_dialogs`).
  Future<BackendPeerDialogsDto> peerDialogs(List<int> chatIds) => _function(
    'get_peer_dialogs',
    {'chat_ids': chatIds},
    BackendPeerDialogsDto.fromJson,
  );

  /// Follows the rows of [userId]'s log as they are written (Realtime
  /// inserts of `user_updates`). A row that does not decode is logged and
  /// dropped. [onLink] and the returned function are
  /// [BackendTransport.followInserts]'.
  void Function() followUpdates({
    required int userId,
    required void Function(BackendUpdateDto update) onUpdate,
    required void Function({required bool up}) onLink,
  }) => _transport.followInserts(
    table: 'user_updates',
    column: 'user_id',
    value: userId,
    onInsert: (row) =>
        _deliver('user_updates', row, BackendUpdateDto.fromJson, onUpdate),
    onLink: onLink,
  );

  // --- A chat's messages ---------------------------------------------------

  /// The chat [chatId] (`load_chat`).
  Future<BackendLoadedChatDto> loadChat(int chatId) => _function('load_chat', {
    'chat_id': chatId,
  }, BackendLoadedChatDto.fromJson);

  /// The most messages one [loadMessages] answers.
  static const int messagesLimit = 256;

  /// The messages of [chatId] from [fromId] to [toId], both included
  /// (`load_messages`), [messagesLimit] at most.
  ///
  /// The backend's ids start at 1: a range that starts below is asked from
  /// there. Any other range goes as it is, an inverted one too, for the
  /// server to refuse.
  Future<BackendMessagesDto> loadMessages(
    int chatId, {
    required int fromId,
    required int toId,
  }) async {
    final from = math.max(1, fromId);
    final to = fromId < 1 ? math.max(from, toId) : toId;
    return _function('load_messages', {
      'chat_id': chatId,
      'from_id': from,
      'to_id': to,
      'limit': math.min(to - from + 1, messagesLimit),
    }, BackendMessagesDto.fromJson);
  }

  /// What changed in [chatId] since [cursor] (`changes_since`); without one
  /// the answer is too far, with the cursor to start from.
  Future<BackendChangesDto> changesSince(int chatId, String? cursor) =>
      _function('changes_since', {
        'chat_id': chatId,
        'cursor': ?cursor,
      }, BackendChangesDto.fromJson);

  /// Stores [content] as [senderId]'s message, once per [clientMessageId]: a
  /// repeat answers the message stored the first time (`send_message`).
  Future<BackendStoredMessageDto> sendMessage(
    int chatId, {
    required int senderId,
    required String content,
    required String clientMessageId,
  }) => _function('send_message', {
    'chat_id': chatId,
    'content': content,
    'sender_id': senderId,
    'client_message_id': clientMessageId,
  }, BackendStoredMessageDto.fromJson);

  /// Makes [senderId]'s message [content], once per [editId]
  /// (`edit_message`). Exactly one of [messageId] and [clientMessageId]
  /// names it.
  Future<BackendStoredMessageDto> editMessage(
    int chatId, {
    required int senderId,
    required String content,
    required String editId,
    int? messageId,
    String? clientMessageId,
  }) => _function('edit_message', {
    'chat_id': chatId,
    'content': content,
    'sender_id': senderId,
    'edit_id': editId,
    'message_id': ?messageId,
    'client_message_id': ?clientMessageId,
  }, BackendStoredMessageDto.fromJson);

  /// Deletes [senderId]'s message for everyone (`delete_message`): one
  /// deleted before, or never stored, is deleted too. Exactly one of
  /// [messageId] and [clientMessageId] names it.
  Future<void> deleteMessage(
    int chatId, {
    required int senderId,
    int? messageId,
    String? clientMessageId,
  }) => _decoded(
    'delete_message',
    () => _transport.invoke('delete_message', {
      'chat_id': chatId,
      'sender_id': senderId,
      'message_id': ?messageId,
      'client_message_id': ?clientMessageId,
    }),
  );

  /// [userId]'s read mark in [chatId] (`get_read_state`).
  Future<BackendReadStateDto> readState(int chatId, {required int userId}) =>
      _function('get_read_state', {
        'chat_id': chatId,
        'user_id': userId,
      }, BackendReadStateDto.fromJson);

  /// Moves the user's read mark in [chatId] up to [maxId] (`read_history`),
  /// tagged with [writeTag] when given.
  Future<void> readHistory(
    int chatId, {
    required int maxId,
    String? writeTag,
  }) => _transport.rpc('read_history', {
    'p_chat_id': chatId,
    'p_max_id': maxId,
    'p_write_tag': ?writeTag,
  });

  // --- Opened content ------------------------------------------------------

  /// The user opened [messageIds] of [chatId] (`open_content`).
  Future<void> openContent(int chatId, List<int> messageIds) => _transport.rpc(
    'open_content',
    {'p_chat_id': chatId, 'p_message_ids': messageIds},
  );

  // --- Reactions -----------------------------------------------------------

  /// Makes [reactions] the user's whole set on a message
  /// (`set_message_reactions`). Exactly one of [messageId] and
  /// [clientMessageId] names it.
  Future<void> setMessageReactions(
    int chatId, {
    required List<String> reactions,
    int? messageId,
    String? clientMessageId,
  }) => _transport.rpc('set_message_reactions', {
    'p_chat_id': chatId,
    'p_reactions': reactions,
    'p_message_id': ?messageId,
    'p_client_message_id': ?clientMessageId,
  });

  /// The user saw the reactions on their messages [messageIds]
  /// (`read_reactions`).
  Future<void> readReactions(int chatId, List<int> messageIds) =>
      _transport.rpc('read_reactions', {
        'p_chat_id': chatId,
        'p_message_ids': messageIds,
      });

  /// The user saw every reaction in [chatId] (`read_all_reactions`).
  Future<void> readAllReactions(int chatId) =>
      _transport.rpc('read_all_reactions', {'p_chat_id': chatId});

  /// The most reactors one [messageReactors] answers.
  static const int reactorsLimit = 100;

  /// Who reacted to the message [messageId], [limit] of them at most and
  /// never over [reactorsLimit], with [reaction] alone when given, from
  /// [cursor] on (`get_message_reactors`).
  Future<BackendReactorsPageDto> messageReactors(
    int chatId,
    int messageId, {
    required int limit,
    String? reaction,
    String? cursor,
  }) => _rpcObject('get_message_reactors', {
    'p_chat_id': chatId,
    'p_message_id': messageId,
    'p_limit': math.min(limit, reactorsLimit),
    'p_reaction': ?reaction,
    'p_cursor': ?cursor,
  }, BackendReactorsPageDto.fromJson);

  /// The user's oldest message in [chatId] with a reaction they have not
  /// seen; null for none (`get_oldest_unread_reaction`).
  Future<int?> oldestUnreadReaction(int chatId) => _decoded(
    'get_oldest_unread_reaction',
    () async => switch (await _transport.rpc('get_oldest_unread_reaction', {
      'p_chat_id': chatId,
    })) {
      null => null,
      final int id => id,
      final other => throw FormatException(
        'get_oldest_unread_reaction answered $other',
      ),
    },
  );

  /// What the user may do with reactions in [chatId] (`get_reaction_rules`).
  Future<BackendReactionRulesDto> reactionRules(int chatId) => _rpcObject(
    'get_reaction_rules',
    {'p_chat_id': chatId},
    BackendReactionRulesDto.fromJson,
  );

  /// The reactions there are, each a content key, in the server's order
  /// (`get_available_reactions`).
  Future<List<String>> availableReactions() => _decoded(
    'get_available_reactions',
    () async =>
        switch (await _transport.rpc('get_available_reactions', const {})) {
          final List<Object?> keys => [
            for (final key in keys)
              switch (key) {
                final String key => key,
                final other => throw FormatException('$other is no reaction'),
              },
          ],
          final other => throw FormatException(
            'get_available_reactions answered $other',
          ),
        },
  );

  // --- The content library --------------------------------------------------

  /// The most packs, or pieces of content, one page of the library has.
  static const int libraryPageLimit = 100;

  /// The most keys one [describeContent] takes.
  static const int describedKeysLimit = 100;

  /// [limit] of the user's packs after [cursor] (`get_installed_packs`).
  Future<BackendInstalledPacksDto> installedPacks({
    required int limit,
    String? cursor,
  }) => _rpcObject('get_installed_packs', {
    'p_limit': math.min(limit, libraryPageLimit),
    'p_cursor': ?cursor,
  }, BackendInstalledPacksDto.fromJson);

  /// The pack [id] with everything in it; null when there is none
  /// (`get_pack`).
  Future<BackendPackDto?> pack(String id) =>
      _rpcMaybe('get_pack', {'p_pack_id': id}, BackendPackDto.fromJson);

  /// [limit] of what the pack [id] holds after [cursor]
  /// (`get_pack_contents`).
  Future<BackendContentPageDto> packContents(
    String id, {
    required int limit,
    String? cursor,
  }) => _rpcObject('get_pack_contents', {
    'p_pack_id': id,
    'p_limit': math.min(limit, libraryPageLimit),
    'p_cursor': ?cursor,
  }, BackendContentPageDto.fromJson);

  /// [limit] of the content [query] finds after [cursor]
  /// (`search_content`).
  Future<BackendContentPageDto> searchContent(
    String query, {
    required int limit,
    String? cursor,
  }) => _rpcObject('search_content', {
    'p_query': query,
    'p_limit': math.min(limit, libraryPageLimit),
    'p_cursor': ?cursor,
  }, BackendContentPageDto.fromJson);

  /// What each of [keys] is, [describedKeysLimit] of them at most; one there
  /// is not is left out (`describe_content`).
  Future<List<BackendContentItemDto>> describeContent(List<String> keys) =>
      _rpcList('describe_content', {
        'p_keys': keys,
      }, BackendContentItemDto.fromJson);

  /// Where the file of [key] is; null when there is none
  /// (`get_content_file`).
  Future<BackendContentFileDto?> contentFile(String key) => _rpcMaybe(
    'get_content_file',
    {'p_key': key},
    BackendContentFileDto.fromJson,
  );

  /// The bytes at [path] of the library's bucket from [start] up to but
  /// without [end]: [BackendTransport.download].
  Future<Uint8List> downloadContent(String path, {int start = 0, int? end}) =>
      _transport.download('library', path, start: start, end: end);

  // --- The user's chats ----------------------------------------------------

  /// Changes the user's settings of [chatId] (`update_chat_settings`).
  Future<void> updateChatSettings(
    int chatId,
    BackendChatSettingsDto settings,
  ) => _transport.rpc('update_chat_settings', {
    'p_chat_id': chatId,
    'p_settings': settings.toJson(),
  });

  /// Pins [chatId] on top, or unpins it (`pin_chat`).
  Future<void> pinChat(int chatId, {required bool pinned}) =>
      _transport.rpc('pin_chat', {'p_chat_id': chatId, 'p_pinned': pinned});

  /// Puts the pinned chats of [folder] in the order of [chatIds]
  /// (`reorder_pinned_chats`).
  Future<void> reorderPinnedChats(int folder, List<int> chatIds) => _transport
      .rpc('reorder_pinned_chats', {'p_folder': folder, 'p_chat_ids': chatIds});

  /// Deletes [chatId], [how] being `for_me`, `for_everyone` or `leave`
  /// (`delete_chat`).
  Future<void> deleteChat(int chatId, {required String how}) =>
      _transport.rpc('delete_chat', {'p_chat_id': chatId, 'p_how': how});

  /// Makes [text] the user's draft in [chatId]; null clears it
  /// (`save_draft`).
  Future<void> saveDraft(int chatId, String? text) =>
      _transport.rpc('save_draft', {
        'p_chat_id': chatId,
        'p_draft': switch (text) {
          final text? => {'text': text},
          null => null,
        },
      });

  /// Makes [userId] the user's contact (`add_contact`), or no longer one
  /// (`remove_contact`).
  Future<void> setContact(int userId, {required bool contact}) => _transport
      .rpc(contact ? 'add_contact' : 'remove_contact', {'p_user_id': userId});

  // --- Chat filters --------------------------------------------------------

  /// The user's chat filters, in order (`get_chat_filters`).
  Future<List<BackendChatFilterDto>> chatFilters() =>
      _rpcList('get_chat_filters', const {}, BackendChatFilterDto.fromJson);

  /// Makes [filter], or edits the one of its id, whole (`save_chat_filter`).
  Future<void> saveChatFilter(BackendChatFilterDto filter) =>
      _transport.rpc('save_chat_filter', {'p_filter': filter.toJson()});

  /// Deletes the filter [id] (`delete_chat_filter`).
  Future<void> deleteChatFilter(int id) =>
      _transport.rpc('delete_chat_filter', {'p_id': id});

  /// Puts the filters in the order of [ids] (`reorder_chat_filters`).
  Future<void> reorderChatFilters(List<int> ids) =>
      _transport.rpc('reorder_chat_filters', {'p_ids': ids});

  /// Pins [chatId] in the filter [id], or unpins it (`pin_in_filter`).
  Future<void> pinInFilter(int id, int chatId, {required bool pinned}) =>
      _transport.rpc('pin_in_filter', {
        'p_filter': id,
        'p_chat_id': chatId,
        'p_pinned': pinned,
      });

  /// Puts the filter [id]'s pinned chats in the order of [chatIds]
  /// (`reorder_filter_pinned`).
  Future<void> reorderFilterPinned(int id, List<int> chatIds) => _transport.rpc(
    'reorder_filter_pinned',
    {'p_filter': id, 'p_chat_ids': chatIds},
  );

  // --- Presence ------------------------------------------------------------

  /// Follows the presence events sent to [userId], on the private broadcast
  /// channel `user:<id>`. An event that does not decode is logged and
  /// dropped, one of another name dropped. [onLink] and the returned
  /// function are [BackendTransport.followBroadcast]'s.
  void Function() followPresence({
    required int userId,
    required void Function(BackendStatusDto status) onStatus,
    required void Function(BackendChatActionDto action) onAction,
    required void Function({required bool up}) onLink,
  }) => _transport.followBroadcast(
    topic: 'user:$userId',
    onEvent: (event, payload) {
      switch (event) {
        case 'status':
          _deliver(event, payload, BackendStatusDto.fromJson, onStatus);
        case 'action':
          _deliver(event, payload, BackendChatActionDto.fromJson, onAction);
      }
    },
    onLink: onLink,
  );

  /// The statuses of [userIds] (`get_statuses`).
  Future<List<BackendStatusDto>> statuses(List<int> userIds) => _rpcList(
    'get_statuses',
    {'p_user_ids': userIds},
    BackendStatusDto.fromJson,
  );

  /// How many of [chatId]'s members are online (`get_chat_online`).
  Future<BackendChatOnlineDto> chatOnline(int chatId) => _rpcObject(
    'get_chat_online',
    {'p_chat_id': chatId},
    BackendChatOnlineDto.fromJson,
  );

  /// Tells the user is online for a while, or [offline] now
  /// (`update_status`).
  Future<BackendServerTimeDto> updateStatus({required bool offline}) =>
      _rpcObject('update_status', {
        'p_offline': offline,
      }, BackendServerTimeDto.fromJson);

  /// Tells [chatId]'s members the user does [kind] in it; null stops
  /// (`send_chat_action`).
  Future<void> sendChatAction(int chatId, String? kind) =>
      _transport.rpc('send_chat_action', {'p_chat_id': chatId, 'p_kind': kind});

  /// Makes [privacy] who sees the user's last seen time: `everybody` or
  /// `nobody` (`set_last_seen_privacy`).
  Future<void> setLastSeenPrivacy(String privacy) =>
      _transport.rpc('set_last_seen_privacy', {'p_privacy': privacy});

  // --- Notifications -------------------------------------------------------

  /// The account's notification settings (`get_notify_settings`).
  Future<BackendNotifySettingsDto> notifySettings() => _rpcObject(
    'get_notify_settings',
    const {},
    BackendNotifySettingsDto.fromJson,
  );

  /// Sets those of one [kind] of chat, `direct`, `group` or `channel`
  /// (`set_notify_settings`); answers them all.
  Future<BackendNotifySettingsDto> setNotifySettings({
    required String kind,
    required int? mutedUntil,
    required bool preview,
  }) => _rpcObject('set_notify_settings', {
    'p_kind': kind,
    'p_muted_until': mutedUntil,
    'p_preview': preview,
  }, BackendNotifySettingsDto.fromJson);

  /// Puts every kind back to its default (`reset_notify_settings`); answers
  /// them all.
  Future<BackendNotifySettingsDto> resetNotifySettings() => _rpcObject(
    'reset_notify_settings',
    const {},
    BackendNotifySettingsDto.fromJson,
  );

  /// Registers a device for pushes (`register_push_device`); [keyId] and
  /// [key] in base64.
  Future<void> registerPushDevice({
    required String deviceId,
    required String platform,
    required String token,
    required String keyId,
    required String key,
    required String? locale,
    required String? appVersion,
  }) => _transport.rpc('register_push_device', {
    'p_device_id': deviceId,
    'p_platform': platform,
    'p_token': token,
    'p_key_id': keyId,
    'p_key': key,
    'p_locale': locale,
    'p_app_version': appVersion,
  });

  /// Forgets the device registered with [token] (`unregister_push_device`).
  Future<void> unregisterPushDevice(String token) =>
      _transport.rpc('unregister_push_device', {'p_token': token});

  // --- Decoding ------------------------------------------------------------

  // An Edge Function that answers an object.
  Future<T> _function<T>(
    String function,
    Map<String, Object?> body,
    T Function(Map<String, dynamic> json) decode,
  ) => _decoded(
    function,
    () async => decode(await _transport.invoke(function, body)),
  );

  // An RPC that answers an object.
  Future<T> _rpcObject<T>(
    String function,
    Map<String, Object?> params,
    T Function(Map<String, dynamic> json) decode,
  ) => _decoded(
    function,
    () async =>
        decode(_objectOf(function, await _transport.rpc(function, params))),
  );

  // An RPC that answers an object, or null for none.
  Future<T?> _rpcMaybe<T extends Object>(
    String function,
    Map<String, Object?> params,
    T Function(Map<String, dynamic> json) decode,
  ) => _decoded(
    function,
    () async => switch (await _transport.rpc(function, params)) {
      null => null,
      final json => decode(_objectOf(function, json)),
    },
  );

  // An RPC that answers an array of objects.
  Future<List<T>> _rpcList<T>(
    String function,
    Map<String, Object?> params,
    T Function(Map<String, dynamic> json) decode,
  ) => _decoded(
    function,
    () async => switch (await _transport.rpc(function, params)) {
      final List<Object?> rows => [
        for (final row in rows) decode(_objectOf(function, row)),
      ],
      final other => throw FormatException('$function answered $other'),
    },
  );

  // [call]'s answer; one that is not [function]'s shape is a failure of the
  // backend like the others.
  static Future<T> _decoded<T>(
    String function,
    Future<T> Function() call,
  ) async {
    try {
      return await call();
    } on FormatException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        BackendFailure.malformed(function, error),
        stackTrace,
      );
    } on CheckedFromJsonException catch (error, stackTrace) {
      Error.throwWithStackTrace(
        BackendFailure.malformed(function, error),
        stackTrace,
      );
    }
  }

  static Map<String, dynamic> _objectOf(String function, Object? json) =>
      switch (json) {
        final Map<String, dynamic> object => object,
        final other => throw FormatException('$function answered $other'),
      };

  // Hands what a feed sent to [deliver]; one that does not decode is logged
  // and dropped: a feed has no caller to fail.
  static void _deliver<T>(
    String feed,
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> json) decode,
    void Function(T dto) deliver,
  ) {
    final T dto;
    try {
      dto = decode(json);
    } on Object catch (error, stackTrace) {
      l.w('A row of the feed $feed was dropped: $error', stackTrace);
      return;
    }
    deliver(dto);
  }
}
