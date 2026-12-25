/// The layers of a feature: what owns behaviour (`controller/`, `model/`,
/// `data/`) imports no widget file, so a host can keep the owner and draw the
/// surface itself.
///
/// **Seam:** the import lines of `lib/src/feature/`.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The files that import a widget all the same, each with its reason.
const Map<String, String> _allowed = {
  'composer/controller/chat_caption_dock.dart':
      'the attach sheet asks its dock for the widget of its place',
  'initialization/data/initialization.dart': 'the start puts the app on screen',
  'lab/controller/debug_tools_lab.dart':
      'the debug tools are sheets: opening one is each tool',
};

void main() {
  test('no controller, model or data file of a feature imports a widget '
      'file', () {
    final features = Directory('lib/src/feature');
    expect(features.existsSync(), isTrue, reason: 'run from the package root');
    final widget = RegExp(
      r'''^(?:import|export)\s+'package:chat_scroll_view_example/[^']*/widget/''',
      multiLine: true,
    );
    final found = <String>{
      for (final entry in features.listSync(recursive: true))
        if (entry is File &&
            entry.path.endsWith('.dart') &&
            RegExp('/(?:controller|model|data)/').hasMatch(entry.path) &&
            widget.hasMatch(entry.readAsStringSync()))
          entry.uri.pathSegments
              .skipWhile((segment) => segment != 'feature')
              .skip(1)
              .join('/'),
    };

    expect(
      found.difference(_allowed.keys.toSet()),
      isEmpty,
      reason:
          'what shows it goes behind a seam (ChatSurfaces), what is no '
          'widget leaves widget/',
    );
    expect(
      _allowed.keys.toSet().difference(found),
      isEmpty,
      reason: 'imports none any more: take the entry off the list',
    );
  });
}
