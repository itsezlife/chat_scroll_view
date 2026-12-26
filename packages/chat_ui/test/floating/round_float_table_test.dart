/// V-42, P-55: what floats over the app, for every state and trigger. A test
/// is named by its row of the float's table.
library;

import 'package:chat_ui/src/floating/floating_media_controller.dart';
import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_places.dart';
import 'package:chat_ui/src/floating/floating_media_policy.dart';
import 'package:chat_ui/src/floating/floating_media_state.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart' show MediaRowPictures;
import 'package:mpx_core/mpx_core.dart' show MediaKey, SoundKind;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

import '../player/player_bar_rig.dart';

final PlaybackItem _a = PlayerBarRig.round('a');
final PlaybackItem _b = PlayerBarRig.round('b');

const _layout = FloatingMediaLayout(size: Size(400, 800));

const _picture = PlayerState(
  textureId: 4,
  videoSize: Size(240, 240),
  firstFrameRendered: true,
);

final class _Places implements FloatingMediaPlaces {
  final Map<FloatingMediaPlaceKey, FloatingMediaPlace> kept = {};

  @override
  FloatingMediaPlace? placeOf(FloatingMediaPlaceKey key) => kept[key];

  @override
  void keepPlace(FloatingMediaPlaceKey key, FloatingMediaPlace place) =>
      kept[key] = place;
}

/// A float over a fake player, with frames that end by hand.
final class _Rig {
  _Rig([this.policy = FloatingMediaPolicy.android]);

  final FloatingMediaPolicy policy;
  final FakeSharedPlayer player = FakeSharedPlayer(
    policy: SharedPlayerPolicy.$Android,
  );
  final MediaRowPictures rows = MediaRowPictures();
  final ValueNotifier<bool> recording = ValueNotifier(false);
  final _Places places = _Places();
  final Object row = Object();
  final List<PlaybackItem> revealed = [];
  final List<FloatingMediaState> told = [];
  List<VoidCallback> _callbacks = [];

  late final FloatingMediaController float = _make();

  FloatingMediaController _make() {
    final float = FloatingMediaController(
      player: player,
      rows: rows,
      policy: policy,
      places: places,
      recording: recording,
      itemOf: (item) => MediaItemId(item.key.id),
      afterFrame: (callback) => _callbacks.add(callback),
    );
    return float
      ..addListener(() => told.add(float.value))
      ..addRevealListener(revealed.add);
  }

  void frames([int count = 1]) {
    for (var at = 0; at < count; at++) {
      final callbacks = _callbacks;
      _callbacks = [];
      for (final callback in callbacks) {
        callback();
      }
    }
  }

  void rowShows(PlaybackItem item, {required bool shows}) =>
      rows.report(row, MediaItemId(item.key.id), shows: shows);

  /// Plays [_a] with no row to show it, until it floats.
  void shown() {
    expect(float.value, const FloatingMediaState.absent());
    player.voice.picture.value = _picture;
    player.play(_a);
    frames(2);
    expect(float.value, isA<FloatingMediaState$Shown>());
    told.clear();
  }

  void letGoAt(double left, [Offset velocity = Offset.zero]) => float.letGo(
    Offset(left, 300) & policy.size.boxIn(_layout.size),
    velocity,
    _layout,
  );
}

FloatingMediaState _shown(PlaybackItem item, {bool isOn = true}) =>
    FloatingMediaState.shown(item, isOn: isOn);

const FloatingMediaState _toRow = FloatingMediaState.absent(
  last: FloatingMediaEnd.toRow,
);
const FloatingMediaState _ended = FloatingMediaState.absent(
  last: FloatingMediaEnd.ended,
);
const FloatingMediaState _out = FloatingMediaState.absent(
  last: FloatingMediaEnd.thrownOut,
);

void main() {
  test('a listener added twice hears once, and one that left nothing', () {
    final rig = _Rig(FloatingMediaPolicy.desktop)..shown();
    var heard = 0;
    final revealed = <PlaybackItem>[];
    void listener() => heard++;
    void reveals(PlaybackItem item) => revealed.add(item);
    rig.float
      ..addListener(listener)
      ..addListener(listener)
      ..addRevealListener(reveals)
      ..addRevealListener(reveals)
      ..reveal();
    expect(revealed, [_a]);
    expect(heard, 1, reason: 'the first tap of the two is undone');
    rig.float
      ..removeListener(listener)
      ..removeRevealListener(reveals)
      ..reveal();
    expect(revealed, [_a]);
    expect(heard, 1);
  });

  test('F-01 a round no row can show floats after two frames', () {
    final rig = _Rig()..float;
    rig.player.play(_a);
    expect(rig.float.value, const FloatingMediaState.absent());
    rig.frames();
    expect(rig.float.value, const FloatingMediaState.absent());
    rig.frames();
    expect(rig.float.value, _shown(_a));
  });

  test('F-02 one a row shows by then does not flash a float', () {
    final rig = _Rig()..float;
    rig.player.play(_a);
    rig
      ..frames()
      ..rowShows(_a, shows: true)
      ..frames(3);
    expect(rig.told, isEmpty);
  });

  test('F-03 it comes as soon as the row cannot show the round', () {
    final rig = _Rig()..float;
    rig.player.play(_a);
    rig
      ..rowShows(_a, shows: true)
      ..frames(3)
      ..rowShows(_a, shows: false);
    expect(rig.float.value, _shown(_a));
  });

  test('F-04 it goes to the row that can show the round again', () {
    final rig = _Rig()
      ..shown()
      ..rowShows(_a, shows: true);
    expect(rig.float.value, _toRow);
  });

  test('F-05 a voice or music in its place ends it, and starts none', () {
    for (final other in [PlayerBarRig.voice('v'), PlayerBarRig.music('m')]) {
      final rig = _Rig()..shown();
      if (other.kind == SoundKind.music) rig.player.voice.close();
      rig.player.play(other);
      rig.frames(3);
      expect(rig.float.value, _ended, reason: '$other');
    }
  });

  test('F-06 the next round of the queue goes on in the same float', () {
    final rig = _Rig()..shown();
    rig.player.play(_b);
    expect(rig.told, [_shown(_b)]);
  });

  test('F-06 the next round after one in a row is judged anew', () {
    final rig = _Rig()..float;
    rig.player.play(_a);
    rig
      ..rowShows(_a, shows: true)
      ..frames(2);
    rig.player.play(_b);
    expect(rig.float.value, const FloatingMediaState.absent());
    rig.frames(2);
    expect(rig.float.value, _shown(_b));
  });

  test('F-07 it goes with its item', () {
    final rig = _Rig()..shown();
    rig.player.voice.close();
    expect(rig.float.value, _ended);
  });

  test('F-08, F-09 it hides while a round is recorded, and its item plays '
      'on', () {
    final rig = _Rig()..shown();
    rig.recording.value = true;
    expect(
      rig.float.value,
      FloatingMediaState.hidden(_a, by: FloatingMediaHiddenBy.recording),
    );
    expect(rig.player.voice.state.value.isOn, isTrue);
    rig.recording.value = false;
    expect(rig.float.value, _shown(_a));
  });

  test('F-08 a policy that does not hide it leaves it', () {
    final rig = _Rig(
      FloatingMediaPolicy.android.copyWith(hidesWhileRecording: false),
    )..shown();
    rig.recording.value = true;
    expect(rig.told, isEmpty);
  });

  test('F-10 without a picture it waits, where the policy waits', () {
    final waits = _Rig(FloatingMediaPolicy.desktop)..shown();
    waits.player.voice.picture.value = null;
    expect(
      waits.float.value,
      FloatingMediaState.hidden(_a, by: FloatingMediaHiddenBy.noPicture),
    );
    waits.player.voice.picture.value = _picture;
    expect(waits.float.value, _shown(_a));

    final shows = _Rig()..shown();
    shows.player.voice.picture.value = null;
    expect(shows.told, isEmpty);
  });

  test('F-11 it tells whether the item plays', () {
    final rig = _Rig()..shown();
    rig.player.voice.pause();
    expect(rig.float.value, _shown(_a, isOn: false));
  });

  test('F-12 an item that cannot play has nothing to show', () {
    final rig = _Rig()..shown();
    rig.player.voice.show(
      PlaybackSlotState$Failed(_a, PlaybackProblem.unplayable),
    );
    expect(
      rig.float.value,
      FloatingMediaState.hidden(_a, by: FloatingMediaHiddenBy.noPicture),
    );
  });

  test('a host hides it for a while', () {
    final rig = _Rig()..shown();
    rig.float.isSuppressed = true;
    expect(
      rig.float.value,
      FloatingMediaState.hidden(_a, by: FloatingMediaHiddenBy.host),
    );
    rig.float.isSuppressed = false;
    expect(rig.float.value, _shown(_a));
  });

  test('F-13 a tap pauses, the next plays; hidden or gone it does nothing', () {
    final rig = _Rig()..shown();
    rig.float.toggle();
    expect(rig.float.value, _shown(_a, isOn: false));
    rig.float.toggle();
    expect(rig.float.value, _shown(_a));
    rig.recording.value = true;
    rig.float.toggle();
    expect(rig.player.voice.state.value.isOn, isTrue);
    rig.player.voice.close();
    rig.float.toggle();
    expect(rig.player.voice.state.value.item, isNull);
  });

  test('F-14 a double tap undoes its first tap and shows the message', () {
    final rig = _Rig(FloatingMediaPolicy.desktop)..shown();
    rig.float
      ..toggle()
      ..reveal();
    expect(rig.float.value, _shown(_a));
    expect(rig.revealed, [_a]);
    final without = _Rig()..shown();
    without.float.reveal();
    expect(without.revealed, isEmpty);
    expect(without.float.value, _shown(_a));
  });

  test('F-15 let go it rests, and is there the next time', () {
    final rig = _Rig()
      ..shown()
      ..letGoAt(20);
    expect(rig.float.value, _shown(_a));
    expect(rig.float.rectIn(_layout).topLeft, const Offset(16, 300));
    rig.player.voice.close();
    rig.player.play(_b);
    rig.frames(2);
    expect(rig.float.rectIn(_layout).topLeft, const Offset(16, 300));
  });

  test('F-15 its place is kept as long as the policy says', () {
    const wide = FloatingMediaLayout(size: Size(800, 400));
    Rect again(_Rig rig, [FloatingMediaLayout layout = _layout]) {
      final next = _Rig(rig.policy);
      next.places.kept.addAll(rig.places.kept);
      return next.float.rectIn(layout);
    }

    for (final MapEntry(key: policy, value: kept) in {
      FloatingMediaPolicy.android: (true, false),
      FloatingMediaPolicy.ios: (false, false),
      FloatingMediaPolicy.desktop: (true, true),
    }.entries) {
      final rig = _Rig(policy)
        ..shown()
        ..letGoAt(20);
      final box = policy.size.boxIn(wide.size);
      expect((
        again(rig) == rig.float.rectIn(_layout),
        again(rig, wide) !=
            policy.rest.rectOf(policy.rest.firstPlace(box, wide), box, wide),
      ), kept);
    }
  });

  test('F-15 a window that changes its size keeps the side', () {
    final rig = _Rig()
      ..shown()
      ..letGoAt(20);
    const wide = FloatingMediaLayout(size: Size(800, 400));
    expect(
      rig.float.rectIn(wide),
      const Rect.fromLTWH(16, 400 - 126 - 16, 126, 126),
    );
  });

  test('F-16 thrown out it flies, then its item ends', () {
    final rig = _Rig()
      ..shown()
      ..letGoAt(-90);
    expect(
      rig.float.value,
      FloatingMediaState.dismissing(_a, edge: AxisDirection.left),
    );
    expect(rig.player.voice.state.value.isOn, isTrue);
    rig.float.dismissed();
    expect(rig.player.voice.state.value.item, isNull);
    expect(rig.float.value, _out);
  });

  test('F-16 where throwing it out ends the item at once it falls silent', () {
    final rig = _Rig(FloatingMediaPolicy.desktop)
      ..shown()
      ..letGoAt(-90);
    expect(rig.player.voice.state.value.isOn, isFalse);
    expect(rig.float.value, isA<FloatingMediaState$Dismissing>());
    rig.float.dismissed();
    expect(rig.float.value, _out);
  });

  test('F-16 a burst throws it out once, and it takes no other touch', () {
    final rig = _Rig()..shown();
    rig.float
      ..dismiss(AxisDirection.left)
      ..dismiss()
      ..toggle()
      ..reveal();
    rig.letGoAt(500);
    expect(rig.told, [
      FloatingMediaState.dismissing(_a, edge: AxisDirection.left),
    ]);
    rig.float
      ..dismissed()
      ..dismissed();
    expect(rig.told.last, _out);
    expect(rig.told, hasLength(2));
  });

  test('F-06, F-16 the item the queue went on to ends with it, one the user '
      'started does not', () {
    final rig = _Rig()..float;
    rig.player.play(_a, queue: PlaybackList([_a, _b]));
    rig.frames(2);
    rig.float.dismiss();
    rig.player.voice.next();
    expect(rig.float.value, isA<FloatingMediaState$Dismissing>());
    rig.float.dismissed();
    expect(rig.player.voice.state.value.item, isNull);

    rig.player.play(_a);
    rig.frames(2);
    rig.float.dismiss();
    rig.player.play(_b);
    rig.float.dismissed();
    expect(rig.player.voice.state.value.item, _b);
    rig.frames(2);
    expect(rig.float.value, _shown(_b));
  });

  test('F-04, F-07 what happens to it while it flies does not call it '
      'back', () {
    final rig = _Rig()..shown();
    rig.float.dismiss();
    rig.rowShows(_a, shows: true);
    expect(rig.float.value, isA<FloatingMediaState$Dismissing>());
    rig.player.voice.close();
    expect(rig.float.value, _out);
  });

  test('F-17 a platform without a float has none', () {
    final rig = _Rig(FloatingMediaPolicy.web)..float;
    rig.player.play(_a);
    rig.frames(3);
    rig.float
      ..toggle()
      ..dismiss();
    expect(rig.told, isEmpty);
    expect(rig.player.voice.state.value.isOn, isTrue);
  });

  test('F-18 it is in the last window the user was in', () {
    final rig = _Rig()..shown();
    final windows = <Object?>[];
    rig.float.window.addListener(() => windows.add(rig.float.window.value));
    rig.float
      ..attach('one')
      ..attach('two')
      ..activate('two')
      ..activate('one')
      ..detach('one')
      ..detach('two');
    expect(windows, ['one', 'two', 'one', 'two', null]);
    expect(rig.float.value, _shown(_a));
  });

  test('F-18 without a window its throw ends at once', () {
    final rig = _Rig()..shown();
    rig.float
      ..attach('one')
      ..dismiss()
      ..detach('one');
    expect(rig.float.value, _out);
  });

  test('F-19 disposed it ends what was thrown out and does no more', () {
    final rig = _Rig()..shown();
    rig.float.dismiss();
    rig.told.clear();
    rig.float.dispose();
    expect(rig.player.voice.state.value.item, isNull);
    rig.player.play(_a);
    rig
      ..frames(3)
      ..rowShows(_a, shows: true)
      ..letGoAt(20);
    rig.float
      ..isSuppressed = true
      ..attach('one')
      ..activate('one')
      ..detach('one')
      ..toggle()
      ..reveal()
      ..dismiss()
      ..dismissed()
      ..dispose();
    expect(rig.told, isEmpty);
    expect(rig.player.voice.state.value.isOn, isTrue);
  });

  test('it tells how much has played, once the length is known', () {
    final rig = _Rig()..shown();
    rig.player.voice.position = const Duration(seconds: 5);
    expect(rig.float.progress, .25);
    rig.player.play(
      const PlaybackItem(
        key: PlaybackItemKey('me/chat', 'c'),
        kind: SoundKind.roundMessage,
        media: MediaKey.remote('c'),
        mimeType: 'video/mp4',
      ),
    );
    expect(rig.float.progress, isNull);
  });

  test('F-03, F-04 it knows where the row has the picture, or had it as the '
      'float came', () {
    final rig = _Rig()..float;
    void row({required bool shows, Rect? rect}) => rig.rows.report(
      rig.row,
      const MediaItemId('a'),
      shows: shows,
      rect: rect,
    );
    const first = Rect.fromLTWH(10, 20, 200, 200);
    rig.player.play(_a);
    row(shows: true, rect: first);
    rig.frames(2);
    row(shows: false);
    expect(rig.float.rowRect, first);
    // Played again from elsewhere, where the row was then says nothing.
    rig.player.voice.close();
    expect(rig.float.rowRect, isNull);
    rig.player.play(_a);
    rig.frames(2);
    expect(rig.float.value, _shown(_a));
    expect(rig.float.rowRect, isNull);
  });
}
