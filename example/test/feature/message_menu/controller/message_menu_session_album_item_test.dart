/// An album's item in the message menu: where the platform says so, Forward
/// and Delete act on the pressed item alone; anywhere else on the message
/// they act on the whole album.
///
/// **Seam:** a presented [MessageMenuSession] over a message with two media items,
/// observed through the commands its rows run; and its query of a press.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/demo_photos.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

import '../../../support/chat_actions_fake.dart';
import '../../../support/menu_surfaces.dart';

final _photo = MediaItem(
  id: const MediaItemId('1.0'),
  descriptor: DemoPhotos.harbour.descriptor,
);
final _video = MediaItem(
  id: const MediaItemId('1.1'),
  descriptor: DemoPhotos.meadow.descriptor,
  kind: MediaItemKind.video,
);

class _Source extends ChatDataSource {
  _Source() {
    upsertMessages(<IChatMessage>[
      UserChatMessage(
        id: 1,
        sender: 'User',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        content: '',
        media: [_photo, _video],
      ),
    ]);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

ChatMessageMenuRequest _on(MediaItem? item, {MediaPart? part}) =>
    ChatMessageMenuRequest(
      gesture: ChatMessageMenuGesture.secondaryTap,
      messageId: 1,
      slotGlobal: const Rect.fromLTWH(0, 100, 400, 200),
      tapGlobal: const Offset(140, 130),
      inlineHit: switch (item) {
        final item? => ChatInlineHit.bodyPart(
          messageId: 1,
          partId: MediaHitPart(item.id, part: part ?? MediaPart.content),
          role: ChatBodyPartRole.menu,
          rect: const Rect.fromLTWH(0, 100, 400, 200),
        ),
        null => null,
      },
    );

void main() {
  late _Source source;
  late MessageMenuSession menu;
  late ChatActions$Fake actions;

  setUp(() {
    source = _Source();
    addTearDown(source.dispose);
    actions = ChatActions$Fake();
    menu = MessageMenuSession(
      dataSource: source,
      actions: actions,
      onOutcome: (_) {},
      surfaces: MenuSurfaces(),
    );
  });

  Future<void> choose(
    WidgetTester tester,
    TargetPlatform platform,
    ChatMessageMenuRequest request,
    String label,
  ) async {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await tester.pumpWidget(
      ChromeThemeScope(
        palette: const ChromePalette.dark(),
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => menu.present(context, request),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    debugDefaultTargetPlatformOverride = null;
  }

  test("a press on an album's item asks as an album, naming whether the "
      'item is a photo', () {
    final onPhoto = menu.queryOf(_on(_photo));
    expect(onPhoto.subject.album, isTrue);
    expect(onPhoto.pressedPhoto, isTrue);
    expect(menu.queryOf(_on(_video)).pressedPhoto, isFalse);
    expect(menu.queryOf(_on(null)).pressedPhoto, isFalse);
  });

  for (final (platform, request, label, expected) in [
    (TargetPlatform.macOS, _on(_photo), 'Delete', 'delete 1 item:1.0'),
    (TargetPlatform.macOS, _on(_photo), 'Forward', 'forward 1 item:1.0'),
    (TargetPlatform.macOS, _on(null), 'Delete', 'delete 1'),
    (
      TargetPlatform.android,
      _on(_video, part: MediaPart.options),
      'Delete',
      'delete 1 item:1.1',
    ),
    (
      TargetPlatform.android,
      _on(_video, part: MediaPart.options),
      'Forward',
      'forward 1 item:1.1',
    ),
    (TargetPlatform.android, _on(null), 'Delete', 'delete 1'),
    (TargetPlatform.android, _on(null), 'Forward', 'forward 1'),
  ]) {
    testWidgets('${platform.name}: $label from '
        '${request.partId ?? 'beside the media'} -> $expected', (tester) async {
      await choose(tester, platform, request, label);
      expect(actions.heard, [expected]);
    });
  }
}
