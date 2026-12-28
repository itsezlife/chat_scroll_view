import 'package:chat_ui/src/sound_picker/sound_picker_policy.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  test('each platform has its preset (V-50)', () {
    const onLeave = SoundPickerSaves.onLeave;
    const onConfirm = SoundPickerSaves.onConfirm;
    const atOnce = SoundPickerSaves.atOnce;
    final table = {
      for (final platform in SoundPlatform.values)
        platform: switch (SoundPickerPolicy.of(platform)) {
          final it => (
            it.saves,
            it.offersTones,
            it.offersVolume,
            it.defaultFollowsKind,
            it.choosesAdded,
          ),
        },
    };

    expect(table, const {
      SoundPlatform.android: (onLeave, true, false, false, false),
      SoundPlatform.ios: (onConfirm, true, false, true, false),
      SoundPlatform.desktop: (onConfirm, true, true, false, true),
      SoundPlatform.web: (atOnce, false, false, false, false),
    });
  });

  test('a copy changes what it is given', () {
    const ios = SoundPickerPolicy.ios;
    final changed = [
      ios.copyWith(saves: SoundPickerSaves.atOnce),
      ios.copyWith(offersTones: false),
      ios.copyWith(offersVolume: true),
      ios.copyWith(leastVolume: 0.5),
      ios.copyWith(defaultFollowsKind: false),
      ios.copyWith(choosesAdded: true),
      ios.copyWith(tapWindow: Duration.zero),
    ];

    expect(ios.copyWith(), ios);
    expect(ios.copyWith().hashCode, ios.hashCode);
    expect({ios, ...changed}, hasLength(8));
  });
}
