/// The sound picker of each preset: its geometry, what a host replaces, and
/// its picture.
library;

import 'package:chat_ui/src/sound_picker/skin/sound_picker_colors.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_mark.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_sections.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_slots.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_specs.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_style.dart';
import 'package:chat_ui/src/sound_picker/skin/sound_picker_surface.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import 'sound_picker_skin_rig.dart';

const _sizes = {
  SoundPlatform.android: Size(384, 832),
  SoundPlatform.ios: Size(390, 844),
  SoundPlatform.desktop: Size(800, 700),
  SoundPlatform.web: Size(800, 700),
};

void main() {
  useGoldenBaselines('test/sound_picker/skin/sound_picker_looks_test.dart');

  Future<SoundPickerSkinRig> pump(
    WidgetTester tester,
    SoundPlatform platform, {
    SoundPickerStyle? style,
    SoundPickerSlots slots = const SoundPickerSlots(),
    TextDirection direction = TextDirection.ltr,
    ChromePalette palette = const ChromePalette.light(),
  }) async {
    final rig = SoundPickerSkinRig(
      tester,
      platform: platform,
      style: style,
      sounds: const NoticeSounds(
        group: NoticeSound.tone(NoticeToneId('knock')),
      ),
    );
    await rig.pump(
      size: _sizes[platform]!,
      slots: slots,
      direction: direction,
      palette: palette,
    );
    return rig;
  }

  group('geometry', () {
    // The row's place, height, and where its mark's middle and words are from
    // its start.
    for (final (platform, left, width, height, mark, words) in const [
      (SoundPlatform.android, 12.0, 360.0, 50.0, 31.0, 61.0),
      (SoundPlatform.ios, 16.0, 358.0, 52.0, 31.0, 62.0),
      (SoundPlatform.desktop, 218.0, 364.0, 38.0, 35.0, 56.0),
    ]) {
      testWidgets('of a row, ${platform.name}', (tester) async {
        final rig = await pump(tester, platform);
        final row = tester.getRect(rig.row('Knock'));
        expect(row.left, left);
        expect(row.width, width);
        expect(row.height, closeTo(height, 1));
        expect(
          tester
                  .getCenter(
                    find.descendant(
                      of: rig.row('Knock'),
                      matching: find.byType(SoundPickerMark),
                    ),
                  )
                  .dx -
              row.left,
          mark,
        );
        expect(rig.rectOf('Knock').left - row.left, words);
      });
    }

    testWidgets('mirrors where it is read from right to left', (tester) async {
      final rig = await pump(
        tester,
        SoundPlatform.android,
        direction: TextDirection.rtl,
      );
      final row = tester.getRect(rig.row('Knock'));
      expect(row.right - rig.rectOf('Knock').right, 61);
      expect(
        row.right - tester.getCenter(find.byType(SoundPickerMark).first).dx,
        31,
      );
    });

    testWidgets('grows with the words', (tester) async {
      final rig = SoundPickerSkinRig(tester, platform: SoundPlatform.android);
      tester.platformDispatcher.textScaleFactorTestValue = 3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await rig.pump();
      expect(tester.getRect(rig.row('Knock')).height, greaterThan(50));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a tone that is added fades in, those there from the start do '
      'not', (tester) async {
    final rig = await pump(tester, SoundPlatform.ios);
    double opacityOf(String title) => tester
        .widgetList<FadeTransition>(
          find.ancestor(
            of: find.text(title),
            matching: find.byType(FadeTransition),
          ),
        )
        .map((fade) => fade.opacity.value)
        .fold(1, (least, value) => value < least ? value : least);
    expect(opacityOf('Knock'), 1);

    await rig.picker.add(
      ToneCandidate(
        file: Uri.file('/picked/gong.mp3'),
        name: 'gong.mp3',
        bytes: 1000,
        length: const Duration(seconds: 1),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacityOf('gong.mp3'), inExclusiveRange(0, 1));
    expect(opacityOf('Knock'), 1);
    await tester.pumpAndSettle();
    expect(opacityOf('gong.mp3'), 1);
  });

  group('a host', () {
    testWidgets('replaces what stands where, the colours and the sizes', (
      tester,
    ) async {
      final style = SoundPickerStyle.android.copyWith(
        sections: const [
          SoundPickerSectionSpec([
            SoundPickerRowKind.system,
            SoundPickerRowKind.none,
          ], title: SoundPickerTitleKind.app),
        ],
        colors: _own,
        row: const SoundPickerRowSpec(minHeight: 70, textStart: 80),
        mark: const SoundPickerMarkSpec.check(),
      );
      final rig = await pump(tester, SoundPlatform.android, style: style);
      expect(find.text('Knock'), findsNothing);
      expect(rig.rectOf('Chime').top, lessThan(rig.rectOf('No sound').top));
      expect(tester.getRect(rig.row('Chime')).height, 70);
      expect(
        tester.widget<Text>(find.text('Alert tones')).style!.color,
        const Color(0xFF00FF00),
      );
    });

    testWidgets('draws any part itself, over the stock one or not', (
      tester,
    ) async {
      Widget part(String name) =>
          Builder(builder: (context) => Text(name, key: ValueKey(name)));
      final rig = await pump(
        tester,
        SoundPlatform.desktop,
        slots: SoundPickerSlots(
          header: (context, view, stock) => part('header'),
          title: (context, view, section, stock) =>
              part('title ${section.spec.title!.name}'),
          note: (context, view, section, stock) => part('note'),
          mark: (context, view, row, stock) => part(
            view.state.isChosen((row as SoundPickerRow$Choice).sound)
                ? 'on'
                : 'off',
          ),
          row: (context, view, row, stock) => switch (row) {
            SoundPickerRow$Upload() => GestureDetector(
              onTap: view.actions.upload,
              child: part('add'),
            ),
            _ => stock,
          },
          footer: (context, view, stock) => GestureDetector(
            onTap: () => view.leave(isSaved: true),
            child: part('footer'),
          ),
        ),
      );
      for (final name in [
        'header',
        'title choose',
        'title volume',
        'note',
        'on',
        'add',
        'footer',
      ]) {
        expect(find.byKey(ValueKey(name)), findsOneWidget, reason: name);
      }
      await tester.tap(find.text('add'));
      expect(rig.picks, hasLength(1));
      await tester.tap(find.text('footer'));
      expect(rig.leaves, 1);
    });

    test('has a preset for every platform, and every part in a copy', () {
      for (final platform in SoundPlatform.values) {
        final style = SoundPickerStyle.of(platform);
        expect(style.copyWith(), style);
        expect(
          style.copyWith(delete: SoundPickerDelete.none, footer: () => null),
          isA<SoundPickerStyle>()
              .having((s) => s.delete, 'delete', SoundPickerDelete.none)
              .having((s) => s.footer, 'footer', isNull),
        );
      }
      expect(SoundPickerStyle.of(SoundPlatform.ios), SoundPickerStyle.ios);
    });
  });

  group('the look', () {
    for (final platform in SoundPlatform.values) {
      for (final palette in const [
        ChromePalette.light(),
        ChromePalette.dark(),
      ]) {
        testWidgets('of ${platform.name}, ${palette.brightness.name}', (
          tester,
        ) async {
          await pump(tester, platform, palette: palette);
          final surface = find.byType(SoundPickerSurface);
          expectChromeText(tester, within: surface);
          await expectLater(
            surface,
            matchesGoldenFile(
              'goldens/sound_picker_${platform.name}_'
              '${palette.brightness.name}.png',
            ),
          );
        });
      }
    }
  });
}

SoundPickerColors _own(ChromePalette palette) => SoundPickerColors.plain(
  palette,
).copyWith(sectionTitle: const Color(0xFF00FF00));
