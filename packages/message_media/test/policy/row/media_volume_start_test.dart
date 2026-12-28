/// Which item of a chat a volume key starts.
///
/// **Seam:** `MediaVolumeStart.choose`, over candidates in their order on
/// screen.
library;

import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart';

const _a = MediaItemId('a');

MediaStartCandidate _at(
  String id,
  double visible, {
  MediaItemKind kind = MediaItemKind.round,
  bool isOpened = true,
  MediaLifetime lifetime = MediaLifetime.none,
  bool isSending = false,
}) => MediaStartCandidate(
  id: MediaItemId(id),
  kind: kind,
  visible: visible,
  isOpened: isOpened,
  lifetime: lifetime,
  isSending: isSending,
);

void main() {
  MediaItemId? chosen(
    MediaVolumeStart? policy,
    List<MediaStartCandidate> candidates, {
    MediaStartFreedom freedom = MediaStartFreedom.idle,
  }) => policy?.choose(candidates, freedom: freedom);

  test('V-33, P-45: only the phones have one', () {
    expect(MediaRoundRowPolicy.android.volumeStart, isNotNull);
    expect(MediaRoundRowPolicy.ios.volumeStart, isNotNull);
    expect(MediaRoundRowPolicy.desktop.volumeStart, isNull);
    expect(MediaRoundRowPolicy.web.volumeStart, isNull);
  });

  const android = MediaVolumeStart.android;
  const ios = MediaVolumeStart.ios;
  for (final (what, policy, candidates, want) in [
    ('the first whole one', android, [_at('a', .9), _at('b', 1)], 'b'),
    ('else the first that shows', android, [_at('a', 0), _at('b', .1)], 'b'),
    (
      'heard or not is the same',
      android,
      [_at('a', 1), _at('b', 1, isOpened: false)],
      'a',
    ),
    ('over 70 % of it', ios, [_at('a', .7), _at('b', .71)], 'b'),
    (
      'one nobody heard first',
      ios,
      [_at('a', 1), _at('b', .8, isOpened: false)],
      'b',
    ),
    ('none that shows enough', ios, [_at('a', .5)], null),
    (
      'never one seen once',
      android,
      [_at('a', 1, lifetime: MediaLifetime.once)],
      null,
    ),
    ('nor one being sent', android, [_at('a', 1, isSending: true)], null),
    (
      'a video too',
      android,
      [_at('a', 1, kind: MediaItemKind.video), _at('b', 1)],
      'a',
    ),
    (
      'nor a voice message',
      ios,
      [_at('a', 1, kind: MediaItemKind.voice)],
      null,
    ),
  ]) {
    test('P-45: $what (${identical(policy, android) ? 'android' : 'ios'})', () {
      expect(
        chosen(policy, candidates),
        want == null ? null : MediaItemId(want),
      );
    });
  }

  for (final (freedom, onAndroid, onIos) in [
    (MediaStartFreedom.idle, _a, _a),
    (MediaStartFreedom.otherAppPlays, _a, null),
    (MediaStartFreedom.busy, null, null),
  ]) {
    test('P-45: while ${freedom.name}', () {
      final candidates = [_at('a', 1)];
      expect(chosen(android, candidates, freedom: freedom), onAndroid);
      expect(chosen(ios, candidates, freedom: freedom), onIos);
    });
  }
}
