/// What a screen reports of itself for the floats over it.
library;

import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/skin/floating_media_areas.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('an area is told where it is, as it moves, and that it went', (
    tester,
  ) async {
    final areas = FloatingMediaAreas();
    addTearDown(areas.dispose);
    var told = 0;
    areas.addListener(() => told++);
    Widget page(double top, {bool isThere = true}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          SizedBox(height: top),
          if (isThere)
            Expanded(
              child: FloatingMediaAreaBox(
                areas: areas,
                id: 'chat',
                isMain: true,
                child: const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
    FloatingMediaArea at(double top) => FloatingMediaArea(
      id: 'chat',
      rect: Rect.fromLTRB(0, top, 800, 600),
      isMain: true,
    );
    await tester.pumpWidget(page(50));
    expect(areas.areas, [at(50)]);
    await tester.pumpWidget(page(80));
    expect(areas.areas, [at(80)]);
    await tester.pumpWidget(page(80));
    expect(told, 2);
    await tester.pumpWidget(page(80, isThere: false));
    expect(areas.areas, isEmpty);
  });
}
