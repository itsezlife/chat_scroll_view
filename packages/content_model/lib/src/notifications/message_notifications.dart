import 'dart:async';
import 'dart:collection';

import 'package:content_model/src/data/message_cache.dart';
import 'package:content_model/src/diagnostics/chat_diagnostics.dart';
import 'package:content_model/src/diagnostics/chat_event.dart';
import 'package:content_model/src/notifications/message_notice.dart';
import 'package:content_model/src/notifications/notice_activity.dart';
import 'package:content_model/src/notifications/notice_alert.dart';
import 'package:content_model/src/notifications/notice_board.dart';
import 'package:content_model/src/notifications/notice_response.dart';
import 'package:content_model/src/notifications/notice_sound.dart';
import 'package:content_model/src/notifications/notification_policy.dart';
import 'package:content_model/src/notifications/notification_settings.dart';
import 'package:content_model/src/notifications/notification_sink.dart';
import 'package:content_model/src/notifications/push_wake_up.dart';
import 'package:content_model/src/notifications/quiet_modes.dart';
import 'package:content_model/src/sync/chat_summary.dart';
import 'package:content_model/src/sync/sync_commit.dart';
import 'package:content_model/src/sync/sync_engine.dart';
import 'package:content_model/src/sync/sync_phase.dart';
import 'package:content_model/src/sync/sync_update.dart';
import 'package:listen/listen.dart';

/// The operations of the `notifications` diagnostics events. Ids, counts
/// and kinds only, never a message's words or a sender's name.
enum NotificationOp implements DiagnosticOp {
  /// A chat's notification was drawn: `chat`, `notices`, `alert`. Debug.
  posted,

  /// A chat's notification was taken away: `chat`. Debug.
  removed,

  /// An alert without a notification (banner, in-chat sound): `chat`,
  /// `alert`. Debug.
  alerted,

  /// An incoming message was not shown: `chat`, `reason` (`muted`,
  /// `kindOff`, `read`, `dismissed`). Trace.
  suppressed,

  /// An alert lost its sound: `chat`, `gate` (`recording`, `call`,
  /// `quietMode`, `throttle`, `limit`). Trace.
  silenced,

  /// A push reached the running app: `kind`, `pts`. Debug.
  pushed,

  /// The user acted on a notification: `kind`, `chat`; `repeated` when the
  /// input guard dropped it. Debug.
  responded,

  /// A sink call failed: `call`. Warning, with the error.
  failed,
}

/// The device's message notifications for one account: a projection of its
/// incoming unread messages that are not muted and not on screen (the
/// [board]), kept equal to the account as it changes, drawn by a
/// [NotificationSink], with the alert decided when a notice first appears.
///
/// One per account, made by the host beside the account's sync and fed its
/// commits ([follow]), the app's lifecycle ([foregroundChanged]), the chat
/// open and visible ([visibleChat]: the chat whose read gate is open) and
/// the settings. It starts hidden with an empty board: notices of a
/// catch-up are posted quietly.
///
/// ## The board (per chat C, message m)
///
/// | State | Trigger | Effect |
/// | --- | --- | --- |
/// | any | m incoming, C not muted, C's kind on, C not visible | m on C (the newest [NotificationPolicy.perChat]); C posted; the alert below |
/// | any | m outgoing (from any device) | nothing |
/// | any | m in a muted C, not a mention | nothing |
/// | any | m in a muted C, a mention or reply | as unmuted |
/// | any | m's kind off | nothing |
/// | any | m at or below C's read mark or dismissed mark | nothing |
/// | any | m in C open and visible, not read on arrival, and the policy asks ([NotificationPolicy.openChat]) | as C not visible |
/// | any | m in C open and visible, otherwise | not shown; [NoticeAlert.inChat] when the policy and settings let it |
/// | any | m silent, or brought by a catch-up | posted with [NoticeAlert.none]; a silent one where a banner is all there is, a banner with no sound and no vibration |
/// | any | m edited | nothing: a shown notice keeps its words |
/// | C shown | read of C up to x (here, told by [readHere] at once, or elsewhere) | after [NotificationPolicy.readDebounce], notices ≤ x go; C re-posted or removed |
/// | C shown | messages of C deleted | they go; C re-posted or removed |
/// | C shown | C muted, removed, or its kind turned off | C removed |
/// | C shown | C becomes visible | nothing: its notices go as its messages are read (the open chat reads what it shows) |
/// | C shown | [NoticeResponse.swiped] up to u | notices ≤ u go without a call (the OS took them); later ones ≤ u are never shown |
/// | C shown | [NoticeResponse.markedRead] or [NoticeResponse.replied] up to x | notices ≤ x go at once; the host reads |
/// | n chats shown | another arrives past [NotificationPolicy.maxChats] | the oldest drawn one is removed (kept on the board) |
/// | 2+ chats shown | [NotificationPolicy.summary] | the summary drawn or updated; at 1 or 0, taken away |
/// | any | [clear] (sign-out) | every notification removed, the badge 0 |
///
/// ## The alert (one per change: the newest live arrival's)
///
/// | App | Policy [NotificationPolicy.inFront] | Alert |
/// | --- | --- | --- |
/// | hidden | any | [NoticeAlert.system] |
/// | in front | [NoticeInFront.system] | [NoticeAlert.system] |
/// | in front | [NoticeInFront.inApp] | [NoticeAlert.inApp] by the in-app settings |
/// | in front | [NoticeInFront.banner] | not drawn on the board: [NoticeAlert.banner] when in-app preview is on, else [NoticeAlert.inApp] sound and vibration only |
///
/// The sound in it is what the user chose for the chat, else for its kind
/// ([NotificationSettings.sounds]), as far as [NotificationPolicy.soundOf]
/// follows the choice; [NoticeSound.none] with the in-app sound setting off,
/// which counts for [NoticeAlert.system] too where the policy says
/// ([NotificationPolicy.soundSettingAlways]).
///
/// Every other chat re-posted in the same change is quiet.
///
/// ## The gates (in this order; the first that is closed decides)
///
/// | Gate | Closed while | The alert |
/// | --- | --- | --- |
/// | recording, call | the host's [NoticeActivity] says so, unless [NotificationPolicy.soundsWhileRecording] or [NotificationPolicy.soundsInCall] | loses its sound, by [NotificationPolicy.silencing] |
/// | quiet mode | a [QuietMode] of [NotificationPolicy.quietModes] holds | the same |
/// | throttle | [NotificationPolicy.soundThrottle] has not passed since the last sound (per chat or for all) | is posted quietly; a banner loses its sound |
/// | limit | the chat made as many sounds as [NotificationPolicy.soundLimit] lets it | loses its sound, by [NotificationPolicy.silencing] |
///
/// The open chat's sound has the first two only. This is where a notice's
/// sound is decided: whatever plays it is told once and asks nothing.
///
/// ## Pushes while running
///
/// [pushed] only tells the followed engine the account moved: the sync
/// shows what the push said, by the same key.
final class MessageNotifications {
  /// The notifications drawn by [sink] under [policy].
  ///
  /// [settings] are the notification settings (the policy's defaults when
  /// null); [visibleChat] is the chat open and visible, or null, and
  /// [readsOnArrival] whether that chat reads a message as it arrives, for a
  /// policy that asks ([NoticeOpenChat.readOnArrival]); without it a visible
  /// chat does. [soundLimitOf] is a chat's own
  /// limit, null for none; without it each has [NotificationPolicy.soundLimit].
  /// [activity] tells, as an alert is made, what the app's audio is busy with, and
  /// [quietModes] what the system asks for; the caller keeps both. [chats]
  /// answers every chat the device keeps, for the badge and for a chat not
  /// heard in a commit yet. [senderOf] names a message's sender (its row's
  /// [CachedMessage.sender] when null). [onResponse] hears taps, replies
  /// and mark-reads (swipes are the model's), a repeated one dropped.
  MessageNotifications({
    required NotificationSink sink,
    this.policy = NotificationPolicy.standard,
    ValueListenable<NotificationSettings>? settings,
    ValueListenable<CachedChatId?>? visibleChat,
    bool Function(CachedChatId chat)? readsOnArrival,
    NoticeSoundLimit? Function(CachedChatId chat)? soundLimitOf,
    NoticeActivity Function()? activity,
    QuietModes? quietModes,
    Iterable<ChatSummary> Function()? chats,
    NoticeSender Function(CachedChatId chat, CachedMessage message)? senderOf,
    void Function(NoticeResponse response)? onResponse,
    DateTime Function()? now,
  }) : _sink = sink,
       _settings = settings,
       _visibleChat = visibleChat,
       _readsOnArrival = readsOnArrival,
       _soundLimitOf = soundLimitOf ?? ((_) => policy.soundLimit),
       _activity = activity,
       _quietModes = quietModes,
       _chats = chats,
       _senderOf = senderOf,
       _onResponse = onResponse,
       _now = now ?? DateTime.now {
    _settings?.addListener(_settingsChanged);
    _$stopResponses = sink.listen(_respond);
  }

  /// The platform's rules.
  final NotificationPolicy policy;

  final NotificationSink _sink;
  final ValueListenable<NotificationSettings>? _settings;
  final ValueListenable<CachedChatId?>? _visibleChat;
  final bool Function(CachedChatId chat)? _readsOnArrival;
  final NoticeSoundLimit? Function(CachedChatId chat) _soundLimitOf;
  final NoticeActivity Function()? _activity;
  final QuietModes? _quietModes;
  final Iterable<ChatSummary> Function()? _chats;
  final NoticeSender Function(CachedChatId chat, CachedMessage message)?
  _senderOf;
  final void Function(NoticeResponse response)? _onResponse;
  final DateTime Function() _now;

  late final void Function() _$stopResponses;
  void Function()? _$stopEngine;
  SyncEngine? _$engine;
  bool _$disposed = false;
  bool _$foreground = false;

  final Map<CachedChatId, _ChatState> _$states = {};
  final Map<CachedChatId, ChatSummary> _$summaries = {};
  final ValueNotifier<NoticeBoard> _$board = ValueNotifier(NoticeBoard.empty);
  NoticeBoard _$drawn = NoticeBoard.empty;
  NoticeSummary? _$summary;
  int? _$badge;

  final Map<CachedChatId, int> _$pendingReads = {};
  Timer? _$readTimer;
  final Map<CachedChatId?, DateTime> _$lastSound = {};
  final Map<CachedChatId, ({int sounds, DateTime last})> _$soundRuns = {};
  final Map<(Type, CachedChatId, int), DateTime> _$lastResponse = {};

  /// Every chat's notices on show, newest first (past
  /// [NotificationPolicy.maxChats] too).
  ValueListenable<NoticeBoard> get board => _$board;

  /// Whether the app is in front.
  bool get isForeground => _$foreground;

  NotificationSettings get _currentSettings =>
      _settings?.value ?? policy.defaults;

  // --- Inputs -----------------------------------------------------------------

  /// Follows [engine]'s commits (those of a catch-up quietly) and sends it
  /// [pushed] wake-ups; the returned function stops it.
  void Function() follow(SyncEngine engine) {
    _$stopEngine?.call();
    _$engine = engine;
    final stop = engine.followCommits(
      (commit) => heard(commit, catchUp: engine.value is SyncPhase$CatchingUp),
    );
    void stopFollowing() {
      stop();
      if (identical(_$engine, engine)) {
        _$engine = null;
        _$stopEngine = null;
      }
    }

    return _$stopEngine = stopFollowing;
  }

  /// The app came to the front ([foreground] true) or left it. Leaving
  /// clears the reads waiting for [NotificationPolicy.readDebounce] at once.
  void foregroundChanged({required bool foreground}) {
    if (_$disposed || foreground == _$foreground) return;
    _$foreground = foreground;
    if (!foreground) _flushReads();
  }

  /// A push reached the running app: the account moved to its cursor. The
  /// sync shows what it said.
  void pushed(PushWakeUp wakeUp) {
    if (_$disposed) return;
    _report(ChatEventLevel.debug, NotificationOp.pushed, {
      'kind': switch (wakeUp) {
        PushWakeUp$Message() => 'msg',
        PushWakeUp$Read() => 'read',
        PushWakeUp$Deleted() => 'del',
      },
      'pts': wakeUp.pts,
    });
    _$engine?.pushed(pts: wakeUp.pts);
  }

  /// A push reached the running app that could not be read (another wire
  /// version, another key): the account moved, by how much it did not say.
  void pushedUnread() {
    if (_$disposed) return;
    _report(ChatEventLevel.debug, NotificationOp.pushed, {'kind': 'unread'});
    _$engine?.pushed();
  }

  /// Applies one committed write of the account; [catchUp] when a
  /// difference brought it (its arrivals post quietly). [follow] calls this.
  void heard(SyncCommit commit, {bool catchUp = false}) {
    if (_$disposed) return;
    final settings = _currentSettings;
    for (final summary in commit.chats) {
      _$summaries[summary.chat] = summary;
      if (summary.muted) _keepMentionsOnly(summary.chat);
      // A read the summary carries (a page, a fetch) or a counter at zero
      // clears like a read update.
      if (_$states[summary.chat]?.notices case final notices?
          when notices.isNotEmpty) {
        final upTo = summary.unreadCount == 0 && !summary.markedUnread
            ? notices.lastKey()!
            : summary.readInboxMaxId;
        if (upTo >= notices.firstKey()!) _read(summary.chat, upTo);
      }
    }
    for (final chat in commit.removedChats) {
      _$summaries.remove(chat);
      _$states.remove(chat);
    }
    final arrivals = <MessageNotice>[];
    final inChat = <CachedChatId>{};
    for (final update in commit.updates) {
      switch (update) {
        case final SyncUpdate$NewMessage update when !update.outgoing:
          switch (_admit(update, settings)) {
            case _Admitted(:final notice):
              arrivals.add(notice);
            case _Visible(:final chat):
              if (!update.silent) inChat.add(chat);
            case _Refused() || _Duplicate():
              break;
          }
        case SyncUpdate$ReadInbox(:final chat, :final maxId):
          _read(chat, maxId);
        case SyncUpdate$DeleteMessages(:final chat, :final ids):
          if (_$states[chat] case final state?)
            ids.forEach(state.notices.remove);
        case SyncUpdate$ChatRemoved(:final chat):
          _$states.remove(chat);
        case SyncUpdate$NewMessage() ||
            SyncUpdate$EditMessage() ||
            SyncUpdate$MessageReactions() ||
            SyncUpdate$ContentOpened() ||
            SyncUpdate$ReadOutbox() ||
            SyncUpdate$ChatSummary() ||
            SyncUpdate$PinnedOrder() ||
            SyncUpdate$Draft() ||
            SyncUpdate$ChatTooLong() ||
            SyncUpdate$NotifySettings() ||
            SyncUpdate$Filters() ||
            SyncUpdate$Unknown():
          break;
      }
    }
    final quiet = catchUp;
    for (final chat in inChat) {
      if (!quiet && policy.openChatSound && settings.inChatSound) {
        final alert = _gated(
          const NoticeAlert.inChat(),
          chat,
          _summaryOf(chat)?.kind ?? ChatKind.direct,
        );
        if (!alert.isQuiet) _alert(alert, chat);
      }
    }
    _publish(arrivals: quiet ? const [] : arrivals);
  }

  /// The user read [chat] up to [maxId] (a server message id) on this
  /// device: its notices up to it go now, before the read comes back
  /// through the sync, after the policy's [NotificationPolicy.readDebounce]
  /// as any read.
  void readHere(CachedChatId chat, int maxId) {
    if (_$disposed) return;
    _read(chat, maxId);
    if (policy.readDebounce == Duration.zero) _publish();
  }

  /// Takes every notification away and forgets every notice (sign-out).
  void clear() {
    if (_$disposed) return;
    _$states.clear();
    _$summaries.clear();
    _$pendingReads.clear();
    _$lastSound.clear();
    _$soundRuns.clear();
    _$readTimer?.cancel();
    _$readTimer = null;
    _$drawn = NoticeBoard.empty;
    _$board.value = NoticeBoard.empty;
    _$summary = null;
    _$badge = 0;
    _call('removeAll', _sink.removeAll);
    _call('setBadge', () => _sink.setBadge(0));
  }

  /// Stops every input; the notifications drawn stay.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$stopEngine?.call();
    _$stopResponses();
    _settings?.removeListener(_settingsChanged);
    _$readTimer?.cancel();
    _$board.dispose();
  }

  // --- Admission --------------------------------------------------------------

  _Admission _admit(
    SyncUpdate$NewMessage update,
    NotificationSettings settings,
  ) {
    final chat = update.chat;
    final summary = _summaryOf(chat);
    final kind = summary?.kind ?? ChatKind.direct;
    final message = update.message;
    if (_isSeen(chat)) return _Visible(chat);
    final state = _$states[chat];
    final readUpTo = [
      summary?.readInboxMaxId ?? 0,
      state?.readUpTo ?? 0,
      _$pendingReads[chat] ?? 0,
    ].reduce((a, b) => a > b ? a : b);
    final kindSettings = settings.forKind(kind);
    final reason = switch (update) {
      _ when (summary?.muted ?? false) && !update.mentionsMe => 'muted',
      _ when !kindSettings.enabledAt(_now()) => 'kindOff',
      _ when message.id <= readUpTo => 'read',
      _ when message.id <= (state?.dismissedUpTo ?? 0) => 'dismissed',
      _ => null,
    };
    if (reason != null) {
      _report(ChatEventLevel.trace, NotificationOp.suppressed, {
        'chat': chat,
        'reason': reason,
      });
      return const _Refused();
    }
    final notice = MessageNotice(
      chat: chat,
      messageId: message.id,
      sender:
          _senderOf?.call(chat, message) ?? NoticeSender(name: message.sender),
      chatTitle: summary?.title ?? message.sender,
      chatKind: kind,
      preview: kindSettings.preview ? update.preview : null,
      date: message.createdAt,
      mention: update.mentionsMe,
      silent: update.silent,
    );
    if (_bannerInFront) return _Admitted(notice);
    final notices = _$states.putIfAbsent(chat, _ChatState.new).notices;
    final known = notices[message.id];
    notices[message.id] = notice;
    // A push's copy replaced by the sync's is the same notice: no alert.
    return known == null ? _Admitted(notice) : const _Duplicate();
  }

  bool get _bannerInFront =>
      _$foreground && policy.inFront == NoticeInFront.banner;

  // Whether a message of [chat] is seen as it arrives.
  bool _isSeen(CachedChatId chat) =>
      _$foreground &&
      _visibleChat?.value == chat &&
      switch (policy.openChat) {
        NoticeOpenChat.visible => true,
        NoticeOpenChat.readOnArrival => _readsOnArrival?.call(chat) ?? true,
      };

  ChatSummary? _summaryOf(CachedChatId chat) {
    if (_$summaries[chat] case final summary?) return summary;
    for (final summary in _chats?.call() ?? const <ChatSummary>[]) {
      if (summary.chat == chat) return summary;
    }
    return null;
  }

  // A muted chat keeps only the notices that would notify in it anyway.
  void _keepMentionsOnly(CachedChatId chat) {
    _$states[chat]?.notices.removeWhere((_, notice) => !notice.mention);
  }

  // --- Reads --------------------------------------------------------------------

  void _read(CachedChatId chat, int maxId) {
    if (policy.readDebounce == Duration.zero) {
      _applyRead(chat, maxId);
      return;
    }
    final pending = _$pendingReads[chat];
    if (pending == null || maxId > pending) _$pendingReads[chat] = maxId;
    _$readTimer?.cancel();
    _$readTimer = Timer(policy.readDebounce, () {
      _$readTimer = null;
      _flushReads();
    });
  }

  void _flushReads() {
    _$readTimer?.cancel();
    _$readTimer = null;
    if (_$pendingReads.isEmpty) return;
    for (final MapEntry(key: chat, value: maxId) in _$pendingReads.entries) {
      _applyRead(chat, maxId);
    }
    _$pendingReads.clear();
    _publish();
  }

  void _applyRead(CachedChatId chat, int maxId) {
    final state = _$states.putIfAbsent(chat, _ChatState.new);
    if (maxId > state.readUpTo) state.readUpTo = maxId;
    state.notices.removeWhere((id, _) => id <= maxId);
  }

  // --- Responses ----------------------------------------------------------------

  void _respond(NoticeResponse response) {
    if (_$disposed) return;
    final kind = switch (response) {
      NoticeResponse$Opened() => 'opened',
      NoticeResponse$Replied() => 'replied',
      NoticeResponse$MarkedRead() => 'markedRead',
      NoticeResponse$Swiped() => 'swiped',
    };
    switch (response) {
      case NoticeResponse$Swiped(:final chat, :final upTo):
        _report(ChatEventLevel.debug, NotificationOp.responded, {
          'kind': kind,
          'chat': chat,
        });
        final state = _$states.putIfAbsent(chat, _ChatState.new);
        if (upTo > state.dismissedUpTo) state.dismissedUpTo = upTo;
        state.notices.removeWhere((id, _) => id <= upTo);
        // The OS already took the notification away: forget it was drawn,
        // so nothing removes it again.
        _$drawn = NoticeBoard([
          for (final shown in _$drawn.chats)
            if (shown.chat != chat) shown,
        ]);
        _publish();
        return;
      case NoticeResponse$Replied(:final chat, toMessage: final upTo) ||
          NoticeResponse$MarkedRead(:final chat, maxId: final upTo):
        final key = (response.runtimeType, chat, upTo);
        final now = _now();
        final last = _$lastResponse[key];
        if (last != null && now.difference(last) < policy.responseGuard) {
          _report(ChatEventLevel.debug, NotificationOp.responded, {
            'kind': kind,
            'chat': chat,
            'repeated': true,
          });
          return;
        }
        _$lastResponse
          ..removeWhere((_, at) => now.difference(at) >= policy.responseGuard)
          ..[key] = now;
        _applyRead(chat, upTo);
        _publish();
      case NoticeResponse$Opened():
        break;
    }
    _report(ChatEventLevel.debug, NotificationOp.responded, {
      'kind': kind,
      'chat': response.chat,
    });
    _onResponse?.call(response);
  }

  // --- Inputs that change what shows --------------------------------------------

  void _settingsChanged() {
    if (_$disposed) return;
    final settings = _currentSettings;
    final now = _now();
    for (final MapEntry(key: chat, value: state) in _$states.entries) {
      final kind = _summaryOf(chat)?.kind ?? state.kind;
      if (!settings.forKind(kind).enabledAt(now)) state.notices.clear();
    }
    _publish();
  }

  // --- Drawing --------------------------------------------------------------------

  void _publish({List<MessageNotice> arrivals = const []}) {
    if (_$disposed) return;
    final board = NoticeBoard([
      for (final MapEntry(key: chat, value: state) in _$states.entries)
        ?_noticesOf(chat, state),
    ]);
    _$board.value = board;
    final drawn = switch (policy.maxChats) {
      final max? => board.take(max),
      null => board,
    };
    final (:alertChat, :alert) = _alertFor(arrivals);
    final diff = drawn.diff(_$drawn);
    _$drawn = drawn;
    for (final chat in diff.removed) {
      _report(ChatEventLevel.debug, NotificationOp.removed, {'chat': chat});
      _call('remove', () => _sink.remove(chat));
    }
    for (final chat in diff.posted.reversed) {
      final chatAlert = chat.chat == alertChat
          ? alert
          : const NoticeAlert.none();
      _report(ChatEventLevel.debug, NotificationOp.posted, {
        'chat': chat.chat,
        'notices': chat.notices.length,
        'alert': _alertName(chatAlert),
      });
      _call('post', () => _sink.post(chat, alert: chatAlert));
    }
    if (policy.summary) {
      final summary = board.chats.length >= 2 ? board.summary : null;
      if (summary != _$summary) {
        _$summary = summary;
        _call('summarize', () => _sink.summarize(summary));
      }
    }
    _updateBadge();
  }

  ChatNotices? _noticesOf(CachedChatId chat, _ChatState state) {
    if (state.notices.isEmpty) return null;
    final ordered = state.notices.values.toList();
    final kept = ordered.length > policy.perChat
        ? ordered.sublist(ordered.length - policy.perChat)
        : ordered;
    final summary = _summaryOf(chat);
    state.kind = summary?.kind ?? kept.last.chatKind;
    return ChatNotices(
      chat: chat,
      title: summary?.title ?? kept.last.chatTitle,
      kind: state.kind,
      notices: kept,
      unreadCount: summary?.unreadCount,
    );
  }

  // The newest live arrival alerts; in banner mode it alerts without being
  // drawn. Answers the chat whose post carries the alert, if any.
  ({CachedChatId? alertChat, NoticeAlert alert}) _alertFor(
    List<MessageNotice> arrivals,
  ) {
    const quiet = (alertChat: null, alert: NoticeAlert.none());
    MessageNotice? newest;
    MessageNotice? newestSilent;
    for (final notice in arrivals) {
      final last = notice.silent ? newestSilent : newest;
      if (last != null && !notice.date.isAfter(last.date)) continue;
      notice.silent ? newestSilent = notice : newest = notice;
    }
    if (newest == null) {
      // The board does not draw it either: without a banner it would be shown
      // nowhere.
      if (newestSilent != null &&
          _bannerInFront &&
          _currentSettings.inApp.preview) {
        _alert(
          NoticeAlert.banner(
            newestSilent,
            sound: const NoticeSound.none(),
            vibrate: false,
          ),
          newestSilent.chat,
        );
      }
      return quiet;
    }
    final settings = _currentSettings;
    final inApp = settings.inApp;
    final chosen = policy.soundOf(
      settings.sounds.of(newest.chat, newest.chatKind),
      foreground: _$foreground,
    );
    final sound = inApp.sound ? chosen : const NoticeSound.none();
    if (_bannerInFront) {
      final alert = inApp.preview
          ? NoticeAlert.banner(newest, sound: sound, vibrate: inApp.vibrate)
          : NoticeAlert.inApp(
              sound: sound,
              vibrate: inApp.vibrate,
              preview: false,
            );
      final gated = _gated(alert, newest.chat, newest.chatKind);
      if (!gated.isQuiet) _alert(gated, newest.chat);
      return quiet;
    }
    final alert = switch ((_$foreground, policy.inFront)) {
      (false, _) || (true, NoticeInFront.system) => NoticeAlert.system(
        sound: policy.soundSettingAlways ? sound : chosen,
      ),
      (true, NoticeInFront.inApp || NoticeInFront.banner) => NoticeAlert.inApp(
        sound: sound,
        vibrate: inApp.vibrate,
        preview: inApp.preview,
      ),
    };
    return (
      alertChat: newest.chat,
      alert: _gated(alert, newest.chat, newest.chatKind),
    );
  }

  // [alert] as the gates leave it: whole, or without what it may not make
  // now. One that passes with its sound counts for the throttle and the
  // limit.
  NoticeAlert _gated(NoticeAlert alert, CachedChatId chat, ChatKind kind) {
    if (_closedGate() case final gate?) {
      _silenced(chat, gate);
      return _silence(alert, policy.silencing);
    }
    if (!alert.isAudible || alert is NoticeAlert$InChat) return alert;
    final now = _now();
    final throttleKey = policy.soundThrottlePerChat ? chat : null;
    if (policy.soundThrottle case final throttle?) {
      final last = _$lastSound[throttleKey];
      if (last != null && now.difference(last) < throttle) {
        _silenced(chat, 'throttle');
        return alert is NoticeAlert$System
            ? const NoticeAlert.none()
            : alert.withoutSound();
      }
    }
    if (_soundLimitOf(chat) case final limit? when limit.kinds.contains(kind)) {
      final run = switch (_$soundRuns[chat]) {
        final run? when now.difference(run.last) <= limit.window => run.sounds,
        _ => 0,
      };
      if (run >= limit.sounds) {
        _silenced(chat, 'limit');
        return _silence(alert, policy.silencing);
      }
      _$soundRuns[chat] = (sounds: run + 1, last: now);
    }
    _$lastSound[throttleKey] = now;
    return alert;
  }

  // What no notice may sound over now, whichever it is, if anything.
  String? _closedGate() {
    final activity = _activity?.call() ?? NoticeActivity.idle;
    if (activity.isRecording && !policy.soundsWhileRecording) {
      return 'recording';
    }
    if (activity.isInCall && !policy.soundsInCall) return 'call';
    final active = _quietModes?.active.value ?? const <QuietMode>{};
    return active.any(policy.quietModes.contains) ? 'quietMode' : null;
  }

  static NoticeAlert _silence(NoticeAlert alert, NoticeSilencing silencing) =>
      switch ((silencing, alert)) {
        (NoticeSilencing.soundOnly, _) => alert.withoutSound(),
        (NoticeSilencing.everything, NoticeAlert$Banner(:final notice)) =>
          NoticeAlert.banner(
            notice,
            sound: const NoticeSound.none(),
            vibrate: false,
          ),
        (NoticeSilencing.everything, _) => const NoticeAlert.none(),
      };

  void _silenced(CachedChatId chat, String gate) => _report(
    ChatEventLevel.trace,
    NotificationOp.silenced,
    {'chat': chat, 'gate': gate},
  );

  void _alert(NoticeAlert alert, CachedChatId chat) {
    _report(ChatEventLevel.debug, NotificationOp.alerted, {
      'chat': chat,
      'alert': _alertName(alert),
    });
    _call('alert', () => _sink.alert(alert, chat: chat));
  }

  void _updateBadge() {
    final badge = _currentSettings.badge;
    final summaries = _chats?.call() ?? _$summaries.values;
    var count = 0;
    for (final summary in summaries) {
      if (summary.muted && !badge.includeMuted) continue;
      if (badge.countMessages) {
        count += summary.unreadCount;
      } else if (summary.unreadCount > 0 || summary.markedUnread) {
        count += 1;
      }
    }
    if (count == _$badge) return;
    _$badge = count;
    _call('setBadge', () => _sink.setBadge(count));
  }

  void _call(String call, Future<void> Function() run) {
    Future<void> future;
    try {
      future = run();
    } on Object catch (error, stackTrace) {
      future = Future.error(error, stackTrace);
    }
    unawaited(
      future.catchError((Object error, StackTrace stackTrace) {
        _report(
          ChatEventLevel.warning,
          NotificationOp.failed,
          {'call': call},
          error: error,
          stackTrace: stackTrace,
        );
      }),
    );
  }

  static String _alertName(NoticeAlert alert) => switch (alert) {
    NoticeAlert$None() => 'none',
    NoticeAlert$System() => 'system',
    NoticeAlert$InApp() => 'inApp',
    NoticeAlert$Banner() => 'banner',
    NoticeAlert$InChat() => 'inChat',
  };

  static void _report(
    ChatEventLevel level,
    NotificationOp op,
    Map<String, Object> fields, {
    Object? error,
    StackTrace? stackTrace,
  }) => ChatDiagnostics.current.emit(
    level,
    ChatEventCategory.notifications,
    op,
    fields: () => fields,
    error: error,
    stackTrace: stackTrace,
  );
}

/// One chat's part of the board: its notices by message id (ascending) and
/// the marks below which nothing shows again.
final class _ChatState {
  final SplayTreeMap<int, MessageNotice> notices = SplayTreeMap();
  int readUpTo = 0;
  int dismissedUpTo = 0;
  ChatKind kind = ChatKind.direct;
}

sealed class _Admission {
  const _Admission();
}

final class _Admitted extends _Admission {
  const _Admitted(this.notice);
  final MessageNotice notice;
}

final class _Visible extends _Admission {
  const _Visible(this.chat);
  final CachedChatId chat;
}

final class _Refused extends _Admission {
  const _Refused();
}

final class _Duplicate extends _Admission {
  const _Duplicate();
}
