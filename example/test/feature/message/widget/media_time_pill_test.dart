/// The time pill over a message's media is as wide as what it shows: the
/// time (with "edited" when shown), the status the platform puts in it and
/// a failed message's badge where the platform puts it there, padded as
/// the platform pads it; its fill and corners are the platform's. A failed
/// badge's larger press area does not widen it.
///
/// | | Android | iOS | Desktop |
/// | --- | --- | --- | --- |
/// | padding a side | 6 | 7 | 8 |
/// | outgoing status | a 20 slot (checks, clock or the failed badge) | the glyph in the meta | the glyph in the meta, or the failed badge after it |
/// | height | max(17, text + 5) | text + 4 | text + 4 |
/// | fill | black at 0.24 | black at 0.3 | black at 0.33 |
/// | corners | 8 | 9 | half the height |
///
/// **Seam:** `DemoMediaBubble` over a `ContentAssetScope` with a
/// `FakeAssetProducer`, its time pill found around its `DemoDeliveryMeta`.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/media_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/widget/delivery_mark_motion.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/testing.dart';

import '../../../support/test_l10n.dart';

void main() {
  final photo = MediaItem(
    id: const MediaItemId('p'),
    kind: MediaItemKind.photo,
    descriptor: const ContentDescriptor(
      key: ContentKey.document('doc-p'),
      size: ContentSize(1200, 900),
    ),
  );

  for (final (name, platform, policy, badge, padding, fill, statusSlot) in [
    (
      'android',
      TargetPlatform.android,
      const MessageMediaPolicy.android(),
      const DemoErrorBadgeStyle.android(),
      6.0,
      const Color(0x3D000000),
      20.0,
    ),
    (
      'ios',
      TargetPlatform.iOS,
      const MessageMediaPolicy.ios(),
      const DemoErrorBadgeStyle.ios(),
      7.0,
      const Color(0x4D000000),
      null,
    ),
    (
      'desktop',
      TargetPlatform.macOS,
      const MessageMediaPolicy.desktop(),
      const DemoErrorBadgeStyle.desktop(),
      8.0,
      const Color(0x54000000),
      null,
    ),
  ]) {
    group(name, () {
      for (final (state, delivery, edited) in [
        ('sent', DeliveryGlyph.sent, false),
        ('sending', DeliveryGlyph.sending, false),
        ('failed', DeliveryGlyph.notSent, false),
        ('edited', DeliveryGlyph.read, true),
      ]) {
        testWidgets('a $state message: the pill is its meta plus the '
            'padding a side', (tester) async {
          final scope = ContentAssetScope.withMedia(
            producer: FakeAssetProducer(),
          );
          addTearDown(scope.dispose);
          final host = ChatMediaHost(
            chatId: const ChatId('chat-1'),
            resolver: FakeLinkPreviewResolver(),
            policy: policy,
          );
          addTearDown(host.dispose);
          final selection = ChatSelectionController(chatId: 'chat-1');
          addTearDown(selection.dispose);
          final createdAt = DateTime(2026, 11, 29, 5, 9);
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              theme: ThemeData(platform: platform),
              builder: (context, child) => ChromeThemeScope(
                palette: const ChromePalette.dark(),
                child: ChromeStringsScope(
                  strings: TestL10n.chrome,
                  child: child!,
                ),
              ),
              home: ContentAssetProvider(
                scope: scope,
                child: Scaffold(
                  body: Align(
                    alignment: Alignment.topRight,
                    child: SizedBox(
                      width: 320,
                      child: DemoMediaBubble(
                        messageId: 1,
                        items: [photo],
                        payload: const {},
                        body: '',
                        host: host,
                        createdAt: createdAt,
                        isOutgoing: true,
                        color: const Color(0xFF2B5278),
                        metaColor: const Color(0xFFFFFFFF),
                        textStyle: const TextStyle(fontSize: 16),
                        borderRadius: BorderRadius.circular(17),
                        textPadding: const EdgeInsets.all(8),
                        edited: edited,
                        delivery: delivery,
                        selection: selection,
                        onRetry: () {},
                        errorBadge: badge,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));

          final meta = find.byType(DemoDeliveryMeta);
          final pill = find
              .ancestor(of: meta, matching: find.byType(DecoratedBox))
              .first;
          final drawnMeta = tester.getSize(meta);
          final inPill =
              delivery == DeliveryGlyph.notSent &&
              badge.placement == DemoErrorBadgePlacement.time;
          // What the meta shows: its time (and "edited") and, but for a
          // failed message, its status glyph after a gap.
          final glyph = delivery == DeliveryGlyph.notSent
              ? 0.0
              : DemoMessageMeta.statusWidth;
          final content = switch (statusSlot) {
            // Android keeps a slot of its own for the status, the failed
            // badge's place too.
            final slot? => drawnMeta.width - glyph + slot,
            null =>
              drawnMeta.width +
                  (inPill ? DemoMessageMeta.statusGap + badge.size : 0),
          };
          final drawn = tester.getRect(pill);
          expect(drawn.width, moreOrLessEquals(content + 2 * padding));

          final decoration =
              tester.widget<DecoratedBox>(pill).decoration as BoxDecoration;
          expect(decoration.color, fill);
          final radius = (decoration.borderRadius! as BorderRadius).topLeft.x;
          expect(radius, switch (platform) {
            TargetPlatform.android => 8,
            TargetPlatform.iOS => 9,
            _ => drawn.height / 2,
          });
          // The pill is centred on its meta's row.
          expect(
            tester.getCenter(meta).dy,
            moreOrLessEquals(drawn.center.dy, epsilon: 0.5),
          );
        });
      }
    });
  }
}
