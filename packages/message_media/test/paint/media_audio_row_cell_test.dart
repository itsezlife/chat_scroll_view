/// The audio form of the file row: where its parts stand per platform, what
/// they say, the cover, the control, the seek line and the clock over a fake
/// playback, and a host's own look.
///
/// **Seam:** `MessageMediaPolicy.layout` and `MessageMediaView` over a
/// `ContentAssetScope` whose producer is a fake, under a
/// `MediaItemPlaybackScope` with `FakeMediaItemPlayback`; observed through
/// the laid-out rects and what is drawn.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

import '../support/media_scopes.dart';

final _presets = <String, MessageMediaPolicy>{
  'android': const MessageMediaPolicy.android(),
  'ios': const MessageMediaPolicy.ios(),
  'desktop': const MessageMediaPolicy.desktop(),
  'web': MessageMediaPolicy.web(platform: TargetPlatform.macOS),
};

const _id = MediaItemId('a');

MediaItem _audio({
  String id = 'a',
  String? title = 'Morning',
  String? performer = 'The Larks',
  String? fileName = 'morning.mp3',
  ContentKey? cover,
}) => MediaItemFixtures.audio(
  id: id,
  title: title,
  performer: performer,
  fileName: fileName,
  cover: cover,
);

MediaItem _file(String id) => MediaItem(
  id: MediaItemId(id),
  kind: MediaItemKind.file,
  descriptor: ContentDescriptor(
    key: ContentKey.document(id),
    fileName: '$id.zip',
    byteSize: 2048,
  ),
);

void main() {
  late FakeAssetProducer producer;
  late ContentAssetScope scope;
  late FakeMediaItemPlayback playback;

  setUp(() {
    producer = FakeAssetProducer();
    scope = ContentAssetScope.withMedia(producer: producer);
    playback = FakeMediaItemPlayback(
      length: const Duration(minutes: 3, seconds: 20),
    );
    addTearDown(scope.dispose);
    addTearDown(playback.dispose);
  });

  MediaLayout layoutOf(MessageMediaPolicy policy, List<MediaItem> items) =>
      policy.layout(
        MediaLayoutInput(
          text: MediaScopes.text,
          items: items,
          availableWidth: 364,
        ),
      );

  List<MediaFileRow> rowsOf(MediaLayout layout) => [
    for (final block in layout.blocks)
      if (block case MediaBlock$FileStack(:final rows)) ...rows,
  ];

  Future<void> pump(
    WidgetTester tester,
    MessageMediaPolicy policy,
    List<MediaItem> items, {
    MediaFileRowColors? colors,
    TextDirection direction = TextDirection.ltr,
    bool plays = true,
  }) {
    final view = Align(
      alignment: Alignment.topLeft,
      child: RepaintBoundary(
        key: const ValueKey('shot'),
        child: MessageMediaView(
          layout: layoutOf(policy, items),
          items: items,
          policy: policy,
          fileRowColors: colors,
        ),
      ),
    );
    return tester.pumpWidget(
      MediaScopes.wrap(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: ContentAssetProvider(
              scope: scope,
              child: plays
                  ? MediaItemPlaybackScope(playback: playback, child: view)
                  : view,
            ),
          ),
        ),
      ),
    );
  }

  double opacityOf(WidgetTester tester, String key) =>
      tester.widget<AnimatedOpacity>(find.byKey(ValueKey(key))).opacity;

  MediaStatus statusOf(WidgetTester tester) => tester
      .widget<MediaStatusControl>(find.byType(MediaStatusControl))
      .status!;

  FakeAssetAttempt attemptOf(ContentKey key) => producer.attempts.firstWhere(
    (attempt) => attempt.request.key == key.mediaKey,
  );

  group('V-39 the row', () {
    // Name, info line at rest.
    const texts = {
      'android': ('Morning', 'The Larks'),
      'ios': ('Morning', 'The Larks'),
      'desktop': ('The Larks – Morning', '3:20, 3.1 MB'),
      'web': ('The Larks — Morning', '3:20 • 3.1 MB'),
    };
    for (final MapEntry(key: name, value: policy) in _presets.entries) {
      test('M-03 $name says the title, the performer and the size', () {
        final row = rowsOf(layoutOf(policy, [_audio()])).single;
        expect((row.nameText, row.infoText), texts[name]);
        expect(row.hasThumbnail, isFalse);
      });
    }

    test('M-03 android: 44 control, three lines, 78 high, 270 wide at '
        'least', () {
      final layout = layoutOf(const MessageMediaPolicy.android(), [_audio()]);
      final row = rowsOf(layout).single;
      expect(row.control, const Rect.fromLTWH(10, 11, 44, 44));
      expect(row.name.topLeft, const Offset(63, 11));
      expect(row.info.topLeft, const Offset(63, 33));
      expect(row.time!.topLeft, const Offset(63, 55));
      expect(layout.blocks.single.cells.single.rect.height, 78);
      expect(layout.size.width, greaterThanOrEqualTo(270));
      // The seek line is centred on the performer's place.
      expect(row.seek!.center.dy, row.info.center.dy);
      expect(row.seek!.height, 30);
      expect(row.seek!.left, 63);
    });

    test('M-03 iOS and the desktop keep the file row of a file without a '
        'picture', () {
      for (final policy in const [
        MessageMediaPolicy.ios(),
        MessageMediaPolicy.desktop(),
      ]) {
        final layout = layoutOf(policy, [_audio()]);
        final row = rowsOf(layout).single;
        expect(row.control, policy.fileStack.plain.leading);
        expect(row.name.left, policy.fileStack.plain.textLeft);
        expect(row.time, isNull);
        expect(row.seek, isNull, reason: 'M-05: no seek line');
      }
    });

    test('M-03 web: 48 control in a 64 row, the bar after the clock', () {
      final layout = layoutOf(_presets['web']!, [_audio()]);
      final row = rowsOf(layout).single;
      expect(row.control.size, const Size(48, 48));
      expect(row.name.left, 72);
      expect(layout.blocks.single.cells.single.rect.height, 64);
      expect(row.seek!.left, greaterThan(row.info.left + 8));
      expect(row.seek!.right, row.info.right);
    });

    test(
      'groups as files do: rows meet, the stack keeps its outer margins',
      () {
        final layout = layoutOf(const MessageMediaPolicy.android(), [
          _audio(id: 'a'),
          _audio(id: 'b'),
          _audio(id: 'c'),
        ]);
        final cells = layout.blocks.single.cells;
        final rows = rowsOf(layout);
        expect([for (final cell in cells) cell.rect.height], [72, 66, 72]);
        expect(cells[1].rect.top, cells[0].rect.bottom);
        expect(cells[2].rect.top, cells[1].rect.bottom);
        expect([for (final row in rows) row.control.top], [11, 5, 5]);
        expect([for (final row in rows) row.time!.top], [55, 49, 49]);
      },
    );

    test('an audio beside files leaves their rows as they were', () {
      for (final policy in _presets.values) {
        final files = [_file('x'), _file('y')];
        final before = policy.fileStack.layout(
          files,
          MediaLayoutInput(
            text: MediaScopes.text,
            items: files,
            availableWidth: 364,
          ),
          top: 0,
          topSide: MediaNeighbour.bubbleEdge,
          bottomSide: MediaNeighbour.bubbleEdge,
          isLastBlock: true,
        );
        expect(rowsOf(layoutOf(policy, files)), before.rows);
        final mixed = layoutOf(policy, [_file('x'), _audio(), _file('y')]);
        final row = rowsOf(mixed).first;
        expect(row.leading, before.rows.first.leading);
        expect(row.name.topLeft, before.rows.first.name.topLeft);
        expect(row.seek, isNull);
      }
    });
  });

  group('what a track is called', () {
    test('M-02 without a title it is the file name', () {
      for (final MapEntry(key: name, value: policy) in _presets.entries) {
        final row = rowsOf(
          layoutOf(policy, [_audio(title: null, performer: null)]),
        ).single;
        expect(row.nameText, 'morning.mp3', reason: name);
      }
    });

    test("without either, the host's word, or the file's kind", () {
      final item = _audio(title: null, performer: null, fileName: null);
      const base = MessageMediaPolicy.android();
      expect(
        rowsOf(layoutOf(base, [item])).single.nameText,
        MediaScopes.strings.fileKind,
      );
      final worded = base.copyWith(
        rows: base.rows.copyWith(
          audio: base.rows.audio.copyWith(
            words: const MediaAudioWords(
              unknownTitle: 'No title',
              unknownPerformer: 'No one',
            ),
          ),
        ),
      );
      final row = rowsOf(layoutOf(worded, [item])).single;
      expect((row.nameText, row.infoText), ('No title', 'No one'));
    });

    test('M-02 without a performer the second line is the size', () {
      final row = rowsOf(
        layoutOf(const MessageMediaPolicy.ios(), [_audio(performer: null)]),
      ).single;
      expect(row.infoText, '3.1 MB');
    });
  });

  group('the control', () {
    testWidgets('plays and pauses by the playback, whatever the file is, and '
        'stands in the disc without a cover', (tester) async {
      await pump(tester, const MessageMediaPolicy.android(), [_audio()]);

      expect(statusOf(tester).icon, MediaStatusIcon.play);
      expect(find.byKey(const ValueKey('audio-cover')), findsNothing);
      expect(
        tester.getRect(find.byKey(const ValueKey('audio-disc'))),
        const Rect.fromLTWH(10, 11, 44, 44),
      );

      playback.toggle(_id);
      await tester.pump();
      expect(statusOf(tester).icon, MediaStatusIcon.pause);
      await tester.pumpAndSettle();
    });

    testWidgets('offers the download where all of the file is needed', (
      tester,
    ) async {
      const base = MessageMediaPolicy.android();
      final whole = base.copyWith(
        rows: base.rows.copyWith(
          audio: base.rows.audio.copyWith(needsWholeFile: true),
        ),
      );
      await pump(tester, whole, [_audio()]);
      attemptOf(const ContentKey.document('a')).awaitingUser();
      await tester.pump();

      expect(statusOf(tester).icon, MediaStatusIcon.download);
    });

    testWidgets('M-04 the cover is drawn under the scrim once it is here, '
        'and not where the policy takes none', (tester) async {
      const cover = ContentKey.document('cover');
      await pump(tester, const MessageMediaPolicy.android(), [
        _audio(cover: cover),
      ]);
      expect(find.byKey(const ValueKey('audio-scrim')), findsNothing);

      attemptOf(cover).advance(AssetStage.full);
      await tester.pump();
      expect(find.byKey(const ValueKey('audio-cover')), findsOneWidget);
      final scrim = tester.widget<DecoratedBox>(
        find.byKey(const ValueKey('audio-scrim')),
      );
      expect(
        (scrim.decoration as BoxDecoration).color,
        const Color(0x64000000),
      );

      const base = MessageMediaPolicy.android();
      await pump(
        tester,
        base.copyWith(
          rows: base.rows.copyWith(
            audio: base.rows.audio.copyWith(cover: false),
          ),
        ),
        [_audio(cover: cover)],
      );
      expect(find.byKey(const ValueKey('audio-cover')), findsNothing);
    });

    testWidgets('without a playback above it, it shows the item idle', (
      tester,
    ) async {
      await pump(tester, const MessageMediaPolicy.android(), [
        _audio(),
      ], plays: false);
      expect(statusOf(tester).icon, MediaStatusIcon.play);
      expect(find.text('0:00 / 3:20'), findsOneWidget);
    });
  });

  group('M-05 the seek line and the clock', () {
    testWidgets('android: the line takes the performer\'s place while the '
        'track is a slot\'s, over 100 ms', (tester) async {
      await pump(tester, const MessageMediaPolicy.android(), [_audio()]);
      expect(opacityOf(tester, 'audio-seek'), 0);
      expect(opacityOf(tester, 'audio-info'), 1);

      playback.toggle(_id);
      await tester.pump();
      expect(opacityOf(tester, 'audio-seek'), 1);
      expect(opacityOf(tester, 'audio-info'), 0);
      final swap = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey('audio-seek')),
      );
      expect(swap.duration, const Duration(milliseconds: 100));

      playback.tick(const Duration(seconds: 65));
      await tester.pump();
      expect(find.text('1:05 / 3:20'), findsOneWidget);

      playback.put(_id, const MediaPlaybackState.idle());
      await tester.pump();
      expect(opacityOf(tester, 'audio-seek'), 0);
      await tester.pumpAndSettle();
    });

    testWidgets('ios: neither a line nor a clock', (tester) async {
      await pump(tester, const MessageMediaPolicy.ios(), [_audio()]);
      playback.toggle(_id);
      await tester.pump();
      expect(find.byType(MediaSeekBar), findsNothing);
      expect(find.text('The Larks'), findsOneWidget);
      expect(find.textContaining('3:20'), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('desktop: the clock in the size\'s place while active', (
      tester,
    ) async {
      await pump(tester, const MessageMediaPolicy.desktop(), [_audio()]);
      expect(find.text('3:20, 3.1 MB'), findsOneWidget);
      playback.toggle(_id);
      await tester.pump();
      expect(find.text('0:00 / 3:20'), findsOneWidget);
      expect(find.text('3:20, 3.1 MB'), findsNothing);
      expect(find.byType(MediaSeekBar), findsNothing);
      await tester.pumpAndSettle();
    });

    testWidgets('web: the clock and the line once started; a paused track at '
        'its start shows the size again', (tester) async {
      await pump(tester, _presets['web']!, [_audio()]);
      expect(find.text('3:20 • 3.1 MB'), findsOneWidget);
      playback
        ..toggle(_id)
        ..tick(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text('0:05'), findsOneWidget);
      expect(opacityOf(tester, 'audio-seek'), 1);
      playback
        ..toggle(_id)
        ..seek(_id, 0);
      await tester.pump();
      expect(find.text('3:20 • 3.1 MB'), findsOneWidget);
      expect(opacityOf(tester, 'audio-seek'), 0);
      await tester.pumpAndSettle();
    });

    testWidgets('a line that tells the size tells the bytes as they come; a '
        'performer stays', (tester) async {
      for (final (policy, shows) in const [
        (MessageMediaPolicy.desktop(), true),
        (MessageMediaPolicy.android(), false),
      ]) {
        await pump(tester, policy, [_audio()]);
        attemptOf(const ContentKey.document('a')).transfer(1024, 2048);
        await tester.pump();
        expect(
          find.textContaining('1.0 KB'),
          shows ? findsOneWidget : findsNothing,
          reason: policy.family.name,
        );
      }
    });

    testWidgets('a tick rebuilds nothing but a clock whose text changed', (
      tester,
    ) async {
      var built = 0;
      const base = MessageMediaPolicy.android();
      await pump(
        tester,
        base.copyWith(
          cells: base.cells.copyWith(
            audio: (context, data) {
              built++;
              return MediaAudioRowCell.builder(context, data);
            },
          ),
        ),
        [_audio()],
      );
      playback.toggle(_id);
      await tester.pumpAndSettle();
      final before = built;
      final status = tester.widget(find.byType(MediaStatusControl));
      playback.tick(const Duration(milliseconds: 200));
      await tester.pump();
      expect(built, before);
      expect(tester.widget(find.byType(MediaStatusControl)), same(status));
      expect(
        find.text('0:00 / 3:20'),
        findsOneWidget,
        reason: 'the second has not passed',
      );
    });

    testWidgets('the bar paints the played, the buffered and the rest, from '
        'the right in a mirrored row', (tester) async {
      const colors = MediaFileRowColors(
        disc: Color(0xFF0000FF),
        seekPlayed: Color(0xFFFF0000),
        seekBuffered: Color(0xFF00FF00),
        seekTrack: Color(0xFF00FFFF),
      );
      const base = MessageMediaPolicy.android();
      for (final mirrored in [false, true]) {
        final policy = base.copyWith(
          fileStack: base.fileStack.copyWith(mirrorsInRtl: mirrored),
        );
        await pump(
          tester,
          policy,
          [_audio()],
          colors: colors,
          direction: mirrored ? TextDirection.rtl : TextDirection.ltr,
        );
        playback.put(
          _id,
          const MediaPlaybackState.active(
            MediaPlaybackPhase.paused,
            position: Duration(seconds: 50),
            duration: Duration(seconds: 200),
            buffered: MediaTimeRange(Duration.zero, Duration(seconds: 100)),
          ),
        );
        await tester.pumpAndSettle();
        final bar = tester.getRect(find.byType(MediaSeekBar));
        final shot = await _Shot.of(tester);
        Color at(double share) => shot.at(
          Offset(
            mirrored
                ? bar.right - bar.width * share
                : bar.left + bar.width * share,
            bar.center.dy,
          ),
        );
        expect(at(0.1), colors.seekPlayed);
        expect(at(0.4), colors.seekBuffered);
        expect(at(0.8), colors.seekTrack);
      }
    });
  });

  group("a host's own row", () {
    testWidgets('another look, line and sources come from the policy alone', (
      tester,
    ) async {
      const base = MessageMediaPolicy.ios();
      final own = base.copyWith(
        rows: base.rows.copyWith(
          audio: base.rows.audio.copyWith(
            info: MediaAudioInfo.lengthAndSize,
            lengthAndSizeSeparator: ' · ',
            clock: const MediaRowClock(active: MediaClockForm.remaining),
            timeLine: true,
            seekLine: const MediaSeekLine(
              seek: MediaRowSeek(reach: MediaSeekReach.active),
              thickness: 6,
              thumbRadius: 0,
              touchHeight: 20,
            ),
            look: const MediaAudioRowLook(
              metrics: MediaFileRowMetrics(
                height: 90,
                leading: Rect.fromLTWH(20, 10, 60, 60),
                textLeft: 100,
                trailingPadding: 0,
                nameTop: 4,
                infoTop: 30,
                linkTop: 60,
              ),
              minWidth: 350,
            ),
          ),
        ),
      );
      await pump(tester, own, [_audio()]);
      expect(
        tester.getSize(find.byType(MediaAudioRowCell)),
        const Size(350, 94),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('audio-disc'))),
        const Rect.fromLTWH(20, 10, 60, 60),
      );
      expect(find.text('3:20 · 3.1 MB'), findsOneWidget);
      playback
        ..toggle(_id)
        ..tick(const Duration(seconds: 20));
      await tester.pump();
      expect(find.text('3:00'), findsOneWidget);
      expect(tester.getSize(find.byType(MediaSeekBar)).height, 20);
      await tester.pumpAndSettle();
    });

    testWidgets('another widget takes the audio slot; files keep theirs', (
      tester,
    ) async {
      const base = MessageMediaPolicy.android();
      await pump(
        tester,
        base.copyWith(
          cells: base.cells.copyWith(
            audio: (context, data) => Text('own ${data.fileRow!.nameText}'),
          ),
        ),
        [_audio(), _file('x')],
      );
      expect(find.text('own Morning'), findsOneWidget);
      expect(find.byType(MediaRowCell), findsOneWidget);
    });

    testWidgets('its status slot builds the play control', (tester) async {
      const base = MessageMediaPolicy.android();
      await pump(
        tester,
        base.copyWith(
          chrome: base.chrome.copyWith(
            statusControl: (context, data, state, stock) =>
                ColoredBox(color: const Color(0xFF123456), child: stock),
          ),
        ),
        [_audio()],
      );
      expect(
        find.ancestor(
          of: find.byType(MediaStatusControl),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is ColoredBox && widget.color == const Color(0xFF123456),
          ),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('texts start from the chrome typography', (tester) async {
    await pump(tester, const MessageMediaPolicy.android(), [_audio()]);
    final context = tester.element(find.byType(MediaAudioRowCell));
    final base = ChromeTypography.of(context);
    for (final text in ['Morning', 'The Larks', '0:00 / 3:20']) {
      final style = tester.widget<Text>(find.text(text)).style!;
      expect(style.fontFamily, base.fontFamily, reason: text);
      expect(style.decoration, isNot(TextDecoration.underline), reason: text);
    }
  });
}

/// What the view drew, by pixel.
final class _Shot {
  const _Shot._(this.width, this.bytes);

  static Future<_Shot> of(WidgetTester tester) async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot')),
    );
    final image = await boundary.toImage();
    final bytes = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    );
    final shot = _Shot._(image.width, bytes!);
    image.dispose();
    return shot;
  }

  final int width;
  final ByteData bytes;

  Color at(Offset point) {
    final at = (point.dy.floor() * width + point.dx.floor()) * 4;
    return Color.fromARGB(
      bytes.getUint8(at + 3),
      bytes.getUint8(at),
      bytes.getUint8(at + 1),
      bytes.getUint8(at + 2),
    );
  }
}
