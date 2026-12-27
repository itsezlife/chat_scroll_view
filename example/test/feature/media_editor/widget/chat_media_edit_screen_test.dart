/// A sent photo replaced on the real chat screen: from its menu, through the
/// bar's button and the picker, to the history, on each platform.
///
/// **Seam:** the whole chat screen over a generated history, an outbox over
/// fake transfers and a stub picker, driven by real gestures, with no editor on
/// the device, as in a browser. In a file of its
/// own because it builds the full screen.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_capabilities/chat_capabilities.dart' show MediaKind;
import 'package:chat_composer/chat_composer.dart'
    show ComposerEditBarStyle, ComposerHeader$Edit, ComposerView;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/chat_edit_strings.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_bubble.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeStringsScope;
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' as content;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' hide MediaKind;
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/soft_keyboard_port_fake.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const _history = 200;

const _everywhere = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
});

final class _Screen {
  _Screen(this.tester);

  final WidgetTester tester;
  final transfers = FakeOutboxTransfers();
  final source = GeneratedChatDataSource(messageCount: _history);
  final picks = <Completer<AttachOutcome>>[];
  late Dependencies dependencies;

  static Future<_Screen> open(WidgetTester tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in [
      'dev.mpx.device_signals',
      'dev.mpx.library',
      'dev.mpx.library/events',
      'plugins.flutter.io/path_provider',
    ]) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    final screen = _Screen(tester);
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keyboard = SoftKeyboardPort$Fake();
    addTearDown(keyboard.dispose);
    final dependencies = screen.dependencies = (await tester.runAsync(
      () => createTestDependencies(outboxTransfers: screen.transfers),
    ))!;
    addTearDown(dependencies.dispose);
    await tester.pumpWidget(
      dependencies.inject(
        App(
          softKeyboard: keyboard,
          chats: ChatRepository$Lab(
            dependencies.chat,
            source: () async => screen.source,
          ),
          attachPicker: (_) {
            final pick = Completer<AttachOutcome>();
            screen.picks.add(pick);
            return pick.future;
          },
        ),
      ),
    );
    await screen.frames();
    return screen;
  }

  Future<void> frames([int count = 20]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  static PreparedMedia prepared(String name) => PreparedMedia(
    kind: PreparedKind.photo,
    path: '/$name.jpg',
    isOriginal: false,
    byteSize: 100,
    dimensions: const MediaDimensions(320, 240),
  );

  Future<void> sendPhoto(String body, {AttachTimer? timer}) async {
    dependencies.account.outbox
        .chat(dependencies.config.startChat)
        .sendPlanned(
          [
            PlannedSend.single(
              AttachItems.photo('old', timer: timer),
              form: SendForm.media,
            ),
          ],
          bodies: [body],
          prepared: {const AttachItemId('old'): prepared('old')},
        );
    await publish();
  }

  Future<void> publish() async {
    for (final job in transfers.jobs) {
      if (job.state is PublishJobState$Completed) continue;
      transfers.setState(job.id, const PublishJobState.publishing());
    }
    await frames(40);
  }

  ChatMessage$User get row => source.getMessage(_history)! as ChatMessage$User;

  ComposerView get composer =>
      tester.widget<ComposerView>(find.byType(ComposerView));

  Finder get bubble => find.byWidgetPredicate(
    (widget) => switch (widget) {
      MessageBubble(message: ChatMessage$User(:final id)) => id == _history,
      _ => false,
    },
  );

  // The menu of the message, opened beside its picture, and its Edit.
  Future<void> beginEdit() async {
    final rect = tester.getRect(bubble);
    final caption = Offset(rect.right - 40, rect.bottom - 12);
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      await tester.tapAt(
        caption,
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
    } else {
      await tester.tapAt(caption);
    }
    await frames();
    await tester.tap(find.text('Edit'));
    await frames(30);
  }

  Finder get replaceButton => defaultTargetPlatform == TargetPlatform.macOS
      ? find.byKey(const ValueKey<String>(ChatComposerActions.replaceMedia))
      : find.text(ChatEditStrings.of(TestL10n.en).replace(MediaKind.photo));
}

void main() {
  testWidgets(
    'Edit in the menu, another photo on the bar, Done: the message holds it, '
    'and the draft is back',
    (tester) async {
      final screen = await _Screen.open(tester);
      await screen.sendPhoto('a caption');
      final before = screen.row;
      final text = screen.composer.controller.text..text = 'a new message';
      await screen.frames(4);

      await screen.beginEdit();
      expect(text.text, 'a caption');
      expect(screen.replaceButton, findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>(ChatComposerActions.attach)),
        findsNothing,
      );
      expectChromeText(tester, within: find.byType(ComposerView));
      expect(tester.takeException(), isNull, reason: '390 wide');

      for (var i = 0; i < 4; i++) {
        await tester.tap(screen.replaceButton, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await screen.frames(4);
      expect(screen.picks, hasLength(1), reason: 'a burst');
      screen.picks.single.complete(
        AttachOutcome.send(
          SendRequest(
            items: [AttachItems.photo('new')],
            caption: const content.RichText.plain('another caption'),
            options: const SendOptions(),
          ),
          prepared: {const AttachItemId('new'): _Screen.prepared('new')},
        ),
      );
      await screen.frames();
      await screen.publish();

      expect(screen.row.content, 'another caption');
      expect(screen.row.media.single.id, before.media.single.id);
      expect(screen.row.media.single, isNot(before.media.single));
      expect(screen.source.newestKnownId, _history, reason: 'no new message');
      expect(text.text, 'a new message');
      expect(screen.replaceButton, findsNothing);
    },
    variant: _everywhere,
  );

  testWidgets(
    'on the bar of a desktop a photo opened once has no picture',
    (tester) async {
      final screen = await _Screen.open(tester);
      await screen.sendPhoto('a caption', timer: const AttachTimer.once());
      expect(screen.row.media.single.lifetime, content.MediaLifetime.once);
      await screen.beginEdit();
      final header = screen.composer.spec.header! as ComposerHeader$Edit;
      expect(header.style, ComposerEditBarStyle.$Desktop);
      expect(header.media, isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'on the bar of a desktop a right click hides the picture, and the confirm '
    'saves it with the text as it was',
    (tester) async {
      final screen = await _Screen.open(tester);
      await screen.sendPhoto('a caption');
      await screen.beginEdit();
      final header = screen.composer.spec.header! as ComposerHeader$Edit;
      expect(header.style, ComposerEditBarStyle.$Desktop);
      expect(header.media, isNotNull);
      final bar = find.descendant(
        of: find.byType(ComposerView),
        matching: find.text(
          ChromeStringsScope.composerOf(
            tester.element(find.byType(ComposerView)),
          ).editingMessage,
        ),
      );
      await tester.tap(bar);
      await screen.frames();
      expect(tester.takeException(), isNull);

      await tester.tap(
        bar,
        buttons: kSecondaryButton,
        kind: PointerDeviceKind.mouse,
      );
      await screen.frames();
      final entry = ChromeStringsScope.attachOf(
        tester.element(find.byType(ComposerView)),
      ).enableSpoiler;
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text(entry), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await screen.frames();
      expect(
        (screen.composer.spec.header! as ComposerHeader$Edit).media!.veil,
        isNotNull,
      );
      expect(screen.row.media.single.spoiler, isFalse);
      expect(screen.composer.controller.hasFocus, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await screen.frames(40);
      expect(screen.row.media.single.spoiler, isTrue);
      expect(screen.row.content, 'a caption');
      expect(screen.composer.spec.header, isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets(
    'the up arrow in an empty field edits the last own message, but not on '
    'Android',
    (tester) async {
      final screen = await _Screen.open(tester);
      await screen.sendPhoto('a caption');
      final composer = screen.composer.controller..requestFocus();
      await screen.frames(4);

      composer.text.text = 'typed';
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await screen.frames(4);
      expect(composer.text.text, 'typed', reason: 'the field has the key');

      composer.text.text = '';
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await screen.frames(4);
      expect(
        composer.text.text,
        defaultTargetPlatform == TargetPlatform.android ? '' : 'a caption',
      );
    },
    variant: _everywhere,
  );
}
