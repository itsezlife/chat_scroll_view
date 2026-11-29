/// The chrome a box cell shows in each state of its content, per platform:
/// the status control's icon (play, a download's cancel, an upload's cancel)
/// and the options dots. Each rule holds only in the states the platform
/// applies it in, so a rule of one state does not leak into another.
///
/// | State | Android | iOS | Desktop |
/// | --- | --- | --- | --- |
/// | ready video, not playing inline | play, dots | play | play |
/// | ready video, playing inline | nothing, dots | nothing | nothing |
/// | ready photo | nothing | nothing | nothing |
/// | ready GIF (plays inline) | nothing, dots | nothing | nothing |
/// | video downloading | cancel, dots | cancel | cancel |
/// | video sending | upload's cancel, dots | upload's cancel | upload's cancel |
///
/// **Seam:** `MessageMediaView` over a `ContentAssetScope` whose media
/// producer is a `FakeAssetProducer` and whose transfers are tracked
/// (`FakeTrackedTransfers`); read through the control's semantics and the
/// options dots in the tree.
library;

import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart' hide RecordingDiagnostics;

import '../support/media_scopes.dart';

MediaItem _item(String id, MediaItemKind kind) => MediaItem(
  id: MediaItemId(id),
  kind: kind,
  descriptor: ContentDescriptor(
    key: ContentKey.document('doc-$id'),
    mediaForm: switch (kind) {
      MediaItemKind.video => MediaForm.video,
      MediaItemKind.animation => MediaForm.animatedImage,
      _ => MediaForm.still,
    },
    animated: kind == MediaItemKind.animation,
    size: const ContentSize(4, 3),
  ),
);

/// What the cell shows: the status control's label (null for none) and
/// whether the options dots are there.
typedef _Shown = ({String? status, bool options});

enum _State { ready, readyPlayingInline, downloading, sending }

void main() {
  late FakeAssetProducer producer;
  late FakeTrackedTransfers tracked;
  late ContentAssetScope scope;

  setUp(() {
    producer = FakeAssetProducer();
    tracked = FakeTrackedTransfers();
    scope = ContentAssetScope.withMedia(producer: producer, tracked: tracked);
    addTearDown(scope.dispose);
  });

  const correlation = ChatCorrelation(chatId: 'chat-1', scrollId: 'm-1');

  Future<_Shown> show(
    WidgetTester tester,
    MessageMediaPolicy policy,
    MediaItem item,
    _State state,
  ) async {
    // Whether a video plays inline is the host's flag; the states are read
    // both ways.
    final played = policy.copyWith(
      autoplay: MediaAutoplayPolicy(
        animations: policy.autoplay.animations,
        video: state == _State.readyPlayingInline
            ? MediaVideoAutoplay.always
            : MediaVideoAutoplay.never,
      ),
    );
    final layout = played.layout(
      MediaLayoutInput(
        text: MediaScopes.text,
        items: [item],
        availableWidth: 375,
        displaySize: const Size(375, 640),
      ),
    );
    await tester.pumpWidget(
      MediaScopes.wrap(
        Directionality(
          textDirection: TextDirection.ltr,
          child: ContentAssetProvider(
            scope: scope,
            child: Align(
              alignment: Alignment.topLeft,
              child: MessageMediaView(
                layout: layout,
                items: [item],
                policy: played,
                correlation: correlation,
                sendState: state == _State.sending
                    ? MediaSendState.sending
                    : MediaSendState.none,
              ),
            ),
          ),
        ),
      ),
    );
    final plays = item.kind.plays;
    for (final attempt in [...producer.attempts]) {
      switch (state) {
        case _State.ready || _State.readyPlayingInline:
          attempt.advance(
            AssetStage.full,
            animated: plays,
            frames: plays ? const [Duration(milliseconds: 40)] : const [],
          );
        case _State.downloading || _State.sending:
          attempt.advance(AssetStage.placeholder);
      }
    }
    // A download or an upload of the content is the tracked transfers' job.
    switch (state) {
      case _State.downloading:
        tracked.drive(
          item.descriptor.key.mediaKey,
          const AssetTransfer.receiving(30, 100),
        );
      case _State.sending:
        tracked.drive(
          item.descriptor.key.mediaKey,
          const AssetTransfer.sending(10, 100),
        );
      case _State.ready || _State.readyPlayingInline:
        break;
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final cell = find.byKey(ValueKey(item.id));
    // What the control shows, from its own inputs, as a screen reader
    // would say it.
    String? status;
    for (final control in tester.widgetList<MediaStatusControl>(
      find.descendant(of: cell, matching: find.byType(MediaStatusControl)),
    )) {
      final shown = switch ((control.status, control.binding)) {
        (final status?, _) => status,
        (null, final binding?) => AssetLoadState.of(
          binding,
        ).status(playAction: control.playAction, look: control.progressLook),
        (null, null) => MediaStatus.none,
      };
      status ??= const MediaStatusStrings().labelOf(shown);
    }
    final options = find
        .descendant(of: cell, matching: find.byType(MediaOptionsDots))
        .evaluate()
        .isNotEmpty;
    return (status: status, options: options);
  }

  final video = _item('v', MediaItemKind.video);
  final photo = _item('p', MediaItemKind.photo);
  final gif = _item('g', MediaItemKind.animation);

  for (final (name, policy, dots) in [
    ('android', const MessageMediaPolicy.android(), true),
    ('ios', const MessageMediaPolicy.ios(), false),
    ('desktop', const MessageMediaPolicy.desktop(), false),
  ]) {
    group(name, () {
      testWidgets('a ready video shows play'
          '${dots ? ' and its options' : ', and no options'}', (tester) async {
        expect(await show(tester, policy, video, _State.ready), (
          status: 'Play',
          options: dots,
        ));
      });

      testWidgets('a ready video playing inline shows no play'
          '${dots ? ', and its options' : ''}', (tester) async {
        expect(await show(tester, policy, video, _State.readyPlayingInline), (
          status: null,
          options: dots,
        ));
      });

      testWidgets('a ready photo shows no control and no options', (
        tester,
      ) async {
        expect(await show(tester, policy, photo, _State.ready), (
          status: null,
          options: false,
        ));
      });

      testWidgets('a ready GIF plays inline with no control'
          '${dots ? ', and shows its options' : ''}', (tester) async {
        expect(await show(tester, policy, gif, _State.ready), (
          status: null,
          options: dots,
        ));
      });

      testWidgets("a downloading video shows the download's cancel"
          '${dots ? ' and its options' : ''}', (tester) async {
        expect(await show(tester, policy, video, _State.downloading), (
          status: 'Cancel download',
          options: dots,
        ));
      });

      testWidgets("a sending video shows the upload's cancel"
          '${dots ? ' and its options' : ''}', (tester) async {
        expect(await show(tester, policy, video, _State.sending), (
          status: 'Cancel upload',
          options: dots,
        ));
      });
    });
  }
}
