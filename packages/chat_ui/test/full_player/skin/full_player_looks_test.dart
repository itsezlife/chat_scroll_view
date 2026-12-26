/// The full player of each preset as a picture.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golden_baseline/golden_baseline.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

import '../full_player_rig.dart';
import 'full_player_skin_rig.dart';

void main() {
  useGoldenBaselines('test/full_player/skin/full_player_looks_test.dart');

  for (final (platform, target, size) in const [
    (SoundPlatform.android, TargetPlatform.android, Size(384, 832)),
    (SoundPlatform.ios, TargetPlatform.iOS, Size(390, 844)),
    (SoundPlatform.desktop, TargetPlatform.macOS, Size(800, 600)),
  ]) {
    testWidgets('the look of ${platform.name}', (tester) async {
      final isPanel = platform == SoundPlatform.desktop;
      await FullPlayerSkinRig.pumpOpener(
        tester,
        rig: FullPlayerRig(policy: FullPlayerPolicy.of(platform), count: 5),
        style: FullPlayerStyle.of(platform),
        size: size,
      );
      final surface = find.byType(isPanel ? FullPlayerPanel : FullPlayerSheet);
      expect(surface, findsOneWidget);
      expectChromeText(tester, within: surface);
      await expectLater(
        surface,
        matchesGoldenFile('goldens/full_player_${platform.name}.png'),
      );
    }, variant: TargetPlatformVariant.only(target));
  }
}
