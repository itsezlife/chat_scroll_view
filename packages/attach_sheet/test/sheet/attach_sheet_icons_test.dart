import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test("the package draws every icon as a chrome icon, never Material's", () {
    final material = RegExp(r'\bIcons\.|(?<![A-Za-z])Icon\(');
    final offenders = <String>[
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final (i, line) in file.readAsLinesSync().indexed)
            if (material.hasMatch(line)) '${file.path}:${i + 1}: $line',
    ];
    expect(offenders, isEmpty);
  });
}
