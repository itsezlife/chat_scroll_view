/// How a round video is laid out: at rest, grown while it plays, and as a
/// row once its transcript is open.
///
/// **Seam:** `MessageMediaPolicy.layout` of a real input, and
/// `MediaLayout.lerp` between two of its layouts.
library;

import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/animation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

import '../support/media_scopes.dart';

const _id = MediaItemId('round');
const _heard = MediaTranscript(text: MediaTranscriptText.heard('some words'));

const _policies = {
  'android': MessageMediaPolicy.android(),
  'ios': MessageMediaPolicy.ios(),
  'desktop': MessageMediaPolicy.desktop(),
};

MediaLayoutInput _input({
  bool playing = false,
  bool keyboardUp = false,
  bool isOutgoing = false,
  Size window = const Size(384, 832),
  double available = 384,
  MediaTranscript? transcript,
  double timeWidth = 0,
}) => MediaLayoutInput(
  items: [MediaItemFixtures.round()],
  availableWidth: available,
  displaySize: window,
  text: MediaScopes.text,
  isOutgoing: isOutgoing,
  playing: {if (playing) _id},
  keyboardUp: keyboardUp,
  transcripts: {_id: ?transcript},
  chrome: MediaLayoutChrome(timeWidth: timeWidth),
);

MediaBlock$Round _round(MediaLayout layout) =>
    layout.blocks.single as MediaBlock$Round;

void main() {
  const android = MessageMediaPolicy.android();

  test('V-42, P-53: at rest it is a circle, 0.6 of the window', () {
    final layout = android.layout(_input());
    final block = _round(layout);
    expect(layout.size, const Size.square(230));
    expect(block.isOpen, isFalse);
    expect(layout.cellOf(_id)!.rect, Offset.zero & const Size.square(230));
    expect(layout.cellOf(_id)!.radii, const MediaCornerRadii.all(115));
    expect(block.kindName, 'round');
  });

  for (final (name, input, sizes) in [
    ('upright', _input(playing: true), (356.0, 364.0, 240.0)),
    (
      'under the keyboard',
      _input(playing: true, keyboardUp: true),
      (230.0, 364.0, 240.0),
    ),
    (
      'on its side',
      _input(playing: true, window: const Size(832, 384), available: 600),
      (230.0, 404.0, 240.0),
    ),
    ('at rest', _input(), (230.0, 212.0, 240.0)),
  ]) {
    test('V-42, P-53: its size while it plays, $name', () {
      expect(
        [
          for (final policy in _policies.values)
            policy.layout(input).cellOf(_id)!.rect.width,
        ],
        [sizes.$1, sizes.$2, sizes.$3],
      );
    });
  }

  test('it never grows past the room there is', () {
    final layout = android.layout(_input(playing: true, available: 300));
    expect(layout.size.width, 300);
  });

  test('its button stands outside the circle, on the side of the list', () {
    final incoming = android.layout(
      _input(transcript: const MediaTranscript()),
    );
    expect(incoming.size, const Size(274, 230));
    expect(incoming.cellOf(_id)!.rect, const Rect.fromLTWH(0, 0, 230, 230));
    expect(_round(incoming).button, const Rect.fromLTWH(242, 198, 32, 32));
    final outgoing = android.layout(
      _input(transcript: const MediaTranscript(), isOutgoing: true),
    );
    expect(outgoing.cellOf(_id)!.rect.left, 44);
    expect(_round(outgoing).button!.left, 0);
  });

  test('V-42, P-53: the growth is the layout\'s transition: a quarter of a '
      'second, the circle\'s far side still', () {
    final rest = android.layout(
      _input(transcript: const MediaTranscript(), isOutgoing: true),
    );
    final grown = android.layout(
      _input(
        transcript: const MediaTranscript(),
        isOutgoing: true,
        playing: true,
      ),
    );
    final curve = android.transition.moveCurve;
    expect(android.transition.move, const Duration(milliseconds: 250));
    for (final (ms, diameter) in [
      (0, 230.0),
      (125, 230 + 126 * const Cubic(.1992, .0106, .2792, .9103).transform(.5)),
      (250, 356.0),
    ]) {
      final t = curve.transform(ms / 250);
      final frame = MediaLayout.lerp(rest, grown, t);
      final circle = frame.cellOf(_id)!.rect;
      expect(circle.width, closeTo(diameter, .01));
      expect(frame.size.width - circle.right, closeTo(0, 1e-9));
      final block = _round(frame);
      expect(block.circle.left, closeTo(circle.left, 1e-9));
      expect(block.circle.width, closeTo(circle.width, 1e-9));
    }
  });

  test('the message\'s time is over the circle, not over the button', () {
    final layout = android.layout(
      _input(timeWidth: 30, transcript: const MediaTranscript()),
    );
    expect(layout.timePill!.right, lessThan(230));
  });

  group('with its transcript open', () {
    final closed = android.layout(_input(transcript: const MediaTranscript()));
    final open = android.layout(_input(transcript: _heard));

    test('V-53: it is a row like a voice one, its transcript under it', () {
      final block = _round(open);
      expect(block.isOpen, isTrue);
      final row = block.rowOf(_id)!;
      expect(row.voice, isNotNull);
      expect(row.voice!.transcriptButton, isNotNull);
      expect(row.transcriptBox, isNotNull);
      expect(
        open.cellOf(_id)!.rect.height,
        android.rows.voice.look.metrics.height,
      );
      expect(block.button, isNull);
      expect(open.bubbleOpacity, 1);
      expect(closed.bubbleOpacity, 0);
      expect(_round(closed).rows, isEmpty);
    });

    test('V-53: it does not grow while it plays', () {
      final playing = android.layout(_input(transcript: _heard, playing: true));
      expect(playing.size, open.size);
    });

    test('V-53: the picture goes from the circle to the disc and back', () {
      final disc = _round(open).picture;
      final half = _round(MediaLayout.lerp(closed, open, .5));
      expect(half.openness, .5);
      expect(half.picture, Rect.lerp(_round(closed).circle, disc, .5));
      expect(half.rowOf(_id), isNotNull);
      final back = MediaLayout.lerp(open, closed, .25);
      expect(_round(back).openness, .75);
      expect(_round(back).row, isNotNull);
      expect(back.bubbleOpacity, .75);
      expect(MediaLayout.lerp(open, closed, 1), closed);
      expect(MediaLayout.lerp(closed, open, 1), open);
    });
  });

  test('several rounds are blocks of their own', () {
    final layout = android.layout(
      MediaLayoutInput(
        items: [
          MediaItemFixtures.round(),
          MediaItemFixtures.round(id: 'other'),
          MediaItemFixtures.voice(),
        ],
        availableWidth: 384,
        displaySize: const Size(384, 832),
        text: MediaScopes.text,
      ),
    );
    expect(
      [for (final block in layout.blocks) block.kindName],
      ['round', 'round', 'fileStack'],
    );
  });

  test('a stack without a round form lays it out as a file, as before', () {
    final layout = const MediaLayoutPolicy.android().layout(
      _input(),
      fileStack: const MediaFileStackPolicy.android(),
      linkPreview: const LinkPreviewCardPolicy.android(),
    );
    expect(layout.blocks.single, isA<MediaBlock$FileStack>());
  });

  test('a host\'s own size, growth and button are what is laid out', () {
    final round = android.rows.round;
    final own = android.copyWith(
      rows: android.rows.copyWith(
        round: round.copyWith(
          growth: const MediaRoundGrowth(maxSize: 300),
          look: round.look.copyWith(
            size: const MediaRoundSize(compact: 100),
            button: const MediaRoundButtonLook(extent: 20, gap: 5),
          ),
        ),
      ),
    );
    final layout = own.layout(_input(transcript: const MediaTranscript()));
    expect(layout.size, const Size(125, 100));
    expect(own.layout(_input(playing: true)).size, const Size.square(300));
  });
}
