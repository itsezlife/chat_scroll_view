/// The one layout of the chat list's header: where the band, the folder
/// tabs and the panels stand and where the rows start, by how much of each
/// is there.
///
/// **Seam:** the pure value; no widget.
library;

import 'package:chat_scroll_view_example/src/feature/chat_list/widget/chat_list_header_layout.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Panels = ({double height, double presence, double room});

void main() {
  const none = (height: 0.0, presence: 0.0, room: 0.0);
  const bar = (height: 36.0, presence: 1.0, room: 36.0);

  ChatListHeaderLayout layout(
    ChatListHeaderForm form, {
    double tabs = 0,
    _Panels panels = none,
    double band = 48,
  }) => ChatListHeaderLayout.of(
    form,
    bandShown: band,
    fieldOpacity: band / 48,
    tabs: tabs,
    panels: panels,
  );

  group('android', () {
    const form = ChatListHeaderForm.android;
    // Whether there are tabs, the panels, where the panels' slot starts
    // (their card is 7 under it), where the rows start.
    for (final (tabs, panels, panelsTop, rows) in [
      (0.0, none, 51.0, 48.0),
      (1.0, none, 94.0, 93.0),
      (0.0, bar, 44.0, 93.0),
      (1.0, bar, 87.0, 136.0),
      (0.5, bar, 65.5, 114.5),
    ]) {
      test('tabs $tabs, panels ${panels.presence}', () {
        final at = layout(form, tabs: tabs, panels: panels);
        expect(at.tabsTop, 44);
        expect(at.panelsTop, panelsTop);
        expect(at.listTop, rows);
        expect(at.listInset, greaterThanOrEqualTo(rows));
      });
    }

    test('collapsed, both stand under the title; the rows keep their '
        'room', () {
      final at = layout(form, tabs: 1, panels: bar, band: 0);
      expect(at.tabsTop, 0);
      expect(at.panelsTop, 43);
      expect(at.listTop, 136);
    });

    test('the room holds while the bar comes and goes; the list moves by '
        'the rest', () {
      for (final t in [0.01, 0.3, 0.7, 1.0]) {
        final at = layout(
          form,
          tabs: 1,
          panels: (height: 36 * t, presence: t, room: 36),
        );
        expect(at.listInset, 136);
        expect(at.listTop, moreOrLessEquals(93 + 43 * t));
        // The bar's card, under the tabs' pill all along.
        expect(at.panelsTop + 7 * t, moreOrLessEquals(94));
      }
    });

    test('the fade holds down to the bar with both, to the pill with one', () {
      final one = layout(form, tabs: 1);
      expect((one.fadeSolid, one.fadeHeight), (7, 36));
      final both = layout(form, tabs: 1, panels: bar);
      expect((both.fadeSolid, both.fadeHeight), (50, 36));
      expect(layout(form).fadeOpacity, 0);
    });
  });

  test('iOS: the tabs are a row of the panels\' card', () {
    const form = ChatListHeaderForm.iOS;
    const both = (height: 80.0, presence: 1.0, room: 80.0);
    final at = layout(form, panels: both);
    expect(at.panelsTop, 44);
    expect(at.listTop, 44 + 80 + 3);
    expect(layout(form).listTop, 48);
  });

  test('desktop: what plays is over the band and moves all of it', () {
    const form = ChatListHeaderForm.desktop;
    final before = layout(form, tabs: 1);
    expect((before.bandTop, before.tabsTop, before.listTop), (0, 48, 81));
    final at = layout(form, tabs: 1, panels: bar);
    expect(at.panelsTop, 0);
    expect((at.bandTop, at.tabsTop, at.listTop), (36, 84, 117));
    final collapsed = layout(form, tabs: 1, panels: bar, band: 0);
    expect((collapsed.panelsTop, collapsed.tabsTop), (0, 36));
    expect(collapsed.shadowTop, 36 + 33);
  });

  test('web: the same, with the tabs on their plate', () {
    const form = ChatListHeaderForm.webApp;
    final at = layout(form, tabs: 1, panels: bar);
    expect((at.panelsTop, at.tabsTop, at.listTop), (0, 84, 148));
  });
}
