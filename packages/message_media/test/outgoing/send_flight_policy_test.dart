/// What flies into its row from how far, and where to while the list moves.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatScrollController;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

void main() {
  // Rows of 50 in a list of 600.
  SendFlightDistance at(double left, {bool isAtEnd = false}) =>
      SendFlightDistance(isAtEnd: isAtEnd, left: left, row: 50, list: 600);

  final places = <String, SendFlightDistance>{
    'at the end': at(50, isAtEnd: true),
    'a little up': at(149),
    'three rows up': at(150),
    'under a list up': at(599),
    'far up': at(600),
  };

  const text = SendFlightKind.text;
  const media = SendFlightKind.media;
  const voice = SendFlightKind.voice;
  const round = SendFlightKind.round;

  // Which kinds fly, by platform and place.
  const table = <String, (SendFlightPolicy, Map<String, Set<SendFlightKind>>)>{
    'Android': (
      SendFlightPolicy.android(),
      {
        'at the end': {text, media, voice, round},
        'a little up': {text, media, voice, round},
        'three rows up': {text, media, round},
        'under a list up': {text, media, round},
        'far up': {media, round},
      },
    ),
    'iOS': (
      SendFlightPolicy.ios(),
      {
        'at the end': {text, media, voice, round},
        'a little up': {media},
        'three rows up': {media},
        'under a list up': {media},
        'far up': {media},
      },
    ),
    'desktop': (
      SendFlightPolicy.desktop(),
      {
        'at the end': {text, media},
        'a little up': {text, media},
        'three rows up': {text, media},
        'under a list up': {text, media},
        'far up': {text, media},
      },
    ),
    'web': (
      SendFlightPolicy.web(),
      {
        'at the end': {text, media, round},
        'a little up': {},
        'three rows up': {},
        'under a list up': {},
        'far up': {},
      },
    ),
  };

  for (final MapEntry(key: name, value: (policy, rows)) in table.entries) {
    for (final MapEntry(key: place, value: kinds) in rows.entries) {
      test('$name, $place', () {
        expect({
          for (final kind in SendFlightKind.values)
            if (policy.of(kind).reach.reaches(places[place]!)) kind,
        }, kinds);
      });
    }
  }

  test('a voice follows its row on Android, all else goes to its place', () {
    for (final (policy, _) in table.values) {
      for (final kind in SendFlightKind.values) {
        expect(
          policy.of(kind).aim,
          kind == voice && policy == const SendFlightPolicy.android()
              ? SendFlightAim.row
              : SendFlightAim.place,
        );
      }
    }
  });

  test('the preset is the platform\'s, and the web is none of them', () {
    SendFlightPolicy of(TargetPlatform platform, {bool isWeb = false}) =>
        SendFlightPolicy.platform(platform: platform, isWeb: isWeb);
    expect(of(TargetPlatform.android), const SendFlightPolicy.android());
    expect(of(TargetPlatform.iOS), const SendFlightPolicy.ios());
    expect(of(TargetPlatform.macOS), const SendFlightPolicy.desktop());
    expect(
      of(TargetPlatform.android, isWeb: true),
      const SendFlightPolicy.web(),
    );
  });

  testWidgets('a course reads the scope of a host: its rule, and where the '
      'rows are now', (tester) async {
    final scroll = ChatScrollController();
    final slide = ValueNotifier<double>(120);
    addTearDown(scroll.dispose);
    addTearDown(slide.dispose);

    Future<(bool, Rect)> course(SendFlightRule rule) async {
      final part = GlobalKey();
      late SendFlightCourse course;
      await tester.pumpWidget(
        SendFlightScope(
          key: UniqueKey(),
          scroll: scroll,
          rowSlide: slide,
          policy: const SendFlightPolicy.android().copyWith(voice: rule),
          child: Center(
            child: Builder(
              builder: (context) {
                course = SendFlightCourse.of(context, voice);
                return SizedBox(key: part, width: 50, height: 50);
              },
            ),
          ),
        ),
      );
      return (
        course.reaches(part.currentContext!),
        course.aimAt(const Rect.fromLTWH(0, 500, 50, 50)),
      );
    }

    const drawn = Rect.fromLTWH(0, 500, 50, 50);
    const place = Rect.fromLTWH(0, 380, 50, 50);
    expect(
      await course(
        const SendFlightRule(SendFlightReach.rows(3), aim: SendFlightAim.row),
      ),
      (true, drawn),
    );
    expect(await course(const SendFlightRule(SendFlightReach.rows(2))), (
      false,
      place,
    ));
    // The list was not at its end.
    expect(await course(const SendFlightRule(SendFlightReach.atEnd())), (
      false,
      place,
    ));
    expect(await course(const SendFlightRule(SendFlightReach.never())), (
      false,
      place,
    ));
  });

  testWidgets('without a scope what has a flight flies to where the row is', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox(key: ValueKey('row')));
    final context = tester.element(find.byKey(const ValueKey('row')));
    final course = SendFlightCourse.of(context, voice);
    const drawn = Rect.fromLTWH(0, 500, 50, 50);
    expect(course.reaches(context), isTrue);
    expect(course.aimAt(drawn), drawn);
  });
}
