import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = CachedChatId('a');
const _b = CachedChatId('b');

MessageNotice _notice(
  int id, {
  CachedChatId chat = _a,
  ChatKind kind = ChatKind.direct,
}) => MessageNotice(
  chat: chat,
  messageId: id,
  sender: const NoticeSender(name: 'Anna'),
  chatTitle: 'Team',
  chatKind: kind,
  date: DateTime.utc(2026),
  preview: MessagePreview.text('hello $id'),
);

void main() {
  final strings = ChromeStringsPresets.english;

  group('InAppNoticeController (state x trigger)', () {
    test('a notice shows for its duration', () {
      fakeAsync((async) {
        final controller = InAppNoticeController();
        controller.show(_notice(1));
        expect(controller.value?.notice.messageId, 1);

        async.elapse(const Duration(milliseconds: 4999));
        expect(controller.value, isNotNull);
        async.elapse(const Duration(milliseconds: 1));
        expect(controller.value, isNull);
      });
    });

    test('a newer notice of any chat replaces it and restarts the time', () {
      fakeAsync((async) {
        final controller = InAppNoticeController()..show(_notice(1));
        final first = controller.value;
        async.elapse(const Duration(seconds: 4));
        controller.show(_notice(2, chat: _b));

        expect(controller.value?.notice.chat, _b);
        expect(controller.value?.serial, first!.serial + 1);
        async.elapse(const Duration(seconds: 4));
        expect(controller.value, isNotNull);
        async.elapse(const Duration(seconds: 1));
        expect(controller.value, isNull);
      });
    });

    test('a hold stops the time; a release gives it whole again', () {
      fakeAsync((async) {
        final controller = InAppNoticeController()..show(_notice(1));
        async.elapse(const Duration(seconds: 3));
        controller.hold();
        expect(controller.isHeld, isTrue);
        async.elapse(const Duration(seconds: 30));
        expect(controller.value, isNotNull);

        controller.release();
        async.elapse(const Duration(milliseconds: 4999));
        expect(controller.value, isNotNull);
        async.elapse(const Duration(milliseconds: 1));
        expect(controller.value, isNull);
      });
    });

    test('a burst of taps opens the chat once', () {
      final opened = <MessageNotice>[];
      final controller = InAppNoticeController(onOpen: opened.add)
        ..show(_notice(1));

      expect(controller.open(), isTrue);
      expect(controller.open(), isFalse);
      expect(controller.open(), isFalse);
      expect(opened.map((notice) => notice.messageId), [1]);
      expect(controller.value, isNull);
    });

    test('its chat becoming visible takes it away, another does not', () {
      final controller = InAppNoticeController()..show(_notice(1));
      controller.chatVisible(_b);
      expect(controller.value, isNotNull);
      controller.chatVisible(_a);
      expect(controller.value, isNull);
    });

    test('listeners are added once and hear each change', () {
      final controller = InAppNoticeController();
      var heard = 0;
      void listener() => heard++;
      controller
        ..addListener(listener)
        ..addListener(listener)
        ..show(_notice(1))
        ..dismiss()
        ..dismiss();
      expect(heard, 2);

      controller
        ..dispose()
        ..show(_notice(2));
      expect(heard, 2);
      expect(controller.isDisposed, isTrue);
    });
  });

  group('InAppNoticeBannerMetrics', () {
    test('the card\'s top per status bar', () {
      const metrics = InAppNoticeBannerMetrics.ios;
      expect(metrics.topOf(59), 65);
      expect(metrics.topOf(47), 42);
      expect(metrics.topOf(40), 37);
      expect(metrics.topOf(20), 28);
      expect(metrics.topOf(0), 8);
    });

    test('up follows the finger, down rubber-bands below 50', () {
      const metrics = InAppNoticeBannerMetrics.ios;
      expect(metrics.offsetOf(-30), -30);
      expect(metrics.offsetOf(0), 0);
      expect(metrics.offsetOf(40), closeTo(15.28, 0.01));
      expect(metrics.offsetOf(10000), lessThan(50));
    });
  });

  group('InAppNoticeHost', () {
    Future<(InAppNoticeController, List<MessageNotice>)> pump(
      WidgetTester tester,
    ) async {
      final opened = <MessageNotice>[];
      final controller = InAppNoticeController(onOpen: opened.add);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => ChromeThemeScope(
            palette: const ChromePalette.light(),
            child: ChromeStringsScope(
              strings: strings,
              child: InAppNoticeHost(
                controller: controller,
                avatarBuilder: (context, notice) => const SizedBox.shrink(),
                child: child!,
              ),
            ),
          ),
          home: const Scaffold(body: Text('screen')),
        ),
      );
      return (controller, opened);
    }

    testWidgets('a banner slides in with its words, in the chrome text', (
      tester,
    ) async {
      final (controller, _) = await pump(tester);
      controller.show(_notice(1, kind: ChatKind.group));
      await tester.pumpAndSettle();

      expect(find.text('Team'), findsOneWidget);
      expect(find.text('Anna: hello 1'), findsOneWidget);
      expectChromeText(tester, within: find.byType(InAppNoticeBanner));
      expect(
        tester.getSemantics(find.byType(InAppNoticeBanner)),
        isSemantics(
          label: 'Team: Anna: hello 1',
          hint: strings.notification.bannerHint,
          isLiveRegion: true,
          isButton: true,
        ),
      );
      final card = tester.getRect(find.byType(InAppNoticeBanner));
      expect(card.top, InAppNoticeBannerMetrics.ios.topOf(0));
      expect(card.height, InAppNoticeBannerMetrics.ios.height);
      controller.dismiss();
      await tester.pumpAndSettle();
    });

    testWidgets('it leaves after five seconds', (tester) async {
      final (controller, _) = await pump(tester);
      controller.show(_notice(1));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(find.byType(InAppNoticeBanner), findsNothing);
    });

    testWidgets('a newer banner replaces the one on show', (tester) async {
      final (controller, _) = await pump(tester);
      controller.show(_notice(1));
      await tester.pumpAndSettle();
      controller.show(_notice(2, chat: _b));
      await tester.pump();
      expect(find.byType(InAppNoticeBanner), findsNWidgets(2));

      await tester.pumpAndSettle();
      expect(find.text('hello 2'), findsOneWidget);
      expect(find.text('hello 1'), findsNothing);
      controller.dismiss();
      await tester.pumpAndSettle();
    });

    testWidgets('a burst of taps opens the chat once', (tester) async {
      final (controller, opened) = await pump(tester);
      controller.show(_notice(1));
      await tester.pumpAndSettle();
      final banner = find.byType(InAppNoticeBanner);
      await tester.tap(banner);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(banner, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(banner, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(opened, hasLength(1));
      expect(find.byType(InAppNoticeBanner), findsNothing);
    });

    testWidgets('a swipe up dismisses without opening', (tester) async {
      final (controller, opened) = await pump(tester);
      controller.show(_notice(1));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(InAppNoticeBanner), const Offset(0, -40));
      await tester.pumpAndSettle();

      expect(controller.value, isNull);
      expect(opened, isEmpty);
      expect(find.byType(InAppNoticeBanner), findsNothing);
    });

    testWidgets('a pull down opens the chat', (tester) async {
      final (controller, opened) = await pump(tester);
      controller.show(_notice(1));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(InAppNoticeBanner), const Offset(0, 120));
      await tester.pumpAndSettle();

      expect(opened, hasLength(1));
    });

    testWidgets('a short drag settles back and shows the whole time again', (
      tester,
    ) async {
      final (controller, _) = await pump(tester);
      controller.show(_notice(1));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 4));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(InAppNoticeBanner)),
      );
      // Past the touch slop, so the drag starts.
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump(const Duration(seconds: 2));
      expect(controller.isHeld, isTrue);
      await gesture.moveBy(const Offset(0, -6));
      await tester.pump(const Duration(seconds: 1));
      await gesture.up();
      await tester.pumpAndSettle();

      expect(controller.value, isNotNull);
      expect(
        tester.getRect(find.byType(InAppNoticeBanner)).top,
        InAppNoticeBannerMetrics.ios.topOf(0),
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(controller.value, isNull);
    });
  });

  test('the chrome strings word the notification rules', () {
    final words = NotificationStringsWords.of(strings);
    expect(words.newMessage, 'New message');
    expect(words.previewWord(MessagePreviewKind.photo, 1), 'Photo');
    expect(
      NoticeText.bodyOf(
        const MessagePreview(kind: MessagePreviewKind.voice),
        words,
      ),
      strings.chatList.voice,
    );
    expect(
      [
        for (final kind in [
          MessagePreviewKind.photo,
          MessagePreviewKind.video,
          MessagePreviewKind.voice,
          MessagePreviewKind.roundVideo,
        ])
          words.veiledWord(kind),
      ],
      [
        'Self-destructing photo',
        'Self-destructing video',
        'One-time voice message',
        'One-time video message',
      ],
    );
    expect(words.summary(5, 2), '5 new messages from 2 chats');
  });
}
