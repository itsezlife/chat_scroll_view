import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' as content;
import 'package:content_model/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../page/fake_caption_dock.dart';
import '../page/pages_rig.dart';

/// A host whose caption draws inline content: its builder counts the spans
/// it is asked for.
final class _InlineHost extends AttachSheetHost {
  final drawn = <String>[];

  @override
  ComposerTextController? createCaptionText() => ComposerTextController(
    inlineContentBuilder: (context, reference, style) {
      drawn.add(reference.alternativeText);
      return WidgetSpan(
        child: SizedBox(
          key: ValueKey('inline-${reference.alternativeText}'),
          width: 20,
          height: 20,
        ),
      );
    },
  );
}

final class _Host extends AttachSheetHost {
  final interactions = <AttachInteraction>[];
  SendSchedule? schedule;
  int scheduleAsks = 0;
  int externals = 0;

  @override
  void interaction(AttachInteraction interaction) =>
      interactions.add(interaction);

  @override
  Future<SendSchedule?> pickSchedule(BuildContext context) async {
    scheduleAsks++;
    return schedule;
  }

  @override
  void openExternalPicker() => externals++;
}

void main() {
  const android = AttachSheetPolicy.android();
  const ios = AttachSheetPolicy.ios();

  Future<(PagesRig, AttachPageScope)> open(
    WidgetTester tester, {
    AttachSheetPolicy policy = android,
    AttachPolicy attachPolicy = const AttachPolicy.android(),
    AttachLimits limits = const AttachLimits(),
    AttachSheetHost host = const AttachSheetHost(),
    content.RichText caption = content.RichText.empty,
    SendOptionStore? store,
    double safeBottom = 0,
  }) async {
    late AttachPageScope scope;
    final rig = await PagesRig.open(
      tester,
      policy: policy,
      attachPolicy: attachPolicy,
      limits: limits,
      host: host,
      initialCaption: caption,
      optionStore: store,
      // A safe area under the screen (a gesture bar), which a raised
      // keyboard covers.
      wrap: safeBottom == 0
          ? null
          : (app) => Builder(
              builder: (context) {
                final media = MediaQuery.of(context);
                final keyboard = media.viewInsets.bottom;
                return MediaQuery(
                  data: media.copyWith(
                    padding: media.padding.copyWith(bottom: safeBottom),
                    viewPadding: media.viewPadding.copyWith(
                      bottom: safeBottom + keyboard,
                    ),
                  ),
                  child: app,
                );
              },
            ),
      pages: [
        rowsPage('gallery', onScope: (s) => scope = s),
        rowsPage('files'),
      ],
    );
    return (rig, scope);
  }

  Opacity panel(WidgetTester tester) =>
      tester.widget<Opacity>(find.byKey(const ValueKey('attach-panel')));

  final captionGlass = find
      .descendant(
        of: find.byType(ComposerView),
        matching: find.byType(GlassSurface),
      )
      .first;

  double sendScale(WidgetTester tester) => tester
      .widget<Transform>(find.byKey(const ValueKey('attach-send-reveal')))
      .transform
      .storage[0];

  group('swap', () {
    testWidgets('Android: the panel fades in and Send grows from 0.2 over '
        '180 ms', (tester) async {
      final (rig, _) = await open(tester);
      expect(
        find.byKey(const ValueKey('attach-panel'), skipOffstage: true),
        findsNothing,
      );

      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(panel(tester).opacity, inExclusiveRange(0, 1));
      expect(sendScale(tester), inExclusiveRange(0.2, 1));

      await tester.pumpAndSettle();
      expect(panel(tester).opacity, 1);
      expect(sendScale(tester), 1);

      rig.selection.clear();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('attach-panel'), skipOffstage: true),
        findsNothing,
      );
    });

    testWidgets('iOS: the panel fades in where it stands over 0.25 s, Send '
        'growing from nothing', (tester) async {
      final (rig, _) = await open(
        tester,
        policy: ios,
        attachPolicy: const AttachPolicy.ios(),
      );
      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      double rise() => tester
          .widget<Transform>(
            find
                .descendant(
                  of: find.byKey(const ValueKey('attach-panel')),
                  matching: find.byType(Transform),
                )
                .first,
          )
          .transform
          .getTranslation()
          .y;
      expect(rise(), 0);
      expect(sendScale(tester), lessThan(0.05));
      await tester.pump(const Duration(milliseconds: 125));
      expect(panel(tester).opacity, closeTo(0.5, 0.05));
      expect(sendScale(tester), closeTo(0.5, 0.05));
      await tester.pumpAndSettle();
      expect(rise(), 0);
      expect(sendScale(tester), 1);
    });
  });

  group('counter', () {
    testWidgets('Android shows it at 100 left', (tester) async {
      final (rig, scope) = await open(
        tester,
        limits: const AttachLimits(captionLength: 200),
      );
      rig.selection.toggle(AttachItems.photo('p'));
      scope.panel.caption.restore(content.RichText.plain('a' * 99));
      await tester.pumpAndSettle();
      final counter = find.byKey(const ValueKey('composer-length-counter'));
      expect(counter, findsNothing);
      scope.panel.caption.restore(content.RichText.plain('a' * 100));
      await tester.pumpAndSettle();
      expect(tester.widget<ComposerRollingNumber>(counter).value, 100);
    });

    testWidgets('iOS shows it under 5 left', (tester) async {
      final (rig, scope) = await open(
        tester,
        policy: ios,
        attachPolicy: const AttachPolicy.ios(),
        limits: const AttachLimits(captionLength: 10),
      );
      rig.selection.toggle(AttachItems.photo('p'));
      scope.panel.caption.restore(content.RichText.plain('a' * 5));
      await tester.pumpAndSettle();
      expect(find.text('5'), findsNothing);
      scope.panel.caption.restore(content.RichText.plain('a' * 6));
      await tester.pumpAndSettle();
      expect(find.text('4'), findsOneWidget);
    });
  });

  group('over the limit', () {
    for (final (name, policy, haptic) in [
      ('Android', android, 'HapticFeedbackType.selectionClick'),
      ('iOS', ios, 'HapticFeedbackType.heavyImpact'),
    ]) {
      testWidgets('$name: shakes, plays its haptic, tells the host, sends '
          'nothing', (tester) async {
        final haptics = <Object?>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              haptics.add(call.arguments);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        final host = _Host();
        final (rig, _) = await open(
          tester,
          policy: policy,
          host: host,
          limits: const AttachLimits(captionLength: 5),
          caption: const content.RichText.plain('abcdefg'),
        );
        rig.selection.toggle(AttachItems.photo('p'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('attach-send')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final field = tester.widget<Transform>(
          find.byKey(const ValueKey('attach-caption-shake')),
        );
        expect(field.transform.getTranslation().x, isNot(0));
        await tester.pumpAndSettle();

        expect(rig.outcome, isNull);
        expect(host.interactions, [
          const AttachInteraction.captionTooLong(over: 2),
        ]);
        expect(haptics, [haptic]);
      });
    }
  });

  group('send', () {
    testWidgets('Send hands the host a request with the caption', (
      tester,
    ) async {
      final (rig, scope) = await open(
        tester,
        caption: const content.RichText.plain('hello'),
      );
      final photo = AttachItems.photo('p');
      rig.selection.toggle(photo);
      await tester.pumpAndSettle();
      expect(
        scope.panel.caption.richText,
        const content.RichText.plain('hello'),
      );

      await tester.tap(find.byKey(const ValueKey('attach-send')));
      await tester.pumpAndSettle();

      final outcome = rig.outcome! as AttachOutcome$Send;
      expect(outcome.request.items, [photo]);
      expect(outcome.request.caption, const content.RichText.plain('hello'));
      expect(outcome.request.options, const SendOptions());
    });

    testWidgets('the field is the selection\'s shared caption, both ways; '
        'items go with their own captions', (tester) async {
      final (rig, scope) = await open(tester);
      final a = AttachItems.photo('a');
      final b = AttachItems.photo('b');
      rig.selection
        ..toggle(a)
        ..toggle(b);
      await tester.pumpAndSettle();
      scope.panel.caption.restore(const content.RichText.plain('aye'));
      expect(rig.selection.caption, const content.RichText.plain('aye'));

      rig.selection.setCaptionOf(b, const content.RichText.plain('bee'));
      // The first item moves: its caption goes with it, and the new first
      // item's becomes the field's.
      rig.selection.reorder(1, 0);
      await tester.pump();
      expect(scope.panel.caption.richText, const content.RichText.plain('bee'));

      await tester.tap(find.byKey(const ValueKey('attach-send')));
      await tester.pumpAndSettle();
      final outcome = rig.outcome! as AttachOutcome$Send;
      expect(outcome.request.caption, const content.RichText.plain('bee'));
      expect(outcome.request.items.map((i) => i.caption), [
        null,
        const content.RichText.plain('aye'),
      ]);
    });

    testWidgets('Send spammed sends once', (tester) async {
      final sends = <SendRequest>[];
      final controller = AttachSendController(
        selection: AttachSelection(
          policy: const AttachPolicy.android(),
          limits: const AttachLimits(),
        )..toggle(AttachItems.photo('p')),
        policy: const AttachSheetPolicy.android(),
        host: const AttachSheetHost(),
        onSend: sends.add,
      );
      addTearDown(controller.dispose);
      expect(controller.send(), isTrue);
      expect(controller.send(), isFalse);
      expect(controller.send(), isFalse);
      expect(sends, hasLength(1));
    });

    testWidgets('an edited video over the size limit is refused with a word, '
        'at each press; one within it goes, whatever it was picked at', (
      tester,
    ) async {
      final sends = <SendRequest>[];
      final host = _Host();
      AttachItem edited(int bytes) => AttachItems.video('v').copyWith(
        facts: const AttachFacts(byteSize: 500),
        edits: ItemEdits(recipe: const [1]),
        derived: DerivedOutput(byteSize: bytes),
      );
      final selection = AttachSelection(
        policy: const AttachPolicy.android(),
        limits: const AttachLimits(fileSizeLimit: 100),
      )..restoreDraft(AttachDraft(items: [edited(101)]));
      final controller = AttachSendController(
        selection: selection,
        policy: const AttachSheetPolicy.android(),
        host: host,
        onSend: sends.add,
      );
      addTearDown(controller.dispose);

      expect(controller.send(), isFalse);
      expect(sends, isEmpty);
      expect(host.interactions, [
        isA<AttachInteraction$Refused>().having(
          (i) => i.reason,
          'reason',
          AttachRefusal.fileTooLarge,
        ),
      ]);

      selection.update(const AttachItemId('v'), (_) => edited(100));
      expect(controller.send(), isTrue);
      expect(sends, hasLength(1));
    });

    testWidgets('a Send burst over thirty picked items hands one request '
        'over, planned as three albums of ten, each item once', (tester) async {
      final (rig, _) = await open(tester);
      final picked = [for (var i = 0; i < 30; i++) AttachItems.photo('p$i')];
      picked.forEach(rig.selection.toggle);
      await tester.pumpAndSettle();

      final send = find.byKey(const ValueKey('attach-send'));
      await tester.tap(send);
      await tester.tap(send, warnIfMissed: false);
      await tester.tap(send, warnIfMissed: false);
      await tester.pumpAndSettle();

      final request = (rig.outcome! as AttachOutcome$Send).request;
      expect(request.items, hasLength(30));
      final plan =
          planSend(request, rig.selection.policy, rig.selection.limits)
              as SendPlan$Ready;
      final albums = [
        for (final send in plan.sends) (send as PlannedSend$Group).items,
      ];
      expect([for (final album in albums) album.length], [10, 10, 10]);
      expect(
        [for (final album in albums) ...album.map((item) => item.id)],
        [for (final item in picked) item.id],
      );
    });

    testWidgets('a cancel returns the caption', (tester) async {
      final (rig, _) = await open(
        tester,
        caption: const content.RichText.plain('draft'),
      );
      await tester.tapAt(const Offset(200, 60));
      await tester.pumpAndSettle();
      expect(
        rig.outcome,
        const AttachOutcome.cancelled(content.RichText.plain('draft')),
      );
    });

    testWidgets('a discard returns the caption as it was edited', (
      tester,
    ) async {
      final (rig, scope) = await open(
        tester,
        caption: const content.RichText.plain('draft'),
      );
      rig.selection.toggle(AttachItems.photo('p'));
      scope.panel.caption.restore(const content.RichText.plain('draft 2'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 60));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(
        rig.outcome,
        const AttachOutcome.cancelled(content.RichText.plain('draft 2')),
      );
    });
  });

  group('send menu', () {
    Future<void> longPressSend(WidgetTester tester) async {
      await tester.longPress(find.byKey(const ValueKey('attach-send')));
      await tester.pumpAndSettle();
    }

    Finder entry(String id) =>
        find.byKey(ChromeMenuRow.keyOf('attach-menu-send-$id'));

    testWidgets('Android: without sound and schedule; caption above with a '
        'caption', (tester) async {
      final (rig, scope) = await open(tester);
      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pumpAndSettle();
      expect(scope.panel.sendMenu, [
        AttachSendMenuItem.silent,
        AttachSendMenuItem.schedule,
      ]);
      scope.panel.caption.restore(const content.RichText.plain('x'));
      expect(scope.panel.sendMenu, [
        AttachSendMenuItem.silent,
        AttachSendMenuItem.schedule,
        AttachSendMenuItem.captionAbove,
      ]);
    });

    testWidgets('iOS adds when online', (tester) async {
      final (rig, scope) = await open(
        tester,
        policy: ios,
        attachPolicy: const AttachPolicy.ios(),
      );
      rig.selection.toggle(AttachItems.photo('p'));
      expect(scope.panel.sendMenu, [
        AttachSendMenuItem.silent,
        AttachSendMenuItem.schedule,
        AttachSendMenuItem.whenOnline,
      ]);
    });

    testWidgets('a timer hides scheduling', (tester) async {
      final (rig, scope) = await open(
        tester,
        policy: ios,
        attachPolicy: const AttachPolicy.ios(),
      );
      rig.selection.toggle(
        AttachItems.photo('t', timer: const AttachTimer.once()),
      );
      expect(scope.panel.sendMenu, [AttachSendMenuItem.silent]);
    });

    testWidgets('no schedule right hides scheduling', (tester) async {
      final (rig, scope) = await open(
        tester,
        limits: const AttachLimits(scheduleAllowed: false),
      );
      rig.selection.toggle(AttachItems.photo('p'));
      expect(scope.panel.sendMenu, [AttachSendMenuItem.silent]);
    });

    testWidgets('Schedule asks the host and sends at its time', (tester) async {
      final host = _Host()..schedule = SendSchedule.at(DateTime(2030));
      final (rig, _) = await open(tester, host: host);
      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pumpAndSettle();

      await longPressSend(tester);
      await tester.tap(entry('schedule'));
      await tester.pumpAndSettle();

      expect(host.scheduleAsks, 1);
      final outcome = rig.outcome! as AttachOutcome$Send;
      expect(outcome.request.options.schedule, SendSchedule.at(DateTime(2030)));
    });

    testWidgets('a cancelled schedule sends nothing', (tester) async {
      final host = _Host();
      final (rig, _) = await open(tester, host: host);
      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pumpAndSettle();
      await longPressSend(tester);
      await tester.tap(entry('schedule'));
      await tester.pumpAndSettle();
      expect(rig.outcome, isNull);
    });

    testWidgets('Without sound sends silently', (tester) async {
      final (rig, _) = await open(tester);
      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pumpAndSettle();
      await longPressSend(tester);
      await tester.tap(entry('silent'));
      await tester.pumpAndSettle();
      expect((rig.outcome! as AttachOutcome$Send).request.options.silent, true);
    });

    testWidgets('stands above the send button in the chrome text; a burst '
        'of taps on a row sends once', (tester) async {
      final host = _Host();
      final (rig, _) = await open(tester, host: host);
      rig.selection.toggle(AttachItems.photo('p'));
      await tester.pumpAndSettle();
      final button = tester.getRect(find.byKey(const ValueKey('attach-send')));

      await longPressSend(tester);
      final menu = tester.getRect(find.byType(AppearFrameView));
      expect(menu.bottom, lessThanOrEqualTo(button.top));
      expectChromeText(tester, within: entry('schedule'));

      await tester.tap(entry('schedule'));
      await tester.tap(entry('schedule'), warnIfMissed: false);
      await tester.tap(entry('silent'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(host.scheduleAsks, 1);
      expect(find.byType(AppearFrameView), findsNothing);
    });
  });

  group('overflow', () {
    testWidgets('Android entries follow the selection', (tester) async {
      final (rig, scope) = await open(tester);
      final send = scope.panel;
      expect(send.overflow, [
        [AttachOverflowItem.openExternal],
      ]);

      rig.selection.toggle(AttachItems.photo('p'));
      expect(send.overflow, [
        [AttachOverflowItem.sendAsFiles],
        [AttachOverflowItem.spoiler, AttachOverflowItem.quality],
      ]);

      rig.selection.toggle(AttachItems.photo('q'));
      send.caption.restore(const content.RichText.plain('x'));
      expect(send.overflow, [
        [AttachOverflowItem.sendAsFiles, AttachOverflowItem.withoutGrouping],
        [
          AttachOverflowItem.spoiler,
          AttachOverflowItem.quality,
          AttachOverflowItem.captionAbove,
        ],
      ]);

      rig.selection.toggle(AttachItems.file('f'));
      expect(send.overflow, [
        [AttachOverflowItem.sendAsFiles, AttachOverflowItem.withoutGrouping],
        [AttachOverflowItem.spoiler],
      ]);
    });

    testWidgets('iOS entries; send as file hides under a spoiler', (
      tester,
    ) async {
      final (rig, scope) = await open(
        tester,
        policy: ios,
        attachPolicy: const AttachPolicy.ios(),
      );
      final send = scope.panel;
      expect(send.overflow, isEmpty);
      rig.selection.toggle(AttachItems.photo('p'));
      expect(send.overflow, [
        [AttachOverflowItem.sendAsFiles, AttachOverflowItem.highQuality],
        [AttachOverflowItem.spoiler],
      ]);
      send.runOverflow(AttachOverflowItem.spoiler);
      expect(rig.selection.items.single.spoiler, isTrue);
      expect(send.overflow, [
        [AttachOverflowItem.highQuality],
        [AttachOverflowItem.spoiler],
      ]);
    });

    testWidgets('open in an external app goes to the host', (tester) async {
      final host = _Host();
      final (_, scope) = await open(tester, host: host);
      scope.panel.runOverflow(AttachOverflowItem.openExternal);
      expect(host.externals, 1);
    });

    testWidgets('the overflow button shows the entries and runs them', (
      tester,
    ) async {
      final (rig, scope) = await open(tester);
      rig.selection.toggle(AttachItems.photo('p'));
      rig.selection.toggle(AttachItems.photo('q'));
      scope.headerItems = AttachOverflowButton(controller: scope.panel);
      scope.requestExpansion();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('attach-overflow')));
      await tester.pumpAndSettle();
      expect(find.text('Send as files'), findsOneWidget);
      // The menu is a route of its own: it carries the chrome text root.
      expectChromeText(tester);
      await tester.tap(find.text('Send without grouping'));
      await tester.pumpAndSettle();

      final outcome = rig.outcome! as AttachOutcome$Send;
      expect(outcome.request.options.grouped, isFalse);
    });
  });

  group('options store', () {
    testWidgets('iOS restores high quality on open', (tester) async {
      final storage = FakeKeyValueStore();
      await storage.write(
        SendOptionStore.namespace,
        'high_quality',
        const content.StoredValue('true', version: 1),
      );
      final (_, scope) = await open(
        tester,
        policy: ios,
        attachPolicy: const AttachPolicy.ios(),
        store: SendOptionStore(storage, policy: const AttachPolicy.ios()),
      );
      await tester.pump();
      expect(scope.panel.options.value.highQuality, isTrue);
    });

    testWidgets('Android remembers the quality switch', (tester) async {
      final storage = FakeKeyValueStore();
      final (rig, scope) = await open(
        tester,
        store: SendOptionStore(storage, policy: const AttachPolicy.android()),
      );
      rig.selection.toggle(AttachItems.photo('p'));
      scope.panel.runOverflow(AttachOverflowItem.quality);
      await tester.pump();
      expect(
        storage.entries['attach_model:high_quality'],
        const content.StoredValue('true', version: 1),
      );
    });
  });

  testWidgets('iOS: focusing the caption expands the sheet', (tester) async {
    final (rig, _) = await open(
      tester,
      policy: ios,
      attachPolicy: const AttachPolicy.ios(),
    );
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('attach-caption')));
    await tester.pumpAndSettle();
    expect(rig.top, 34);
  });

  testWidgets('iOS: Send is a 40 x 34 capsule in the field, 3 in from its end '
      'and its bottom, without a count; it shrinks to 0.75 under a press', (
    tester,
  ) async {
    final (rig, _) = await open(
      tester,
      policy: ios,
      attachPolicy: const AttachPolicy.ios(),
    );
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('attach-send'));
    final send = tester.getRect(button);
    final glass = tester.getRect(captionGlass);
    expect(send.size, const Size(40, 34));
    expect(glass.height, 40);
    expect(glass.right - send.right, 3);
    expect(glass.bottom - send.bottom, 3);
    expect(find.byKey(const ValueKey('attach-send-count')), findsNothing);
    final press = tester.widget<ChromeInk>(button).scale;
    expect(press, isA<ChromeInkBounce>().having((b) => b.factor, 'to', 0.75));
  });

  testWidgets('Android: Send is a 52 x 38 capsule in the field, 3 in from its '
      'end and its bottom, the text ending before it', (tester) async {
    final (rig, scope) = await open(tester);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    scope.panel.caption.text.text = 'a\nb\nc\nd\ne\nf';
    await tester.pumpAndSettle();
    final send = tester.getRect(find.byKey(const ValueKey('attach-send')));
    final glass = tester.getRect(captionGlass);
    expect(send.size, const Size(52, 38));
    expect(glass.right - send.right, 3);
    expect(glass.bottom - send.bottom, 3);
    // Four lines at the most, 18 x 1.25 each, and the pads.
    expect(glass.height, closeTo(4 * 22.5 + 19, 3));
  });

  testWidgets('the count: the fill, a ring of 2 left out of the button '
      'round it, white medium 12, on the button top-start corner, rolling to a new '
      'value', (tester) async {
    final (rig, _) = await open(tester);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final badge = find.byKey(const ValueKey('attach-send-count'));
    final button = tester.getRect(find.byKey(const ValueKey('attach-send')));
    final rect = tester.getRect(badge);
    // max(9 + the count's width, 18), and the ring on both sides; the test
    // face draws a digit 12 wide.
    expect(rect.height, 18 + 4);
    expect(rect.width, 9 + 12 + 4);
    expect(rect.center.dy, closeTo(button.top + 8.34, 0.01));
    expect(rect.center.dx, closeTo(button.left + 2, 0.01));

    final context = tester.element(badge);
    final palette = ChromeThemeScope.paletteOf(context);
    final fill = find.descendant(
      of: badge,
      matching: find.byType(DecoratedBox),
    );
    expect(
      (tester.widget<DecoratedBox>(fill).decoration as BoxDecoration).color,
      palette.accent,
    );
    expect(tester.getSize(fill), Size(rect.width - 4, 18));
    final text = tester.widget<Text>(
      find.descendant(of: badge, matching: find.text('1')),
    );
    expect(text.style!.fontSize, 12);
    expect(text.style!.fontWeight, FontWeight.w500);
    expect(text.style!.color, palette.onAccent);

    rig.selection.toggle(AttachItems.photo('q'));
    await tester.pump();
    // The roll: 320 ms on an ease out quint; the old digit drops 0.3 of the
    // text size and fades, the new one drops in from that far above.
    double dyOf(String digit) => tester
        .widget<Positioned>(
          find
              .ancestor(
                of: find.descendant(of: badge, matching: find.text(digit)),
                matching: find.byType(Positioned),
              )
              .first,
        )
        .top!;
    double opacityOf(String digit) => tester
        .widget<Opacity>(
          find
              .ancestor(
                of: find.descendant(of: badge, matching: find.text(digit)),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    await tester.pump(const Duration(milliseconds: 40));
    final t = Curves.easeOutQuint.transform(40 / 320);
    expect(dyOf('1'), closeTo(12 * 0.3 * t, 0.01));
    expect(opacityOf('1'), closeTo(1 - t, 0.01));
    expect(dyOf('2'), closeTo(-12 * 0.3 * (1 - t), 0.01));
    expect(opacityOf('2'), closeTo(t, 0.01));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.descendant(of: badge, matching: find.text('1')), findsNothing);
    expect(dyOf('2'), 0);
    await tester.pumpAndSettle();

    // 9 to 10: the badge widens with the text through the roll.
    for (var i = 0; i < 7; i++) {
      rig.selection.toggle(AttachItems.photo('r$i'));
    }
    await tester.pumpAndSettle();
    final nine = tester.getSize(badge).width;
    rig.selection.toggle(AttachItems.photo('x'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final mid = tester.getSize(badge).width;
    await tester.pumpAndSettle();
    final ten = tester.getSize(badge).width;
    expect(mid, greaterThan(nine));
    expect(mid, lessThan(ten));

    // Emptied, it rolls away to nothing, shrinking with the text.
    rig.selection.clear();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final scale = tester.widget<Transform>(
      find.byKey(const ValueKey('attach-send-bounce')),
    );
    expect(scale.transform.storage[0], closeTo(1 - t, 0.02));
    expectChromeText(tester, within: badge);
    await tester.pumpAndSettle();
    expect(badge, findsNothing);
  });

  testWidgets("the caption is the chat's composer island floating over the "
      "page in the sheet's bottom fade, Send in it", (tester) async {
    final (rig, _) = await open(tester);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final panel = find.byKey(const ValueKey('attach-panel'));
    expect(
      find.descendant(of: panel, matching: find.byType(ComposerView)),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('attach-bottom-fade')), findsOneWidget);
    expect(find.text('Add a caption…'), findsOneWidget);
    final island = tester.getRect(
      find.descendant(of: panel, matching: find.byType(ComposerView)),
    );
    final send = tester.getRect(find.byKey(const ValueKey('attach-send')));
    expect(send.right, lessThan(island.right));
    // With no button leading it the hint keeps off the pill's round start.
    final hint = tester.getRect(find.text('Add a caption…'));
    expect(hint.left - island.left, greaterThanOrEqualTo(18));
    expectChromeText(tester, within: panel);
  });

  testWidgets('a close takes the keyboard down: the caption lets go of '
      'focus as the sheet closes on a send', (tester) async {
    final (rig, scope) = await open(tester);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    scope.panel.caption.focusNode.requestFocus();
    await tester.pump();
    expect(scope.panel.caption.focusNode.hasFocus, isTrue);

    await tester.tap(find.byKey(const ValueKey('attach-send')));
    await tester.pump();
    expect(scope.panel.caption.focusNode.hasFocus, isFalse);
    await tester.pumpAndSettle();
    expect(rig.outcome, isA<AttachOutcome$Send>());
  });

  testWidgets('99 to 100: the badge grows as a pill through the roll and '
      'the count never leaves it', (tester) async {
    final (rig, _) = await open(tester);
    for (var i = 0; i < 99; i++) {
      rig.selection.toggle(AttachItems.photo('p$i'));
    }
    await tester.pumpAndSettle();
    final badge = find.byKey(const ValueKey('attach-send-count'));
    final at99 = tester.getRect(badge);
    expect(at99.height, 22);

    rig.selection.toggle(AttachItems.photo('p99'));
    await tester.pump();
    for (final ms in [20, 60, 120, 320]) {
      await tester.pump(Duration(milliseconds: ms == 20 ? 20 : ms - 20));
      final rect = tester.getRect(badge);
      expect(
        tester.getSize(badge).height,
        22,
        reason: 'a pill: the height holds ($ms ms)',
      );
      // The text is drawn clipped to its box, and the box sits inside the
      // badge at every frame.
      final text = tester.getRect(
        find.descendant(of: badge, matching: find.byType(ClipRect)),
      );
      expect(text.left, greaterThanOrEqualTo(rect.left - 0.01), reason: '$ms');
      expect(text.right, lessThanOrEqualTo(rect.right + 0.01), reason: '$ms');
    }
    await tester.pumpAndSettle();
    final at100 = tester.getSize(badge);
    // max(9 + text, 18) and the ring: three digits of the test face, 12 each.
    expect(at100.width, 9 + 36 + 4);
    expect(at100.width, greaterThan(at99.width));
  });

  testWidgets("the bottom fade: the sheet's background ramping in over 48 "
      'above the safe area, under the tab bar and under the caption; it '
      'drops away at the top with no bar up', (tester) async {
    final (rig, scope) = await open(tester);
    final fade = find.byKey(const ValueKey('attach-bottom-fade'));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(tester.getRect(fade).bottom, closeTo(screen.height, 0.5));
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: fade, matching: find.byType(DecoratedBox)),
    );
    final gradient =
        (box.decoration as BoxDecoration).gradient! as LinearGradient;
    final background = ChromeThemeScope.attachOf(
      tester.element(fade),
    ).background;
    expect(gradient.colors.first.a, 0);
    expect(gradient.colors.last, background);

    scope.requestExpansion();
    await tester.pumpAndSettle();
    expect(
      tester.getRect(fade).top,
      closeTo(screen.height, 0.5),
      reason: 'dropped 48: no bar at the top',
    );

    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    expect(tester.getRect(fade).bottom, closeTo(screen.height, 0.5));
  });

  testWidgets('Android: the caption raising the keyboard raises the rest, '
      'not the top: the sheet follows the keyboard up to the rest over the '
      'window above it, the caption bar on the keyboard; as it goes the '
      'sheet stays', (tester) async {
    final (rig, scope) = await open(tester);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    const policy = AttachSheetPolicy.android();
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    final padding = MediaQuery.paddingOf(
      tester.element(find.byKey(const ValueKey('attach-sheet-bar'))),
    );
    final rest = policy.collapsedTop(screen, padding);
    expect(rig.top, closeTo(rest, 0.5));

    scope.panel.caption.focusNode.requestFocus();
    addTearDown(tester.view.resetViewInsets);
    // The keyboard rises over a few frames: the sheet keeps up.
    for (final up in [100.0, 200.0, 300.0]) {
      tester.view.viewInsets = FakeViewPadding(
        bottom: up * tester.view.devicePixelRatio,
      );
      await tester.pump();
      await tester.pump();
      expect(
        rig.top,
        closeTo(
          policy.collapsedTop(Size(screen.width, screen.height - up), padding),
          0.5,
        ),
        reason: 'keyboard $up',
      );
    }
    await tester.pumpAndSettle();
    expect(rig.top, greaterThan(24), reason: 'not its top');
    final bar = tester.getRect(find.byKey(const ValueKey('attach-sheet-bar')));
    expect(bar.bottom, closeTo(screen.height - 300, 0.5));
    final send = tester.getRect(find.byKey(const ValueKey('attach-send')));
    expect(send.bottom, lessThanOrEqualTo(screen.height - 300));

    // The keyboard goes: the rest returns, the sheet stays where it is.
    final raised = rig.top;
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(rig.top, closeTo(raised, 0.5));
  });

  testWidgets('Android: a sheet above the raised rest stays where it is as '
      'the keyboard rises', (tester) async {
    final (rig, scope) = await open(tester);
    rig.selection.toggle(AttachItems.photo('p'));
    scope.requestExpansion();
    await tester.pumpAndSettle();
    expect(rig.top, 24);
    scope.panel.caption.focusNode.requestFocus();
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();
    expect(rig.top, 24);
  });

  testWidgets("custom content in the caption is drawn by the host's builder, "
      'as in the chat composer', (tester) async {
    final host = _InlineHost();
    final (rig, scope) = await open(tester, host: host);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    scope.panel.caption.insertContent(
      const content.InlineContentRef(
        key: content.ContentKey.document('party'),
        alternativeText: '★',
      ),
    );
    await tester.pumpAndSettle();
    expect(host.drawn, contains('★'));
    expect(find.byKey(const ValueKey('inline-★')), findsOneWidget);
  });

  testWidgets("the caption's focus node logs who unfocuses it, with a stack", (
    tester,
  ) async {
    final (rig, scope) = await open(tester);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final lines = <String>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => lines.add(message ?? '');
    scope.panel.caption.requestFocus();
    await tester.pump();
    scope.panel.caption.focusNode.unfocus();
    await tester.pump();
    debugPrint = print;
    final line = lines.firstWhere(
      (l) => l.startsWith('[attach.focus] caption unfocus'),
    );
    expect(line, contains('attach_panel_test.dart'));
  });

  testWidgets("the host's dock: its button leads the caption and follows the "
      'panel; its place stands under the bar, the bar on the bottom and not '
      "on the keyboard's inset (the place holds it); the field pads what the "
      'place leaves', (tester) async {
    final host = DockHost();
    final (rig, scope) = await open(tester, host: host, safeBottom: 34);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final dock = host.dock;
    final english = ChromeStringsPresets.english.composer;
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;

    await tester.tap(find.bySemanticsLabel(english.showPanelAction));
    await tester.pump();
    expect(dock.calls, ['toggle']);
    expect(find.bySemanticsLabel(english.showKeyboardAction), findsOneWidget);

    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 300 * tester.view.devicePixelRatio,
    );
    dock
      ..place = 300
      ..pad.value = 0;
    dock.show(panel: false);
    await tester.pumpAndSettle();
    final place = find.byKey(const ValueKey('fake-dock-place'));
    expect(tester.getRect(place).bottom, closeTo(screen.height, 0.5));
    final island = find.byKey(const ValueKey('attach-caption'));
    expect(
      tester.getRect(island).bottom,
      closeTo(tester.getRect(place).top, 0.5),
    );

    dock
      ..place = 0
      ..pad.value = 34;
    tester.view.resetViewInsets();
    dock.show(panel: false);
    await tester.pumpAndSettle();
    expect(
      tester.getRect(island).bottom,
      closeTo(screen.height, 0.5),
      reason: 'the pad inside the island view',
    );
    final view = tester.widget<ComposerView>(island);
    expect(view.safeAreaBottom, 34);
  });

  testWidgets("Send stands on the island's baseline in every state of the "
      'dock: keyboard down (the safe area padded), keyboard up, panel up', (
    tester,
  ) async {
    final host = DockHost();
    final (rig, scope) = await open(tester, host: host, safeBottom: 34);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final dock = host.dock;
    final glass = find.descendant(
      of: find.byKey(const ValueKey('attach-caption')),
      matching: find.byType(GlassSurface),
    );
    final send = find.byKey(const ValueKey('attach-send'));
    Future<void> state(
      String name, {
      required double place,
      required double pad,
    }) async {
      dock
        ..place = place
        ..pad.value = pad;
      dock.show(panel: dock.up);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(send).bottom,
        closeTo(tester.getRect(glass.first).bottom - 3, 0.5),
        reason: name,
      );
    }

    await state('keyboard down', place: 0, pad: 34);
    await state('keyboard up', place: 300, pad: 0);
    dock.show(panel: true);
    await state('panel up', place: 300, pad: 0);
  });

  testWidgets("the caption's taps go to the dock; with no panel up a field "
      'that lost its focus takes it back and asks for its keyboard', (
    tester,
  ) async {
    final host = DockHost();
    final (rig, scope) = await open(tester, host: host);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final caption = scope.panel.caption;
    expect(caption.focusNode.hasFocus, isFalse);
    scope.panel.captionTapped();
    await tester.pump();
    expect(caption.focusNode.hasFocus, isTrue);
    expect(host.dock.calls, ['tap']);

    host.dock.show(panel: true);
    caption.focusNode.unfocus();
    await tester.pump();
    scope.panel.captionTapped();
    expect(host.dock.calls, ['tap', 'tap']);
  });

  testWidgets('back goes to the dock first (its panel closes), then the '
      'sheet; the dock is disposed with the sheet', (tester) async {
    final host = DockHost();
    final (rig, scope) = await open(tester, host: host);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final dock = host.dock..takesBack = true;
    dock.show(panel: true);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(dock.calls, ['back']);
    expect(dock.panelUp, isFalse);
    expect(find.byKey(const ValueKey('attach-caption')), findsOneWidget);
  });

  testWidgets("a pick the panel types takes the caption's handle down", (
    tester,
  ) async {
    final host = DockHost();
    final (rig, scope) = await open(tester, host: host);
    rig.selection.toggle(AttachItems.photo('p'));
    await tester.pumpAndSettle();
    final caption = scope.panel.caption;
    var hides = 0;
    void count() => hides++;
    caption.selectionUiHides.addListener(count);
    addTearDown(() => caption.selectionUiHides.removeListener(count));
    host.dock.show(panel: true);
    caption.insertText('x');
    await tester.pump();
    expect(hides, 1);
    host.dock.show(panel: false);
    caption.insertText('y');
    await tester.pump();
    expect(hides, 1);
  });
}
