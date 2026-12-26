/// The app's short vibrations all go through the one door: what is felt is
/// told by a moment, and the setting that turns it off has them all.
///
/// **Seam:** the sources, and `AppAudio.door`'s table.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/feature/audio/model/chat_moments.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('nothing vibrates past the door', () {
    final past = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          if (file.readAsLinesSync().any(
            (line) =>
                line.contains('HapticFeedback.') &&
                !line.trimLeft().startsWith('///'),
          ))
            file.path,
    ];
    // The one with a channel of its own: the door's player has no vibration
    // of its length.
    expect(past, ['lib/src/feature/chat/widget/selection_cap_haptic.dart']);
  });

  test('each moment has its row on every platform: a phone feels it, a '
      'desktop does not', () {
    for (final platform in TargetPlatform.values) {
      final table = ChatMoments.over(ChromeCueTable.forPlatform(platform));
      expect(
        {for (final moment in ChatMoments.values) moment: table[moment].haptic},
        switch (platform) {
          TargetPlatform.android ||
          TargetPlatform.fuchsia ||
          TargetPlatform.iOS => {
            ChatMoments.contentPicked: ChromeHapticKind.selection,
            ChatMoments.textDeleted: ChromeHapticKind.selection,
            ChatMoments.recentsCleared: ChromeHapticKind.medium,
            ChatMoments.reactionLanded: ChromeHapticKind.medium,
            ChatMoments.linkHeld: ChromeHapticKind.light,
            ChatMoments.codeHeld: ChromeHapticKind.light,
          },
          _ => {for (final moment in ChatMoments.values) moment: null},
        },
        reason: platform.name,
      );
      expect(
        table[ChromeMoment.menuHeld],
        ChromeCueTable.forPlatform(platform)[ChromeMoment.menuHeld],
      );
    }
  });
}
