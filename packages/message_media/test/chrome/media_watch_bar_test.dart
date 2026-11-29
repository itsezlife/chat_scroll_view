import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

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

  test("the bar is Android's and iOS's; the desktop has none, and a host "
      'can clear it', () {
    expect(
      const MediaChromeSlots.android().watchBar,
      MediaWatchBarStyle.$Android,
    );
    expect(const MediaChromeSlots.ios().watchBar, MediaWatchBarStyle.$IOS);
    expect(const MediaChromeSlots.desktop().watchBar, isNull);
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
