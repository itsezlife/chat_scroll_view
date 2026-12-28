import 'package:chat_ui/src/sound_picker/skin/sound_picker_frames.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SoundRadioFrame radio(double progress, SoundRadioFill fill) =>
      SoundRadioFrame.at(progress, fill: fill, size: 20, inset: 1, dot: 10);

  void expectRadio(
    SoundRadioFrame frame,
    double ring,
    double disc,
    double hole,
    double tint,
  ) {
    expect(frame.ring, closeTo(ring, 1e-9), reason: 'ring of $frame');
    expect(frame.disc, closeTo(disc, 1e-9), reason: 'disc of $frame');
    expect(frame.hole, closeTo(hole, 1e-9), reason: 'hole of $frame');
    expect(frame.tint, closeTo(tint, 1e-9), reason: 'tint of $frame');
  }

  test('a radio closes to a disc, then draws in to its dot', () {
    for (final (progress, ring, disc, hole, tint) in const [
      (0.0, 9.0, 8.0, 8.0, 0.0),
      (0.25, 8.5, 7.5, 3.75, 0.0),
      (0.5, 8.0, 7.0, 0.0, 0.0),
      (0.75, 8.5, 6.25, 0.0, 0.5),
      (1.0, 9.0, 5.0, 0.0, 1.0),
    ]) {
      expectRadio(
        radio(progress, SoundRadioFill.closing),
        ring,
        disc,
        hole,
        tint,
      );
    }
  });

  test('a radio whose dot grows keeps its ring', () {
    for (final progress in const [0.0, 0.3, 1.0]) {
      expectRadio(
        radio(progress, SoundRadioFill.growing),
        9,
        5 * progress,
        0,
        progress,
      );
    }
  });

  test('the action under a row comes up as it is bared, and widens past its '
      'place', () {
    SoundRevealFrame reveal(double pulled) =>
        SoundRevealFrame.at(pulled, pill: 60, edge: 10);

    expect(reveal(0).opacity, 0);
    expect(reveal(60).opacity, 0);
    expect(reveal(60).scale, closeTo(0.3, 1e-9));
    expect(reveal(70).opacity, closeTo(0.846, 0.001));
    expect(reveal(80).opacity, 1);
    expect(reveal(80).scale, 1);
    expect(reveal(80).width, 60);
    expect(reveal(130).width, 110);
    expect(reveal(130).opacity, 1);
  });
}
