/// The floating header's state table: the display, the selection, the scroll
/// and an album switch on one side, the header's parts on the other.
///
/// **Seam:** [AttachFloatingHeaderStyle], plain values.
library;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const style = AttachFloatingHeaderStyle.compact;
  const top = AttachHeaderScroll.top;
  const near = AttachHeaderScroll.near;
  const away = AttachHeaderScroll.away;
  const none = AttachHeaderEdge.none;
  const plain = AttachHeaderEdge.plain;
  const shade = AttachHeaderEdge.shade;

  // previewing, count, albums, scroll, switching:
  // lead, title, title enabled, count, more, edge.
  const table = [
    ((false, 0, true, top, false), ('close', true, true, false, false, none)),
    ((false, 0, true, near, false), ('close', true, true, false, false, plain)),
    ((false, 0, true, away, false), ('close', true, true, false, false, shade)),
    ((false, 0, true, away, true), ('close', true, true, false, false, plain)),
    ((false, 0, true, top, true), ('close', true, true, false, false, none)),
    ((false, 0, false, top, false), ('close', true, false, false, false, none)),
    ((false, 1, true, top, false), ('close', true, true, true, true, none)),
    ((false, 3, true, near, false), ('close', true, true, true, true, plain)),
    ((false, 3, true, away, false), ('close', true, true, true, true, shade)),
    // Picks from before the access went away still count.
    ((false, 2, false, top, false), ('close', true, false, true, true, none)),
    ((true, 1, true, top, false), ('back', false, false, false, true, none)),
    ((true, 3, true, away, false), ('back', false, false, false, true, none)),
    ((true, 3, true, away, true), ('back', false, false, false, true, none)),
  ];

  for (final (input, output) in table) {
    test('$input', () {
      final (previewing, count, albums, scroll, switching) = input;
      final (lead, title, enabled, counts, more, edge) = output;
      expect(
        style.stateOf(
          previewing: previewing,
          count: count,
          hasAlbums: albums,
          scroll: scroll,
          switchingAlbum: switching,
        ),
        AttachFloatingHeaderState(
          lead: AttachHeaderLead.values.byName(lead),
          showsTitle: title,
          titleEnabled: enabled,
          showsCount: counts,
          showsMore: more,
          edge: edge,
        ),
      );
    });
  }

  test('the content is off its top from 5, under the header from 30', () {
    expect(style.scrollOf(-20), top);
    expect(style.scrollOf(4.9), top);
    expect(style.scrollOf(5), near);
    expect(style.scrollOf(29.9), near);
    expect(style.scrollOf(30), away);
  });

  test('its measures and its motion', () {
    expect((style.height, style.side, style.top), (68, 16, 16));
    expect((style.button, style.buttonGap), (44, 12));
    expect((style.titleSize, style.titleMaxWidth), (17, 210));
    // The number's room: 38 beside its text.
    expect(style.countTextStart + style.countTextEnd, 38);
    expect((style.edgeHeight, style.edgeOpacity), (80, 0.8));
    expect(style.controls.duration, const Duration(milliseconds: 250));
    expect(style.edgeAway.duration, const Duration(milliseconds: 500));
    expect(style.albumHold, const Duration(milliseconds: 100));
  });

  test('only the iOS sheet has one', () {
    expect(const AttachSheetPolicy.ios().selectionHeader.floating, style);
    expect(const AttachSheetPolicy.android().selectionHeader.floating, isNull);
    expect(const AttachSheetPolicy.desktop().selectionHeader.floating, isNull);
  });
}
