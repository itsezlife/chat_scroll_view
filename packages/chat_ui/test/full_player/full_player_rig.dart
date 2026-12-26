import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey, SoundKind;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

/// A full player over a fake player whose queue has [songs], and what it told.
final class FullPlayerRig {
  FullPlayerRig({
    FullPlayerPolicy? policy,
    int count = 5,
    this.atHand,
    this.gated = const {...FullPlayerAction.values},
    this.onAction,
    this.hasCast = false,
    this.windowOf = FullPlayerWindow.of,
  }) : policy = policy ?? FullPlayerPolicy.android,
       songs = [for (var i = 0; i < count; i++) song(i)];

  final FullPlayerPolicy policy;

  /// The songs of the chat, oldest first.
  final List<PlaybackItem> songs;

  /// Which of them the queue has without asking.
  final Set<PlaybackItemKey>? atHand;

  /// The actions the host has a gate for.
  final Set<FullPlayerAction> gated;
  final FullPlayerActionHandler? onAction;
  final bool hasCast;
  final FullPlayerWindowOf windowOf;

  final FakeSharedPlayer player = FakeSharedPlayer(
    policy: SharedPlayerPolicy.$Android,
  );
  late final FakePlaybackQueueSource source = FakePlaybackQueueSource(
    songs,
    atHand: atHand,
  );
  final FakePlayerCast cast = FakePlayerCast();

  /// The gates, all open at first.
  final Map<FullPlayerAction, ValueNotifier<bool>> gates = {
    for (final action in FullPlayerAction.values) action: ValueNotifier(true),
  };

  /// What was asked of the host.
  final List<(FullPlayerAction, PlaybackItem)> asked = [];

  /// Every state told, in order.
  final List<FullPlayerState> told = [];
  final List<PlayerBarNotice> notices = [];
  int menus = 0;
  int closes = 0;

  /// The accounts' part of the facts.
  final Set<PlaybackItemKey> elsewhere = {};

  late final FullPlayerController full =
      FullPlayerController(
          player: player,
          policy: policy,
          factsOf: factsOf,
          gates: {for (final action in gated) action: (item) => gates[action]!},
          onAction: onAction ?? (action, item) => asked.add((action, item)),
          cast: hasCast ? cast : null,
          windowOf: windowOf,
        )
        ..addNoticeListener(notices.add)
        ..addSpeedMenuListener(() => menus++)
        ..addCloseListener(() => closes++);

  /// Starts [songs] at [at], and the full player.
  Future<void> open({int at = 2}) async {
    full.addListener(() => told.add(full.value));
    player.play(
      songs[at],
      queue: PlaybackSourceQueue(
        source,
        policy: const PlaybackQueuePolicy(
          music: PlaybackQueueRules(
            next: PlaybackEnd.oldest,
            reach: PlaybackReach(page: 2, margin: 1),
          ),
        ),
      ),
    );
    await settle();
  }

  static Future<void> settle() => Future<void>.delayed(Duration.zero);

  FullPlayerState$Open get shown => full.value as FullPlayerState$Open;

  bool get isClosed => full.value is FullPlayerState$Closed;

  /// The numbers of the rows, from the top.
  List<int> get rows => [
    for (final item in shown.list!.rows) int.parse(item.key.id),
  ];

  ValueListenable<PlayerBarFacts?> factsOf(PlaybackItem item) => ValueNotifier(
    PlayerBarFacts(
      isElsewhere: elsewhere.contains(item.key),
      item: MediaItem(
        id: MediaItemId(item.key.id),
        kind: MediaItemKind.audio,
        audio: AudioDetails.track(
          title: 'Song ${item.key.id}',
          performer: int.parse(item.key.id).isEven ? 'Larks' : 'Owls',
        ),
        descriptor: ContentDescriptor(
          key: ContentKey.document(item.key.id),
          fileName: 'track${item.key.id}.mp3',
        ),
      ),
    ),
  );

  static PlaybackItem song(
    int id, {
    Duration? length = const Duration(minutes: 20),
  }) => PlaybackItem(
    key: PlaybackItemKey('me/chat', '$id'),
    kind: SoundKind.music,
    media: MediaKey.remote('$id'),
    mimeType: 'audio/mpeg',
    duration: length,
  );

  static const PlaybackItem voice = PlaybackItem(
    key: PlaybackItemKey('me/chat', 'voice'),
    kind: SoundKind.voiceMessage,
    media: MediaKey.remote('voice'),
    mimeType: 'audio/ogg',
    duration: Duration(seconds: 10),
  );
}
