import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_session.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_sync_adapter.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_sync_dto.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/backend/backend_transport.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:l/l.dart';

/// The demo backend's account sync ([SyncSource]): the signed-in user's
/// update log through the account sync Edge Functions, its live feed over
/// Realtime inserts of `public.user_updates`, and the chat list.
///
/// ## Wire
///
/// | Call | Edge Function | Body |
/// | --- | --- | --- |
/// | [state] | `get_state` | `{}` |
/// | [difference] | `get_difference` | `{pts, total_limit?}` (the [difference]'s limit is the launch's count cutoff) |
/// | [chats] | `load_dialogs` | `{limit, page_token?}` |
/// | [chatsById] | `get_peer_dialogs` | `{chat_ids}`, at most 100 a request |
/// | [filters] | the RPC `get_chat_filters` | none |
/// | [listen] | Realtime `INSERT` on `user_updates`, `user_id=eq.<user>` | |
///
/// Each acts as the session's user ([BackendSession.userId], signed in and
/// joined on first use). The answers are decoded into the DTOs and mapped
/// by [BackendSyncAdapter]; a kind this build does not know is
/// [SyncUpdate.unknown] and still moves the cursor.
///
/// ## Failures
///
/// A server not reached ([BackendUnreachable], the session's included)
/// throws [SyncUnreachable]: the engine keeps its cursor and tries again on
/// the next trigger. A refusal ([BackendRefused]) or an answer of the wrong
/// shape throws as it is: the engine fails and retries with backoff.
///
/// ## The live feed
///
/// The first subscribe waits for the session; until it is up, the feed
/// tries again every [resubscribeAfter], and the subscribe that finally
/// lands after a failed one is a resubscribe (the launch's difference may
/// have failed meanwhile). The client resubscribes on its own after a
/// drop; each such return is a resubscribe. [live] is whether the feed is
/// up, for the connection status. A row that does not decode is logged and
/// dropped: the gap it leaves makes the engine ask the difference.
final class BackendSyncSource implements SyncSource {
  /// The source over [transport], as [session]'s user.
  BackendSyncSource({
    required BackendTransport transport,
    required this.session,
    this.resubscribeAfter = const Duration(seconds: 5),
    DateTime Function()? now,
  }) : _transport = transport,
       _now = now;

  final BackendTransport _transport;

  /// The calls' transport, for the other calls made as the same user.
  BackendTransport get transport => _transport;

  /// The user the source acts as.
  final BackendSession session;

  /// How long the live feed waits before trying a subscribe again while
  /// the session cannot be had.
  final Duration resubscribeAfter;

  final DateTime Function()? _now;

  /// The most chat ids one `get_peer_dialogs` takes.
  static const int peerDialogsLimit = 100;

  /// Whether the live feed is up.
  ValueListenable<bool> get live => _$live;
  final ValueNotifier<bool> _$live = ValueNotifier(false);

  BackendSyncAdapter? _$adapter;

  Future<BackendSyncAdapter> _adapter() async {
    final userId = await session.userId();
    return switch (_$adapter) {
      final adapter? when adapter.userId == userId => adapter,
      _ => _$adapter = switch (_now) {
        final now? => BackendSyncAdapter(userId: userId, now: now),
        null => BackendSyncAdapter(userId: userId),
      },
    };
  }

  // --- Requests -------------------------------------------------------------

  @override
  Future<SyncState> state() => _request((adapter) async {
    final answer = await _transport.invoke('get_state', const {});
    return adapter.stateOf(BackendStateDto.fromJson(answer));
  });

  @override
  Future<Difference> difference(SyncState from, {int? limit}) =>
      _request((adapter) async {
        // The server takes a count cutoff of 1 or more; none at all
        // means: anything past the cursor is too many.
        if (limit != null && limit < 1) {
          final answer = await _transport.invoke('get_state', const {});
          final now = adapter.stateOf(BackendStateDto.fromJson(answer));
          return now.pts > from.pts
              ? Difference.tooLong(now)
              : Difference.empty(now);
        }
        final answer = await _transport.invoke('get_difference', {
          'pts': from.pts,
          'total_limit': ?limit,
        });
        return adapter.differenceOf(BackendDifferenceDto.fromJson(answer));
      });

  @override
  Future<ChatListPage> chats({required int limit, PageToken? after}) =>
      _request((adapter) async {
        final answer = await _transport.invoke('load_dialogs', {
          'limit': limit,
          'page_token': ?after?.value,
        });
        final page = BackendDialogsDto.fromJson(answer);
        return ChatListPage(
          [for (final dialog in page.dialogs) adapter.summaryOf(dialog)],
          next: switch (page.nextPageToken) {
            final token? => PageToken(token),
            null => null,
          },
        );
      });

  @override
  Future<List<ChatSummary>> chatsById(Iterable<CachedChatId> ids) =>
      _request((adapter) async {
        // Another source's chat is never the backend's.
        final chatIds = {
          for (final id in ids) ?BackendChatDataSource.chatIdOfCache(id),
        }.toList();
        final summaries = <ChatSummary>[];
        for (var at = 0; at < chatIds.length; at += peerDialogsLimit) {
          final answer = await _transport.invoke('get_peer_dialogs', {
            'chat_ids': chatIds.sublist(
              at,
              math.min(at + peerDialogsLimit, chatIds.length),
            ),
          });
          summaries.addAll([
            for (final dialog in BackendPeerDialogsDto.fromJson(answer).dialogs)
              adapter.summaryOf(dialog),
          ]);
        }
        return summaries;
      });

  @override
  Future<ChatFilters> filters() => _request((adapter) async {
    final answer = await _transport.rpc('get_chat_filters', const {});
    return adapter.filtersOf(switch (answer) {
      final List<dynamic> list => BackendChatFiltersDto.fromJson(list).filters,
      _ => throw const FormatException('get_chat_filters: not a list'),
    });
  });

  // One request as the session's user: a server not reached is
  // [SyncUnreachable], anything else goes up as it is.
  Future<T> _request<T>(
    Future<T> Function(BackendSyncAdapter adapter) call,
  ) async {
    try {
      return await call(await _adapter());
    } on BackendUnreachable catch (error) {
      throw SyncUnreachable(error);
    }
  }

  // --- The live feed --------------------------------------------------------

  @override
  void Function() listen({
    required void Function(UpdateBatch batch) onBatch,
    required void Function() onResubscribed,
  }) {
    var stopped = false;
    var everUp = false;
    var failedBefore = false;
    void Function()? unfollow;
    Timer? retry;

    void onLink({required bool up}) {
      if (stopped) return;
      _$live.value = up;
      if (!up) return;
      if (everUp || failedBefore) onResubscribed();
      everUp = true;
    }

    Future<void> subscribe() async {
      final BackendSyncAdapter adapter;
      try {
        adapter = await _adapter();
      } on Object catch (error, stackTrace) {
        if (stopped) return;
        failedBefore = true;
        l.w('The account feed waits for the session: $error', stackTrace);
        retry = Timer(resubscribeAfter, () => unawaited(subscribe()));
        return;
      }
      if (stopped) return;
      unfollow = _transport.followInserts(
        table: 'user_updates',
        column: 'user_id',
        value: adapter.userId,
        onInsert: (row) {
          if (stopped) return;
          final UpdateBatch batch;
          try {
            batch = adapter.batchOf(BackendUpdateDto.fromJson(row));
          } on Object catch (error, stackTrace) {
            l.w('An account feed row was dropped: $error', stackTrace);
            return;
          }
          onBatch(batch);
        },
        onLink: onLink,
      );
    }

    unawaited(subscribe());
    return () {
      if (stopped) return;
      stopped = true;
      retry?.cancel();
      unfollow?.call();
      _$live.value = false;
    };
  }

  /// Frees [live].
  void dispose() => _$live.dispose();
}
