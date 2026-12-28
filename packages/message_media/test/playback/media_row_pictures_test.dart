/// Whether a row can show an item's moving picture now, and what the row and
/// another surface show by it.
///
/// **Seam:** `MediaRowPictures` alone, then the rows of a mounted chat list
/// that report to it, and `MediaPictureView` as another surface.
library;

import 'dart:async';

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';

import '../support/row_chat.dart';

const _id = MediaItemId('round');
const _pictureKey = ValueKey('round-picture');
const _loopKey = ValueKey('round-loop');

void main() {
  test('one row has the picture at a time: the first that shows', () {
    final pictures = MediaRowPictures();
    addTearDown(pictures.dispose);
    final (a, b) = (Object(), Object());
    var changes = 0;
    pictures.canShow(_id).addListener(() => changes++);
    expect(pictures.canShow(_id).value, isFalse);
    pictures
      ..report(a, _id, shows: true)
      ..report(b, _id, shows: true);
    expect(pictures.has(a, _id), isTrue);
    expect(pictures.has(b, _id), isFalse);
    pictures.report(a, _id, shows: false);
    expect(pictures.has(b, _id), isTrue);
    expect(changes, 1);
    pictures.withdraw(b);
    expect(pictures.canShow(_id).value, isFalse);
    expect(changes, 2);
  });

  group('a row', () {
    late RowChat chat;
    late MediaRowPictures pictures;
    setUp(() {
      chat = RowChat();
      pictures = chat.pictures = MediaRowPictures();
      addTearDown(pictures.dispose);
    });

    Future<void> play(WidgetTester tester, {int count = 1}) async {
      await chat.pump(tester, items: [MediaItemFixtures.round()], count: count);
      chat.playback
        ..toggle(_id)
        ..putPicture(_id, (context) => const SizedBox.expand());
      await tester.pump();
      await tester.pump();
    }

    testWidgets('that shows has the picture; under another screen it has '
        'not, and holds its frame', (tester) async {
      await play(tester);
      expect(pictures.canShow(_id).value, isTrue);
      expect(find.byKey(_pictureKey), findsOneWidget);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) =>
                const ColoredBox(color: Color(0xFF000000)),
          ),
        ),
      );
      for (var at = 0; at < 30; at++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(pictures.canShow(_id).value, isFalse);
      expect(find.byKey(_pictureKey, skipOffstage: false), findsNothing);
      expect(find.byKey(_loopKey, skipOffstage: false), findsOneWidget);
      navigator.pop();
      for (var at = 0; at < 30; at++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(pictures.canShow(_id).value, isTrue);
      expect(find.byKey(_pictureKey), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(pictures.canShow(_id).value, isFalse);
    });

    testWidgets('tells where its picture is, and keeps it for what flies out '
        'of it', (tester) async {
      expect(pictures.rectOf(_id), isNull);
      await play(tester);
      final rect = tester.getRect(find.byKey(_loopKey));
      expect(pictures.rectOf(_id)!.center, rect.center);
      expect(pictures.rectOf(_id)!.width, lessThanOrEqualTo(rect.width));
      expect(pictures.rectOf(_id)!.width, greaterThan(100));
      final was = pictures.rectOf(_id);
      await tester.pumpWidget(const SizedBox());
      expect(pictures.canShow(_id).value, isFalse);
      expect(pictures.rectOf(_id), was);
    });

    testWidgets('of a surface that never shows rows has it never', (
      tester,
    ) async {
      chat.showsPictures = false;
      await play(tester);
      expect(pictures.canShow(_id).value, isFalse);
      expect(find.byKey(_pictureKey), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('another surface holds what it is given until the picture is '
      'there', (tester) async {
    final playback = FakeMediaItemPlayback();
    addTearDown(playback.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaItemPlaybackScope(
          playback: playback,
          child: const MediaPictureView(
            itemId: _id,
            standIn: Text('last frame'),
          ),
        ),
      ),
    );
    expect(find.text('last frame'), findsOneWidget);
    playback.putPicture(_id, (context) => const Text('player'));
    await tester.pump();
    expect(find.text('player'), findsOneWidget);
    playback.putPicture(_id, null);
    await tester.pump();
    expect(find.text('player'), findsNothing);
    expect(find.text('last frame'), findsOneWidget);
  });
}
