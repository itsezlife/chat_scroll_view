/// The media editor speaks the app's language: every label it has is given.
///
/// **Seam:** the labels the editor's package declares, read from its source
/// so that a label it gains fails here, against those of [AppEditorSkin].
library;

import 'dart:convert';
import 'dart:io';

import 'package:chat_scroll_view_example/src/feature/media_editor/widget/app_editor_skin.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeInk;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';

import '../../../support/test_l10n.dart';

void main() {
  final look = AppEditorSkin.lookFor(
    const EditEnvironment(
      platform: EditPlatform.macOS,
      width: EditWidthClass.wide,
      input: EditInputClass.pointer,
    ),
    TestL10n.ru,
  );

  // The one-word labels that read the same in both languages.
  const same = {'photoHd', 'photoSd'};

  final root = switch (jsonDecode(
    File('../.dart_tool/package_config.json').readAsStringSync(),
  )) {
    {'packages': final List<Object?> packages} => Uri.parse(
      packages
          .cast<Map<String, Object?>>()
          .firstWhere((package) => package['name'] == 'mpx_editor')['rootUri']!
          .toString(),
    ).toFilePath(),
    _ => throw const FormatException('No package config'),
  };
  final russian =
      jsonDecode(File('lib/src/common/l10n/app_ru.arb').readAsStringSync())
          as Map<String, Object?>;
  final ours = File(
    'lib/src/feature/media_editor/widget/app_editor_skin.dart',
  ).readAsStringSync();

  for (final (type, path) in const [
    ('EditorLabels', 'lib/src/skin/editor_labels.dart'),
    ('ColorLabels', 'lib/src/color/color_labels.dart'),
    ('EditorDrawLabels', 'lib/src/skin/draw/draw_look.dart'),
  ]) {
    test('every one of $type is in Russian', () {
      final theirs = File('$root/$path').readAsStringSync();
      final declared = RegExp(
        'const $type\\(\\{(.*?)\\n  \\}\\)',
        dotAll: true,
      ).firstMatch(theirs)!.group(1)!;
      final given = RegExp(
        '=> $type\\((.*?)\\n  \\);',
        dotAll: true,
      ).firstMatch(ours)!.group(1)!;
      final names = {
        for (final match in RegExp(r'this\.(\w+) =').allMatches(declared))
          match.group(1)!,
      };
      final values = {
        for (final match in RegExp(
          r'^    (\w+): l10n\.(\w+),',
          multiLine: true,
        ).allMatches(given))
          match.group(1)!: russian[match.group(2)!]! as String,
      };

      expect(names, isNotEmpty);
      expect(
        names.difference({...values.keys, 'typefaces', 'describeVideo'}),
        isEmpty,
      );
      for (final MapEntry(:key, :value) in values.entries) {
        if (same.contains(key)) continue;
        expect(value, matches(RegExp('[а-яё]')), reason: key);
      }
    });
  }

  test('what a video goes out as is in Russian', () {
    final output = VideoOutput.of(
      const SourceVideo(
        dimensions: MediaDimensions(1280, 720),
        duration: Duration(seconds: 8),
        codec: SourceCodec.h264,
      ),
      sourceBytes: 2411724,
    );
    expect(look.labels.describeVideo(output), '1280x720, 0:08, ~2,3 МБ');
  });

  testWidgets("the editor's buttons press as the chat's do", (tester) async {
    var taps = 0;
    var holds = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: EditorPressScope(
          tokens: look.press,
          child: Row(
            children: [
              EditorPress(
                label: 'Знак',
                onPressed: () => taps++,
                onHeld: () => holds++,
                child: const SizedBox.square(dimension: 48),
              ),
              EditorButton(
                label: 'Отмена',
                tokens: look.tokens,
                onPressed: () => taps++,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(InkResponse), findsNothing);
    final inks = tester.widgetList<ChromeInk>(find.byType(ChromeInk)).toList();
    expect([for (final ink in inks) ink.circleRadius], [24.0, null]);
    expect(inks.last.borderRadius, BorderRadius.circular(6));
    await tester.tap(find.byType(ChromeInk).first);
    await tester.tap(find.text('Отмена'));
    expect((taps, holds), (2, 0));
    await tester.longPress(find.byType(ChromeInk).first);
    await tester.pumpAndSettle();
    expect((taps, holds), (2, 1));
  });

  testWidgets('the plate of a row under the pointer is behind its words', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    const plate = Color(0xFFFF0000);
    const words = Color(0xFF0000FF);
    const picture = Key('picture');
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: picture,
            child: EditorPressScope(
              tokens: look.press.copyWith(hoverFill: plate),
              child: EditorPress(
                label: 'Квадрат',
                shape: const EditorPressShape.row(),
                onPressed: () {},
                child: const SizedBox(
                  width: 60,
                  height: 20,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: ColoredBox(color: words),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(find.byKey(picture)));
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(picture),
    );
    final pixels = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData();
      image.dispose();
      return bytes!;
    });
    Color at(int x) => Color.fromARGB(
      255,
      pixels!.getUint8((10 * 60 + x) * 4),
      pixels.getUint8((10 * 60 + x) * 4 + 1),
      pixels.getUint8((10 * 60 + x) * 4 + 2),
    );
    debugDefaultTargetPlatformOverride = null;
    expect((at(5), at(30)), (plate, words));
  });

  test("each platform's own form, in the app's words", () {
    const forms = {
      EditPlatform.android: null,
      EditPlatform.iOS: null,
      EditPlatform.web: null,
      EditPlatform.macOS: EditorForm.window,
      EditPlatform.desktop: EditorForm.window,
    };
    expect(forms.keys, unorderedEquals(EditPlatform.values));
    for (final MapEntry(key: platform, value: form) in forms.entries) {
      for (final width in EditWidthClass.values) {
        for (final input in EditInputClass.values) {
          final environment = EditEnvironment(
            platform: platform,
            width: width,
            input: input,
          );
          final look = AppEditorSkin.lookFor(environment, TestL10n.ru);
          expect(look.form, form, reason: '$environment');
          expect(look.tokens, EditorLook.forEnvironment(environment).tokens);
          expect(look.labels.done, 'Готово');
          expect(look.draw.labels.typefaces.keys, isNotEmpty);
          expect(look.draw.labels.back, isNot(const EditorDrawLabels().back));
        }
      }
    }
  });

  test('every typeface is named', () {
    final names = look.draw.labels.typefaces;
    expect(names.keys, const EditorDrawLabels().typefaces.keys);
    expect(names.values, everyElement(matches(RegExp('[а-яё]'))));
  });

  test('what a video goes as is told in Russian units', () {
    final output = VideoOutput.of(
      const SourceVideo(
        dimensions: MediaDimensions(1280, 720),
        duration: Duration(seconds: 8),
        codec: SourceCodec.h264,
        videoBitrate: 8000000,
        frameRate: 30,
      ),
    );
    expect(
      look.labels.describeVideo(output),
      matches(RegExp(r'^\d+x\d+, 0:08, ~[\d,]+ МБ$')),
    );
  });
}
