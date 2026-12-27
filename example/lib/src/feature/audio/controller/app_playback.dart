import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/opened_content.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/hint_counts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/once_player.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/once_settings.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/spent_content.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show PlayerStrings;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart' show MediaRowPictures;
import 'package:mpx_core/mpx_core.dart'
    show
        RecordSession,
        SoundArbiter,
        SoundKind,
        SoundPlatform,
        SoundPolicies,
        TrackedTransfers;
import 'package:mpx_player/mpx_player.dart';

/// Has the device's copy of the account say that the messages of a chat, by
/// their rows, were opened here, and when.
typedef MarkContentOpened =
    Future<void> Function(CachedChatId chat, Set<int> ids, DateTime at);

/// The one player of the app and everything that stands over it: the bar, the
/// full player, the floating round video and the system's own controls.
///
/// A chat plays through [open]; what plays is the app's and outlives the
/// chat's screen.
final class AppPlayback {
  /// The player over [backends], under the app's [arbiter], by the rules of
  /// [platform].
  ///
  /// [memory], [places], [hints] and [spent], owned here, keep what is
  /// remembered over a restart; [isReported] says whether the server was told
  /// that a message was opened, and [spent], which has the server's ids by
  /// [serverIdOf] (null for a message it does not have yet), is kept until
  /// then. [mark]
  /// has the device's copy of the account say what was opened, and [report]
  /// tells the server, both by the chat's own rows. [surface] makes the
  /// system's controls, null where there are none, and [words] what they and the bar say. [know]
  /// hears of every item a chat offers before it plays.
  AppPlayback({
    required this.platform,
    required bool hasTouch,
    required SoundArbiter arbiter,
    required this.backends,
    required this.memory,
    required FloatingMediaPlaces places,
    required this.spent,
    required HintCounts hints,
    required UserId? Function() self,
    required MarkContentOpened mark,
    required ContentOpenedReport report,
    required NowPlayingSurface? Function() surface,
    required PlayerStrings Function() words,
    required this.onceSettings,
    bool Function(CachedChatId chat, int message)? isReported,
    int? Function(CachedChatId chat, int message)? serverIdOf,
    void Function(MediaItem item)? know,
    ViewOnceDevice device = const ViewOnceDevice$None(),
    TrackedTransfers? transfers,
    DateTime Function() now = DateTime.now,
  }) : _hasTouch = hasTouch,
       _arbiter = arbiter,
       _places = places,
       _hints = hints,
       _isReported = isReported,
       _serverIdOf = serverIdOf ?? _sameId,
       _self = self,
       _mark = mark,
       _report = report,
       _surface = surface,
       _words = words,
       _know = know,
       _device = device,
       _transfers = transfers,
       _now = now {
    onceSettings.addListener(_onOnceSettings);
  }

  static int? _sameId(CachedChatId chat, int message) => message;

  final bool _hasTouch;
  final SoundArbiter _arbiter;
  final FloatingMediaPlaces _places;
  final HintCounts _hints;
  final bool Function(CachedChatId chat, int message)? _isReported;
  final int? Function(CachedChatId chat, int message) _serverIdOf;
  final UserId? Function() _self;
  final MarkContentOpened _mark;
  final ContentOpenedReport _report;
  final NowPlayingSurface? Function() _surface;
  final PlayerStrings Function() _words;
  final void Function(MediaItem item)? _know;
  final TrackedTransfers? _transfers;
  final ViewOnceDevice _device;
  final DateTime Function() _now;

  // Made with the first screen that reads any of it, not by the app's start.
  _Players? _$players;
  _Players get _players {
    assert(!_$disposed, 'The playback is disposed.');
    return _$players ??= _make();
  }

  _Players _make() {
    final opened = ContentOpened(
      policy: ChatListenedSink.policyOf(platform),
      mark: (chat, ids, at) {
        openedContent.add(chat, ids);
        return _mark(chat, ids, at);
      },
      report: _report,
      now: _now,
    );
    final player = PolicySharedPlayer(
      backends: backends,
      arbiter: _arbiter,
      policy: SharedPlayerPolicy.of(platform),
      routes: SoundPolicies.of(platform).routes,
      transfers: _transfers,
      store: memory,
      listened: ChatListenedSink(opened, copiesOf: _copiesOf),
    );
    return (
      player: player,
      bar:
          PlayerBarController(
              player: player,
              policy: PlayerBarPolicy.of(platform, hasTouch: _hasTouch),
              factsOf: factsOf,
              mayAct: (_, _) => mayLeave(),
              hint: () => _hints.playerBar,
              onHint: (hint) => _hints.playerBar = hint,
            )
            ..addOpenListener(_go)
            ..preview = _$preview,
      full: FullPlayerController(
        player: player,
        policy: FullPlayerPolicy.of(platform),
        factsOf: factsOf,
        gates: {
          for (final action in FullPlayerAction.values)
            action: (item) => _TrackGate(
              _$trackActions,
              () => _trackActionsOf(item).contains(action),
            ),
        },
        onAction: _actOnTrack,
      ),
      float: FloatingMediaController(
        player: player,
        rows: rows,
        policy: FloatingMediaPolicy.of(platform),
        places: _places,
        recording: recordingRound,
      )..addRevealListener((item) => _go(PlayerBarDestination.item(item))),
      once: switch (OncePlayer.over(backends)) {
        final backend? => ViewOnceController(
          backend: backend,
          arbiter: _arbiter,
          policy: _oncePolicy,
          opened: opened,
          onSpent: _spend,
          onCounting: _count,
          isGone: _wentMeanwhile,
          now: _now,
          device: _device,
          hints: _hints,
        )..addListener(_onOnce),
        null => null,
      },
      system: switch (_surface()) {
        final surface? => NowPlayingPublisher(
          player: player,
          surface: surface,
          detailsOf: _detailsOf,
          onOpen: (item) => _go(PlayerBarDestination.item(item)),
        ),
        null => null,
      },
    );
  }

  /// Whose rules everything here follows.
  final SoundPlatform platform;

  /// What plays here.
  final PlayerBackends backends;

  /// What is remembered over a restart.
  final ChatPlaybackStore memory;

  /// What was opened here in this run: shown before the account says it.
  final OpenedContent openedContent = OpenedContent();

  /// What was played once here and is gone, [isGone] before the account says
  /// it.
  final SpentContent spent;

  /// The user's settings of what is played once; owned here.
  final OnceSettings onceSettings;

  /// Which rows of the chats can show the playing round video.
  final MediaRowPictures rows = MediaRowPictures();

  /// Where the columns of the window's screens are, which the floating round
  /// video of a desktop stays in.
  final FloatingMediaAreas floatAreas = FloatingMediaAreas();

  /// Whether a round video is being recorded: the floating one hides.
  final ValueNotifier<bool> recordingRound = ValueNotifier(false);

  /// The player.
  SharedPlayer get player => _players.player;

  /// What every screen's bar shows.
  PlayerBarController get bar => _players.bar;

  /// What the full player shows.
  FullPlayerController get full => _players.full;

  /// The round video over the app.
  FloatingMediaController get float => _players.float;

  /// Plays what is played once; null where nothing here plays it.
  ViewOnceController? get once => _players.once;

  RecordPreviewSlot? _$preview;

  /// Has the bar show a take that [recorder] plays before it is sent, on a
  /// platform that has it there.
  void showPreviewsOf(RecordSession recorder) {
    if (_$disposed) return;
    _$preview?.dispose();
    _$preview = RecordPreviewSlot.of(recorder);
    _$players?.bar.preview = _$preview;
  }

  /// Goes where no open chat can: to a message of another chat, to the full
  /// player. The app's navigator sets it.
  ValueChanged<PlayerBarDestination>? goes;

  /// Takes the full player away: an action may lead to the chat under it.
  /// The app's page sets it.
  VoidCallback? closesFull;

  final ValueNotifier<int> _$trackActions = ValueNotifier(0);

  /// What a chat offers to do with a track is another.
  void trackActionsChanged() {
    if (!_$disposed) _$trackActions.value++;
  }

  bool _$disposed = false;

  // The chats whose screens are there, the topmost last.
  final List<ChatPlayback> _$open = [];

  // What is known of an item, for as long as anyone has it. A message's media
  // item stays the same object while the message is replaced around it.
  final Expando<ValueListenable<PlayerBarFacts?>> _$facts = Expando('facts');

  static final ValueListenable<PlayerBarFacts?> _unknown = ValueNotifier(null);

  /// The playback of [chat], whose messages are [source]'s; its screen closes
  /// it.
  ChatPlayback open(ChatId chat, ChatDataSource source) {
    late final ChatPlayback opened;
    opened = ChatPlayback(
      chat: chat,
      source: source,
      app: this,
      onClose: () => _$open.remove(opened),
    );
    _$open.add(opened);
    return opened;
  }

  /// Whether [message] of [chat] was opened: the account says so, or it was
  /// here and the account is still to be told.
  bool isOpened(ChatId chat, ChatMessage$User message) =>
      message.contentOpened || openedContent.has(chat, message.id);

  /// Whether what [message] of [chat] had is over: it was to go once it was
  /// opened, and it was closed here, or opened elsewhere; or its seconds are
  /// over. One still open here is not over, whatever the account says.
  ///
  /// [goneChanges] tells the end of the seconds of whatever this was asked of.
  bool isGone(ChatId chat, ChatMessage$User message) {
    if (_$onSurface.value == (chat: chat, id: message.id)) return false;
    if (!message.media.any((item) => item.lifetime.isLimited)) return false;
    if (_serverIdOf(chat, message.id) case final id? when spent.has(chat, id)) {
      return true;
    }
    if (_endOf(chat, message) case final end?) {
      return _$deadlines.isPast(end.endsAt);
    }
    return message.contentOpened && !openedContent.has(chat, message.id);
  }

  /// The time the content of [message] of [chat] still has; null while it does
  /// not run.
  MediaCountdown? countdownOf(ChatId chat, ChatMessage$User message) =>
      switch (_endOf(chat, message)) {
        final countdown? when !countdown.isOverAt(_now()) => countdown,
        _ => null,
      };

  // Counted here, it goes by this device, which knew the moment first and how
  // long a video is; otherwise by the server's word of when it was opened.
  MediaCountdown? _endOf(ChatId chat, ChatMessage$User message) =>
      switch (_serverIdOf(chat, message.id)) {
        final id? => spent.countdownOf(chat, id),
        null => null,
      } ??
      message.countdown;

  late final MediaDeadlines _$deadlines = MediaDeadlines(now: _now);

  /// The time now, by the server's clock.
  DateTime now() => _now();

  // The message whose item is on the surface of what is played once, which it
  // still has there, whoever opened it meanwhile.
  final ValueNotifier<OpenedMessage?> _$onSurface = ValueNotifier(null);

  /// Tells that [isGone] may answer otherwise.
  late final Listenable goneChanges = Listenable.merge([
    openedContent,
    spent,
    _$onSurface,
    _$deadlines,
  ]);

  void _onOnce() => _$onSurface.value = switch (_$players?.once?.value) {
    ViewOnceState$Shown(:final request) ||
    ViewOnceState$Leaving(
      :final request,
      isSpent: false,
    ) => (chat: request.entry.chat, id: request.entry.messageId),
    _ => null,
  };

  // The record of what is spent outlives the rows: they are numbered anew
  // where something waits to be sent. One the server does not have yet has no
  // id there.
  void _spend(ViewOnceRequest request) {
    final ChatPlaybackEntry(:chat, :messageId) = request.entry;
    if (_serverIdOf(chat, messageId) case final id?) spent.add(chat, id);
  }

  // By its item: a row that waited to be sent is numbered anew once it is.
  bool _wentMeanwhile(ViewOnceRequest request) {
    final open = _chatOf(request.entry);
    if (open == null) return false;
    return switch (open.messageOf(request.entry.item.id)) {
      final id? => open.wasOpenedElsewhere(id),
      null => true,
    };
  }

  void _count(ViewOnceRequest request, MediaCountdown countdown) {
    final ChatPlaybackEntry(:chat, :messageId) = request.entry;
    if (_serverIdOf(chat, messageId) case final id?) {
      spent.count(chat, id, countdown);
    }
  }

  ViewOncePolicy get _oncePolicy {
    final preset = ViewOncePolicy.of(platform);
    return onceSettings.countsOwn
        ? preset.copyWith(counts: ViewOnceSide.both)
        : preset;
  }

  void _onOnceSettings() => _$players?.once?.policy = _oncePolicy;

  /// What [message] of [chat] has to play.
  List<ChatPlaybackEntry> entriesOf(ChatId chat, IChatMessage message) {
    if (message is! ChatMessage$User) return const [];
    if (message.contentOpened &&
        (_isReported?.call(chat, message.id) ?? true)) {
      if (_serverIdOf(chat, message.id) case final id?
          when spent.countdownOf(chat, id) == null) {
        spent.settle(chat, id);
      }
    }
    if (isGone(chat, message)) return const [];
    final isOwn = message.isFrom(_self());
    return [
      for (final item in message.media)
        if (_kinds.contains(item.kind))
          _entryOf(chat, message, item, isOwn: isOwn),
    ];
  }

  /// The photo or video [item] of [message] of [chat], opened once; null once
  /// it is gone. No queue plays it, so [entriesOf] leaves it out.
  ChatPlaybackEntry? onceEntryOf(
    ChatId chat,
    ChatMessage$User message,
    MediaItem item,
  ) => isGone(chat, message)
      ? null
      : ChatPlaybackEntry(
          chat: chat,
          messageId: message.id,
          item: item,
          isIncoming: !message.isFrom(_self()),
          isOpened: isOpened(chat, message),
        );

  ChatPlaybackEntry _entryOf(
    ChatId chat,
    ChatMessage$User message,
    MediaItem item, {
    required bool isOwn,
  }) {
    _know?.call(item);
    _$facts[item] ??= ValueNotifier(
      PlayerBarFacts(
        sender: message.sender,
        isOwn: isOwn,
        group: _$open.where((open) => open.chat == chat).lastOrNull?.group,
        sentAt: message.createdAt,
        item: item,
      ),
    );
    return ChatPlaybackEntry(
      chat: chat,
      messageId: message.id,
      item: item,
      isIncoming: !isOwn,
      isOpened: isOpened(chat, message),
      needsWhole: message.isProtected,
    );
  }

  static final Set<MediaItemKind> _kinds = {
    MediaItemKind.voice,
    MediaItemKind.round,
    MediaItemKind.audio,
  };

  /// What the bar and the players say of [item].
  ValueListenable<PlayerBarFacts?> factsOf(PlaybackItem item) =>
      switch (ChatPlaybackEntry.of(item)) {
        final entry? => _$facts[entry.item] ?? _unknown,
        null => _unknown,
      };

  ValueListenable<NowPlayingDetails> _detailsOf(PlaybackItem item) {
    final facts = factsOf(item).value;
    final words = _words();
    return ValueNotifier(switch (item.kind) {
      SoundKind.music => NowPlayingDetails(
        title: facts?.title ?? facts?.fileName ?? words.unknownTitle,
        performer: facts?.performer ?? words.unknownPerformer,
      ),
      final kind => NowPlayingDetails(
        title: switch (facts) {
          PlayerBarFacts(isOwn: true) => words.you,
          PlayerBarFacts(:final sender?) => sender,
          _ => words.unknownPerformer,
        },
        performer: kind == SoundKind.roundMessage
            ? words.roundKind
            : words.voiceKind,
      ),
    });
  }

  // The copies of a message's sound in the chats that are open, as far as they
  // are loaded: of those that are not, the server tells.
  Iterable<OpenedMessage> _copiesOf(ChatPlaybackEntry entry) sync* {
    final key = entry.item.descriptor.key;
    for (final open in _$open) {
      for (final message in open.loaded) {
        if (message.id == entry.messageId && open.chat == entry.chat) continue;
        for (final other in entriesOf(open.chat, message)) {
          if (other.item.descriptor.key != key) continue;
          if (!other.isIncoming || other.isOpened) continue;
          yield (chat: open.chat, id: other.messageId);
        }
      }
    }
  }

  ChatPlayback? _chatOf(ChatPlaybackEntry entry) =>
      _$open.where((open) => open.chat == entry.chat).lastOrNull;

  // Its message can always be gone to; the rest is its chat's to do, while
  // that is open.
  Set<FullPlayerAction> _trackActionsOf(PlaybackItem item) =>
      switch (ChatPlaybackEntry.of(item)) {
        final entry? => {
          FullPlayerAction.showInChat,
          ...?_chatOf(entry)?.actions?.of(entry.messageId, entry.item),
        },
        null => const {},
      };

  void _actOnTrack(FullPlayerAction action, PlaybackItem item) {
    final entry = ChatPlaybackEntry.of(item);
    if (entry == null) return;
    if (action == FullPlayerAction.showInChat) {
      closesFull?.call();
      return _go(PlayerBarDestination.item(item));
    }
    _chatOf(entry)?.actions?.act(action, entry.messageId, entry.item);
  }

  void _go(PlayerBarDestination destination) {
    if (destination case PlayerBarDestination$Item(:final item)) {
      for (final chat in _$open.reversed) {
        final reveal = chat.reveal;
        if (reveal == null || chat.chat != item.key.owner) continue;
        final message = switch (MediaItemId.tryParse(item.key.id)) {
          final id? => chat.messageOf(id),
          null => null,
        };
        final to = message ?? ChatPlaybackEntry.of(item)?.messageId;
        if (to != null) return reveal(to);
      }
    }
    goes?.call(destination);
  }

  ({CachedChatId chat, int message})? _$reveal;

  /// The next time [chat] opens it shows [message] and marks it.
  void revealOnceOpen(CachedChatId chat, int message) =>
      _$reveal = (chat: chat, message: message);

  /// The message [chat] was opened for, once.
  int? takeReveal(CachedChatId chat) {
    final reveal = _$reveal;
    _$reveal = null;
    return reveal?.chat == chat ? reveal?.message : null;
  }

  /// Whether the open chats may be left, or what plays be closed: each is
  /// asked, the topmost first, and one that refuses ends it.
  FutureOr<bool> mayLeave() {
    final asked = [for (final chat in _$open.reversed) ?chat.mayLeave];
    return switch (asked) {
      [] => true,
      [final only] => only(),
      _ => _allLet(asked),
    };
  }

  static Future<bool> _allLet(List<FutureOr<bool> Function()> asked) async {
    for (final mayLeave in asked) {
      if (!await mayLeave()) return false;
    }
    return true;
  }

  /// Ends everything. Idempotent.
  void dispose() {
    if (_$disposed) return;
    for (final chat in [..._$open]) {
      chat.close();
    }
    _$disposed = true;
    if (_$players
        case (
              :final player,
              :final bar,
              :final full,
              :final float,
              :final once,
              :final system,
            )?) {
      // The system's controls first: they would show a player that is gone.
      system?.dispose();
      once?.dispose();
      float.dispose();
      full.dispose();
      bar.dispose();
      player.dispose();
    }
    _$preview?.dispose();
    rows.dispose();
    floatAreas.dispose();
    recordingRound.dispose();
    openedContent.dispose();
    _$trackActions.dispose();
    _$onSurface.dispose();
    _$deadlines.dispose();
    onceSettings.dispose();
    spent.dispose();
  }
}

typedef _Players = ({
  SharedPlayer player,
  PlayerBarController bar,
  FullPlayerController full,
  FloatingMediaController float,
  ViewOnceController? once,
  NowPlayingPublisher? system,
});

/// Whether one action is open for one track, as the chats that are open say.
final class _TrackGate implements ValueListenable<bool> {
  _TrackGate(this._changes, this._isOpen);

  final Listenable _changes;
  final ValueGetter<bool> _isOpen;

  @override
  bool get value => _isOpen();

  @override
  void addListener(VoidCallback listener) => _changes.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _changes.removeListener(listener);
}
