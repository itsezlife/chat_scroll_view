/// The send box of the desktop: what lands in it, its footer, rows, titles,
/// keys and motion.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' as content;
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show PreparedKind, PreparedMedia;
import 'package:mpx_core/testing.dart' show FakeFetcher;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import 'confirm_box_driver.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

base class _Policy extends AttachSheetPolicy$Desktop {
  const _Policy(this.confirmBox);

  @override
  final ConfirmBoxStyle confirmBox;
}

final class _Host extends AttachSheetHost {
  _Host({this.popup});

  final FakeRichClipboard clipboard = FakeRichClipboard();
  final List<AttachInteraction> interactions = [];
  final _Popup? popup;
  List<IntakeFile> pasted = [];

  @override
  content.RichClipboard get captionClipboard => clipboard;

  @override
  Future<List<IntakeFile>> filesOfPasted(
    List<content.PastedMedia> media,
  ) async => pasted;

  @override
  AttachCaptionPopup? createCaptionPopup(ComposerController caption) => popup;

  @override
  void interaction(AttachInteraction interaction) =>
      interactions.add(interaction);
}

// A dialog that stays up until the test answers it.
final class _SlowIntake implements FileIntake {
  final List<Completer<List<IntakeFile>>> picks = [];

  @override
  Future<List<IntakeFile>> pickFiles({
    IntakeFilter filter = IntakeFilter.allFiles,
    bool multiple = true,
  }) => (picks..add(Completer())).last.future;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _Popup implements AttachCaptionPopup {
  @override
  final ValueNotifier<bool> isOpen = ValueNotifier(false);
  bool isDisposed = false;

  @override
  void toggle() => isOpen.value = !isOpen.value;

  @override
  bool close() {
    final was = isOpen.value;
    isOpen.value = false;
    return was;
  }

  @override
  Widget wrapButton(BuildContext context, Widget button) => button;

  @override
  Widget wrapPage(BuildContext context, Widget page) => page;

  @override
  void dispose() => isDisposed = true;
}

void main() {
  final strings = ChromeStringsPresets.english.attach;
  const photo = ConfirmBoxRig.photo;
  const video = ConfirmBoxRig.video;
  const doc = ConfirmBoxRig.doc;

  group('dropped on the open box', () {
    testWidgets('files land in it, by the cards over the box', (tester) async {
      final source = FakeDropSource();
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [photo('a.jpg')],
        dropSource: source,
      );
      final card = tester.getRect(_key('confirm-box'));
      source
        ..add(
          DropEnter(const DropOffer(types: ['Files']), position: card.center),
        )
        ..add(DropOver(position: card.center));
      await tester.pumpAndSettle();
      expectChromeText(tester);
      source.drop([photo('b.jpg'), doc('c.pdf')], at: card.center);
      await tester.pumpAndSettle();
      expect(rig.box.selection.length, 3);
      expect(rig.outcome, isNull);
    });

    testWidgets('a refusal is told, and nothing is added', (tester) async {
      final source = FakeDropSource();
      final told = <DropRefusal>[];
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [photo('a.jpg')],
        dropSource: source,
        onDropRefused: told.add,
      );
      source.drop(
        const [],
        refusals: [DropRefusal.emptyFolder],
        at: tester.getCenter(_key('confirm-box')),
      );
      await tester.pumpAndSettle();
      expect(told, [DropRefusal.emptyFolder]);
      expect(rig.box.selection.length, 1);
    });

    // The send is what was in the box at the press, and an item may take long
    // to prepare.
    testWidgets('while it prepares a send no cards come, and what arrives is '
        'refused aloud', (tester) async {
      final source = FakeDropSource();
      final told = <DropRefusal>[];
      final prepared = Completer<PreparedMedia>();
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [photo('a.jpg')],
        dropSource: source,
        onDropRefused: told.add,
        preparation: AttachPreparation(prepare: (_, _) => prepared.future),
      );
      final at = tester.getCenter(_key('confirm-box'));
      Future<void> hover() async {
        source
          ..add(DropEnter(const DropOffer(types: ['Files']), position: at))
          ..add(DropOver(position: at));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      await hover();
      expect(find.byType(DropZoneCard), findsWidgets);
      // Let go before the press, and read after it: a promised file.
      await tester.tap(_key('attach-send'), warnIfMissed: false);
      await tester.pump();
      expect(_key('confirm-box-preparing'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DropZoneCard), findsNothing);
      rig.box.addFiles([photo('promised.jpg'), photo('other.jpg')]);
      expect(told, [DropRefusal.notHere]);
      source.drop([photo('b.jpg')], at: at);
      await tester.pump();
      expect(told, [DropRefusal.notHere, DropRefusal.notHere]);
      expect(rig.box.selection.length, 1);

      prepared.complete(
        const PreparedMedia(
          kind: PreparedKind.photo,
          path: '/out/a.jpg',
          isOriginal: false,
          byteSize: 100,
        ),
      );
      await tester.pumpAndSettle();
      final outcome = rig.outcome;
      expect(outcome, isA<AttachOutcome$Send>());
    });
  });

  testWidgets('media pasted into the caption goes into the box', (
    tester,
  ) async {
    final host = _Host()..pasted = [photo('b.png')];
    host.clipboard.putMedia([
      content.PastedMedia.bytes(Uint8List(4), mimeType: 'image/png'),
    ]);
    final rig = await ConfirmBoxRig.open(
      tester,
      files: [photo('a.jpg')],
      host: host,
    );
    await rig.box.panel.caption.paste();
    await tester.pumpAndSettle();
    expect(rig.box.selection.items.map((i) => i.facts.name), [
      'a.jpg',
      'b.png',
    ]);
    expect(rig.box.panel.caption.text.text, isEmpty);
  });

  testWidgets("the caption's caret and selection have the box's accent, "
      "whatever the app's theme is", (tester) async {
    await ConfirmBoxRig.open(tester, files: [photo('a.jpg')]);
    final caption = tester.element(_key('attach-caption'));
    final accent = ChromeThemeScope.paletteOf(caption).accent;
    final selection = DefaultSelectionStyle.of(caption);
    expect(selection.cursorColor, accent);
    expect(selection.selectionColor?.withAlpha(0xFF), accent);
  });

  testWidgets('the title says what is in the box', (tester) async {
    final rig = await ConfirmBoxRig.open(tester, files: [photo('a.jpg')]);
    for (final (files, title) in [
      (<IntakeFile>[], strings.sendPhoto),
      ([photo('b.jpg')], strings.photosSelected(2)),
      ([video('c.mp4')], strings.filesSelected(3)),
      ([doc('d.pdf')], strings.filesSelected(4)),
    ]) {
      rig.box.addFiles(files);
      await tester.pumpAndSettle();
      expect(rig.title, title);
    }
  });

  group('the footer', () {
    testWidgets('has a line field with Add, Cancel and Send, no island', (
      tester,
    ) async {
      await ConfirmBoxRig.open(tester, files: [photo('a.jpg')]);
      expect(find.byType(AttachCaptionBar), findsNothing);
      final box = tester.getRect(_key('confirm-box'));
      final add = tester.getRect(_key('confirm-box-add'));
      final cancel = tester.getRect(_key('confirm-box-cancel'));
      final send = tester.getRect(_key('attach-send'));
      expect(add.left, lessThan(cancel.left));
      expect(cancel.right, lessThan(send.left));
      expect(send.height, 34);
      expect(box.bottom - send.bottom, 10);
      // Nothing is cut, and the two sides end alike.
      expect(box.right - send.right, moreOrLessEquals(10));
      expect(add.left - box.left, moreOrLessEquals(10));
      expect(add.width, greaterThan(40));
      expectChromeText(tester);
    });

    testWidgets('a host takes the island', (tester) async {
      await ConfirmBoxRig.open(
        tester,
        files: [photo('a.jpg')],
        policy: _Policy(
          ConfirmBoxStyle.$Desktop.copyWith(footer: ConfirmBoxFooter.island),
        ),
      );
      expect(find.byType(AttachCaptionBar), findsOneWidget);
      expect(_key('confirm-box-add'), findsNothing);
    });

    testWidgets('a burst on Add opens one dialog; on Send, one send', (
      tester,
    ) async {
      final intake = _SlowIntake();
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [photo('a.jpg')],
        intake: intake,
      );
      for (var i = 0; i < 5; i++) {
        await tester.tap(_key('confirm-box-add'));
      }
      expect(intake.picks, hasLength(1));
      intake.picks.single.complete([photo('b.jpg')]);
      await tester.pumpAndSettle();
      expect(rig.box.selection.length, 2);
      for (var i = 0; i < 5; i++) {
        await tester.tap(_key('attach-send'), warnIfMissed: false);
      }
      await tester.pumpAndSettle();
      expect(rig.outcome, isA<AttachOutcome$Send>());
      expect(_key('open'), findsOneWidget);
    });

    testWidgets('a caption over the limit shows how far, and is not sent', (
      tester,
    ) async {
      final host = _Host();
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [photo('a.jpg')],
        host: host,
        limits: const AttachLimits(captionLength: 5),
        caption: const content.RichText.plain('12345'),
      );
      expect(_key('confirm-box-over'), findsNothing);
      rig.box.panel.caption.insertText('678');
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(_key('confirm-box-over')).data, '−3');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(rig.outcome, isNull);
      expect(host.interactions, isNotEmpty);
    });

    testWidgets('the options button and a right click on Send open the send '
        'menu; the caption has the keys again after it', (tester) async {
      final rig = await ConfirmBoxRig.open(tester, files: [photo('a.jpg')]);
      final caption = rig.box.panel.caption.focusNode;
      expect(caption.hasFocus, isTrue);
      for (final button in ['confirm-box-more', 'attach-send']) {
        await tester.tap(
          _key(button),
          buttons: button == 'attach-send' ? kSecondaryButton : 1,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        expect(find.text(strings.sendSilently), findsOneWidget);
        expectChromeText(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text(strings.sendSilently), findsNothing);
        expect(rig.outcome, isNull);
        expect(caption.hasFocus, isTrue);
      }
    });

    testWidgets(
      "the emoji button is the host's panel; Escape closes it first",
      (tester) async {
        final popup = _Popup();
        final rig = await ConfirmBoxRig.open(
          tester,
          files: [photo('a.jpg')],
          host: _Host(popup: popup),
        );
        await tester.tap(_key('confirm-box-emoji'));
        await tester.pump();
        expect(popup.isOpen.value, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect((popup.isOpen.value, rig.outcome), (false, null));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(rig.outcome, isA<AttachOutcome$Cancelled>());
        rig.box.dispose();
        expect(popup.isDisposed, isTrue);
      },
    );

    testWidgets('without a panel there is no emoji button', (tester) async {
      await ConfirmBoxRig.open(tester, files: [photo('a.jpg')]);
      expect(_key('confirm-box-emoji'), findsNothing);
    });
  });

  testWidgets('a click in the window leaves the caption the keys', (
    tester,
  ) async {
    final rig = await ConfirmBoxRig.open(tester, files: [photo('a.jpg')]);
    for (final at in [
      tester.getCenter(_key('confirm-box-as-documents')),
      tester.getCenter(_key('confirm-box-title')),
      const Offset(5, 5),
    ]) {
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(rig.box.panel.caption.focusNode.hasFocus, isTrue);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(rig.outcome, isA<AttachOutcome$Send>());
  });

  group('a photo on its own', () {
    for (final (pixels, shown) in const [
      (Size(1600, 800), Size(308, 154)),
      (Size(800, 1600), Size(122.5, 245)),
      // A small decode of a picture says nothing of how large it is.
      (Size(100, 50), Size(308, 154)),
    ]) {
      testWidgets('$pixels keeps its ratio, known once it is read', (
        tester,
      ) async {
        final rig = await ConfirmBoxRig.open(
          tester,
          files: [photo('a.jpg')],
          items: IntakeItems()..route(FakeFetcher()),
          slots: ConfirmBoxSlots(thumbnail: (_, _) => const Placeholder()),
        );
        final item = rig.box.selection.items.single;
        rig.box.pictures.learn(rig.box.pictures.of(item)!.key, pixels);
        await tester.pumpAndSettle();
        expect(tester.getSize(_key('confirm-box-picture-${item.id}')), shown);
        expect(
          tester.getSize(_key('confirm-box-single-${item.id}')).width,
          308,
        );
      });
    }
  });

  // A photo is never enlarged; what moves fills the place.
  for (final (pixels, photo, moving) in const [
    (Size(100, 50), Size(100, 50), Size(308, 154)),
    (Size(200, 200), Size(200, 200), Size(245, 245)),
    (Size(616, 308), Size(308, 154), Size(308, 154)),
    (Size(100, 400), Size(37.5, 150), Size(37.5, 150)),
    (Size(10, 10), Size(20, 20), Size(245, 245)),
  ]) {
    test('a picture of $pixels on its own', () {
      const style = ConfirmBoxSingleStyle.$Desktop;
      Matcher near(Size size) => isA<Size>()
          .having((s) => s.width, 'width', moreOrLessEquals(size.width))
          .having((s) => s.height, 'height', moreOrLessEquals(size.height));
      expect(style.fit(pixels, 308), near(photo));
      expect(style.fit(pixels, 308, fills: true), near(moving));
    });
  }

  group('a file', () {
    testWidgets('shows its size; a click on the name renames it, the ending '
        'kept', (tester) async {
      final rig = await ConfirmBoxRig.open(tester, files: [doc('report.pdf')]);
      final id = rig.box.selection.items.single.id;
      expect(
        find.descendant(
          of: _key('confirm-box-file-$id'),
          matching: find.text('900 B'),
        ),
        findsOneWidget,
      );

      await tester.tap(_key('confirm-box-name-$id'));
      await tester.pumpAndSettle();
      expectChromeText(tester);
      final field = tester.widget<TextField>(_key('confirm-box-name'));
      expect(field.controller!.selection.textInside('report'), 'report');

      await tester.enterText(_key('confirm-box-name'), '   ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_key('confirm-box-name'), findsOneWidget);

      await tester.enterText(_key('confirm-box-name'), ' sum ');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_key('confirm-box-name'), findsNothing);
      expect(rig.box.selection.items.single.facts.name, 'sum.pdf');
      expect(rig.box.panel.caption.focusNode.hasFocus, isTrue);
    });

    test('a name is no longer than the style lets it, ending included', () {
      final box = ConfirmBoxController(
        policy: const AttachSheetPolicy.desktop(),
        selection: AttachSelection(
          policy: const AttachPolicy.desktop(),
          limits: const AttachLimits(),
        ),
        intake: FakeFileIntake(),
      )..addFiles([doc('a.pdf')]);
      addTearDown(box.dispose);
      final id = box.selection.items.single.id;
      expect(box.rename(id, 'x' * 60), isTrue);
      expect(box.rename(id, 'x' * 61), isFalse);
      expect(box.selection.items.single.facts.name, '${'x' * 60}.pdf');
    });

    testWidgets('a photo is told from its menu how long it stays', (
      tester,
    ) async {
      final rig = await ConfirmBoxRig.open(tester, files: [photo('a')]);
      final item = rig.box.selection.items.single;
      Future<void> choose(String words) async {
        await tester.tap(_key('confirm-box-menu-${item.id}'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.setTimer));
        await tester.pumpAndSettle();
        expect(_key('attach-timer-about'), findsOneWidget);
        await tester.tap(find.text(words));
        await tester.pumpAndSettle();
      }

      await choose(strings.timer.once);
      expect(rig.box.selection.items.single.timer, const AttachTimer.once());
      await choose(strings.timer.never);
      expect(rig.box.selection.items.single.timer, isNull);
    });

    testWidgets("a photo is given a time of the user's own", (tester) async {
      final rig = await ConfirmBoxRig.open(tester, files: [photo('a')]);
      final item = rig.box.selection.items.single;
      Future<void> choose(String words) async {
        await tester.tap(_key('confirm-box-menu-${item.id}'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.setTimer));
        await tester.pumpAndSettle();
        await tester.tap(find.text(words));
        await tester.pumpAndSettle();
      }

      Duration? time() => rig.box.selection.items.single.timer?.after;
      final wheel = _key('attach-timer-wheel');
      await choose(strings.timer.custom);
      expect(wheel, findsOneWidget);
      expectChromeText(tester);
      await tester.tap(find.text(strings.cancelAction).last);
      await tester.pumpAndSettle();
      expect(time(), isNull);

      await choose(strings.timer.custom);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      // A burst answers once.
      await tester.tap(find.text(strings.box.save));
      await tester.tap(find.text(strings.box.save), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(wheel, findsNothing);
      expect(time(), const Duration(seconds: 12));

      // It starts from the one it has, and ends at the last one.
      await choose(strings.timer.customSeconds(12));
      await tester.drag(wheel, const Offset(0, -9000));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.box.save));
      await tester.pumpAndSettle();
      expect(time(), const Duration(seconds: 60));
    });

    testWidgets('has a caption of its own, shown under it and sent with it', (
      tester,
    ) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [doc('a.pdf'), doc('b.pdf')],
      );
      final first = rig.box.selection.items.first;
      await tester.tap(_key('confirm-box-menu-${first.id}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.box.editCaption));
      await tester.pumpAndSettle();
      expectChromeText(tester);
      tester.testTextInput.enterText('first');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(_key('confirm-box-row-caption-${first.id}')).data,
        'first',
      );
      rig.box.panel.caption.insertText('last');
      rig.box.panel.send();
      await tester.pumpAndSettle();
      final request = (rig.outcome! as AttachOutcome$Send).request;
      final plan = planSend(
        request,
        rig.box.selection.policy,
        const AttachLimits(),
      );
      final sent = (plan as SendPlan$Ready).sends.single;
      expect(
        [
          for (var i = 0; i < 2; i++)
            (sent as PlannedSend$Group).captionOf(i)?.plain,
        ],
        ['first', 'last'],
      );
    });

    testWidgets('a long name loses its middle, not its ending', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [doc('${'long ' * 20}name.pdf')],
      );
      final id = rig.box.selection.items.single.id;
      final shown = tester.widget<Text>(
        find.descendant(
          of: _key('confirm-box-file-$id'),
          matching: find.textContaining('…'),
        ),
      );
      expect(shown.data, endsWith('.pdf'));
    });
  });

  group('the menu of an item', () {
    testWidgets('a right click opens it; the spoiler has a tick; a host adds '
        'its own', (tester) async {
      final rig = await ConfirmBoxRig.open(
        tester,
        files: [photo('a.jpg')],
        // Without the particles of a hidden picture, which never settle.
        wrap: (app) =>
            ChromeMotionScope(speed: ChromeMotionSpeed.instant, child: app),
        slots: ConfirmBoxSlots(
          header: (_) => const SizedBox(key: ValueKey('reply'), height: 20),
          itemEntries: (context, item) => [
            AttachMenuEntry(
              id: 'mine',
              label: 'Mine',
              onSelected: (_) async {},
            ),
          ],
        ),
      );
      expect(_key('reply'), findsOneWidget);
      final item = rig.box.selection.items.single;
      Future<void> open() async {
        await tester.tap(
          _key('confirm-box-single-${item.id}'),
          buttons: kSecondaryButton,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
      }

      await open();
      expect(find.text('Mine'), findsOneWidget);
      expect(find.text(strings.box.renameFile), findsNothing);
      await tester.tap(find.text(strings.enableSpoiler));
      await tester.pumpAndSettle();
      expect(rig.box.selection.items.single.spoiler, isTrue);
      await open();
      expect(find.text(strings.enableSpoiler), findsOneWidget);
    });
  });

  testWidgets('a click beside the box leaves it open; on the web it closes', (
    tester,
  ) async {
    for (final (policy, isOpen) in const [
      (AttachSheetPolicy.desktop(), true),
      (AttachSheetPolicy.web(), false),
    ]) {
      final rig = await ConfirmBoxRig.open(
        tester,
        policy: policy,
        files: [photo('a.jpg')],
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(rig.outcome == null, isOpen);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('many files scroll between two lines, in a low window', (
    tester,
  ) async {
    await ConfirmBoxRig.open(
      tester,
      window: const Size(380, 420),
      files: [for (var i = 0; i < 12; i++) doc('$i.pdf')],
    );
    double line(String edge) =>
        tester.widget<AnimatedOpacity>(_key('confirm-box-edge-$edge')).opacity;
    final box = tester.getRect(_key('confirm-box'));
    expect((box.top, box.bottom), (10, 410));
    expect(box.width, 364);
    expect((line('top'), line('bottom')), (0, 1));
    await tester.drag(_key('confirm-box-list'), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect((line('top'), line('bottom')), (1, 0));
  });

  testWidgets('with reduced motion it is there at once', (tester) async {
    final rig = await ConfirmBoxRig.open(
      tester,
      files: [photo('a.jpg')],
      wrap: (app) =>
          ChromeMotionScope(speed: ChromeMotionSpeed.instant, child: app),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.pump();
    expect(_key('confirm-box'), findsNothing);
    expect(rig.outcome, isA<AttachOutcome$Cancelled>());
  });

  testWidgets('the edit hint goes for good after so many opens', (
    tester,
  ) async {
    final store = FakeKeyValueStore();
    final times = ConfirmBoxStyle.$Desktop.hint!.times;
    for (var i = 0; i < times; i++) {
      final hint = ConfirmBoxEditHint(store, times: times);
      await tester.pump();
      expect(hint.isShown.value, isTrue);
      hint
        ..editorOpened()
        ..editorOpened()
        ..dispose();
      await tester.pump();
    }
    final hint = ConfirmBoxEditHint(store, times: times);
    await tester.pump();
    expect(hint.isShown.value, isFalse);
    hint.dispose();
  });

  testWidgets('the web keeps its island, its size and its menu', (
    tester,
  ) async {
    await ConfirmBoxRig.open(
      tester,
      policy: const AttachSheetPolicy.web(),
      files: [photo('a.jpg')],
    );
    expect(find.byType(AttachCaptionBar), findsOneWidget);
    expect(tester.getSize(_key('confirm-box')).width, 420);
    expect(_key('confirm-box-as-documents'), findsNothing);
    expect(_key('confirm-box-more'), findsOneWidget);
    expect(_key('confirm-box-menu-file:/p/a.jpg'), findsNothing);
  });
}
