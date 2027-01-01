import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeTranscription;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;

import 'media_scopes.dart';

final class _Message implements IChatMessage {
  _Message(this.id);

  @override
  final int id;

  @override
  String get sender => 'host';

  @override
  DateTime get createdAt => DateTime(2026);

  @override
  DateTime get updatedAt => DateTime(2026);
}

final class _Source extends ChatDataSource {
  _Source(int count) {
    for (var id = 0; id < count; id++) {
      upsertMessage(_Message(id));
    }
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

/// A mounted chat list whose rows are media messages that play, over fakes
/// and a clock the test moves.
final class RowChat {
  /// A chat of items [length] long.
  RowChat({Duration length = const Duration(seconds: 12)})
    : playback = FakeMediaItemPlayback(length: length) {
    addTearDown(scope.dispose);
    addTearDown(playback.dispose);
    addTearDown(state.dispose);
  }

  /// What downloads.
  final FakeAssetProducer producer = FakeAssetProducer();

  /// The assets over [producer].
  late final ContentAssetScope scope = ContentAssetScope.withMedia(
    producer: producer,
  );

  /// The player.
  final FakeMediaItemPlayback playback;

  /// The chat's media state.
  final MessageMediaState state = MessageMediaState();

  /// The selection facade of the last [pump].
  late ChatSelectionController selection;

  /// The list's controller of the last [pump].
  late ChatScrollController controller;

  /// The viewer's requests.
  final List<MediaViewerRequest> opened = [];

  /// The recogniser, which the test is.
  final FakeTranscription transcription = FakeTranscription();

  /// Which row has a round's picture; null for a host with rows alone.
  MediaRowPictures? pictures;

  /// Whether the chat's rows may show it.
  bool showsPictures = true;

  /// The transcripts turned down.
  final List<TranscriptionFailure> transcriptsRefused = [];

  /// The languages whose model the host was asked for.
  final List<TranscribedLanguage?> modelsMissing = [];

  /// The chat's transcripts, over [transcription]; null until [transcribes].
  MediaTranscripts? transcripts;

  /// Puts the transcripts of [policy] over the rows, for messages of
  /// [traits].
  MediaTranscripts transcribes(
    MessageMediaPolicy policy, {
    Set<TranscriptionBar> traits = const {},
  }) {
    final made = MediaTranscripts(
      chat: chat,
      transcription: transcription,
      state: state,
      rows: policy.rows,
      onRefused: (_, reason) => transcriptsRefused.add(reason),
      onModelMissing: (_, language) => modelsMissing.add(language),
    );
    addTearDown(transcription.dispose);
    addTearDown(made.dispose);
    this.traits = traits;
    return transcripts = made;
  }

  /// The chat [transcripts] are of.
  static const CachedChatId chat = CachedChatId('7');

  /// What of the messages may keep the button off them.
  Set<TranscriptionBar> traits = const {};

  /// [id] of message 0, as [transcription] knows it.
  static TranscribedItem itemOf(MediaItemId id) =>
      (chat: chat, message: 0, item: id);

  /// The refusals the host was told.
  final List<(MediaItemId, MediaPlaybackRefusal)> refused = [];

  /// The menus of speeds asked for.
  final List<MediaItemId> speedMenus = [];

  Duration _now = Duration.zero;

  /// Moves the clock past the input guard.
  void later([Duration by = const Duration(seconds: 1)]) => _now += by;

  /// The names of the playback's intents.
  List<String> get intents => [for (final it in playback.intents) it.name];

  /// Mounts [count] messages of [items] under [policy]; with [moves] a row
  /// goes to a new layout on its clock, as in a bubble.
  Future<void> pump(
    WidgetTester tester, {
    required List<MediaItem> items,
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
    MediaSendState sendState = MediaSendState.none,
    bool contentOpened = true,
    bool isOutgoing = false,
    Map<MediaItemId, MediaTranscript> transcripts = const {},
    MediaLayoutChrome chrome = MediaLayoutChrome.none,
    TextDirection direction = TextDirection.ltr,
    int count = 1,
    Size? window,
    bool animates = true,
    bool moves = false,
    ChatSelectionPolicy selectionPolicy = const ChatSelectionPolicy.mobile(),
  }) async {
    selection = ChatSelectionController(
      policy: selectionPolicy,
      monotonicClock: () => _now,
    );
    controller = ChatScrollController();
    final source = _Source(count);
    addTearDown(selection.dispose);
    addTearDown(controller.dispose);
    addTearDown(source.dispose);
    Widget view(
      int id,
      Map<MediaItemId, MediaTranscript> transcripts,
      Set<MediaItemId> playing,
    ) {
      final layout = policy.layout(
        MediaLayoutInput(
          text: MediaScopes.text,
          items: items,
          availableWidth: 300,
          listHeight: 600,
          isOutgoing: isOutgoing,
          transcripts: transcripts,
          chrome: chrome,
          displaySize: window,
          playing: playing,
        ),
      );
      void refuse(MediaItemId id, MediaPlaybackRefusal refusal) =>
          refused.add((id, refusal));
      void menuOf(MediaItemId id, Rect _) => speedMenus.add(id);
      return moves
          ? MessageMediaTransition(
              layout: layout,
              items: items,
              policy: policy,
              selection: selection,
              messageId: id,
              onOpenViewer: opened.add,
              sendState: sendState,
              contentOpened: contentOpened,
              isOutgoing: isOutgoing,
              onPlaybackRefused: refuse,
              onSpeedMenu: menuOf,
            )
          : MessageMediaView(
              layout: layout,
              items: items,
              policy: policy,
              selection: selection,
              messageId: id,
              onOpenViewer: opened.add,
              sendState: sendState,
              contentOpened: contentOpened,
              isOutgoing: isOutgoing,
              onPlaybackRefused: refuse,
              onSpeedMenu: menuOf,
            );
    }

    Widget list(Widget child) => switch (this.transcripts) {
      final transcripts? => MediaTranscriptsScope(
        transcripts: transcripts,
        child: child,
      ),
      null => child,
    };
    Widget pictured(Widget child) => switch (pictures) {
      final pictures? => MediaRowPicturesScope(
        pictures: pictures,
        showsRows: showsPictures,
        child: child,
      ),
      null => child,
    };
    playback.rounds.addAll([
      for (final item in items)
        if (item.kind == MediaItemKind.round) item.id,
    ]);
    await tester.pumpWidget(
      MediaScopes.wrap(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: !animates),
            child: child!,
          ),
          home: Directionality(
            textDirection: direction,
            child: ContentAssetProvider(
              scope: scope,
              child: MessageMediaStateScope(
                state: state,
                child: MediaItemPlaybackScope(
                  playback: playback,
                  child: Scaffold(
                    body: SizedBox(
                      width: 400,
                      height: 600,
                      child: pictured(
                        list(
                          ChatScrollView(
                            dataSource: source,
                            controller: controller,
                            selectionController: selection,
                            messageBuilder: (context, id, message, status, _) =>
                                MediaTranscriptsBuilder(
                                  items: items,
                                  message: id,
                                  traits: traits,
                                  builder: (context, watched) =>
                                      MediaPlayingBuilder(
                                        items: items,
                                        builder: (context, playing) => Align(
                                          alignment: Alignment.centerLeft,
                                          child: view(id, {
                                            ...watched,
                                            ...transcripts,
                                          }, playing),
                                        ),
                                      ),
                                ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  /// The media part under [at] in message 0.
  MediaPart? partAt(Offset at) => switch (selection.resolveInlineHit(0, at)) {
    ChatInlineHit$BodyPart(:final MediaHitPart partId) => partId.part,
    _ => null,
  };

  /// Taps at [at].
  Future<void> tap(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump();
  }
}
