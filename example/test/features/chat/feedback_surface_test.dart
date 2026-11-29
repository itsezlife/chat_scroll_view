/// Feedback raised while a surface is up shows on that surface, above its
/// bars, never on the chat behind it; a surface that closes takes its
/// notice with it.
///
/// **Seams:** the chat's capabilities host (`onDenied`, the path a denied
/// pick in the attach sheet's library takes) and its save feedback, under
/// the app's surface stack, with the chat's own host on the home route and
/// a real attach sheet or media viewer pushed over it.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view_example/src/app/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/chat_capabilities_host.dart';
import 'package:chat_scroll_view_example/src/features/chat/capabilities/demo_chat_rights.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/demo_photos.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/chat_confirm_box.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_surface_bulletins.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show AssetCacheProvider;
import 'package:mpx_core/testing.dart' show FakeAssetProducer;

void main() {
  late BulletinController chat;
  late ChatCapabilitiesHost rights;
  late BuildContext home;

  Future<void> pumpChat(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scope = ContentAssetScope.withMedia(producer: FakeAssetProducer());
    addTearDown(scope.dispose);
    chat = BulletinController(policy: const BulletinPolicy.android());
    addTearDown(chat.dispose);
    // The app's stack and surface layer, as `AppChrome` puts them.
    final surfaces = BulletinSurfaces();
    rights = ChatCapabilitiesHost.forRights(
      DemoChatRights.banned,
      chatId: 'chat-1',
      bulletins: surfaces,
      hintBulletins: true,
    );
    addTearDown(rights.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: demoChromeStrings,
            child: ChatSurfaceBulletins.scope(
              surfaces: surfaces,
              child: child!,
            ),
          ),
        ),
        home: AssetCacheProvider(
          scope: scope.media,
          child: Scaffold(
            body: BulletinHost(
              controller: chat,
              child: Builder(
                builder: (context) {
                  home = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  String denyPhoto() {
    rights.feedback.onDenied(
      CapabilityAction.sendPhoto,
      const DenialReason.everyone(),
      consumer: CapabilityConsumer.picker,
      correlation: const ChatCorrelation(chatId: 'chat-1'),
    );
    return rights.denialText(
      CapabilityAction.sendPhoto,
      const DenialReason.everyone(),
    );
  }

  Future<void> frames(WidgetTester tester, [int count = 20]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a denial raised while the attach sheet is up shows on the '
      'sheet, above its bar; closing the sheet takes it, the chat gets '
      'nothing', (tester) async {
    await pumpChat(tester);
    unawaited(
      AttachSheet.showContent(
        home,
        policy: const AttachSheetPolicy.android(),
        selection: AttachSelection(
          policy: const AttachPolicy.android(),
          limits: const AttachLimits(),
        ),
        bottomBar: const SizedBox(key: ValueKey('bar'), height: 120),
        builder: (context, controller) => ListView.builder(
          controller: controller,
          itemCount: 40,
          itemBuilder: (context, i) => const SizedBox(height: 50),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final text = denyPhoto();
    await frames(tester);

    expect(chat.current.value, isNull, reason: 'not on the chat behind');
    expect(find.text(text).hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text(text)).dy,
      lessThanOrEqualTo(
        tester.getTopLeft(find.byKey(const ValueKey('bar'))).dy,
      ),
      reason: 'above the sheet bar',
    );

    Navigator.of(home).pop();
    await frames(tester);
    expect(find.text(text), findsNothing);
    expect(chat.current.value, isNull, reason: 'did not move below');
  });

  testWidgets('a denial raised while the media viewer is up shows on the '
      'viewer, not on the chat behind; closing it takes it', (tester) async {
    await pumpChat(tester);
    // An album of two: the viewer's strip is its bottom bar.
    final shown = [
      for (final (index, photo) in [
        DemoPhotos.harbour,
        DemoPhotos.cliff,
      ].indexed)
        MediaItem(id: MediaItemId('1.$index'), descriptor: photo.descriptor),
    ];
    unawaited(
      ChatMediaViewer.open(
        home,
        MediaViewerRequest(
          messageId: 1,
          items: [for (final item in shown) item.id],
          index: 0,
          originRect: const Rect.fromLTWH(10, 10, 100, 100),
          rectOf: (_) => null,
        ),
        shown,
        chat: ChatMediaViewerContext(
          chatId: 'chat-1',
          entriesOf: (_) => [
            for (final item in shown)
              ChatMediaEntry(
                messageId: 1,
                item: item,
                sender: 'Ada',
                date: DateTime(2026),
              ),
          ],
        ),
      ),
    );
    await frames(tester, 30);

    rights.showDenied(CapabilityAction.save, const DenialReason.everyone());
    final text = rights.denialText(
      CapabilityAction.save,
      const DenialReason.everyone(),
    );
    await frames(tester);

    expect(chat.current.value, isNull, reason: 'not on the chat behind');
    expect(find.text(text).hitTestable(), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text(text)).dy,
      lessThanOrEqualTo(
        tester.getTopLeft(find.byKey(const ValueKey('mpx-viewer-strip'))).dy,
      ),
      reason: 'above the viewer\'s strip',
    );

    // An action of the viewer's own (a copy, a save), with the viewer's
    // context, finds the viewer's host too.
    BulletinScope.of(
      tester.element(find.text('Ada')),
    ).show(const Bulletin(message: 'Copied'));
    await frames(tester);
    expect(chat.current.value, isNull);
    expect(find.text('Copied').hitTestable(), findsOneWidget);

    Navigator.of(home).pop();
    await frames(tester);
    expect(find.text('Copied'), findsNothing);
    expect(chat.current.value, isNull, reason: 'did not move below');
  });

  testWidgets('with nothing over the chat, a denial shows on the chat', (
    tester,
  ) async {
    await pumpChat(tester);
    final text = denyPhoto();
    await frames(tester);
    expect(chat.current.value?.bulletin.message, text);
  });

  // Every other kind of surface the example and the packages open: each
  // page root (a chrome text root, a box layer) mounts its own host.
  final surfaces = <String, Future<void> Function(BuildContext home)>{
    // The chat's confirm box and every `ChromeAlert` (a pack's removal, the
    // attach sheet's discard question, the notification prompt).
    'a box layer': (home) => ChatConfirmBox.open(
      home,
      const ChatConfirmBox(question: 'Remove?', confirm: 'Yes', cancel: 'No'),
    ),
    'a chrome alert': (home) =>
        ChromeAlert.show(home, title: 'Discard?', confirm: 'Yes', cancel: 'No'),
    // The capabilities switcher, the outbox's server scripts.
    'a standard bottom sheet with a text root': (home) =>
        showModalBottomSheet<void>(
          context: home,
          builder: (_) => const ChromeTextRoot(child: SizedBox(height: 300)),
        ),
    // The journal's record details, the source-lost prompt, the save
    // progress dialog.
    'a dialog with a text root': (home) => showDialog<void>(
      context: home,
      builder: (_) => const ChromeTextRoot(
        child: Center(child: SizedBox(width: 200, height: 200)),
      ),
    ),
    // The save and outbox debug panels, the journal page.
    'a pushed page with a text root': (home) => Navigator.of(home).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            const ChromeTextRoot(child: ColoredBox(color: Colors.black)),
      ),
    ),
  };
  for (final MapEntry(key: name, value: open) in surfaces.entries) {
    testWidgets('$name: a denial raised while it is up shows on it; closing '
        'it takes the notice', (tester) async {
      await pumpChat(tester);
      unawaited(open(home));
      await tester.pumpAndSettle();

      final text = denyPhoto();
      await frames(tester);
      expect(chat.current.value, isNull, reason: 'not on the chat behind');
      expect(find.text(text).hitTestable(), findsOneWidget);

      Navigator.of(home).pop();
      await frames(tester);
      expect(find.text(text), findsNothing);
      expect(chat.current.value, isNull, reason: 'did not move below');
    });
  }
}
