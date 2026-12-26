import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_playback.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/opened_content.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/floating_places.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/playback_memory.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show PlayerStrings;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart' show MediaRowPictures;
import 'package:mpx_core/mpx_core.dart'
    show
        SoundArbiter,
        SoundKind,
        SoundPlatform,
        SoundPolicies,
        TrackedTransfers;
import 'package:mpx_player/mpx_player.dart';

/// Tells the account that the messages of a chat were opened here.
typedef MarkContentOpened =
    Future<void> Function(CachedChatId chat, Set<int> ids);

/// The one player of the app and everything that stands over it: the bar, the
/// full player, the floating round video and the system's own controls.
///
/// A chat plays through [open]; what plays is the app's and outlives the
/// chat's screen.
final class AppPlayback {
  /// The player over [backends], under the app's [arbiter], by the rules of
  /// [platform].
  ///
  /// [memory] and [places] keep what is remembered over a restart. [mark]
  /// tells the account what was opened. [surface] is the system's controls,
  /// null where there are none, and [words] what they and the bar say.
  AppPlayback({
    required this.platform,
    required bool hasTouch,
    required SoundArbiter arbiter,
    required PlayerBackends backends,
    required this.memory,
    required FloatingPlaces places,
    required UserId? Function() self,
    required MarkContentOpened mark,
    required NowPlayingSurface? surface,
    required PlayerStrings Function() words,
    TrackedTransfers? transfers,
  }) : _self = self,
       _words = words {
    player = PolicySharedPlayer(
      backends: backends,
      arbiter: arbiter,
      policy: SharedPlayerPolicy.of(platform),
      routes: SoundPolicies.of(platform).routes,
      transfers: transfers,
      store: memory,
      listened: ChatListenedSink(
        ContentOpened(
          policy: switch (platform) {
            SoundPlatform.android => ContentOpenedPolicy.android,
            SoundPlatform.ios => ContentOpenedPolicy.ios,
            SoundPlatform.desktop => ContentOpenedPolicy.desktop,
            SoundPlatform.web => ContentOpenedPolicy.web,
          },
          mark: (chat, ids) {
            openedContent.add(chat, ids);
            return mark(chat, ids);
          },
          report: openedContent,
        ),
      ),
    );
    bar = PlayerBarController(
      player: player,
      policy: PlayerBarPolicy.of(platform, hasTouch: hasTouch),
      factsOf: factsOf,
      mayAct: (_, _) => _mayAct(),
    )..addOpenListener(_go);
    full = FullPlayerController(
      player: player,
      policy: FullPlayerPolicy.of(platform),
      factsOf: factsOf,
    );
    float = FloatingMediaController(
      player: player,
      rows: rows,
      policy: FloatingMediaPolicy.of(platform),
      places: places,
      recording: recordingRound,
    )..addRevealListener((item) => _go(PlayerBarDestination.item(item)));
    if (surface != null) {
      _$system = NowPlayingPublisher(
        player: player,
        surface: surface,
        detailsOf: _detailsOf,
        onOpen: (item) => _go(PlayerBarDestination.item(item)),
      );
    }
  }

  /// Whose rules everything here follows.
  final SoundPlatform platform;

  /// What is remembered over a restart.
  final PlaybackMemory memory;

  /// What was opened in this run.
  final OpenedContent openedContent = OpenedContent();

  /// Which rows of the chats can show the playing round video.
  final MediaRowPictures rows = MediaRowPictures();

  /// Whether a round video is being recorded: the floating one hides.
  final ValueNotifier<bool> recordingRound = ValueNotifier(false);

  /// The player.
  late final SharedPlayer player;

  /// What every screen's bar shows.
  late final PlayerBarController bar;

  /// What the full player shows.
  late final FullPlayerController full;

  /// The round video over the app.
  late final FloatingMediaController float;

  /// Goes where no open chat can: to a message of another chat, to the full
  /// player. The app's navigator sets it.
  ValueChanged<PlayerBarDestination>? goes;

  final UserId? Function() _self;
  final PlayerStrings Function() _words;
  NowPlayingPublisher? _$system;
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

  /// What [message] of [chat] has to play.
  List<ChatPlaybackEntry> entriesOf(ChatId chat, IChatMessage message) {
    if (message is! ChatMessage$User) return const [];
    final isOwn = message.isFrom(_self());
    return [
      for (final item in message.media)
        if (_kinds.contains(item.kind))
          _entryOf(chat, message, item, isOwn: isOwn),
    ];
  }

  ChatPlaybackEntry _entryOf(
    ChatId chat,
    ChatMessage$User message,
    MediaItem item, {
    required bool isOwn,
  }) {
    _$facts[item] ??= ValueNotifier(
      PlayerBarFacts(
        sender: message.sender,
        isOwn: isOwn,
        sentAt: message.createdAt,
        item: item,
      ),
    );
    return ChatPlaybackEntry(
      chat: chat,
      messageId: message.id,
      item: item,
      isIncoming: !isOwn,
      isOpened: openedContent.has(chat, message.id),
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

  FutureOr<bool> _mayAct() {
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
    _$disposed = true;
    for (final chat in [..._$open]) {
      chat.close();
    }
    // The system's controls first: they would show a player that is gone.
    _$system?.dispose();
    float.dispose();
    full.dispose();
    bar.dispose();
    player.dispose();
    rows.dispose();
    recordingRound.dispose();
    openedContent.dispose();
  }
}
