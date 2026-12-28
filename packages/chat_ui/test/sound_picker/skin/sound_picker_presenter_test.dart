/// A sound picker opened over an app.
library;

import 'package:chat_ui/src/sound_picker/skin/sound_picker_presenter.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_surface.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_words.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_controller.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chat_ui/src/sound_picker/sound_picker_scope.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import 'sound_picker_skin_rig.dart';

const _platforms = [
  (SoundPlatform.android, Size(384, 832)),
  (SoundPlatform.ios, Size(390, 844)),
  (SoundPlatform.desktop, Size(900, 700)),
  (SoundPlatform.web, Size(900, 700)),
  (SoundPlatform.web, Size(390, 700)),
];

final class _Notice extends StatelessWidget {
  const _Notice(this.words);
  final String words;
  @override
  Widget build(BuildContext context) =>
      Text(words, style: ChromeTypography.of(context));
}

/// The feedback host an app lays over each of its surfaces.
final class _Feedback extends StatefulWidget {
  const _Feedback({required this.child});
  final Widget child;

  static _FeedbackState of(BuildContext context) =>
      context.findAncestorStateOfType<_FeedbackState>()!;

  @override
  State<_Feedback> createState() => _FeedbackState();
}

class _FeedbackState extends State<_Feedback> {
  String? _words;
  void show(String words) => setState(() => _words = words);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (_words case final words?)
        Align(alignment: Alignment.bottomCenter, child: _Notice(words)),
    ],
  );
}

final class _Opener {
  _Opener(this.rig) {
    presenter = SoundPickerPresenter(
      style: rig.style,
      pickFile: () async => picked,
      onNotice: (context, notice, words) => _Feedback.of(context).show(words),
    );
  }

  final SoundPickerSkinRig rig;
  late final SoundPickerPresenter presenter;
  ToneCandidate? picked;
  final FocusNode field = FocusNode();
  final List<SoundPickerController> made = [];

  Future<void> pump(Size size) async {
    addTearDown(field.dispose);
    await rig.pumpApp(
      Scaffold(
        body: Column(
          children: [
            const SizedBox(height: 40),
            TextField(focusNode: field),
            Builder(
              builder: (context) => TextButton(
                onPressed: () => presenter.open(
                  context,
                  create: () {
                    final picker = SoundPickerController(
                      scope: const SoundPickerScope.kind(ChatKind.group),
                      policy: rig.policy,
                      catalog: rig.catalog,
                      sounds: () => rig.sounds,
                      onSave: rig.saved.add,
                      onPreview: rig.previews.add,
                      clock: () => rig.now,
                    );
                    addTearDown(picker.dispose);
                    made.add(picker);
                    return picker;
                  },
                ),
                child: const Text('open'),
              ),
            ),
          ],
        ),
      ),
      size: size,
      above: (context, app) => ChromeSurfaceLayer(
        builder: (context, surface, child) => _Feedback(child: child),
        child: app!,
      ),
    );
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }
}

void main() {
  for (final (platform, size) in _platforms) {
    final name = '${platform.name}, ${size.width.round()} wide';

    testWidgets('$name: the picker opens once, in the chrome text', (
      tester,
    ) async {
      final opener = _Opener(SoundPickerSkinRig(tester, platform: platform));
      await opener.pump(size);
      for (var i = 0; i < 4; i++) {
        await tester.tap(find.text('open'), warnIfMissed: false);
      }
      await tester.pumpAndSettle();
      final surface = find.byType(SoundPickerSurface);
      expect(surface, findsOneWidget);
      expect(opener.made, hasLength(1));
      expect(opener.presenter.isOpen, isTrue);
      expectChromeText(tester, within: surface);
    });

    testWidgets('$name: the keyboard goes down and stays down', (tester) async {
      final opener = _Opener(SoundPickerSkinRig(tester, platform: platform));
      await opener.pump(size);
      opener.field.requestFocus();
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);

      await opener.open(tester);
      expect(find.byType(SoundPickerSurface), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      await navigator.maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(SoundPickerSurface), findsNothing);
      expect(opener.presenter.isOpen, isFalse);
      expect(opener.field.hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('$name: leaving ends the picker, and another opens', (
      tester,
    ) async {
      final opener = _Opener(SoundPickerSkinRig(tester, platform: platform));
      await opener.pump(size);
      await opener.open(tester);
      await tester.tap(find.text('No sound'));
      await tester.pump();
      final leave = switch (platform) {
        SoundPlatform.android => 'Back',
        SoundPlatform.ios || SoundPlatform.desktop => 'Save',
        SoundPlatform.web => 'Close',
      };
      await tester.tap(find.bySemanticsLabel(leave).last);
      await tester.pumpAndSettle();
      expect(find.byType(SoundPickerSurface), findsNothing);
      expect(opener.made.single.isDisposed, isTrue);
      expect(opener.rig.saved, const [NoticeSounds(group: NoticeSound.none())]);

      await opener.open(tester);
      expect(find.byType(SoundPickerSurface), findsOneWidget);
      expect(opener.made, hasLength(2));
    });

    if (platform == SoundPlatform.web) continue;
    testWidgets("$name: a file that is refused is told of on the picker's own "
        'surface', (tester) async {
      final opener = _Opener(SoundPickerSkinRig(tester, platform: platform))
        ..picked = ToneCandidate(
          file: Uri.file('/picked/song.mp3'),
          name: 'song.mp3',
          bytes: 9000000,
          length: const Duration(seconds: 2),
        );
      await opener.pump(size);
      await opener.open(tester);
      await tester.tap(find.text('Upload sound'));
      await tester.pumpAndSettle();
      final notice = find.byType(_Notice);
      expect(notice, findsOneWidget);
      expect(find.textContaining('100 KB'), findsOneWidget);
      // One surface: the picker's route holds both.
      final route = ModalRoute.of(tester.element(notice));
      expect(
        route,
        ModalRoute.of(tester.element(find.byType(SoundPickerSurface))),
      );
      expect(route!.isFirst, isFalse);
    });
  }

  testWidgets('a surface that is on its way out is still drawn', (
    tester,
  ) async {
    final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.android);
    final opener = _Opener(rig);
    await opener.pump(const Size(384, 832));
    await opener.open(tester);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(opener.made.single.isDisposed, isTrue);
    expect(find.byType(SoundPickerSurface), findsOneWidget);
    // The window changes under it.
    tester.view.physicalSize = const Size(500, 832);
    await tester.pump(const Duration(milliseconds: 20));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byType(SoundPickerSurface), findsNothing);
  });

  test('every notice has words of its own, with the limit it names', () {
    final strings = ChromeStringsPresets.english.soundPicker!;
    const rules = ToneRules.ios;
    String of(SoundPickerNotice notice) => SoundPickerWords.of(strings, notice);
    String refused(ToneRefusal reason) =>
        of(SoundPickerNotice.refused(reason, rules));

    expect(refused(ToneRefusal.wrongType), strings.wrongType);
    expect(refused(ToneRefusal.tooLarge), strings.tooLarge(rules.maxBytes));
    expect(refused(ToneRefusal.tooLong), strings.tooLong(rules.maxLength));
    expect(refused(ToneRefusal.tooMany), strings.tooMany(100));
    expect(of(const SoundPickerNotice.addFailed()), strings.addFailed);
    expect(of(const SoundPickerNotice.removeFailed()), strings.removeFailed);
  });
}
