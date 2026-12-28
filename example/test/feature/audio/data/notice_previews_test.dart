import 'package:chat_scroll_view_example/src/feature/audio/data/notice_previews.dart';
import 'package:chat_ui/chat_ui.dart' show SoundPreview;
import 'package:content_model/content_model.dart' show PlayableNoticeSound;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_cues/mpx_cues.dart';
import 'package:mpx_cues/testing.dart';

void main() {
  late FakeSamplePlayer player;
  late NoticePreviews previews;

  setUp(() {
    player = FakeSamplePlayer();
    previews = NoticePreviews(player: player);
  });

  Future<void> take(SoundPreview preview) async {
    previews.take(preview);
    await pumpEventQueue();
  }

  List<(SampleSource, double, SampleUse)> sounding() => [
    for (final play in player.sounding) (play.source, play.volume, play.use),
  ];

  test('a chosen file sounds as asked for at its volume, and the default as '
      'the app\'s notice; one at a time', () async {
    await take(
      SoundPreview.play(
        PlayableNoticeSound.file(Uri.file('/tones/bell.mp3'), volume: 0.4),
      ),
    );
    expect(sounding(), [
      (const SampleSource.file('/tones/bell.mp3'), 0.4, SampleUse.askedFor),
    ]);

    await take(const SoundPreview.play(PlayableNoticeSound.standard()));
    expect(sounding(), [
      (
        const SampleSource.asset('assets/cues/notice.wav'),
        1.0,
        SampleUse.askedFor,
      ),
    ]);

    await take(const SoundPreview.stop());
    expect(sounding(), isEmpty);
  });

  test('one stopped while its file is read never sounds', () async {
    previews
      ..take(
        SoundPreview.play(
          PlayableNoticeSound.file(Uri.file('/tones/bell.mp3')),
        ),
      )
      ..take(const SoundPreview.stop());
    await pumpEventQueue();

    expect(player.plays, isEmpty);
  });
}
