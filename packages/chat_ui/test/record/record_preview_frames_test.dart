/// The recorded voice message as it waits: its strip, the drop it comes out
/// of and the button that lets it be heard once, frame by frame.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  const preview = RecordPreviewSpec.android;
  Duration ms(int value) => Duration(milliseconds: value);

  group('the strip', () {
    // Eleven seconds over 220 between the insets: 20 a second.
    RecordStripFrame strip({
      RecordTrim? trim,
      double entry = 1,
      double textWidth = 30,
      double chipFull = 1,
      double chipShown = 1,
      double press = 0,
      Rect track = const Rect.fromLTWH(0, 0, 248, 32),
    }) => RecordStripFrame.at(
      track: track,
      line: RecordTrimLine(
        width: 248,
        duration: const Duration(seconds: 11),
        spec: preview.trim,
        rules: RecordTrimRules.android,
        trim: trim,
      ),
      wave: preview.wave,
      entry: entry,
      textWidth: textWidth,
      chipFull: chipFull,
      chipShown: chipShown,
      press: press,
    );
    const middle = RecordTrim(Duration(seconds: 2), Duration(seconds: 7));

    test('uncut, it is handles from end to end around the bars', () {
      final frame = strip();
      expect(frame.kept, const Rect.fromLTRB(0, 0, 248, 32));
      expect(frame.startHandle, const Rect.fromLTRB(0, 0, 10, 32));
      expect(frame.endHandle, const Rect.fromLTRB(238, 0, 248, 32));
      expect(frame.radius, 9);
      expect(frame.contentAlpha, 1);
      expect(frame.count, 55);
      expect(frame.pitch, 4);
      expect(frame.barWidth, 2);
      expect(frame.barX(0), 15);
    });

    test('cut, only the kept part is left of it', () {
      final frame = strip(trim: middle);
      // 14 + 40 - 14 and 14 + 140 + 14.
      expect(frame.kept, const Rect.fromLTRB(40, 0, 168, 32));
      expect(frame.startHandle.right, 50);
      expect(frame.endHandle.left, 158);
      expect(frame.isCut(9), isTrue);
      expect(frame.isCut(10), isFalse);
      expect(frame.isCut(34), isFalse);
      expect(frame.isCut(35), isTrue);
    });

    test('the time stands in the middle of the kept part', () {
      final full = strip(trim: middle);
      expect(full.chip.center, const Offset(104, 16));
      expect(full.chip.size, const Size(63, 22));
      final small = strip(trim: middle, chipFull: 0);
      expect(small.chip.size, const Size(24, 22));
      expect(strip(press: 1).chipScale, closeTo(0.94, 1e-9));
      expect(strip(chipShown: 0).chipScale, 0.5);
      expect(strip(chipShown: 0).chipAlpha, 0);
    });

    test('the words of the time go before the glyph does', () {
      // 108 between the handles: 63 fits with 8 to spare, 101 does not.
      expect(strip(trim: middle).fitsTime, isTrue);
      expect(strip(trim: middle, textWidth: 68).fitsTime, isFalse);
      expect(strip(trim: middle).fitsChip, isTrue);
      const narrow = RecordTrim(Duration(seconds: 2), Duration(seconds: 3));
      // 28 between the handles.
      expect(strip(trim: narrow).fitsChip, isFalse);
    });

    test('it comes round and empty, and fills', () {
      for (final (entry, radius, content) in [
        (0.35, 16.0, 0.0),
        (0.4, 16.0, 0.077),
        (0.7, 12.5, 0.538),
        (1.0, 9.0, 1.0),
      ]) {
        final frame = strip(entry: entry);
        expect(frame.radius, closeTo(radius, 0.01), reason: '$entry');
        expect(frame.contentAlpha, closeTo(content, 0.001), reason: '$entry');
      }
    });

    test('a bar is as high as it was loud among the others', () {
      final heights = RecordStripFrame.heightsOf([4, 20, 12, 4], 4);
      expect(heights, [0, 1, 0.5, 0]);
      expect(RecordStripFrame.heightsOf(const [], 3), [0, 0, 0]);
      expect(RecordStripFrame.heightsOf([7, 7], 2), [0, 0]);
    });
  });

  group('the drop', () {
    // A circle of 41 around the button, and the strip beside it.
    const place = Rect.fromLTRB(-303, -16, -27, 16);
    RecordDropFrame at(int milliseconds) => RecordDropFrame.at(
      ms(milliseconds),
      preview.drop!,
      from: Offset.zero,
      radius: 41,
      strip: place,
    );

    test('begins as the circle, the pill inside of it', () {
      final frame = at(0);
      expect(frame.radius, 41);
      expect(frame.circleAlpha, 1);
      expect(frame.pill.right, closeTo(-41 * 0.35, 0.001));
      expect(frame.hasNeck, isTrue);
      expect(frame.isApart, isFalse);
      expect(frame.toSend, 0);
    });

    test('the neck thins and parts half way', () {
      expect(at(100).waist, greaterThan(at(200).waist));
      expect(at(279).isApart, isFalse);
      expect(at(279).waist, closeTo(0.6, 0.05));
      expect(at(280).isApart, isTrue);
      expect(at(280).hasNeck, isFalse);
      // Held back by 16 until it does.
      expect(at(280).pill.right, closeTo(-27 - 16, 0.01));
      expect(at(280).entry, closeTo(0.35, 1e-6));
    });

    test('the pill springs past its place once', () {
      // cos passes zero at u = 1 / 10.4 s.
      expect(at(280 + 96).pill.right, closeTo(-27, 0.1));
      expect(at(280 + 150).pill.right, greaterThan(-27));
      expect(at(560).pill.right, closeTo(-27, 0.5));
    });

    test('ends as the send button and the strip', () {
      final frame = at(560);
      expect(frame.radius, closeTo(19, 0.001));
      expect(frame.circleAlpha, 0);
      expect(frame.toSend, 1);
      expect(frame.pill.left, closeTo(-303, 1.5));
      expect(frame.pill.height, closeTo(32, 0.6));
      expect(frame.entry, 1);
      expect(at(9999).pill, place);
    });

    test('from wherever the circle is it goes to the button', () {
      RecordDropFrame moved(int milliseconds) => RecordDropFrame.at(
        ms(milliseconds),
        preview.drop!,
        from: const Offset(-60, -20),
        radius: 41,
        strip: place,
      );
      expect(moved(0).centre, const Offset(-60, -20));
      expect(moved(348).centre.distance, lessThan(0.01));
    });
  });

  group('the button for once', () {
    RecordOnceFrame at(int milliseconds, {required bool isOn}) =>
        RecordOnceFrame.at(ms(milliseconds), preview.once!, isOn: isOn);

    test('stands over the pause', () {
      const pill = Rect.fromLTRB(-18, -118, 18, -82);
      expect(
        preview.once!.rectOver(pill),
        const Rect.fromLTRB(-18, -166, 18, -130),
      );
    });

    test('its ring turns away as the disc fills', () {
      final rest = at(9999, isOn: false);
      expect((rest.disc, rest.ring, rest.ringTurn), (0, 1, 0));
      final on = at(9999, isOn: true);
      expect(on.discAlpha, 1);
      expect(on.disc, 1);
      expect(on.ringAlpha, 0);
      final half = at(96, isOn: true);
      expect(half.discAlpha, closeTo(0.5, 0.001));
      expect(half.ringAlpha, closeTo(0.5, 0.001));
      expect(half.ringTurn, greaterThan(45));
    });

    test('off again it goes back, with no grains', () {
      expect(at(100, isOn: true).grains, greaterThan(0));
      expect(at(400, isOn: true).grains, 0);
      expect(at(100, isOn: false).grains, 0);
    });
  });
}
