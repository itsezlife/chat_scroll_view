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
import 'package:chat_composer/chat_composer.dart'
    show
        DraftLinkPart,
        DraftOptionsController,
        DraftOptionsPolicy,
        DraftOptionsPolicy$Android;
import 'package:chat_composer/testing.dart'
    show FakeDraftBubbleBuilder, ManualComposerClock, RecordingDraftOptionsHost;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatDataSource, ChatMessageMenuRequest, IChatMessage;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/seed_chat_rights.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_surface_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_record.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/widget/journal_record_details_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/packs/widget/chat_confirm_box.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show RecordingDiagnostics;
import 'package:flutter/material.dart' hide RichText;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart' show AssetCacheProvider;
import 'package:mpx_core/testing.dart' show FakeAssetProducer;
import 'package:mpx_library/mpx_library.dart' show IntakeFile, IntakeSource;
import 'package:mpx_library/testing.dart' show FakeFileIntake;

import '../../../support/chat_actions_fake.dart';
import '../../../support/menu_surfaces.dart';
import '../../../support/test_l10n.dart';

class _OneMessage extends ChatDataSource {
  _OneMessage() {
    upsertMessages(<IChatMessage>[
      ChatMessage$User(
        id: 1,
        sender: 'User',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        content: 'hello',
      ),
    ]);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

void main() {
  late BulletinController chat;
  late ChatCapabilitiesBinding rights;
  late BuildContext home;
  late BulletinSurfaces surfaces;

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
    surfaces = BulletinSurfaces();
    rights = ChatCapabilitiesBinding(
      initial: SeedChatRights.banned.resolve(
        DateTime.now(),
        messageLength: AppConfig.defaultMessageLengthMax,
      ),
      chatId: const ChatId('chat-1'),
      bulletins: surfaces,
      strings: () => ChatDenialStrings.of(TestL10n.en),
      hintBulletins: true,
    );
    addTearDown(rights.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => ChromeThemeScope(
          palette: const ChromePalette.dark(),
          child: ChromeStringsScope(
            strings: TestL10n.chrome,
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
        BundledPhotos.harbour,
        BundledPhotos.cliff,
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

  group('the message menu', () {
    // The chat's menu over a generated message, its notices raised without
    // a context (the chat's `_showNotice` goes to the stack).
    Future<void> openMenu(WidgetTester tester) async {
      final source = _OneMessage();
      addTearDown(source.dispose);
      final menu = MessageMenuSession(
        dataSource: source,
        actions: ChatActions$Fake(),
        onOutcome: (outcome) {
          if (outcome case ChatActionOutcome$NotBuilt(:final feature)) {
            surfaces.show(Bulletin(message: feature.text(TestL10n.en)));
          }
        },
        surfaces: MenuSurfaces(),
      );
      unawaited(
        menu.present(
          home,
          const ChatMessageMenuRequest(
            messageId: 1,
            slotGlobal: Rect.fromLTWH(0, 300, 400, 80),
            tapGlobal: Offset(100, 340),
          ),
        ),
      );
      await frames(tester);
      expect(find.text('Reply'), findsOneWidget, reason: 'the menu is up');
    }

    testWidgets('a denial raised while it is up shows on it, not on the '
        'chat; closing it takes the notice', (tester) async {
      await pumpChat(tester);
      await openMenu(tester);

      final text = denyPhoto();
      await frames(tester);
      expect(chat.current.value, isNull, reason: 'not on the chat behind');
      expect(find.text(text).hitTestable(), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await frames(tester);
      expect(find.text('Reply'), findsNothing, reason: 'the menu closed');
      expect(find.text(text), findsNothing);
      expect(chat.current.value, isNull, reason: 'did not move below');
    });

    testWidgets('what a chosen row reports shows on the chat the menu '
        'uncovers, not on the closing menu', (tester) async {
      await pumpChat(tester);
      await openMenu(tester);

      await tester.tap(find.text('Reply'));
      await frames(tester);

      expect(find.text('Reply'), findsNothing, reason: 'the menu closed');
      expect(
        chat.current.value?.bulletin.message,
        NotBuilt.reply.text(TestL10n.en),
      );
    });
  });

  // Overlay entries, which are no route: one that covers the chat (the
  // draft options' scrim) is a surface of its own; a small popup that
  // covers nothing (a pointer menu) is not, and its notices stay on the
  // surface under it, which the user still sees.
  testWidgets('the draft options overlay: a denial raised while it is up '
      'shows on it; as it closes it takes the notice, and the chat gets '
      'nothing', (tester) async {
    RecordingDiagnostics.install();
    await pumpChat(tester);
    final clock = ManualComposerClock(DateTime(2026, 11, 29));
    final draft = DraftOptionsController(
      policy: const DraftOptionsPolicy$Android(),
      host: RecordingDraftOptionsHost(),
      bubbleBuilder: FakeDraftBubbleBuilder().call,
      clock: clock,
    );
    addTearDown(draft.dispose);
    final url = Uri.parse('https://news.example/story');
    draft.open(
      home,
      value: DraftLinkPart(options: LinkPreviewOptions(url: url)),
      page: LinkPreviewState.loaded(LinkPreview(url: url, title: 'A story')),
      text: const RichText.plain('Read this'),
      links: [url],
    );
    await tester.pumpAndSettle();
    clock.advance(DraftOptionsPolicy.openGuard);

    final text = denyPhoto();
    await frames(tester);
    expect(chat.current.value, isNull, reason: 'not on the chat behind');
    expect(find.text(text).hitTestable(), findsOneWidget);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(draft.isOpen, isFalse);
    expect(find.text(text), findsNothing);
    expect(chat.current.value, isNull, reason: 'did not move below');
  });

  testWidgets("a record's details: Copy says so on the details' own surface, "
      'not on the page behind', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await pumpChat(tester);
    unawaited(
      JournalRecordDetailsDialog.show(
        home,
        JournalRecord(
          time: DateTime.utc(2026, 11, 29),
          level: ChatEventLevel.info,
          source: JournalSource.chat,
          category: 'sync',
          op: 'done',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(TestL10n.en.actionCopy));
    await frames(tester);
    expect(find.byType(SnackBar), findsNothing);
    expect(chat.current.value, isNull, reason: 'not on the chat behind');
    expect(find.text(TestL10n.en.logCopied).hitTestable(), findsOneWidget);

    Navigator.of(home).pop();
    await frames(tester);
    expect(find.text(TestL10n.en.logCopied), findsNothing);
  });

  testWidgets('a pointer menu covers nothing: a denial raised while it is up '
      'shows on the surface under it, and stays there when it closes', (
    tester,
  ) async {
    await pumpChat(tester);
    final menu = PointerMenu.show(
      home,
      globalPosition: const Offset(100, 100),
      entries: [PointerMenuItem(id: 'copy', label: 'Copy', onSelected: () {})],
      tokens: ChromeThemeScope.pointerMenuOf(home),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const PointerMenuRowKey('copy')),
      findsOneWidget,
      reason: 'the menu is up',
    );

    final text = denyPhoto();
    // From the popup's own context too: it has no surface of its own.
    BulletinScope.of(
      tester.element(find.byKey(const PointerMenuRowKey('copy'))),
    ).show(const Bulletin(message: 'Copied'));
    await frames(tester);
    expect(chat.current.value?.bulletin.message, 'Copied');
    expect(find.text('Copied'), findsOneWidget);

    menu.close();
    await tester.pumpAndSettle();
    expect(find.byKey(const PointerMenuRowKey('copy')), findsNothing);
    expect(chat.current.value?.bulletin.message, 'Copied');
    expect(find.text('Copied').hitTestable(), findsOneWidget);
    expect(text, isNotEmpty);
  });

  // Every other kind of surface the example and the packages open: each
  // page root (a chrome text root, a box layer) mounts its own host.
  final pages = <String, Future<void> Function(BuildContext home)>{
    // The chat's confirm box and every `ChromeAlert` (a pack's removal, the
    // attach sheet's discard question, the notification prompt).
    'a box layer': (home) => ChatConfirmBox.open(
      home,
      const ChatConfirmBox(question: 'Remove?', confirm: 'Yes', cancel: 'No'),
    ),
    // The file confirm box (files picked, dropped or pasted).
    'the file confirm box': (home) {
      final box =
          ConfirmBoxController(
            policy: const AttachSheetPolicy.desktop(),
            selection: AttachSelection(
              policy: const AttachPolicy.desktop(),
              limits: const AttachLimits(),
            ),
            intake: FakeFileIntake(),
          )..addFiles([
            const IntakeFile(
              source: IntakeSource.path('/d/report.pdf'),
              name: 'report.pdf',
              size: 900,
              mimeType: 'application/pdf',
            ),
          ]);
      addTearDown(box.dispose);
      return ConfirmBox.show(home, controller: box);
    },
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
  for (final MapEntry(key: name, value: open) in pages.entries) {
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
