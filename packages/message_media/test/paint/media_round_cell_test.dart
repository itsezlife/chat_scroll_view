/// The round video's row: the silent loop, what it shows as its item plays,
/// what holds the picture meanwhile, its marks, the row it becomes with its
/// transcript, and a host's own parts.
///
/// **Seam:** `MessageMediaView` in a chat list over fakes (`RowChat`);
/// observed through what is mounted, its rects, and the pictures a fake
/// player hands over.
library;

import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeIcon, ChromeIconId;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';
import 'package:message_media/src/paint/media_round_painters.dart';
import 'package:mpx_core/mpx_core.dart';

import '../support/row_chat.dart';

const _id = MediaItemId('round');
const _android = MessageMediaPolicy.android();
const _ios = MessageMediaPolicy.ios();
const _desktop = MessageMediaPolicy.desktop();
final _web = MessageMediaPolicy.web(platform: TargetPlatform.macOS);
final _all = <String, MessageMediaPolicy>{
  'android': _android,
  'ios': _ios,
  'desktop': _desktop,
  'web': _web,
};

const _ringKey = ValueKey('round-ring');
const _clockKey = ValueKey('round-clock');
const _mutedKey = ValueKey('round-muted');
const _dotKey = ValueKey('round-dot');
const _loopKey = ValueKey('round-loop');
const _pictureKey = ValueKey('round-picture');
const _scanKey = ValueKey('round-scan');
const _controlKey = ValueKey('round-control');
const _onceKey = ValueKey('once-mark');

final _video = MediaItem(
  id: const MediaItemId('video'),
  kind: MediaItemKind.video,
  descriptor: const ContentDescriptor(
    key: ContentKey.document('video'),
    size: ContentSize(320, 180),
    duration: Duration(seconds: 3),
  ),
);

MessageMediaPolicy _with(
  MediaRoundRowPolicy Function(MediaRoundRowPolicy round) change, {
  MessageMediaPolicy base = _android,
}) => base.copyWith(rows: base.rows.copyWith(round: change(base.rows.round)));

void main() {
  late RowChat chat;
  setUp(() => chat = RowChat());

  Future<void> mount(
    WidgetTester tester, {
    MessageMediaPolicy policy = _android,
    MediaItem? item,
    bool contentOpened = true,
    Map<MediaItemId, MediaTranscript> transcripts = const {},
  }) async {
    await chat.pump(
      tester,
      items: [item ?? MediaItemFixtures.round()],
      policy: policy,
      contentOpened: contentOpened,
      transcripts: transcripts,
    );
    for (final attempt in chat.producer.attempts) {
      attempt.advance(AssetStage.full);
    }
    await tester.pump(const Duration(milliseconds: 400));
  }

  bool loopRuns(WidgetTester tester, [Finder? of]) =>
      TickerMode.valuesOf(tester.element(of ?? find.byKey(_loopKey))).enabled;

  ContentAssetView loop(WidgetTester tester) =>
      tester.widget(find.byKey(_loopKey));

  // A frame or more, never to the end of what does not end.
  Future<void> run(WidgetTester tester, int ms) async {
    for (var at = 0; at < ms; at += 20) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('P-53: at rest it is its silent loop with its length, and no '
      'ring', (tester) async {
    await mount(tester);
    expect(loop(tester).preset.isRound, isTrue);
    expect(loop(tester).preset.profile.animate, isTrue);
    expect(loopRuns(tester), isTrue);
    expect(find.byKey(_ringKey), findsNothing);
    expect(find.byKey(_controlKey), findsNothing);
    expect(find.text('00:08'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the ring never goes back while it plays, however the words of '
      'the player fall between the frames', (tester) async {
    await mount(tester);
    chat.playback.toggle(_id);
    await run(tester, 20);
    double ring() =>
        (tester.widget<CustomPaint>(find.byKey(_ringKey)).painter!
                as MediaRoundRingPainter)
            .motion
            .value
            .progress;
    var last = ring();
    const word = 50;
    for (var ms = 1; ms <= 1500; ms++) {
      if (ms % word == 0) {
        chat.playback.tick(const Duration(milliseconds: word));
      }
      if (ms % 11 != 0) {
        await tester.binding.delayed(const Duration(milliseconds: 1));
        continue;
      }
      await tester.pump(const Duration(milliseconds: 1));
      expect(ring(), greaterThanOrEqualTo(last), reason: '$ms ms');
      last = ring();
    }
    // A move of the user's takes it back at once.
    chat.playback.seek(_id, 0.02);
    await tester.pump(const Duration(milliseconds: 11));
    expect(ring(), lessThan(last));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('without autoplay it stands still under a play control', (
    tester,
  ) async {
    await mount(
      tester,
      policy: _android.copyWith(
        autoplay: _android.autoplay.copyWith(rounds: false),
      ),
    );
    expect(loop(tester).preset.profile.animate, isFalse);
    expect(find.byKey(_controlKey), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("it holds the loop's last frame until the player's picture is "
      'there, and loops again once the item left', (tester) async {
    await mount(tester);
    final element = tester.element(find.byKey(_loopKey));
    chat.playback.toggle(_id);
    await run(tester, 60);
    // The player has no picture yet: the loop stands, drawn, in the grown
    // circle, and nothing else covers it.
    expect(loopRuns(tester), isFalse);
    expect(loop(tester).holdsWhileTickersOff, isTrue);
    expect(find.byKey(_pictureKey), findsNothing);
    expect(tester.getSize(find.byKey(_loopKey)), const Size.square(272));
    await run(tester, 700);
    expect(find.byKey(_loopKey), findsOneWidget);

    chat.playback.putPicture(
      _id,
      (context) => const ColoredBox(color: Color(0xFF00FF00)),
    );
    await tester.pump();
    expect(find.byKey(_pictureKey), findsOneWidget);
    // It is over the loop, which stays the same element under it.
    expect(tester.element(find.byKey(_loopKey)), same(element));

    // The picture goes first: the frame is held again, no hole.
    chat.playback.putPicture(_id, null);
    await tester.pump();
    expect(find.byKey(_pictureKey), findsNothing);
    expect(loopRuns(tester), isFalse);
    chat.playback.put(_id, const MediaPlaybackState.idle());
    await run(tester, 400);
    expect(loopRuns(tester), isTrue);
    expect(find.byKey(_ringKey), findsNothing);
    expect(tester.element(find.byKey(_loopKey)), same(element));
    expect(tester.getSize(find.byKey(_loopKey)), const Size.square(180));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('where nothing plays pictures it stays a loop, ring and time '
      'over it', (tester) async {
    chat.playback.playsPictures = false;
    await mount(tester);
    chat.playback.toggle(_id);
    await run(tester, 100);
    expect(loopRuns(tester), isTrue);
    expect(find.byKey(_ringKey), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (name, playing) in [
    ('android', '00:04'),
    ('ios', '0:08'),
    ('desktop', '0:05'),
    ('web', '0:04'),
  ]) {
    testWidgets('V-42, P-54: its time while it plays, $name', (tester) async {
      await mount(tester, policy: _all[name]!);
      chat.playback.put(
        _id,
        const MediaPlaybackState.active(
          MediaPlaybackPhase.paused,
          position: Duration(seconds: 8),
          duration: Duration(seconds: 12),
        ),
      );
      await run(tester, 60);
      expect(find.text(playing), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('V-42, P-54: on the web a crossed speaker while it is silent', (
    tester,
  ) async {
    await mount(tester, policy: _web);
    expect(find.byKey(_mutedKey), findsOneWidget);
    chat.playback.toggle(_id);
    await run(tester, 60);
    expect(find.byKey(_mutedKey), findsNothing);
    chat.playback.toggle(_id);
    await run(tester, 60);
    expect(find.byKey(_mutedKey), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('V-42, P-54: a dot marks one nobody saw yet', (tester) async {
    await mount(tester, policy: _ios, contentOpened: false);
    expect(find.byKey(_dotKey), findsOneWidget);
    await mount(tester, policy: _ios);
    expect(find.byKey(_dotKey), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (name, stands) in [
    ('android', true),
    ('ios', false),
    ('desktop', true),
    ('web', true),
  ]) {
    testWidgets('V-42, P-57: another round while one plays, $name', (
      tester,
    ) async {
      const other = MediaItemId('other');
      await chat.pump(
        tester,
        items: [
          MediaItemFixtures.round(),
          MediaItemFixtures.round(id: 'other'),
        ],
        policy: _all[name]!,
      );
      final loops = find.byKey(_loopKey);
      expect(loopRuns(tester, loops.last), isTrue);
      chat.playback.toggle(_id);
      await run(tester, 60);
      expect(loopRuns(tester, loops.last), !stands);
      chat.playback.toggle(other);
      await run(tester, 60);
      expect(loopRuns(tester, loops.first), !stands);
      chat.playback.put(other, const MediaPlaybackState.idle());
      await run(tester, 60);
      expect(loopRuns(tester, loops.first), isTrue);
      expect(loopRuns(tester, loops.last), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final (name, stands) in [
    ('android', false),
    ('ios', false),
    ('desktop', true),
    ('web', true),
  ]) {
    testWidgets('V-42, P-57: a video that plays by itself, $name', (
      tester,
    ) async {
      await chat.pump(
        tester,
        items: [MediaItemFixtures.round(), _video],
        policy: _all[name]!.copyWith(
          autoplay: _all[name]!.autoplay.copyWith(
            video: MediaVideoAutoplay.always,
          ),
        ),
      );
      final video = find.descendant(
        of: find.byType(MediaBoxCell),
        matching: find.byType(ContentAssetView),
      );
      expect(loopRuns(tester, video), isTrue);
      chat.playback.toggle(_id);
      await run(tester, 60);
      expect(loopRuns(tester, video), !stands);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('V-42, P-59: a wait for bytes shows after a second, a later one '
      'at once', (tester) async {
    await mount(tester);
    void put(MediaPlaybackPhase phase) =>
        chat.playback.put(_id, MediaPlaybackState.active(phase));
    put(MediaPlaybackPhase.loading);
    await run(tester, 900);
    expect(find.byKey(_controlKey), findsNothing);
    await run(tester, 200);
    expect(find.byKey(_controlKey), findsOneWidget);
    put(MediaPlaybackPhase.playing);
    await run(tester, 60);
    expect(find.byKey(_controlKey), findsNothing);
    put(MediaPlaybackPhase.loading);
    await run(tester, 60);
    expect(find.byKey(_controlKey), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final MapEntry(key: name, value: policy) in _all.entries) {
    for (final isOutgoing in [true, false]) {
      testWidgets('P-52: $name, ${isOutgoing ? 'sent' : 'received'}: one seen '
          'once stands still under a veil, with its glyph and its mark', (
        tester,
      ) async {
        await chat.pump(
          tester,
          items: [MediaItemFixtures.round(lifetime: MediaLifetime.once)],
          policy: policy,
          contentOpened: false,
          isOutgoing: isOutgoing,
        );
        for (final attempt in chat.producer.attempts) {
          attempt.advance(AssetStage.full);
        }
        await tester.pump(const Duration(milliseconds: 400));

        expect(loop(tester).preset.profile.animate, isFalse);
        final veil = find.byType(MediaSpoilerCover);
        expect(veil, findsOneWidget);
        // The whole circle and nothing of the picture beside it.
        expect(tester.getRect(veil), tester.getRect(find.byKey(_loopKey)));
        expect(
          find.ancestor(of: veil, matching: find.byType(ClipOval)),
          findsOneWidget,
        );
        final control = find.byKey(_controlKey);
        expect(
          find.descendant(
            of: control,
            matching: find.byWidgetPredicate(
              (it) => it is ChromeIcon && it.id == ChromeIconId.flame,
            ),
          ),
          name == 'ios' ? findsNothing : findsOneWidget,
        );
        expect(
          tester
              .widgetList<MediaStatusControl>(
                find.descendant(
                  of: control,
                  matching: find.byType(MediaStatusControl),
                ),
              )
              .map((it) => it.status),
          [if (name == 'ios') const MediaStatus.icon(MediaStatusIcon.play)],
        );
        expect(find.byKey(_onceKey), findsOneWidget);
        expect(
          find.byKey(_clockKey),
          name == 'ios' ? findsNothing : findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('one seen once that is not here is veiled, under its download', (
    tester,
  ) async {
    await chat.pump(
      tester,
      items: [MediaItemFixtures.round(lifetime: MediaLifetime.once)],
    );
    expect(find.byType(MediaSpoilerCover), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a host may let one seen once loop', (tester) async {
    await mount(
      tester,
      policy: _with((round) => round.copyWith(veilsViewOnce: false)),
      item: MediaItemFixtures.round(lifetime: MediaLifetime.once),
    );
    expect(loop(tester).preset.profile.animate, isTrue);
    expect(find.byType(MediaSpoilerCover), findsNothing);
    expect(find.byKey(_controlKey), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('under reduced motion each form is there at once and nothing '
      'runs', (tester) async {
    await chat.pump(
      tester,
      items: [MediaItemFixtures.round()],
      animates: false,
    );
    chat.playback.put(
      _id,
      const MediaPlaybackState.active(MediaPlaybackPhase.playing),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(_ringKey), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  group('V-53: with its transcript open', () {
    final heard = {
      _id: const MediaTranscript(text: MediaTranscriptText.heard('some words')),
    };

    testWidgets('it is a voice row, the picture in the disc and the time at '
        'its length', (tester) async {
      await mount(tester, transcripts: heard);
      expect(find.byType(MediaVoiceRowCell), findsOneWidget);
      expect(find.byType(MediaWaveformView), findsOneWidget);
      expect(tester.getSize(find.byKey(_loopKey)), const Size.square(44));
      expect(find.byKey(_clockKey), findsNothing);
      chat.playback.put(
        _id,
        const MediaPlaybackState.active(
          MediaPlaybackPhase.playing,
          position: Duration(seconds: 5),
          duration: Duration(seconds: 8),
        ),
      );
      await run(tester, 60);
      expect(find.text('00:08'), findsOneWidget);
      expect(find.byKey(_ringKey), findsNothing);
      expect(tester.getSize(find.byKey(_loopKey)), const Size.square(44));
      chat.playback.putPicture(_id, (context) => const SizedBox.expand());
      await tester.pump();
      expect(tester.getSize(find.byKey(_pictureKey)), const Size.square(48));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('it keeps its picture as the transcript opens', (tester) async {
      await mount(tester, transcripts: {_id: const MediaTranscript()});
      final element = tester.element(find.byKey(_loopKey));
      await mount(tester, transcripts: heard);
      expect(tester.element(find.byKey(_loopKey)), same(element));
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('a host puts its own parts in their places', (tester) async {
    final built = <String, Size>{};
    MediaRoundSlotBuilder slot(String name) => (context, data, stock) {
      expect(data.item.id, _id);
      return LayoutBuilder(
        builder: (context, constraints) {
          built[name] = constraints.biggest;
          // The clock is as wide as what is in it.
          return SizedBox(width: name == 'clock' ? 20 : null);
        },
      );
    };
    await mount(
      tester,
      policy: _with(
        (round) => round.copyWith(
          look: round.look.copyWith(
            pausedGlyph: const MediaRoundPausedGlyph(extent: 30),
          ),
          slots: MediaRoundRowSlots(
            picture: slot('picture'),
            ring: slot('ring'),
            clock: slot('clock'),
            pausedGlyph: slot('pausedGlyph'),
            transcriptButton: slot('transcriptButton'),
          ),
        ),
      ),
      transcripts: {_id: const MediaTranscript()},
    );
    chat.playback
      ..toggle(_id)
      ..toggle(_id);
    await run(tester, 300);
    expect(built['picture'], const Size.square(272));
    expect(built['ring'], const Size.square(272));
    expect(built['clock']!.height, 17);
    expect(built['pausedGlyph'], const Size.square(30));
    expect(built['transcriptButton'], const Size.square(32));
    expect(find.byKey(_loopKey), findsNothing);
    expect(find.byKey(_ringKey), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a host draws the whole of it with one builder', (tester) async {
    await mount(
      tester,
      policy: _android.copyWith(
        cells: MediaCellBuilders(round: (context, data) => const Text('mine')),
      ),
    );
    expect(find.text('mine'), findsOneWidget);
    expect(find.byKey(_loopKey), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nothing of a scan shows while no side is held', (tester) async {
    await mount(tester);
    chat.playback.toggle(_id);
    await run(tester, 60);
    expect(find.byKey(_scanKey), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
