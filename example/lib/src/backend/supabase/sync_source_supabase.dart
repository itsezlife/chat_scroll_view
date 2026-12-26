import 'dart:async';
import 'dart:math' as math;

import 'package:chat_scroll_view_example/src/backend/supabase/backend_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_client.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_failure.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_request_adapter.dart';
import 'package:chat_scroll_view_example/src/backend/supabase/backend_session.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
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
/// joined on first use). [BackendAdapter] maps the answers; a kind this
/// build does not know is [SyncUpdate.unknown] and still moves the cursor.
///
/// ## Failures
///
/// A server not reached ([BackendFailure$Unreachable], the session's included)
/// throws [SyncUnreachable]: the engine keeps its cursor and tries again on
/// the next trigger. A refusal ([BackendFailure$Refused]) or an answer of
/// the wrong shape throws as it is: the engine fails and retries with
/// backoff.
///
/// ## The live feed
///
/// The first subscribe waits for the session; until it is up, the feed
/// tries again every [resubscribeAfter], and the subscribe that finally
/// lands after a failed one is a resubscribe (the launch's difference may
/// have failed meanwhile). The client resubscribes on its own after a
/// drop; each such return is a resubscribe. [live] is whether the feed is
/// up, for the connection status. A row that cannot be read is logged and
/// dropped: the gap it leaves makes the engine ask the difference.
final class SyncSource$Supabase implements SyncSource {
  /// The source over [client], as [session]'s user.
  SyncSource$Supabase({
    required BackendClient client,
    required this.session,
    required DescribeContent describe,
    this.resubscribeAfter = const Duration(seconds: 5),
    DateTime Function()? now,
  }) : _client = client,
       _describe = describe,
       _now = now;

  final BackendClient _client;
  final DescribeContent _describe;

  /// The user the source acts as.
  final BackendSession session;

  /// How long the live feed waits before trying a subscribe again while
  /// the session cannot be had.
  final Duration resubscribeAfter;

  final DateTime Function()? _now;

  /// Whether the live feed is up.
  ValueListenable<bool> get live => _$live;
  final ValueNotifier<bool> _$live = ValueNotifier(false);

  BackendAdapter? _$adapter;

  Future<BackendAdapter> _adapter() async {
    final userId = await session.userId();
    return switch (_$adapter) {
      final adapter? when adapter.userId == userId => adapter,
      _ => _$adapter = switch (_now) {
        final now? => BackendAdapter(
          userId: userId,
          describe: _describe,
          now: now,
        ),
        null => BackendAdapter(userId: userId, describe: _describe),
      },
    };
  }

  // --- Requests -------------------------------------------------------------

  @override
  Future<SyncState> state() =>
      _request((adapter) async => adapter.stateOf(await _client.state()));

  @override
  Future<Difference> difference(SyncState from, {int? limit}) =>
      _request((adapter) async {
        // The server takes a count cutoff of 1 or more; none at all
        // means: anything past the cursor is too many.
        if (limit != null && limit < 1) {
          final now = adapter.stateOf(await _client.state());
          return now.pts > from.pts
              ? Difference.tooLong(now)
              : Difference.empty(now);
        }
        return adapter.differenceOf(
          await _client.difference(from.pts, totalLimit: limit),
        );
      });

  @override
  Future<ChatListPage> chats({required int limit, PageToken? after}) =>
      _request((adapter) async {
        final page = await _client.dialogs(
          limit: limit,
          pageToken: after?.value,
        );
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
        final chatIds = BackendRequestAdapter.chatIdsOf(ids.toSet());
        return [
          for (
            var at = 0;
            at < chatIds.length;
            at += BackendClient.peerDialogsLimit
          )
            for (final dialog in (await _client.peerDialogs(
              chatIds.sublist(
                at,
                math.min(at + BackendClient.peerDialogsLimit, chatIds.length),
              ),
            )).dialogs)
              adapter.summaryOf(dialog),
        ];
      });

  @override
  Future<ChatFilters> filters() => _request(
    (adapter) async => adapter.filtersOf(await _client.chatFilters()),
  );

  // One request as the session's user: a server not reached is
  // [SyncUnreachable], anything else goes up as it is. An answer that is not the
  // function's too, unlike in the other seams (`BackendFailure.reach`): the
  // server did answer, so no link comes back to ask again after, and the
  // engine asks again by itself what failed.
  Future<T> _request<T>(Future<T> Function(BackendAdapter adapter) call) async {
    try {
      return await call(await _adapter());
    } on BackendFailure$Unreachable catch (error) {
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
      final BackendAdapter adapter;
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
      unfollow = _client.followUpdates(
        userId: adapter.userId,
        onUpdate: (update) {
          if (stopped) return;
          final UpdateBatch batch;
          try {
            batch = adapter.batchOf(update);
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
