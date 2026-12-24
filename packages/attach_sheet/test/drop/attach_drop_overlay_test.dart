/// The cards over the chat while files are dragged over it.
///
/// **Seam:** [AttachDropOverlay] over a scripted drop source: where the cards
/// lie, how they come and go, what a drop does, and what a host can change.
library;

import 'dart:math' as math;

import 'package:attach_sheet/attach_sheet.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

const _photos = DropOffer(items: [DropOfferItem(name: 'a.jpg', size: 1)]);
const _pdf = DropOffer(items: [DropOfferItem(name: 'a.pdf', size: 1)]);

// The region is 400 by 600: the cards are 360 by 270 at 20 and 310.
const _onFiles = Offset(200, 100);
const _onMedia = Offset(200, 400);
const _inGap = Offset(200, 300);

IntakeFile _file(String name) =>
    IntakeFile(source: IntakeSource.path('/p/$name'), name: name, size: 1);

final class _Rig {
  _Rig(this.tester);

  final WidgetTester tester;
  final source = FakeDropSource();
  final drops = <(String, DropZoneId)>[];
  final refused = <DropRefusal>[];

  Future<void> pump({
    DropZonePolicy? zones,
    DropZoneStyle? style,
    DropZoneCardBuilder? cardBuilder,
    AttachSheetPolicy policy = const AttachSheetPolicy.desktop(),
    AttachTokens? tokens,
    ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
    Size size = const Size(400, 600),
    int? maxFileBytes,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ChromeThemeScope(
          palette: const ChromePalette.light(),
          attach: tokens,
          child: ChromeMotionScope(
            speed: speed,
            child: ChromeStringsScope(
              strings: ChromeStringsPresets.english,
              child: AttachDropOverlay(
                source: source,
                policy: policy,
                zones: zones,
                style: style,
                cardBuilder: cardBuilder,
                maxFileBytes: maxFileBytes,
                onRefused: (reason, _) => refused.add(reason),
                onDrop: (files, zone) =>
                    drops.add((files.map((f) => f.name).join(','), zone.id)),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> enter(DropOffer offer, [Offset? at]) async {
    source.add(DropEnter(offer, position: at));
    await tester.pump();
  }

  Finder card(DropZoneId id) => find.byKey(ValueKey(id));

  double get opacity =>
      tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value;

  Color colorOf(String text) =>
      tester.widget<Text>(find.text(text)).style!.color!;
}

void main() {
  final tokens = AttachTokens.fromPalette(const ChromePalette.light());

  group('where the cards lie', () {
    testWidgets('two: 20 from the edges and 20 apart', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_photos, _onFiles);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(rig.card(DropZoneId.files)),
        const Rect.fromLTWH(20, 20, 360, 270),
      );
      expect(
        tester.getRect(rig.card(DropZoneId.media)),
        const Rect.fromLTWH(20, 310, 360, 270),
      );
      expectChromeText(tester);
    });

    testWidgets('one has the whole height, and they follow the region', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_pdf, _onFiles);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(rig.card(DropZoneId.files)),
        const Rect.fromLTWH(20, 20, 360, 560),
      );
      await rig.pump(size: const Size(300, 200));
      await tester.pump();
      expect(
        tester.getRect(rig.card(DropZoneId.files)),
        const Rect.fromLTWH(20, 20, 260, 160),
      );
      final text = tester.getRect(find.text('to send them as documents'));
      expect(text.width, lessThanOrEqualTo(240), reason: 'shrinks to fit');
    });

    testWidgets('the two lines stand in the middle, 72 from the top of the '
        'first to the bottom of the second', (tester) async {
      final rig = _Rig(tester);
      await rig.pump(size: const Size(900, 600));
      await rig.enter(_photos, _onFiles);
      await tester.pumpAndSettle();
      final title = tester.getRect(find.text('Drop images here'));
      final line = tester.getRect(
        find.text('to send them without compression'),
      );
      expect(line.bottom - title.top, 72);
      expect((title.top + line.bottom) / 2, 155);
      expect(title.center.dx, 450);
    });

    testWidgets('where the words of one do not fit, all shrink alike', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump(size: const Size(900, 600));
      await rig.enter(_photos, _onFiles);
      await tester.pumpAndSettle();
      const lines = [
        'Drop images here',
        'to send them without compression',
        'Drop photos here',
        'to send them in a quick way',
      ];
      double width(String text) => tester.getRect(find.text(text)).width;
      final whole = {for (final line in lines) line: width(line)};
      final widest = whole.values.reduce(math.max);

      // The cards are 40 narrower than the region, the words 20 more.
      const room = 200.0;
      await rig.pump(size: const Size(room + 60, 600));
      await tester.pumpAndSettle();
      for (final line in lines) {
        expect(
          width(line) / whole[line]!,
          closeTo(room / widest, 1e-3),
          reason: line,
        );
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('a region with no room for them throws nothing', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump(size: const Size(30, 30));
      await rig.enter(_photos, Offset.zero);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('coming and going', () {
    testWidgets('they fade in together over 200 ms, linear', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      expect(find.byType(DropZoneCard), findsNothing);
      await rig.enter(_photos, _inGap);
      expect(rig.opacity, 0);
      await tester.pump(const Duration(milliseconds: 50));
      expect(rig.opacity, closeTo(0.25, 1e-6));
      await tester.pump(const Duration(milliseconds: 150));
      expect(rig.opacity, 1);
    });

    testWidgets('a leave fades them out, a return goes on from there', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_photos, _onFiles);
      await tester.pumpAndSettle();
      rig.source.add(const DropLeave());
      await tester.pump();
      expect(rig.opacity, 1);
      await tester.pump(const Duration(milliseconds: 120));
      expect(rig.opacity, closeTo(0.4, 1e-6));
      expect(find.text('Drop photos here'), findsOneWidget);

      await rig.enter(_photos, _onFiles);
      expect(rig.opacity, closeTo(0.4, 1e-6), reason: 'no jump');
      await tester.pump(const Duration(milliseconds: 60));
      expect(rig.opacity, closeTo(0.7, 1e-6));

      rig.source.add(const DropLeave());
      await tester.pumpAndSettle();
      expect(find.byType(DropZoneCard), findsNothing);
    });

    testWidgets('a drag that comes back with something else shows its own '
        'cards at once, in the same fade', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_photos, _onFiles);
      await tester.pumpAndSettle();
      rig.source.add(const DropLeave());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await rig.enter(_pdf, _onFiles);
      expect(rig.opacity, closeTo(0.5, 1e-6));
      expect(find.byType(DropZoneCard), findsOneWidget);
    });

    testWidgets('a drop hides them at once, before its files are read', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_photos, _onMedia);
      await tester.pumpAndSettle();
      rig.source.add(const DropRelease(position: _onMedia));
      await tester.pump();
      expect(find.byType(DropZoneCard), findsNothing);
      expect(rig.drops, isEmpty);
      rig.source.add(DropDone([_file('a.jpg')], position: _onMedia));
      expect(rig.drops.single.$2, DropZoneId.media);
    });

    testWidgets('a drop hides them at once also when its files are read before '
        'the next frame', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_photos, _onMedia);
      await tester.pumpAndSettle();
      rig.source
        ..add(const DropRelease(position: _onMedia))
        ..add(DropDone([_file('a.jpg')], position: _onMedia));
      await tester.pump();
      expect(find.byType(DropZoneCard), findsNothing);
      expect(rig.drops, hasLength(1));
    });

    testWidgets('they come again after a drop', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      rig.source.drop([_file('a.jpg')], at: _onMedia, offer: _photos);
      await tester.pumpAndSettle();
      await rig.enter(_photos, _onMedia);
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.opacity, closeTo(0.5, 1e-6));
      rig.source.add(const DropLeave());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(rig.opacity, closeTo(0.25, 1e-6), reason: 'a leave fades again');
      await tester.pumpAndSettle();
    });

    testWidgets('less motion: there and gone on the next frame', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump(speed: ChromeMotionSpeed.instant);
      await rig.enter(_photos, _onFiles);
      expect(rig.opacity, 1);
      expect(rig.colorOf('Drop images here'), tokens.dropTextTarget);
      rig.source.add(const DropOver(position: _onMedia));
      await tester.pump();
      await tester.pump();
      expect(rig.colorOf('Drop images here'), tokens.dropText);
      rig.source.add(const DropLeave());
      await tester.pump();
      await tester.pump();
      expect(find.byType(DropZoneCard), findsNothing);
    });

    testWidgets('a pointer that rests keeps them', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_photos, _onFiles);
      await tester.pump(const Duration(seconds: 10));
      expect(find.byType(DropZoneCard), findsNWidgets(2));
      expect(rig.opacity, 1);
    });

    testWidgets('an offer that gets better changes the cards at once', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(const DropOffer(items: [DropOfferItem()]), _onFiles);
      expect(find.byType(DropZoneCard), findsNWidgets(2));
      rig.source.add(const DropOver(offer: _pdf));
      await tester.pump();
      expect(find.byType(DropZoneCard), findsOneWidget);
      await tester.pumpAndSettle();
    });
  });

  group('the card under the pointer', () {
    testWidgets('its two lines take the accent over 200 ms, the others keep '
        'theirs', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_photos, _inGap);
      await tester.pumpAndSettle();
      expect(rig.colorOf('Drop images here'), tokens.dropText);
      rig.source.add(const DropOver(position: _onFiles));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        rig.colorOf('Drop images here'),
        Color.lerp(tokens.dropText, tokens.dropTextTarget, 0.5),
      );
      await tester.pumpAndSettle();
      expect(rig.colorOf('Drop images here'), tokens.dropTextTarget);
      expect(
        rig.colorOf('to send them without compression'),
        tokens.dropTextTarget,
      );
      expect(rig.colorOf('Drop photos here'), tokens.dropText);

      rig.source.add(const DropOver(position: _inGap));
      await tester.pumpAndSettle();
      expect(rig.colorOf('Drop images here'), tokens.dropText);
    });

    testWidgets('gaps and edges take nothing', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      for (final (at, isTaken) in const [
        (_onFiles, true),
        (_onMedia, true),
        (_inGap, false),
        (Offset(10, 100), false),
        (Offset(200, 10), false),
        (Offset(200, 590), false),
      ]) {
        expect(
          rig.source.answerTo(_photos, at),
          isTaken ? DropAnswer.take : DropAnswer.ignore,
          reason: '$at',
        );
        rig.drops.clear();
        rig.source.drop([_file('a.jpg')], at: at, offer: _photos);
        await tester.pumpAndSettle();
        expect(rig.drops, hasLength(isTaken ? 1 : 0), reason: '$at');
        expect(find.byType(DropZoneCard), findsNothing);
      }
      expect(
        rig.source.answerTo(_pdf, _inGap),
        DropAnswer.take,
        reason: 'one card',
      );
      expect(rig.refused, isEmpty, reason: 'a gap is no refusal');
    });
  });

  group('the drop', () {
    testWidgets('goes to the card it was let go on, whatever comes after', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump();
      await rig.enter(_photos, _onFiles);
      rig.source.add(const DropRelease(position: _onFiles));
      await tester.pump();
      await rig.pump(zones: const DropZonePolicy.none());
      rig.source.add(DropDone([_file('a.jpg')], position: _onFiles));
      expect(rig.drops.single, ('a.jpg', DropZoneId.files));
    });

    testWidgets('told of no place, goes by what it is', (tester) async {
      final rig = _Rig(tester);
      await rig.pump();
      for (final (name, zone) in [
        ('a.jpg', DropZoneId.media),
        ('a.pdf', DropZoneId.files),
      ]) {
        rig.source
          ..add(const DropEnter(DropOffer()))
          ..add(DropDone([_file(name)]));
        expect(rig.drops.last, (name, zone));
      }
      await tester.pumpAndSettle();
    });

    testWidgets('a file too large has no cards when its size is told; it is '
        'refused in words either way', (tester) async {
      final rig = _Rig(tester);
      await rig.pump(maxFileBytes: 0);
      await rig.enter(_photos, _onFiles);
      expect(find.byType(DropZoneCard), findsNothing);
      rig.source.drop([_file('a.jpg')], at: _onFiles, offer: _photos);
      expect(rig.refused, [DropRefusal.tooLarge]);
      rig.source.drop([_file('a.jpg')], at: _onFiles);
      expect(rig.refused, [DropRefusal.tooLarge, DropRefusal.tooLarge]);
      expect(rig.drops, isEmpty);
      await tester.pumpAndSettle();
    });
  });

  group('what a host changes', () {
    testWidgets('no cards where it takes nothing, also in mid-drag', (
      tester,
    ) async {
      final rig = _Rig(tester);
      await rig.pump(zones: const DropZonePolicy.none());
      await rig.enter(_photos, _onFiles);
      await tester.pumpAndSettle();
      expect(find.byType(DropZoneCard), findsNothing);
      rig.source.drop([_file('a.jpg')], at: _onFiles, offer: _photos);
      expect(rig.drops, isEmpty);
      expect(rig.refused, [DropRefusal.notHere]);
      await rig.enter(_photos, _onFiles);

      await rig.pump();
      await tester.pumpAndSettle();
      expect(find.byType(DropZoneCard), findsNWidgets(2));
      await rig.pump(zones: const DropZonePolicy.none());
      await tester.pumpAndSettle();
      expect(find.byType(DropZoneCard), findsNothing);
    });

    testWidgets('one case of a policy', (tester) async {
      final rig = _Rig(tester);
      await rig.pump(zones: const _PhotosOneWay());
      await rig.enter(_photos, _onFiles);
      expect(find.text('Into the album'), findsOneWidget);
      rig.source.add(const DropOver(offer: _pdf));
      await tester.pumpAndSettle();
      expect(find.text('to send them as documents'), findsOneWidget);
    });

    testWidgets('a value of the style, and a colour', (tester) async {
      final rig = _Rig(tester);
      await rig.pump(
        style: const DropZoneStyle.desktop().copyWith(
          insets: const EdgeInsets.all(8),
          gap: 4,
          radius: 16,
          title: const TextStyle(fontSize: 15),
          fade: const MotionSpec(Duration(milliseconds: 100), Curves.linear),
        ),
        tokens: tokens.copyWith(dropCard: const Color(0xFF112233)),
      );
      await rig.enter(_photos, _onFiles);
      await tester.pump(const Duration(milliseconds: 50));
      expect(rig.opacity, closeTo(0.5, 1e-6));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(rig.card(DropZoneId.files)),
        const Rect.fromLTWH(8, 8, 384, 290),
      );
      expect(
        tester.widget<Text>(find.text('Drop images here')).style!.fontSize,
        15,
      );
      final box = tester.widget<DecoratedBox>(
        find.descendant(
          of: rig.card(DropZoneId.files),
          matching: find.byType(DecoratedBox),
        ),
      );
      final look = box.decoration as BoxDecoration;
      expect(look.color, const Color(0xFF112233));
      expect(look.borderRadius, BorderRadius.circular(16));
    });

    testWidgets('a whole card, told whether it is the target', (tester) async {
      final rig = _Rig(tester);
      await rig.pump(
        cardBuilder: (context, zone, {required isTarget, required textScale}) =>
            Text(
              '${zone.id.value} $isTarget',
              style: const TextStyle(fontSize: 10),
            ),
      );
      await rig.enter(_photos, _onMedia);
      expect(find.text('files false'), findsOneWidget);
      expect(find.text('media true'), findsOneWidget);
      expect(
        tester.getSize(rig.card(DropZoneId.media)),
        const Size(360, 270),
        reason: 'in the place the style gives',
      );
      await tester.pumpAndSettle();
    });

    testWidgets("the web's own cards: a dashed line, 10 apart, and a fade on "
        'a drop too', (tester) async {
      final rig = _Rig(tester);
      await rig.pump(policy: const AttachSheetPolicy.web());
      await rig.enter(_photos, _onMedia);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(rig.card(DropZoneId.files)),
        const Rect.fromLTWH(20, 20, 360, 275),
      );
      expect(find.text('Drop files here to send them'), findsNWidgets(2));
      rig.source.add(const DropRelease(position: _onMedia));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(rig.opacity, closeTo(0.5, 1e-6));
      await tester.pumpAndSettle();
    });
  });

  test('a style copy keeps what is not named', () {
    const style = DropZoneStyle.web();
    expect(style.copyWith(), style);
    expect(style.copyWith(outline: () => null).outline, isNull);
    expect(style.copyWith(gap: 1), isNot(style));
  });
}

base class _PhotosOneWay extends DropZonePolicy$Desktop {
  const _PhotosOneWay();

  @override
  List<DropZone> zonesFor(
    DropContent content, {
    required DropOffer offer,
    required AttachDropStrings strings,
  }) => content == DropContent.photos
      ? const [
          DropZone(
            id: DropZoneId.media,
            title: 'Into the album',
            meaning: DropMeaning.media,
          ),
        ]
      : super.zonesFor(content, offer: offer, strings: strings);
}
