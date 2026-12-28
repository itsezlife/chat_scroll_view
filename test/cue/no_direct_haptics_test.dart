/// Every haptic and system sound of the chat's packages goes through one
/// door: `ChromeCues` where the package sees the chrome, a hook its dependent
/// or the host points at the door where it does not.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The files that may call the platform: the door's default sink, and the
/// default of each hook.
const _defaults = {
  'packages/chrome_foundation/lib/src/cue/chrome_cue_sink.dart',
  'packages/viewport_scroll/lib/src/fast_scrollbar_cue.dart',
  'packages/composer_editable/lib/src/widget/field_cue.dart',
  'lib/src/chat_widgets/chat_viewport_cue.dart',
};

final _direct = RegExp(
  r'\b(HapticFeedback|SystemSound|Feedback)\s*\.\s*[a-z]\w*',
);

void main() {
  test('no package calls a haptic or a system sound itself', () {
    final roots = [
      Directory('lib'),
      for (final package in Directory('packages').listSync())
        if (package is Directory) Directory('${package.path}/lib'),
    ];
    final offenders = <String>[];
    final seen = <String>{};
    var files = 0;
    for (final root in roots) {
      if (!root.existsSync()) continue;
      for (final file in root.listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        files++;
        final path = file.path.replaceAll(Platform.pathSeparator, '/');
        // Without the line comments, which may name what they replace.
        final code = [
          for (final line in file.readAsLinesSync())
            line.trimLeft().startsWith('//') ? '' : line,
        ].join('\n');
        for (final match in _direct.allMatches(code)) {
          if (_defaults.contains(path)) {
            seen.add(path);
            continue;
          }
          final line = '\n'.allMatches(code.substring(0, match.start)).length;
          offenders.add('$path:${line + 1}: ${match[0]}');
        }
      }
    }
    expect(files, greaterThan(500), reason: 'the scan reaches the packages');
    expect(
      offenders,
      isEmpty,
      reason: 'name a ChromeMoment to ChromeCues.play, or a cue to a hook',
    );
    expect(seen, _defaults, reason: 'every exception is one still');
  });
}
