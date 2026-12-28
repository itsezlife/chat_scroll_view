/// The row of a message whose media went once it was opened: the line, and the
/// turn into it.
///
/// **Seam:** `SpentMediaRow` alone under the chrome's scopes, and
/// `StandaloneSenderRunLayout` over a source of messages.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _style = SpentMediaStyle(fill: Colors.black, text: Colors.white);
const _content = Key('content');
const _row = Key('row');

Widget _host(
  MessageRowForm form, {
  SpentMediaStyle style = _style,
  ChromeMotionSpeed speed = ChromeMotionSpeed.normal,
  bool isRussian = false,
  Widget Function(BuildContext context, MessageRowForm$Spent form)? line,
}) => MaterialApp(
  home: ChromeThemeScope(
    palette: const ChromePalette.dark(),
    child: ChromeStringsScope(
      strings: isRussian
          ? ChromeStringsPresets.russian
          : ChromeStringsPresets.english,
      child: ChromeMotionScope(
        speed: speed,
        child: ChromeTextRoot(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SpentMediaRow(
              key: _row,
              form: form,
              style: style,
              lineBuilder: line,
              child: const SizedBox(
                key: _content,
                height: 200,
                width: double.infinity,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  const spent = MessageRowForm.spent(MediaItemKind.voice);

  group('what the row is', () {
    MediaItem item(MediaItemKind kind, MediaLifetime lifetime) => MediaItem(
      id: const MediaItemId('1.0'),
      descriptor: const ContentDescriptor(key: ContentKey.document('a')),
      kind: kind,
      lifetime: lifetime,
    );
    for (final kind in [
      MediaItemKind.photo,
      MediaItemKind.video,
      MediaItemKind.voice,
      MediaItemKind.round,
    ]) {
      test('a ${kind.value}: its content, and the line once it is gone', () {
        final media = [item(kind, MediaLifetime.once)];
        expect(
          MessageRowForm.of(media, isGone: false),
          const MessageRowForm.content(),
        );
        expect(
          MessageRowForm.of(media, isGone: true),
          MessageRowForm.spent(kind),
        );
        expect(
          MessageRowForm.of([item(kind, MediaLifetime.none)], isGone: true),
          const MessageRowForm.content(),
          reason: 'it stays',
        );
      });
    }
  });

  testWidgets('each kind has its words, in either language', (tester) async {
    for (final (kind, en, ru) in const [
      (MediaItemKind.photo, 'Photo has expired', 'Истёкшая фотография'),
      (MediaItemKind.video, 'Video has expired', 'Истёкшее видео'),
      (
        MediaItemKind.voice,
        'Expired voice message',
        'Истёкшее голосовое сообщение',
      ),
      (MediaItemKind.round, 'Expired video message', 'Истёкшее видеосообщение'),
    ]) {
      await tester.pumpWidget(_host(MessageRowForm.spent(kind)));
      expect(find.text(en), findsOneWidget);
      await tester.pumpWidget(
        _host(MessageRowForm.spent(kind), isRussian: true),
      );
      expect(find.text(ru), findsOneWidget);
    }
    expectChromeText(tester, within: find.byKey(_row));
  });

  testWidgets('a row on the screen gives up its height as the line comes in, '
      'its end standing still', (tester) async {
    await tester.pumpWidget(_host(const MessageRowForm.content()));
    expect(tester.getSize(find.byKey(_row)).height, 200);
    final end = tester.getRect(find.byKey(_row)).bottom;

    await tester.pumpWidget(_host(spent));
    final heights = <double>[];
    for (var i = 0; i < 5; i++) {
      heights.add(tester.getSize(find.byKey(_row)).height);
      expect(tester.getRect(find.byKey(_row)).bottom, end);
      expect(find.text('Expired voice message'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(heights.first, 200);
    for (var i = 1; i < heights.length; i++) {
      expect(heights[i], lessThan(heights[i - 1]));
    }
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byKey(_row)).height, lessThan(40));
    expect(find.byKey(_content), findsNothing);
  });

  testWidgets('a row built spent, and one under an instant motion, is the line '
      'at once', (tester) async {
    await tester.pumpWidget(_host(spent));
    expect(find.byKey(_content), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(const SizedBox());
    const still = ChromeMotionSpeed.instant;
    await tester.pumpWidget(
      _host(const MessageRowForm.content(), speed: still),
    );
    await tester.pumpWidget(_host(spent, speed: still));
    expect(find.byKey(_content), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a host has another look, time and line', (tester) async {
    const style = SpentMediaStyle(
      fill: Colors.red,
      text: Colors.white,
      radius: 3,
      turn: Duration(seconds: 1),
    );
    await tester.pumpWidget(
      _host(const MessageRowForm.content(), style: style),
    );
    await tester.pumpWidget(_host(spent, style: style));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.hasRunningAnimations, isTrue);
    final box = tester.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(SpentMediaLine),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      box.decoration,
      BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(3)),
    );
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      _host(spent, line: (context, form) => Text('gone: ${form.kind.value}')),
    );
    expect(find.text('gone: voice'), findsOneWidget);
    expect(find.byType(SpentMediaLine), findsNothing);
  });

  test('a line stands alone among the sender runs', () async {
    final source = _Chat()..seedBoundaries(oldestKnownId: 0, newestKnownId: 4);
    addTearDown(source.dispose);
    // ignore: invalid_use_of_internal_member
    source.requestChunks(0, 0);
    await pumpEventQueue();
    final changes = ValueNotifier(2);
    addTearDown(changes.dispose);
    final layout = StandaloneSenderRunLayout(
      standsAlone: (message) => message.id == changes.value,
      changes: changes,
    );
    List<(bool, bool)> runs() => [
      for (var id = 0; id < 5; id++)
        switch (layout.resolve(dataSource: source, messageId: id)) {
          final run => (run.isFirstInSenderRun, run.isLastInSenderRun),
        },
    ];
    expect(runs(), [
      (true, false),
      (false, true),
      (true, true),
      (true, false),
      (false, true),
    ]);
    var told = 0;
    void listener() => told++;
    layout.addListener(listener);
    changes.value = 9;
    layout.removeListener(listener);
    expect(told, 1);
    expect(runs()[2], (false, false));
  });
}

/// Five messages of one sender.
final class _Chat extends ChatDataSource {
  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => [for (var id = fromId; id <= toId && id < 5; id++) _Message(id)];
}

final class _Message implements IChatMessage {
  _Message(this.id);

  @override
  final int id;

  @override
  String get sender => 'Ann';

  @override
  final DateTime createdAt = DateTime(2026);

  @override
  DateTime get updatedAt => createdAt;
}
