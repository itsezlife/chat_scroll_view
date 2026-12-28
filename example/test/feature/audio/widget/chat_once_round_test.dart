/// The row of a round video played once, before it is opened: covered, and
/// still, whoever sent it.
///
/// **Seam:** `ChatScreen` over the composed dependencies with fake engines.
library;

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_send.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_sounds.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:content_assets/content_assets.dart' show ContentAssetView;
import 'package:content_model/content_model.dart' show MediaLifetime;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaSpoilerCover;

import '../../../support/sound_screen_rig.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void expectVeiled(WidgetTester tester, Finder row) {
    final picture = find.descendant(
      of: row,
      matching: find.byKey(const ValueKey('round-loop')),
    );
    expect(
      tester.widget<ContentAssetView>(picture).preset.profile.animate,
      isFalse,
    );
    expect(
      find.descendant(of: row, matching: find.byType(MediaSpoilerCover)),
      findsOneWidget,
    );
  }

  testWidgets("someone else's", (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      endsInRound: true,
      playsOnce: true,
    );
    await rig.transfers();
    expectVeiled(tester, rig.row(59));
    await tester.tapAt(tester.getCenter(rig.row(59)));
    await rig.settle();
    expect(find.byKey(ViewOnceSurface.closeKey), findsOneWidget);
    rig.dependencies.playback.once!
      ..close()
      ..left();
    await rig.leave();
  });

  testWidgets("the user's own", (tester) async {
    final rig = await SoundScreenRig.pump(
      tester,
      kind: ChatDeliveryKind.privateChat,
    );
    const sound = BundledSounds.sunrise;
    final media = rig.dependencies.account.outbox.media.mint();
    await rig.elsewhere(
      (server) => server.send(
        ChatServerSend(
          chatId: SoundScreenRig.chat,
          clientMessageId: 'c1',
          sender: 'Me',
          body: '',
          media: {
            'item:0': const OutgoingMediaItemCodec().encode(
              OutgoingMediaItem(
                mediaKey: media,
                kind: sound.kind,
                width: 400,
                height: 400,
                duration: sound.duration,
                mimeType: sound.mimeType,
                source: OutgoingSource.file(sound.assetPath),
                lifetime: MediaLifetime.once,
              ),
            ),
          },
        ),
      ),
    );
    final own = rig.own.single;
    expect(own.items.single.lifetime, MediaLifetime.once);
    expectVeiled(tester, rig.row(own.messageId!));
    await rig.leave();
  });
}
