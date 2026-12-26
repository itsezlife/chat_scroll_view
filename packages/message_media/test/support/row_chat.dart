import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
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

  /// The refusals the host was told.
  final List<(MediaItemId, MediaPlaybackRefusal)> refused = [];

  /// The menus of speeds asked for.
  final List<MediaItemId> speedMenus = [];

  Duration _now = Duration.zero;

  /// Moves the clock past the input guard.
  void later([Duration by = const Duration(seconds: 1)]) => _now += by;

  /// The names of the playback's intents.
  List<String> get intents => [for (final it in playback.intents) it.name];

  /// Mounts [count] messages of [items] under [policy].
  Future<void> pump(
    WidgetTester tester, {
    required List<MediaItem> items,
    MessageMediaPolicy policy = const MessageMediaPolicy.android(),
    MediaSendState sendState = MediaSendState.none,
    bool contentOpened = true,
    bool isOutgoing = false,
    Set<MediaItemId> transcriptButtons = const {},
    TextDirection direction = TextDirection.ltr,
    int count = 1,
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
    await tester.pumpWidget(
      MediaScopes.wrap(
        MaterialApp(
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
                      child: ChatScrollView(
                        dataSource: source,
                        controller: controller,
                        selectionController: selection,
                        messageBuilder:
                            (context, id, message, status, layout) => Align(
                              alignment: Alignment.centerLeft,
                              child: MessageMediaView(
                                layout: policy.layout(
                                  MediaLayoutInput(
                                    text: MediaScopes.text,
                                    items: items,
                                    availableWidth: 300,
                                    isOutgoing: isOutgoing,
                                    transcriptButtons: transcriptButtons,
                                  ),
                                ),
                                items: items,
                                policy: policy,
                                selection: selection,
                                messageId: id,
                                onOpenViewer: opened.add,
                                sendState: sendState,
                                contentOpened: contentOpened,
                                isOutgoing: isOutgoing,
                                onPlaybackRefused: (id, refusal) =>
                                    refused.add((id, refusal)),
                                onSpeedMenu: (id, _) => speedMenus.add(id),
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
