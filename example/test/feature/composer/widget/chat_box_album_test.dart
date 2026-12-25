import 'dart:math' as math;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_box_album.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  const box = 308.0;

  Future<BuildContext> pump(WidgetTester tester) async {
    late BuildContext inner;
    await tester.pumpWidget(
      MaterialApp(
        home: ChromeStringsScope(
          strings: ChromeStringsPresets.english,
          child: Builder(
            builder: (context) {
              inner = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    return inner;
  }

  // The places of a message with pictures of [sizes], in a bubble [width] wide.
  List<Rect> message(BuildContext context, List<Size> sizes, double width) {
    final layout = MessageMediaPolicy.forPlatform(TargetPlatform.macOS).layout(
      MediaLayoutInput(
        items: [
          for (final (index, size) in sizes.indexed)
            MediaItem(
              id: MediaItemId('$index'),
              kind: MediaItemKind.photo,
              descriptor: ContentDescriptor(
                key: ContentKey.document('$index'),
                size: ContentSize(size.width.round(), size.height.round()),
              ),
            ),
        ],
        availableWidth: width,
        text: MediaLayoutText.of(context),
      ),
    );
    return [
      for (final block in layout.blocks)
        if (block case MediaBlock$Mosaic(:final cells))
          for (final cell in cells) cell.rect,
    ];
  }

  const wide = Size(1600, 900);
  const tall = Size(900, 1600);
  const square = Size(1000, 1000);
  const panorama = Size(3000, 800);
  final ratios = <String, Size Function(int index)>{
    'wide': (_) => wide,
    'tall': (_) => tall,
    'square': (_) => square,
    'panoramas': (_) => panorama,
    'mixed': (index) => [wide, tall, square, panorama][index % 4],
    'a tall one first': (index) => index == 0 ? tall : wide,
  };

  for (final MapEntry(key: name, value: ratio) in ratios.entries) {
    testWidgets('$name: two to ten are in the box as in the message', (
      tester,
    ) async {
      final context = await pump(tester);
      final slots = ChatBoxAlbum.slotsOf(
        context,
        MessageMediaPolicy.forPlatform(TargetPlatform.macOS),
        family: const AttachSheetPolicy.desktop(),
      );
      for (var count = 2; count <= 10; count++) {
        final sizes = List.generate(count, ratio);
        final group = slots.groupLayout!(sizes, box);
        final sent = message(context, sizes, 600);
        expect(group.places, hasLength(count));
        expect(sent, hasLength(count));

        final bounds = group.places.reduce((a, b) => a.expandToInclude(b));
        final whole = sent.reduce((a, b) => a.expandToInclude(b));
        final scale = bounds.width / whole.width;
        expect(bounds.width, lessThanOrEqualTo(box));
        expect(bounds.center.dx, moreOrLessEquals(box / 2, epsilon: 0.5));
        expect(group.height, bounds.height);
        for (var i = 0; i < count; i++) {
          final place = group.places[i].shift(-bounds.topLeft);
          final cell = sent[i].shift(-whole.topLeft);
          // Both are in whole pixels.
          for (final (a, b) in [
            (place.left, cell.left),
            (place.top, cell.top),
            (place.right, cell.right),
            (place.bottom, cell.bottom),
          ]) {
            expect(
              a,
              moreOrLessEquals(b * scale, epsilon: 2),
              reason: '$count, $i',
            );
          }
        }
      }
    });
  }

  testWidgets('pictures not read yet have their places', (tester) async {
    final context = await pump(tester);
    final slots = ChatBoxAlbum.slotsOf(
      context,
      MessageMediaPolicy.forPlatform(TargetPlatform.macOS),
      family: const AttachSheetPolicy.desktop(),
    );
    final group = slots.groupLayout!([null, null, null], box);
    expect(group.places.every((place) => !place.isEmpty), isTrue);
    expect(math.max(group.height, 0), greaterThan(100));
  });

  testWidgets('the web keeps its strip and its look', (tester) async {
    final context = await pump(tester);
    final slots = ChatBoxAlbum.slotsOf(
      context,
      MessageMediaPolicy.web(),
      family: const AttachSheetPolicy.web(),
    );
    expect(slots.groupLayout, isNull);
    expect(slots.spoiler, isNull);
  });

  testWidgets('particles move over a hidden picture, and stand still with '
      'less motion', (tester) async {
    final context = await pump(tester);
    final slots = ChatBoxAlbum.slotsOf(
      context,
      MessageMediaPolicy.forPlatform(TargetPlatform.macOS),
      family: const AttachSheetPolicy.desktop(),
    );
    const item = AttachItem(
      id: AttachItemId('a'),
      source: AttachSource.captured('a'),
      kind: AttachKind.photo,
    );
    for (final (speed, moves) in [
      (ChromeMotionSpeed.normal, true),
      (ChromeMotionSpeed.instant, false),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: ChromeMotionScope(
            speed: speed,
            child: Builder(builder: (context) => slots.spoiler!(context, item)),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, moves);
      expect(find.byType(MediaSpoilerParticles), findsOneWidget);
    }
  });
}
