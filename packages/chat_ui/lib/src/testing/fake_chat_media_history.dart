import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;

/// One question a [FakeChatMediaHistory] was asked.
typedef FakeMediaQuery = ({
  String kind,
  int messageId,
  MediaItemId item,
  ChatMediaFilter filter,
  int before,
  int after,
});

/// A [ChatMediaHistory] over lists the test holds, answering as the lists
/// are when each answer is given.
///
/// With [hold] set, answers wait until the test [release]s them, so a test
/// can see what is asked while a load runs; with [failure] set, the next
/// answers throw it; with [countsKnown] false the slices carry no counts.
/// [changed] tells the listeners the lists changed.
final class FakeChatMediaHistory
    with ChangeNotifier
    implements ChatMediaHistory {
  /// A history of [lists], one per filter (an absent one is empty).
  FakeChatMediaHistory([Map<ChatMediaFilter, List<ChatMediaEntry>>? lists])
    : lists = {
        for (final filter in ChatMediaFilter.values)
          filter: [...?lists?[filter]],
      };

  /// The lists; change them, then call [changed].
  final Map<ChatMediaFilter, List<ChatMediaEntry>> lists;

  /// Every question asked, in order.
  final List<FakeMediaQuery> queries = [];

  /// Whether answers wait for [release].
  bool hold = false;

  /// Whether the answers carry the list's counts; without them a slice says
  /// none (a history still indexing the chat).
  bool countsKnown = true;

  /// What the answers throw, while set.
  Object? failure;

  final List<void Function()> _held = [];

  /// How many answers wait for [release].
  int get pending => _held.length;

  /// Gives the answers held so far, in order.
  void release() {
    final held = [..._held];
    _held.clear();
    for (final answer in held) {
      answer();
    }
  }

  /// Tells the listeners the lists changed.
  void changed() => notifyListeners();

  @override
  Future<ChatMediaSlice?> around(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int before = 48,
    int after = 48,
  }) => _answer((
    kind: 'around',
    messageId: messageId,
    item: item,
    filter: filter,
    before: before,
    after: after,
  ), (at) => (at - before, at + after + 1));

  @override
  Future<ChatMediaSlice?> before(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int limit = 48,
  }) => _answer((
    kind: 'before',
    messageId: messageId,
    item: item,
    filter: filter,
    before: limit,
    after: 0,
  ), (at) => (at - limit, at));

  @override
  Future<ChatMediaSlice?> after(
    int messageId,
    MediaItemId item, {
    required ChatMediaFilter filter,
    int limit = 48,
  }) => _answer((
    kind: 'after',
    messageId: messageId,
    item: item,
    filter: filter,
    before: 0,
    after: limit,
  ), (at) => (at + 1, at + 1 + limit));

  Future<ChatMediaSlice?> _answer(
    FakeMediaQuery query,
    (int, int) Function(int at) range,
  ) {
    queries.add(query);
    final completer = Completer<ChatMediaSlice?>();
    void answer() {
      if (failure case final error?) {
        completer.completeError(error);
        return;
      }
      final list = lists[query.filter]!;
      final at = list.indexWhere(
        (entry) => entry.messageId == query.messageId && entry.id == query.item,
      );
      if (at < 0) {
        completer.complete(null);
        return;
      }
      final (from, to) = range(at);
      final start = math.max(0, from);
      final end = math.min(list.length, math.max(start, to));
      completer.complete(
        ChatMediaSlice(
          entries: List.unmodifiable(list.sublist(start, end)),
          skippedBefore: countsKnown ? start : null,
          skippedAfter: countsKnown ? list.length - end : null,
        ),
      );
    }

    if (hold) {
      _held.add(answer);
    } else {
      scheduleMicrotask(answer);
    }
    return completer.future;
  }
}
