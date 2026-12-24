/// The media editor speaks the app's language: every label it has is given.
///
/// **Seam:** the labels the editor's package declares, read from its source
/// so that a label it gains fails here, against those of [DemoEditorSkin].
library;

import 'dart:convert';
import 'dart:io';

import 'package:chat_scroll_view_example/src/app/demo_editor_skin.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';

void main() {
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
  final ours = File('lib/src/app/demo_editor_skin.dart').readAsStringSync();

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
        '= $type\\((.*?)\\n  \\);',
        dotAll: true,
      ).firstMatch(ours)!.group(1)!;
      final names = {
        for (final match in RegExp(r'this\.(\w+) =').allMatches(declared))
          match.group(1)!,
      };
      final values = {
        for (final match in RegExp(
          r"^    (\w+): '([^']*)',",
          multiLine: true,
        ).allMatches(given))
          match.group(1)!: match.group(2)!,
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
    expect(
      DemoEditorSkin.russian.look.labels.describeVideo(output),
      '1280x720, 0:08, ~2,3 МБ',
    );
  });

  test('every typeface is named', () {
    final names = DemoEditorSkin.russian.look.draw.labels.typefaces;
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
      DemoEditorSkin.russian.look.labels.describeVideo(output),
      matches(RegExp(r'^\d+x\d+, 0:08, ~[\d,]+ МБ$')),
    );
  });
}
