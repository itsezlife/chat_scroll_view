import 'dart:async';

import 'package:chat_ui/chat_ui.dart' show ChatListPresence;
import 'package:chrome_foundation/chrome_foundation.dart'
    show ValueListenableBridge;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' as foundation;
import 'package:flutter/gestures.dart' show GestureBinding, PointerEvent;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyEvent;
import 'package:flutter/widgets.dart'
    show AppLifecycleListener, AppLifecycleState, WidgetsBinding;

/// The account's presence ([presence]) wired to the app: the lifecycle as
/// its shown and hidden, the user's input as activity (a desktop goes
/// offline when idle), every committed incoming message of the account's
/// sync as heard, and the chat list's rows as watches ([chatList]).
///
/// ## Lifecycle
///
/// | App | Presence |
/// | --- | --- |
/// | resumed | shown |
/// | inactive (a window or a tab losing focus), when [blurHides] | hidden |
/// | hidden, paused, detached | hidden |
///
/// A phone's inactive is a passing shade or a call screen, not a leave:
/// only a desktop app and a browser ([blurHides]) go offline on blur.
///
/// The device's own heartbeat and send actions are reported as
/// diagnostics (`presence`: kinds and counts, never text).
final class AccountPresence {
  /// The presence of [self] over [source] under [policy]; [engine]'s
  /// committed incoming messages are heard, their sender read by
  /// [senderOf]; [summaryOf] gives a chat's kind and peer.
  AccountPresence({
    required PresenceSource source,
    required UserId self,
    required PresencePolicy policy,
    required ChatSummary? Function(CachedChatId chat) summaryOf,
    required UserId? Function(CachedChatId chat, CachedMessage message)
    senderOf,
    SyncEngine? engine,
    bool Function(CachedChatId chat)? isSaved,
    this.blurHides = false,
    DateTime Function()? now,
  }) : _summaryOf = summaryOf,
       _senderOf = senderOf,
       _isSaved = isSaved {
    presence = Presence(
      source: _ObservedPresenceSource(source),
      self: self,
      policy: policy,
      now: now,
      canSendActions: canSendActions,
      onFailure: (error, stackTrace) => ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.presence,
        PresenceOp.refused,
        error: error,
        stackTrace: stackTrace,
      ),
    );
    _$stopCommits = engine?.followCommits(_onCommit);
  }

  /// The model.
  late final Presence presence;

  /// Whether losing focus is leaving (a desktop app, a browser).
  final bool blurHides;

  final ChatSummary? Function(CachedChatId chat) _summaryOf;
  final UserId? Function(CachedChatId chat, CachedMessage message) _senderOf;
  final bool Function(CachedChatId chat)? _isSaved;

  void Function()? _$stopCommits;
  AppLifecycleListener? _$lifecycle;
  bool _$followsInput = false;
  DateTime? _$lastInput;
  final List<void Function()> _$stops = [];
  bool _$disposed = false;

  /// The chat list's rows over [presence]: a direct chat's peer watched
  /// while its row is on screen.
  late final ChatListPresence chatList = _ChatListPresence(this);

  /// Starts following the app's lifecycle (shown now when the app is in
  /// front, or before the first frame) and, when the policy goes offline
  /// on idle, the user's input.
  void start() {
    if (_$disposed || _$lifecycle != null) return;
    _$lifecycle = AppLifecycleListener(onStateChange: _onState);
    switch (WidgetsBinding.instance.lifecycleState) {
      case null || AppLifecycleState.resumed:
        presence.shown();
      case _:
        break;
    }
    if (presence.policy.idleOffline != null) {
      _$followsInput = true;
      GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
      HardwareKeyboard.instance.addHandler(_onKey);
    }
  }

  void _onState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        presence.shown();
      case AppLifecycleState.inactive:
        if (blurHides) presence.hidden();
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        presence.hidden();
    }
  }

  // Input is many events a second: one activity a second is enough for an
  // idle rule counted in tens of seconds.
  void _input() {
    final now = DateTime.now();
    if (_$lastInput case final last?
        when now.difference(last) < const Duration(seconds: 1)) {
      return;
    }
    _$lastInput = now;
    presence.userActive();
  }

  void _onPointer(PointerEvent event) => _input();

  bool _onKey(KeyEvent event) {
    _input();
    return false;
  }

  void _onCommit(SyncCommit commit) {
    for (final update in commit.updates) {
      if (update case SyncUpdate$NewMessage(
        :final chat,
        :final message,
        outgoing: false,
      )) {
        if (_senderOf(chat, message) case final user?) {
          presence.heardMessage(chat, user);
        }
      }
    }
  }

  /// Whether the user's send actions in [chat] go to its members: not in
  /// the saved chat, not in a channel.
  bool canSendActions(CachedChatId chat) {
    if (_isSaved?.call(chat) ?? false) return false;
    return switch (_summaryOf(chat)?.kind) {
      ChatKind.channel => false,
      _ => true,
    };
  }

  /// The other user of the direct chat [chat]; null for any other chat.
  UserId? peerOf(CachedChatId chat) => switch (_summaryOf(chat)) {
    ChatSummary(kind: ChatKind.direct, :final peer) => peer,
    _ => null,
  };

  /// The kind of [chat] as the list knows it; null while unknown.
  ChatKind? kindOf(CachedChatId chat) => _summaryOf(chat)?.kind;

  /// The user does [kind] in [chat] now; nothing while the app is hidden
  /// (a panel left open behind it is not the user acting).
  void userActed(CachedChatId chat, SendActionKind kind) {
    if (!presence.isShown) return;
    presence.userActed(chat, kind, peer: peerOf(chat));
  }

  /// The user's uploads, by chat, while [uploading] answers them: each
  /// chat's kind told every second while [changes] says an upload runs.
  void followUploads(
    foundation.Listenable changes,
    Map<CachedChatId, SendActionKind> Function() uploading,
  ) {
    Timer? tick;
    void act() {
      final now = uploading();
      if (now.isEmpty) {
        tick?.cancel();
        tick = null;
        return;
      }
      now.forEach(userActed);
      tick ??= Timer.periodic(const Duration(seconds: 1), (_) => act());
    }

    changes.addListener(act);
    _$stops.add(() {
      changes.removeListener(act);
      tick?.cancel();
    });
  }

  /// Stops the lifecycle, the input, the commits and the model.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$lifecycle?.dispose();
    if (_$followsInput) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
      HardwareKeyboard.instance.removeHandler(_onKey);
    }
    _$stopCommits?.call();
    for (final stop in _$stops) {
      stop();
    }
    presence.dispose();
  }
}

/// The operations of the example's `presence` diagnostics events.
enum PresenceOp implements DiagnosticOp {
  /// The user's send action went to the server: `kind`, or `cancel`.
  sendAction,

  /// The user's own status went to the server: `online`.
  heartbeat,

  /// The server refused a presence request.
  refused,
}

// The source, each own heartbeat and send action reported as it leaves.
final class _ObservedPresenceSource implements PresenceSource {
  _ObservedPresenceSource(this._inner);

  final PresenceSource _inner;

  @override
  void Function() listen({
    required void Function(PresenceSignal signal) onSignal,
    required void Function({required bool up}) onLink,
  }) => _inner.listen(onSignal: onSignal, onLink: onLink);

  @override
  Future<Map<UserId, UserStatus>> statuses(Iterable<UserId> users) =>
      _inner.statuses(users);

  @override
  Future<ChatOnline> chatOnline(CachedChatId chat) => _inner.chatOnline(chat);

  @override
  Future<DateTime> setOnline({required bool online}) {
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.presence,
      PresenceOp.heartbeat,
      fields: () => {'online': online},
    );
    return _inner.setOnline(online: online);
  }

  @override
  Future<void> sendAction(CachedChatId chat, SendActionKind? kind) {
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.presence,
      PresenceOp.sendAction,
      correlation: ChatCorrelation(chatId: chat.value),
      fields: () => {'kind': kind?.value ?? 'cancel'},
    );
    return _inner.sendAction(chat, kind);
  }
}

final class _ChatListPresence implements ChatListPresence {
  _ChatListPresence(this._owner);

  final AccountPresence _owner;

  @override
  foundation.ValueListenable<ChatActivity> activityOf(ChatSummary chat) =>
      ValueListenableBridge(_owner.presence.activityOf(chat.chat));

  @override
  foundation.ValueListenable<UserStatus?>? statusOf(ChatSummary chat) =>
      switch (chat) {
        ChatSummary(kind: ChatKind.direct, :final peer?) =>
          ValueListenableBridge(_owner.presence.statusOf(peer)),
        _ => null,
      };

  @override
  void Function() watch(ChatSummary chat) => switch (chat) {
    ChatSummary(kind: ChatKind.direct, :final peer?) =>
      _owner.presence.watchUsers([peer]),
    _ => () {},
  };
}
