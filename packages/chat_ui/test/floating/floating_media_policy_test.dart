/// V-42: every value of a floating round video, for each platform; the table
/// in the policy's own words.
library;

import 'package:chat_ui/src/floating/floating_media_layout.dart';
import 'package:chat_ui/src/floating/floating_media_place.dart';
import 'package:chat_ui/src/floating/floating_media_policy.dart';
import 'package:chat_ui/src/floating/floating_media_release.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

const _android = SoundPlatform.android;
const _ios = SoundPlatform.ios;
const _desktop = SoundPlatform.desktop;

void main() {
  void table<T>(
    String value,
    T Function(FloatingMediaPolicy policy) of,
    Map<SoundPlatform, T> expected,
  ) => test('V-42: $value', () {
    for (final MapEntry(key: platform, value: want) in expected.entries) {
      expect(of(FloatingMediaPolicy.of(platform)), want, reason: '$platform');
    }
  });

  table('is there a float', (policy) => policy.isOffered, {
    _android: true,
    _ios: true,
    _desktop: true,
    SoundPlatform.web: false,
  });

  const phone = FloatingMediaLayout(
    size: Size(390, 844),
    safe: EdgeInsets.only(top: 47, bottom: 34),
  );
  table('the circle, and its box', (policy) {
    final box = policy.size.boxIn(phone.size).width;
    return (policy.size.extentIn(phone.size), box);
  }, {_android: (120, 126), _ios: (150, 150), _desktop: (128, 152)});
  table(
    'the circle in a window 320 wide',
    (policy) => policy.size.extentIn(const Size(320, 568)),
    {_android: 120, _ios: 120, _desktop: 128},
  );

  Rect rect(
    FloatingMediaPolicy policy, [
    FloatingMediaLayout layout = phone,
    FloatingMediaPlace? place,
  ]) {
    final box = policy.size.boxIn(layout.size);
    return policy.rest.rectOf(
      place ?? policy.rest.firstPlace(box, layout),
      box,
      layout,
    );
  }

  const area = FloatingMediaArea(
    id: 'chat',
    rect: Rect.fromLTRB(0, 100, 390, 700),
    isMain: true,
  );
  table(
    'where it comes first',
    (policy) => rect(
      policy,
      FloatingMediaLayout(
        size: phone.size,
        safe: phone.safe,
        areas: const [area],
      ),
    ).topRight,
    {
      _android: const Offset(390 - 16, 47 + 56 + 16),
      _ios: const Offset(390 - 4, 47 + 44 + 4),
      _desktop: const Offset(390, 100),
    },
  );
  table(
    'its lowest place, over a keyboard of 300 and without one',
    (policy) => [
      for (final keyboard in const [300.0, 0.0])
        rect(
          policy,
          FloatingMediaLayout(
            size: phone.size,
            safe: phone.safe,
            keyboard: keyboard,
          ),
          const FloatingMediaPlace.corner(isRight: true, isBottom: true),
        ).bottom,
    ],
    {
      _android: [844 - 34 - 16, 844 - 34 - 16],
      _ios: [844 - 300 - 52, 844 - 34 - 52],
    },
  );
  table(
    'thrown to the right from the top right corner',
    (policy) => switch (policy.release.letGo(
      rect(policy),
      const Offset(3000, 0),
      phone,
      policy.rest,
    )) {
      FloatingMediaLetGo$Rests() => 'rests',
      FloatingMediaLetGo$Goes(:final edge) => edge.name,
    },
    {_android: 'rests', _ios: 'right', _desktop: 'rests'},
  );
  table(
    'let go slowly, 60 of it past the left edge',
    (policy) => policy.release.letGo(
      const Offset(-60, 300) & policy.size.boxIn(phone.size),
      Offset.zero,
      phone,
      policy.rest,
    ),
    {
      _android: const FloatingMediaLetGo.goes(AxisDirection.left),
      _ios: const FloatingMediaLetGo.rests(
        FloatingMediaPlace.corner(isRight: false, isBottom: false),
      ),
      _desktop: const FloatingMediaLetGo.rests(
        FloatingMediaPlace.corner(isRight: false, isBottom: false),
      ),
    },
  );
  table('how long its place is kept', (policy) => policy.keep, {
    _android: FloatingMediaKeep.perWindowSize,
    _ios: FloatingMediaKeep.whileRunning,
    _desktop: FloatingMediaKeep.always,
  });
  table('when throwing it out ends the item', (policy) => policy.stops, {
    _android: FloatingMediaStop.whenGone,
    _ios: FloatingMediaStop.atOnce,
    _desktop: FloatingMediaStop.atOnce,
  });
  table('a double tap shows the message', (policy) => policy.reveals, {
    _android: false,
    _ios: false,
    _desktop: true,
  });
  table('it waits for a picture', (policy) => policy.waitsForPicture, {
    _android: false,
    _ios: false,
    _desktop: true,
  });
  table('it hides while a round is recorded', (p) => p.hidesWhileRecording, {
    _android: true,
    _ios: true,
    _desktop: true,
  });

  test('V-42: a host changes one value and keeps the rest', () {
    final policy = FloatingMediaPolicy.ios.copyWith(reveals: true);
    expect(policy.reveals, isTrue);
    expect(policy.rest, FloatingMediaPolicy.ios.rest);
  });
}
