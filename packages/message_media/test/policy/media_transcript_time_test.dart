/// Where the message's time goes under an open transcript: beside its last
/// line, or on a line of its own, with every width the time has; and what is
/// seen of the text while the bubble is on its way to that.
///
/// **Seam:** `MessageMediaPolicy.layout` of a real input, and the
/// `MediaTranscriptBox` it gives.
library;

import 'dart:math' as math;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

import '../support/media_scopes.dart';

void main() {
  const policies = {
    'android': MessageMediaPolicy.android(),
    'ios': MessageMediaPolicy.ios(),
    'desktop': MessageMediaPolicy.desktop(),
  };

  MediaLayout layoutOf(
    MessageMediaPolicy policy, {
    required MediaItem item,
    required String text,
    double timeWidth = 30,
    Size? timeLine,
    bool reactionsBelow = false,
  }) => policy.layout(
    MediaLayoutInput(
      items: [item],
      availableWidth: 384,
      maxContentWidth: 300,
      displaySize: const Size(384, 832),
      text: MediaScopes.text,
      reactionsBelow: reactionsBelow,
      transcripts: {
        item.id: MediaTranscript(text: MediaTranscriptText.heard(text)),
      },
      chrome: MediaLayoutChrome(timeWidth: timeWidth, timeLine: timeLine),
    ),
  );

  MediaTranscriptBox boxOf(MediaLayout layout) =>
      layout.blocks.single.rows.single.transcriptBox!;

  double lineOf(MessageMediaPolicy policy) => math.max(
    14,
    MediaScopes.text
        .measureOf(
          TextSpan(
            text: 'i',
            style: policy.rows.transcript.type.over(MediaScopes.text.style),
          ),
        )
        .height,
  );

  for (final MapEntry(key: name, value: policy) in policies.entries) {
    for (final item in [MediaItemFixtures.voice(), MediaItemFixtures.round()]) {
      test(
        '$name, a ${item.kind == MediaItemKind.round ? 'round video' : 'voice'}: the time has room at any length',
        () {
          final type = policy.rows.transcript.type;
          // The time alone; with its status; with the edited mark; with a
          // failed message's badge.
          for (final time in [30.0, 47.0, 84.0, 98.0]) {
            final places = <bool>{};
            for (var length = 1; length < 80; length++) {
              final text = 'i' * length;
              final box = boxOf(
                layoutOf(
                  policy,
                  item: item,
                  text: text,
                  timeLine: Size(time, 14),
                ),
              );
              final last = MediaScopes.text
                  .measureOf(
                    TextSpan(
                      text: text,
                      style: type.over(MediaScopes.text.style),
                    ),
                    maxWidth: box.rect.width,
                    maxLines: 100,
                  )
                  .lastWidth!;
              places.add(box.time != null);
              switch (box.time) {
                case final beside?:
                  expect(beside.width, time + type.timeGap);
                  expect(
                    last + beside.width,
                    lessThanOrEqualTo(box.rect.width),
                  );
                  expect(box.below, closeTo(type.insets.bottom, 1e-6));
                case null:
                  expect(
                    last + type.timeGap + time,
                    greaterThan(box.rect.width),
                    reason: 'a line of its own only without room beside',
                  );
                  expect(
                    box.below,
                    closeTo(type.insets.bottom + lineOf(policy), 1e-6),
                  );
              }
            }
            expect(places, {true, false});
          }
        },
      );
    }

    test('$name: with reactions under it the time is theirs', () {
      final box = boxOf(
        layoutOf(
          policy,
          item: MediaItemFixtures.voice(),
          text: 'i' * 79,
          reactionsBelow: true,
        ),
      );
      expect(box.time, isNull);
      expect(
        box.below,
        closeTo(policy.rows.transcript.type.insets.bottom, 1e-6),
      );
    });
  }

  test('the size on a line is the time alone unless the host tells', () {
    expect(
      const MediaLayoutChrome(timeWidth: 30, timeHeight: 13).timeLine,
      const Size(30, 13),
    );
  });

  group('while the bubble grows', () {
    // Three lines of 20 with the time on the last, in a stack 200 wide that
    // is 100 high once it is open.
    const box = MediaTranscriptBox(
      rect: Rect.fromLTWH(10, 30, 180, 60),
      across: 200,
      below: 10,
      time: Size(50, 20),
    );
    const ltr = TextDirection.ltr;
    const rtl = TextDirection.rtl;

    test('at its size, or larger, all of it is seen where it is', () {
      expect(box.shownIn(const Rect.fromLTWH(0, 0, 200, 100), ltr), isNull);
      expect(box.shownIn(const Rect.fromLTWH(0, 0, 230, 140), ltr), isNull);
      expect(box.shiftIn(const Rect.fromLTWH(0, 0, 200, 100), rtl), 0);
    });

    test('the lines it has no room for are not seen, nor the corner of the '
        'time', () {
      final shown = box.shownIn(const Rect.fromLTWH(0, 0, 200, 80), ltr)!;
      expect(shown.contains(const Offset(170, 19)), isTrue);
      expect(shown.contains(const Offset(170, 21)), isFalse, reason: 'corner');
      expect(shown.contains(const Offset(129, 39)), isTrue);
      expect(shown.contains(const Offset(129, 41)), isFalse);
    });

    test('a narrower stack takes the ends of the lines', () {
      const stack = Rect.fromLTWH(0, 0, 160, 100);
      final shown = box.shownIn(stack, ltr)!;
      expect(shown.contains(const Offset(139, 10)), isTrue);
      expect(shown.contains(const Offset(141, 10)), isFalse);
      expect(shown.contains(const Offset(91, 50)), isFalse, reason: 'corner');
      expect(box.shiftIn(stack, ltr), 0);
    });

    test('right to left the lines keep to the right', () {
      const stack = Rect.fromLTWH(0, 0, 160, 100);
      final shown = box.shownIn(stack, rtl)!;
      expect(shown.contains(const Offset(41, 10)), isTrue);
      expect(shown.contains(const Offset(39, 10)), isFalse);
      expect(shown.contains(const Offset(89, 50)), isFalse, reason: 'corner');
      expect(box.shiftIn(stack, rtl), -40);
    });

    test('before there is any room nothing is seen', () {
      final shown = box.shownIn(const Rect.fromLTWH(0, 0, 200, 20), ltr)!;
      expect(shown.getBounds().isEmpty, isTrue);
    });
  });
}
