/// A feature names a colour by its role: the hex lives in a token
/// definition, so a host restyles in one place.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a colour literal appears only in token files and the lab', () {
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          if (!file.path.endsWith('_tokens.dart') &&
              !file.path.contains('/feature/lab/') &&
              file.readAsStringSync().contains('Color(0x'))
            file.path,
    ];

    expect(offenders, isEmpty);
  });
}
