import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

import '../support/media_scopes.dart';

MediaWatchPosition _at(int position, int duration) => MediaWatchPosition(
  position: Duration(seconds: position),
  duration: Duration(seconds: duration),
);

void main() {
  test('Android shows a video of 10 s or more, between its start and its '
      'end', () {
    const style = MediaWatchBarStyle.$Android;
    expect(style.fractionOf(_at(5, 10)), 0.5);
    expect(style.fractionOf(_at(4, 9)), isNull, reason: 'shorter than 10 s');
    expect(style.fractionOf(_at(0, 60)), isNull, reason: 'at its start');
    expect(style.fractionOf(_at(60, 60)), isNull, reason: 'at its end');
    expect(style.fractionOf(null), isNull);
  });

  test('iOS shows a video longer than 1 s, wherever it was left', () {
    const style = MediaWatchBarStyle.$IOS;
    expect(style.fractionOf(_at(0, 2)), 0);
    expect(style.fractionOf(_at(2, 2)), 1);
    expect(style.fractionOf(_at(1, 1)), isNull);
  });

  test('the desktop shows a video of a minute or more, from 200 ms in and '
      'short of its end', () {
    const style = MediaWatchBarStyle.$Desktop;
    expect(style.fractionOf(_at(30, 60)), 0.5);
    expect(style.fractionOf(_at(59, 60)), closeTo(59 / 60, 1e-9));
    expect(style.fractionOf(_at(30, 59)), isNull, reason: 'under a minute');
    expect(style.fractionOf(_at(60, 60)), isNull, reason: 'at its end');
    const early = MediaWatchPosition(
      position: Duration(milliseconds: 199),
      duration: Duration(minutes: 2),
    );
    expect(style.fractionOf(early), isNull, reason: 'under 200 ms');
    const floor = MediaWatchPosition(
      position: Duration(milliseconds: 200),
      duration: Duration(minutes: 2),
    );
    expect(style.fractionOf(floor), closeTo(0.2 / 120, 1e-9));
    expect(style.fractionOf(null), isNull);
  });

  test('only the desktop leaves the bar out of an album', () {
    expect(MediaWatchBarStyle.$Android.inAlbums, isTrue);
    expect(MediaWatchBarStyle.$IOS.inAlbums, isTrue);
    expect(MediaWatchBarStyle.$Desktop.inAlbums, isFalse);
  });

  testWidgets('the desktop bar is 4 high, its watched part ending between '
      'the bottom corners', (tester) async {
    await tester.pumpWidget(
      MediaScopes.wrap(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: 200,
              height: 100,
              child: MediaWatchBar(
                fraction: 0.5,
                style: MediaWatchBarStyle.$Desktop,
                radii: MediaCornerRadii(
                  topLeft: 0,
                  topRight: 0,
                  bottomLeft: 16,
                  bottomRight: 4,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final painter = find.descendant(
      of: find.byType(MediaWatchBar),
      matching: find.byType(CustomPaint),
    );
    // 16 + (200 - 16 - 4) * 0.5: the left corner is filled from the start,
    // the right one is reached only at the end.
    expect(
      tester.renderObject(painter.first),
      paints
        ..rect(
          rect: const Rect.fromLTWH(0, 96, 200, 4),
          color: const Color(0xC7FFFFFF),
        )
        ..rect(rect: const Rect.fromLTRB(0, 96, 106, 100)),
    );
  });

  test("every family draws the bar, and a host can clear it; the web's "
      'draws none', () {
    expect(
      const MediaChromeSlots.android().watchBar,
      MediaWatchBarStyle.$Android,
    );
    expect(const MediaChromeSlots.ios().watchBar, MediaWatchBarStyle.$IOS);
    expect(
      const MediaChromeSlots.desktop().watchBar,
      MediaWatchBarStyle.$Desktop,
    );
    expect(
      const MessageMediaPolicy.desktop().chrome.watchBar,
      MediaWatchBarStyle.$Desktop,
    );
    for (final platform in TargetPlatform.values) {
      expect(
        MessageMediaPolicy.web(platform: platform).chrome.watchBar,
        isNull,
        reason: platform.name,
      );
    }
    expect(
      const MediaChromeSlots.android().copyWith(replaceWatchBar: true).watchBar,
      isNull,
    );
  });

  test('the chat state keeps how far an item was watched, and forgets it', () {
    final state = MessageMediaState();
    addTearDown(state.dispose);
    const id = MediaItemId('1.0');
    var notified = 0;
    state.of(id).addListener(() => notified++);

    state.setWatched(id, _at(3, 30));
    expect(state.watchedOf(id), _at(3, 30));
    expect(state.of(id).value.watched?.fraction, closeTo(0.1, 1e-9));
    state.revealSpoiler(id);
    expect(state.watchedOf(id), _at(3, 30), reason: 'kept by other changes');
    state.setWatched(id, null);
    expect(state.watchedOf(id), isNull);
    expect(state.isSpoilerRevealed(id), isTrue);
    expect(notified, 3);
  });
}
