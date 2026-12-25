import 'dart:ui';

import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  group('keyboard cell', () {
    test('decodes the cell extent at the device density', () {
      final preset = ContentAssetPresets.keyboardCell(
        extent: 34,
        devicePixelRatio: 3,
      );

      expect(preset.size, const Size(34, 34));
      expect(preset.spec.pixelWidth, 102);
      expect(preset.spec.pixelHeight, 102);
      expect(preset.spec.variant, AssetVariant.full);
    });

    test('plays by default and can be made a still', () {
      final playing = ContentAssetPresets.keyboardCell(
        extent: 34,
        devicePixelRatio: 3,
      );
      final still = ContentAssetPresets.keyboardCell(
        extent: 34,
        devicePixelRatio: 3,
        animate: false,
      );

      expect(playing.profile.animate, isTrue);
      expect(playing.profile.loop, isTrue);
      expect(still.profile.animate, isFalse);
    });
  });

  group('keyboard cell playback', () {
    test('one that does not loop is the same decode, resting on the first '
        'frame', () {
      final cell = ContentAssetPresets.keyboardCell(
        extent: 30,
        devicePixelRatio: 3,
      );
      final resting = ContentAssetPresets.keyboardCell(
        extent: 30,
        devicePixelRatio: 3,
        loop: false,
      );
      expect(resting.spec, cell.spec);
      expect(cell.profile.loop, isTrue);
      expect(resting.profile.loop, isFalse);
      expect(resting.profile.restFrame, AssetRestFrame.first);
      expect(resting.profile.halfFrameRate, cell.profile.halfFrameRate);
    });

    test('a playing cell of up to 90 logical px plays at half rate and '
        'decodes at most 160 px', () {
      final cell = ContentAssetPresets.keyboardCell(
        extent: 66,
        devicePixelRatio: 3,
      );

      expect(cell.size, const Size(66, 66));
      expect(cell.spec.pixelWidth, 160);
      expect(cell.spec.pixelHeight, 160);
      expect(cell.profile.halfFrameRate, isTrue);
    });

    test('a small cell under the cap keeps its pixels', () {
      final cell = ContentAssetPresets.keyboardCell(
        extent: 34,
        devicePixelRatio: 3,
      );

      expect(cell.spec.pixelWidth, 102);
      expect(cell.profile.halfFrameRate, isTrue);
    });

    test('a cell of 90 logical px is still small, one above it is not', () {
      final edge = ContentAssetPresets.keyboardCell(
        extent: 90,
        devicePixelRatio: 2,
      );
      final above = ContentAssetPresets.keyboardCell(
        extent: 91,
        devicePixelRatio: 2,
      );

      expect(edge.spec.pixelWidth, 160);
      expect(edge.profile.halfFrameRate, isTrue);
      expect(above.spec.pixelWidth, 182);
      expect(above.profile.halfFrameRate, isFalse);
    });

    test('a still cell keeps its full pixels and rate', () {
      final still = ContentAssetPresets.keyboardCell(
        extent: 66,
        devicePixelRatio: 3,
        animate: false,
      );

      expect(still.spec.pixelWidth, 198);
      expect(still.profile.halfFrameRate, isFalse);
    });

    test('takes a decode mode and a fit', () {
      final cell = ContentAssetPresets.keyboardCell(
        extent: 40,
        devicePixelRatio: 2,
        decodeMode: AssetDecodeMode.template,
        fit: AssetFit.cover,
      );

      expect(cell.spec.decodeMode, AssetDecodeMode.template);
      expect(cell.profile.fit, AssetFit.cover);
    });

    test('the chat presets play every frame at full pixels', () {
      final inline = ContentAssetPresets.inlineMessage(
        ascent: 15,
        descent: 4,
        devicePixelRatio: 3,
      );
      final emojiOnly = ContentAssetPresets.emojiOnly(
        step: 40,
        devicePixelRatio: 3,
      );
      final sticker = ContentAssetPresets.emojiSticker(
        extent: 60,
        devicePixelRatio: 3,
      );

      expect(inline.profile.halfFrameRate, isFalse);
      expect(emojiOnly.profile.halfFrameRate, isFalse);
      expect(sticker.profile.halfFrameRate, isFalse);
      // 180 px on its rung.
      expect(sticker.spec.pixelWidth, 205);
    });
  });

  group('frame step', () {
    test('half rate shows every second frame of a source above 30 fps', () {
      const half = AssetPaintContext(halfFrameRate: true);

      expect(half.frameStepFor(60), 2);
      expect(half.frameStepFor(59.94), 2);
      expect(half.frameStepFor(30), 1);
      expect(half.frameStepFor(24), 1);
      expect(half.frameStepFor(0), 1);
    });

    test('full rate shows every frame', () {
      const full = AssetPaintContext();

      expect(full.frameStepFor(60), 1);
    });
  });

  group('inline message', () {
    // Ascent 15 and descent 4 give a line of 19 logical px, so the square is
    // 1.2 * 19 = 22.8 logical px, rounded to whole device pixels.
    for (final (dpr, pixels) in [(1.0, 23), (2.0, 46), (3.0, 68)]) {
      test('is a square of 1.2 line heights at density $dpr', () {
        final preset = ContentAssetPresets.inlineMessage(
          ascent: 15,
          descent: 4,
          devicePixelRatio: dpr,
        );

        expect(preset.spec.pixelWidth, pixels);
        expect(preset.spec.pixelHeight, pixels);
        expect(preset.size, Size.square(pixels / dpr));
      });
    }

    test('is one preset for equal metrics, so one cache entry', () {
      final first = ContentAssetPresets.inlineMessage(
        ascent: 15,
        descent: 4,
        devicePixelRatio: 2,
      );
      final second = ContentAssetPresets.inlineMessage(
        ascent: 15,
        descent: 4,
        devicePixelRatio: 2,
      );
      final taller = ContentAssetPresets.inlineMessage(
        ascent: 16,
        descent: 4,
        devicePixelRatio: 2,
      );

      expect(first, second);
      expect(first.spec, second.spec);
      expect(first.spec, isNot(taller.spec));
    });

    test('keeps the colours of the asset unless it is a template', () {
      final original = ContentAssetPresets.inlineMessage(
        ascent: 12,
        descent: 3,
        devicePixelRatio: 2,
      );
      final template = ContentAssetPresets.inlineMessage(
        ascent: 12,
        descent: 3,
        devicePixelRatio: 2,
        decodeMode: AssetDecodeMode.template,
      );

      expect(original.spec.decodeMode, AssetDecodeMode.original);
      expect(template.spec.decodeMode, AssetDecodeMode.template);
    });

    test('plays and loops unless it is made a still', () {
      final playing = ContentAssetPresets.inlineMessage(
        ascent: 12,
        descent: 3,
        devicePixelRatio: 2,
      );
      final still = ContentAssetPresets.inlineMessage(
        ascent: 12,
        descent: 3,
        devicePixelRatio: 2,
        animate: false,
      );

      expect(
        playing.profile,
        const AssetProfile(animate: true, rasterPreview: false),
      );
      expect(still.profile.animate, isFalse);
    });

    test('is a different entry from the keyboard cell of another size', () {
      final cell = ContentAssetPresets.keyboardCell(
        extent: 34,
        devicePixelRatio: 2,
      );
      final inline = ContentAssetPresets.inlineMessage(
        ascent: 12,
        descent: 3,
        devicePixelRatio: 2,
      );

      expect(cell.spec, isNot(inline.spec));
    });
  });

  group('inline font size', () {
    test('is a square of 1.2 times the font size', () {
      final preset = ContentAssetPresets.inlineFontSize(
        fontSize: 15,
        devicePixelRatio: 2,
      );

      expect(preset.size, const Size(18, 18));
      // 36 px on its rung.
      expect(preset.spec.pixelWidth, 40);
    });
  });

  group('square', () {
    test(
      'decodes an explicit extent at the density with the given profile',
      () {
        final preset = AssetPresets.square(
          extent: 40,
          devicePixelRatio: 2.5,
          profile: const AssetProfile(animate: true, loop: false),
        );

        expect(preset.size, const Size(40, 40));
        // 100 px on its rung.
        expect(preset.spec.pixelWidth, 103);
        expect(preset.spec.pixelHeight, 103);
        expect(preset.profile, const AssetProfile(animate: true, loop: false));
      },
    );
  });

  group('emoji only', () {
    // Steps are font sizes; an item box is the step plus 4 logical px.
    test('draws an item in a box of the step plus the box padding', () {
      final preset = ContentAssetPresets.emojiOnly(
        step: 55.2,
        devicePixelRatio: 2,
      );

      expect(preset.size, const Size(59.2, 59.2));
      // 59.2 * 2 = 118.4, rounded up to 119, on its rung.
      expect(preset.spec.pixelWidth, 128);
      expect(preset.spec.pixelHeight, 128);
    });

    test('decodes at the extent at the density', () {
      final preset = ContentAssetPresets.emojiOnly(
        step: 40,
        devicePixelRatio: 3,
      );

      // 132 px on its rung.
      expect(preset.spec.pixelWidth, 160);
      expect(preset.spec.pixelHeight, 160);
    });

    test('is one spec per step and density, two for two steps', () {
      final large = ContentAssetPresets.emojiOnly(
        step: 81.6,
        devicePixelRatio: 2,
      );
      final again = ContentAssetPresets.emojiOnly(
        step: 81.6,
        devicePixelRatio: 2,
      );
      final small = ContentAssetPresets.emojiOnly(
        step: 22.8,
        devicePixelRatio: 2,
      );
      final denser = ContentAssetPresets.emojiOnly(
        step: 81.6,
        devicePixelRatio: 3,
      );

      expect(large.spec, again.spec);
      expect(large.spec, isNot(small.spec));
      expect(large.spec, isNot(denser.spec));
    });

    test('animates and loops, like a custom emoji', () {
      final preset = ContentAssetPresets.emojiOnly(
        step: 40,
        devicePixelRatio: 2,
      );

      expect(preset.profile.animate, isTrue);
      expect(preset.profile.loop, isTrue);
    });

    test('is a different entry from an inline embed of the same box', () {
      // Same pixels would be one entry; a step whose box differs is not.
      final inline = ContentAssetPresets.inlineMessage(
        ascent: 15,
        descent: 4,
        devicePixelRatio: 2,
      );
      final item = ContentAssetPresets.emojiOnly(
        step: 22.8,
        devicePixelRatio: 2,
      );

      expect(item.spec, isNot(inline.spec));
    });
  });

  group('emoji sticker', () {
    test('decodes 112 logical px at density 3 as 336 px, on its rung', () {
      final preset = ContentAssetPresets.emojiSticker(
        extent: 112,
        devicePixelRatio: 3,
      );

      expect(preset.size, const Size(112, 112));
      expect(preset.spec.pixelWidth, 410);
      expect(preset.spec.pixelHeight, 410);
      expect(preset.spec.variant, AssetVariant.full);
    });

    test('plays once, not in a loop', () {
      final preset = ContentAssetPresets.emojiSticker(
        extent: 112,
        devicePixelRatio: 3,
      );

      expect(preset.profile.animate, isTrue);
      expect(preset.profile.loop, isFalse);
    });

    test('holds its first frame when the host says not to autoplay', () {
      final preset = ContentAssetPresets.emojiSticker(
        extent: 112,
        devicePixelRatio: 3,
        autoplay: false,
      );

      expect(preset.profile.animate, isFalse);
      expect(preset.profile.autoplayFirstFrame, isTrue);
    });

    test('rests on the first frame, or on the last when the host says so', () {
      final first = ContentAssetPresets.emojiSticker(
        extent: 112,
        devicePixelRatio: 3,
      );
      final last = ContentAssetPresets.emojiSticker(
        extent: 112,
        devicePixelRatio: 3,
        restFrame: AssetRestFrame.last,
      );

      expect(first.profile.restFrame, AssetRestFrame.first);
      expect(last.profile.restFrame, AssetRestFrame.last);
      expect(first.spec, last.spec);
    });

    test('is the same decode whether or not it autoplays', () {
      final playing = ContentAssetPresets.emojiSticker(
        extent: 112,
        devicePixelRatio: 3,
      );
      final held = ContentAssetPresets.emojiSticker(
        extent: 112,
        devicePixelRatio: 3,
        autoplay: false,
      );

      expect(playing.spec, held.spec);
    });
  });

  group('media', () {
    test('shows the box it is given and decodes it at the density', () {
      final preset = AssetPresets.media(
        size: const Size(160, 90),
        devicePixelRatio: 2,
        profile: const AssetProfile(animate: true),
      );

      expect(preset.size, const Size(160, 90));
      // 320 by 180 px, each side on its rung.
      expect(preset.spec.pixelWidth, 320);
      expect(preset.spec.pixelHeight, 205);
      expect(preset.profile, const AssetProfile(animate: true));
    });

    test('caps the decode at the longer side, keeping the proportion', () {
      // A 206 dp sticker at density 3 is 618 px: decoded at 512.
      final square = AssetPresets.media(
        size: const Size.square(206),
        devicePixelRatio: 3,
        profile: const AssetProfile(),
        maxPixelExtent: 512,
      );
      final wide = AssetPresets.media(
        size: const Size(288, 162),
        devicePixelRatio: 3,
        profile: const AssetProfile(),
        maxPixelExtent: 512,
      );

      expect(square.size, const Size.square(206));
      expect((square.spec.pixelWidth, square.spec.pixelHeight), (512, 512));
      expect((wide.spec.pixelWidth, wide.spec.pixelHeight), (512, 288));
    });

    test('a decode under the cap is not enlarged to it', () {
      final preset = AssetPresets.media(
        size: const Size.square(112),
        devicePixelRatio: 3,
        profile: const AssetProfile(),
        maxPixelExtent: 512,
      );

      // 336 px on its rung, still under the cap.
      expect((preset.spec.pixelWidth, preset.spec.pixelHeight), (410, 410));
    });
  });

  group('AssetPreset', () {
    test('is equal to a preset of the same size, spec and profile', () {
      const spec = AssetSpec(pixelWidth: 4, pixelHeight: 4);
      const a = AssetPreset(
        size: Size(2, 2),
        spec: spec,
        profile: AssetProfile(),
      );
      const b = AssetPreset(
        size: Size(2, 2),
        spec: spec,
        profile: AssetProfile(),
      );
      const c = AssetPreset(
        size: Size(3, 3),
        spec: spec,
        profile: AssetProfile(),
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(c));
    });
  });

  group('roundVideo', () {
    test('is a round, filled, playing circle of its diameter', () {
      final preset = ContentAssetPresets.roundVideo(
        diameter: 200,
        devicePixelRatio: 2,
      );

      expect(preset.size, const Size.square(200));
      // 400 px on its rung.
      expect(preset.spec.pixelWidth, 410);
      expect(preset.spec.pixelHeight, 410);
      expect(preset.isRound, isTrue);
      expect(preset.profile.fit, AssetFit.cover);
      expect(preset.profile.animate, isTrue);
    });

    test('holds still when it does not autoplay', () {
      final preset = ContentAssetPresets.roundVideo(
        diameter: 200,
        devicePixelRatio: 1,
        autoplay: false,
      );

      expect(preset.profile.animate, isFalse);
      expect(preset.isRound, isTrue);
    });
  });

  // Which surfaces show a content's raster preview while it loads: none of
  // the sticker and emoji ones, every picture of a media message.
  group('raster preview per preset', () {
    final table = <(String, AssetPreset, bool)>[
      (
        'a keyboard cell',
        ContentAssetPresets.keyboardCell(extent: 64, devicePixelRatio: 2),
        false,
      ),
      (
        'content inline in a message',
        ContentAssetPresets.inlineMessage(
          ascent: 14,
          descent: 4,
          devicePixelRatio: 2,
        ),
        false,
      ),
      (
        'content inline at a font size',
        ContentAssetPresets.inlineFontSize(fontSize: 16, devicePixelRatio: 2),
        false,
      ),
      (
        'an emoji-only item',
        ContentAssetPresets.emojiOnly(step: 40, devicePixelRatio: 2),
        false,
      ),
      (
        'the emoji sticker',
        ContentAssetPresets.emojiSticker(extent: 160, devicePixelRatio: 2),
        false,
      ),
      (
        'a message picture',
        ContentAssetPresets.messagePicture(
          size: const Size(200, 150),
          devicePixelRatio: 2,
        ),
        true,
      ),
      (
        'a round video',
        ContentAssetPresets.roundVideo(diameter: 200, devicePixelRatio: 2),
        true,
      ),
    ];
    for (final (name, preset, shows) in table) {
      test('$name ${shows ? 'shows' : 'does not show'} it', () {
        expect(preset.profile.rasterPreview, shows);
      });
    }

    test('a panel shows it for a GIF only', () {
      expect(ContentAssetPresets.panelRasterPreviews, {SemanticKind.gif});
    });

    test('a host may turn it on for a sticker-like preset', () {
      final cell = ContentAssetPresets.keyboardCell(
        extent: 64,
        devicePixelRatio: 2,
        rasterPreview: true,
      );

      expect(cell.profile.rasterPreview, isTrue);
    });
  });
}
