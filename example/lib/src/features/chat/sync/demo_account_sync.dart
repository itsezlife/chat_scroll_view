import 'dart:async';

import 'package:chat_outbox/chat_outbox.dart' show ChatOutbox, OutgoingReceipts;
import 'package:chat_scroll_view_example/src/common/utils/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/features/chat/sync/demo_update_log.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter/widgets.dart' show AppLifecycleListener;

/// The demo account kept current by account sync: the [engine] over the
/// demo server's update [log] and the app database's account cache, the
/// headless [chatList], and the outbox's [receipts] (echoes, the second
/// check).
///
/// The host's inputs to the engine are fed here: the app's visibility
/// (`AppLifecycleListener`) is the engine's foreground, and the demo
/// server's link coming back is the live feed's resubscribe, which is the
/// engine's reconnect.
///
/// ## Send while away
///
/// [sendWhileAway] is the debug check of what the app missed: at the next
/// hide of the app the live feed is lost (as a phone's socket dies in the
/// background) and a peer posts into the account's chats a moment later,
/// one message at a time; at the next show the feed is back. The chat
/// list and an open chat then catch up from the log, not from the feed.
/// With the server cut off (offline, or the debug panel's cut) the feed is
/// down already: the peer posts at once.
final class DemoAccountSync {
  /// Keeps [store] equal to [log] under [policy], showing Updating on
  /// [connection]; [outbox]'s messages get their receipts.
  DemoAccountSync({
    required this.log,
    required SyncStore store,
    required ChatOutbox<Object?> outbox,
    ConnectionMonitor? connection,
    SyncPolicy policy = SyncPolicy.mobile,
    this.awayDelay = const Duration(seconds: 1),
    this.awayPace = const Duration(milliseconds: 300),
  }) {
    engine = SyncEngine(
      source: log,
      store: store,
      policy: policy,
      connection: connection,
    );
    chatList = ChatList(engine: engine, store: store, source: log);
    receipts = OutgoingReceipts(outbox);
    _$stopReceipts = receipts.follow(engine);
  }

  /// The demo server's update log.
  final DemoUpdateLog log;

  /// How long after the hide the peer starts posting, for [sendWhileAway].
  final Duration awayDelay;

  /// How long between the peer's posts, for [sendWhileAway].
  final Duration awayPace;

  /// The engine.
  late final SyncEngine engine;

  /// The chat list, headless.
  late final ChatList chatList;

  /// The server's receipts of the user's messages.
  late final OutgoingReceipts receipts;

  late final void Function() _$stopReceipts;
  AppLifecycleListener? _$lifecycle;
  int? _$awayPosts;
  bool _$awayLost = false;
  final List<Timer> _$timers = [];
  bool _$disposed = false;

  /// The chat list as a foundation listenable, for a widget.
  late final foundation.ValueListenable<List<ChatSummary>> summaries =
      ValueListenableBridge(chatList);

  /// Starts: the cached chat list, the engine, and the app's visibility as
  /// its foreground. [onWifi] picks the launch's count cutoff.
  void start({bool onWifi = false}) {
    if (_$disposed || _$lifecycle != null) return;
    unawaited(chatList.load());
    engine.launched(onWifi: onWifi);
    _$lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
  }

  /// The server's unread count of [chatId] (null while the list has no
  /// summary of it): the page-down counter's. The caller disposes it.
  MappedValueListenable<List<ChatSummary>, int?> unreadOf(String chatId) =>
      summaries.map(
        (chats) => switch ([
          for (final summary in chats)
            if (summary.chat.value == chatId) summary,
        ]) {
          [final summary, ...] => summary.unreadCount,
          _ => null,
        },
      );

  /// Arms [count] peer posts for the app's next stay in the background,
  /// with the live feed lost meanwhile; posts at once when the server is
  /// cut off. A later call replaces an armed one.
  void sendWhileAway(int count) {
    if (_$disposed || count < 1) return;
    if (!log.reachable) {
      _post(count);
      return;
    }
    _$awayPosts = count;
  }

  /// Whether a [sendWhileAway] waits for the app to leave.
  bool get awayArmed => _$awayPosts != null;

  void _onHide() {
    engine.foregroundChanged(foreground: false);
    if (_$awayPosts case final count?) {
      _$awayPosts = null;
      _$awayLost = true;
      log.feedLost();
      _$timers.add(Timer(awayDelay, () => _post(count)));
    }
  }

  void _onShow() {
    if (_$awayLost) {
      _$awayLost = false;
      log.feedBack();
    }
    engine.foregroundChanged(foreground: true);
  }

  void _post(int count) {
    final chats = log.directory.toList();
    if (chats.isEmpty) return;
    for (var i = 0; i < count; i++) {
      _$timers.add(
        Timer(awayPace * i, () {
          if (_$disposed) return;
          log.postPeer(
            chats[i % chats.length].id,
            body: 'Posted while you were away (${i + 1} of $count)',
          );
        }),
      );
    }
  }

  /// Stops the engine, the list and the receipts. Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$lifecycle?.dispose();
    for (final timer in _$timers) {
      timer.cancel();
    }
    _$stopReceipts();
    receipts.dispose();
    chatList.dispose();
    engine.dispose();
  }
}
