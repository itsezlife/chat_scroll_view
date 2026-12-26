/// The voice row: where its parts stand per platform, its width, what it
/// draws in each state, what a position tick repaints, and a host's own
/// parts and look.
///
/// **Seam:** `MessageMediaPolicy.layout` and `MessageMediaView` in a chat
/// list over fakes (`RowChat`); observed through the laid-out rects and the
/// pixels drawn.
library;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';

import '../support/media_scopes.dart';
import '../support/row_chat.dart';

final _presets = <String, MessageMediaPolicy>{
  'android': const MessageMediaPolicy.android(),
  'ios': const MessageMediaPolicy.ios(),
  'desktop': const MessageMediaPolicy.desktop(),
  'web': MessageMediaPolicy.web(platform: TargetPlatform.macOS),
};

const _id = MediaItemId('a');

MediaItem _voice({
  Duration duration = const Duration(seconds: 13),
  Waveform? waveform,
}) => MediaItemFixtures.voice(id: 'a', duration: duration, waveform: waveform);

MediaItem _flat() => MediaItem(
  id: _id,
  kind: MediaItemKind.voice,
  descriptor: const ContentDescriptor(
    key: ContentKey.document('flat'),
    duration: Duration(seconds: 13),
  ),
);

(MediaLayout, MediaFileRow) _laid(
  MessageMediaPolicy policy, {
  MediaItem? item,
  bool button = false,
  double available = 300,
  MediaLayoutChrome chrome = MediaLayoutChrome.none,
  bool outgoing = false,
}) {
  final layout = policy.layout(
    MediaLayoutInput(
      text: MediaScopes.text,
      items: [item ?? _voice()],
      availableWidth: available,
      displaySize: const Size(1200, 900),
      chrome: chrome,
      isOutgoing: outgoing,
      transcripts: {if (button) _id: const MediaTranscript()},
    ),
  );
  return (layout, (layout.blocks.single as MediaBlock$FileStack).rows.single);
}

MessageMediaPolicy _with(
  MessageMediaPolicy base,
  MediaVoiceRowPolicy Function(MediaVoiceRowPolicy voice) change,
) => base.copyWith(rows: base.rows.copyWith(voice: change(base.rows.voice)));

void main() {
  group('V-42, P-50 geometry', () {
    // Height, control, waveform left and top, clock.
    const places = {
      'android': (68.0, Rect.fromLTWH(10, 8, 44, 44), 66.0, 15.0, (63.0, 39.5)),
      'ios': (68.0, Rect.fromLTWH(10, 10, 44, 44), 64.0, 14.0, (63.0, 35.0)),
      'desktop': (60.0, Rect.fromLTWH(12, 8, 44, 44), 67.0, 10.5, (67.0, 34.0)),
      'web': (64.0, Rect.fromLTWH(12, 8, 48, 48), 73.0, 9.5, (72.0, 35.5)),
    };
    for (final MapEntry(key: name, value: policy) in _presets.entries) {
      test('$name: the control, the waveform over the time', () {
        final (layout, row) = _laid(policy);
        final voice = row.voice!;
        expect((
          layout.size.height,
          row.control,
          voice.waveform.left,
          voice.waveform.top,
          (voice.clock.left, voice.clock.top),
        ), places[name]);
        expect(row.time, voice.clock);
        expect(row.seek!.left, voice.waveform.left);
        expect(row.seek!.right, voice.waveform.right);
      });

      test('$name: the transcribe button takes its room from the waveform or '
          'widens the row', () {
        final look = policy.rows.transcript;
        final (_, plain) = _laid(policy);
        final (layout, row) = _laid(policy, button: true);
        final button = row.voice!.transcriptButton!;
        expect(plain.voice!.transcriptButton, isNull);
        expect(button.size, look.button);
        expect(button.left, greaterThan(row.voice!.waveform.right));
        expect(button.right, lessThanOrEqualTo(layout.size.width));
      });
    }

    test('android: the width is 156, the time and the clock, and 252 at '
        'most; the marks of an own message add nothing', () {
      const android = MessageMediaPolicy.android();
      double width({bool outgoing = false, double time = 0}) => _laid(
        android,
        outgoing: outgoing,
        chrome: MediaLayoutChrome(timeWidth: time),
      ).$1.size.width;
      final clock = _laid(android).$2.voice!.clock.width;
      expect(width(), 156 + clock);
      expect(width(time: 30), 156 + clock + 30);
      expect(width(time: 50, outgoing: true), 156 + clock + 30);
      expect(width(time: 500), 252);
    });

    test('android: a 13 s row with the button, measured: 35 bars', () {
      const android = MessageMediaPolicy.android();
      final (_, row) = _laid(
        _with(
          android,
          (voice) => voice.copyWith(
            look: voice.look.copyWith(
              // The measured block, whatever the test font's clock.
              width: const MediaVoiceRowWidth.text(base: 1000, most: 216.4),
            ),
          ),
        ),
        button: true,
      );
      final waveform = row.voice!.waveform;
      expect(waveform.width, closeTo(107.4, 0.01));
      expect(android.rows.voice.bars.countIn(waveform.width), 35);
      expect(row.voice!.transcriptButton!.left, closeTo(177.4, 0.01));
    });

    test('ios: the width grows with the length from 2 s to 30 s', () {
      const ios = MessageMediaPolicy.ios();
      double width(int seconds) => _laid(
        ios,
        item: _voice(duration: Duration(seconds: seconds)),
      ).$1.size.width;
      // 120 and 17 of insets; 300 less 36.
      expect(width(1), 137);
      expect(width(2), 137);
      expect(width(16), closeTo((137 + 264) / 2, 1e-9));
      expect(width(30), 264);
      expect(width(300), 264);
    });

    test('desktop: all 100 bars where they fit', () {
      const desktop = MessageMediaPolicy.desktop();
      final (_, wide) = _laid(desktop, available: 600);
      expect(wide.voice!.waveform.width, 300);
      final (_, narrow) = _laid(desktop, available: 280);
      expect(narrow.voice!.waveform.width, 280 - 67 - 9);
    });

    test('web: the waveform is as wide as its length says', () {
      double width(int seconds) => _laid(
        _presets['web']!,
        available: 600,
        item: _voice(duration: Duration(seconds: seconds)),
      ).$2.voice!.waveform.width;
      expect(width(10), 190);
      expect(width(51), closeTo(51 / 60 * 256, 1e-9));
      expect(width(90), 256);
    });

    test('the dot follows the time, on its middle', () {
      final (_, row) = _laid(const MessageMediaPolicy.android());
      final dot = row.voice!.dotAt(30);
      expect(dot.size, const Size(6, 6));
      expect(dot.center.dx, 63 + 30 + 6);
      expect(dot.center.dy, row.voice!.clock.center.dy);
    });
  });

  group('drawn', () {
    late RowChat chat;
    setUp(() => chat = RowChat(length: const Duration(seconds: 13)));

    Finder key(String name) => find.byKey(ValueKey(name));

    for (final MapEntry(key: name, value: policy) in _presets.entries) {
      testWidgets('$name: each part stands where the layout put it', (
        tester,
      ) async {
        await chat.pump(
          tester,
          items: [_voice()],
          policy: policy,
          contentOpened: false,
        );
        final origin = tester.getTopLeft(find.byType(MediaVoiceRowCell));
        final row = tester
            .widget<MediaVoiceRowCell>(find.byType(MediaVoiceRowCell))
            .row;
        expect(tester.getRect(key('voice-disc')), row.control.shift(origin));
        expect(
          tester.getRect(find.byType(MediaWaveformView)),
          row.voice!.waveform.shift(origin),
        );
        expect(
          tester.getRect(key('voice-dot')).left - origin.dx,
          greaterThan(row.voice!.clock.left),
        );
      });
    }

    testWidgets('V-24: the dot is there until the message is opened', (
      tester,
    ) async {
      await chat.pump(tester, items: [_voice()], contentOpened: false);
      expect(key('voice-dot'), findsOneWidget);
      expect(
        tester
            .widget<MediaWaveformView>(find.byType(MediaWaveformView))
            .unlistened,
        isTrue,
      );
      await chat.pump(tester, items: [_voice()]);
      expect(key('voice-dot'), findsNothing);
      await chat.pump(
        tester,
        items: [_voice()],
        contentOpened: false,
        isOutgoing: true,
      );
      expect(key('voice-dot'), findsOneWidget);
      expect(
        tester
            .widget<MediaWaveformView>(find.byType(MediaWaveformView))
            .unlistened,
        isFalse,
      );
    });

    testWidgets('a position tick builds nothing', (tester) async {
      await chat.pump(tester, items: [_voice()]);
      chat.playback.put(
        _id,
        const MediaPlaybackState.active(
          MediaPlaybackPhase.paused,
          position: Duration(milliseconds: 1000),
        ),
      );
      await tester.pumpAndSettle();
      final row = find.byType(MediaVoiceRowCell);
      final elements = [
        for (final element
            in find
                .descendant(of: row, matching: find.bySubtype<Widget>())
                .evaluate())
          (element, element.widget),
      ];
      expect(elements, isNotEmpty);
      chat.playback.put(
        _id,
        const MediaPlaybackState.active(
          MediaPlaybackPhase.paused,
          position: Duration(milliseconds: 1400),
        ),
      );
      final render = tester.renderObject(
        find.descendant(
          of: find.byType(MediaWaveformView),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(render.debugNeedsPaint, isTrue);
      await tester.pump();
      for (final (element, widget) in elements) {
        expect(identical(element.widget, widget), isTrue);
      }
    });

    testWidgets('an item without a waveform draws flat, 2 high', (
      tester,
    ) async {
      await chat.pump(tester, items: [_flat()]);
      final view = find.byType(MediaWaveformView);
      final rect = tester.getRect(view);
      expect(view, findsOneWidget);
      final middle = await _pixel(tester, rect.topLeft + const Offset(1, 8));
      final above = await _pixel(tester, rect.topLeft + const Offset(1, 5));
      expect(middle, isNot(above));
    });

    testWidgets('V-43: an item heard once has its mark', (tester) async {
      await chat.pump(
        tester,
        items: [MediaItemFixtures.voice(id: 'a', lifetime: MediaLifetime.once)],
      );
      final disc = tester.getRect(key('voice-disc'));
      final mark = tester.getRect(key('voice-once'));
      expect(mark.center, disc.center + const Offset(16, 16));
      expect(mark.size, const Size(20, 20));
      final digit = tester.widget<Text>(find.text('1'));
      expect(digit.style!.fontFamily, isNot('monospace'));
      expect(digit.style!.decoration, isNot(TextDecoration.underline));
    });

    testWidgets('the level moves only while the item plays', (tester) async {
      await chat.pump(tester, items: [_voice()]);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      chat.playback
        ..put(_id, const MediaPlaybackState.active(MediaPlaybackPhase.playing))
        ..putLevel(_id, const MediaPlaybackLevel(1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.binding.hasScheduledFrame, isTrue);
      chat.playback.put(
        _id,
        const MediaPlaybackState.active(MediaPlaybackPhase.paused),
      );
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('sent just now, its bars come in from the start, once', (
      tester,
    ) async {
      chat.state.noteSent(_id);
      await chat.pump(tester, items: [_voice()], isOutgoing: true);
      expect(chat.state.takeSent(_id), isFalse);
      expect(
        tester
            .widget<MediaWaveformView>(find.byType(MediaWaveformView))
            .appears,
        isTrue,
      );
      await tester.pumpAndSettle();
    });

    testWidgets('while it downloads the clock tells the bytes on the desktop '
        'and the length elsewhere', (tester) async {
      await chat.pump(
        tester,
        items: [_voice()],
        policy: const MessageMediaPolicy.desktop(),
      );
      chat.producer.attempts.last.transfer(1024, 4096);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('KB'), findsOneWidget);
      await chat.pump(tester, items: [_voice()]);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('00:13'), findsOneWidget);
    });

    testWidgets('a mirrored row starts at the right', (tester) async {
      await chat.pump(
        tester,
        items: [_voice()],
        policy: const MessageMediaPolicy.desktop(),
        direction: TextDirection.rtl,
      );
      final row = tester.getRect(find.byType(MediaVoiceRowCell));
      expect(
        tester.getRect(key('voice-disc')).right,
        closeTo(row.right - 12, 1e-6),
      );
      expect(
        tester
            .widget<MediaWaveformView>(find.byType(MediaWaveformView))
            .mirrored,
        isTrue,
      );
    });
  });

  group('a host with another design', () {
    late RowChat chat;
    setUp(() => chat = RowChat());

    testWidgets('puts its own builder in place of any part, at its place', (
      tester,
    ) async {
      const names = [
        'level',
        'control',
        'waveform',
        'clock',
        'dot',
        'once',
        'speed',
        'transcript',
      ];
      Widget Function(BuildContext, MediaCellData, Widget) own(String name) =>
          (context, data, stock) => SizedBox.expand(key: ValueKey(name));
      final policy = _with(
        const MessageMediaPolicy.android(),
        (voice) => voice.copyWith(
          speed: voice.speed.copyWith(onRow: true),
          slots: MediaVoiceRowSlots(
            level: own('level'),
            control: own('control'),
            waveform: own('waveform'),
            clock: own('clock'),
            dot: own('dot'),
            onceMark: own('once'),
            speedButton: own('speed'),
            transcriptButton: own('transcript'),
          ),
        ),
      );
      await chat.pump(
        tester,
        items: [_voice()],
        policy: policy,
        contentOpened: false,
        transcripts: {_id: const MediaTranscript()},
      );
      for (final name in names) {
        expect(
          find.byKey(ValueKey(name)),
          name == 'once' ? findsNothing : findsOneWidget,
          reason: name,
        );
      }
      expect(find.byType(MediaWaveformView), findsNothing);
      await chat.pump(
        tester,
        items: [MediaItemFixtures.voice(id: 'a', lifetime: MediaLifetime.once)],
        policy: policy,
      );
      expect(find.byKey(const ValueKey('once')), findsOneWidget);
    });

    testWidgets('changes the sizes, the bars, the motion and the glyph', (
      tester,
    ) async {
      final policy = _with(
        const MessageMediaPolicy.android(),
        (voice) => voice.copyWith(
          bars: voice.bars.copyWith(width: 4, gap: 2, maxHeight: 24),
          level: const MediaRowLevel(MediaLevelSource.none),
          look: voice.look.copyWith(
            metrics: voice.look.metrics.copyWith(
              height: 90,
              control: const Rect.fromLTWH(20, 10, 60, 60),
            ),
            width: const MediaVoiceRowWidth.bars(least: 280),
            replaceMorph: true,
          ),
        ),
      );
      await chat.pump(tester, items: [_voice()], policy: policy);
      final cell = find.byType(MediaVoiceRowCell);
      expect(tester.getSize(cell), const Size(300, 90));
      expect(
        tester.getSize(find.byKey(const ValueKey('voice-disc'))),
        const Size(60, 60),
      );
      expect(tester.getSize(find.byType(MediaWaveformView)).height, 24);
      expect(find.byKey(const ValueKey('voice-morph')), findsNothing);
      expect(find.byType(MediaStatusControl), findsOneWidget);
    });

    testWidgets('builds the whole cell', (tester) async {
      await chat.pump(
        tester,
        items: [_voice()],
        policy: const MessageMediaPolicy.android().copyWith(
          cells: MediaCellBuilders(voice: (context, data) => const Text('own')),
        ),
      );
      expect(find.text('own'), findsOneWidget);
    });
  });
}

Future<Color> _pixel(WidgetTester tester, Offset at) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byType(RepaintBoundary).first,
  );
  final data = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final bytes = await image.toByteData();
    final index = (at.dy.floor() * image.width + at.dx.floor()) * 4;
    image.dispose();
    return [for (var i = 0; i < 4; i++) bytes!.getUint8(index + i)];
  });
  return Color.fromARGB(data![3], data[0], data[1], data[2]);
}
