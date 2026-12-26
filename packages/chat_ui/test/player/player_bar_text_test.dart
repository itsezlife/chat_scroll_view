import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chat_ui/src/player/player_bar_text.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind;

final _sentAt = DateTime(2026, 12, 26, 13, 32);

PlayerBarFacts _voice({
  String? sender = 'Anna',
  bool isOwn = false,
  String? group,
}) =>
    PlayerBarFacts(sender: sender, isOwn: isOwn, group: group, sentAt: _sentAt);

PlayerBarFacts _track({String? title, String? performer, String? file}) =>
    PlayerBarFacts(
      sender: 'Anna',
      sentAt: _sentAt,
      item: MediaItem(
        id: const MediaItemId('1'),
        descriptor: ContentDescriptor(
          key: const ContentKey.document('1'),
          mimeType: 'audio/mpeg',
          fileName: file,
        ),
        audio: AudioDetails.track(title: title, performer: performer),
      ),
    );

/// The line as a reader sees it: strong words in stars, the rest by name.
String _read(PlayerBarLine line) => line.words
    .map((word) {
      final text = switch (word) {
        PlayerBarWord$Name(:final text) => text,
        PlayerBarWord$You() => '<you>',
        PlayerBarWord$Kind(:final kind) => '<${kind.name}>',
        PlayerBarWord$Date() => '<date>',
        PlayerBarWord$UnknownTitle() => '<title?>',
        PlayerBarWord$UnknownPerformer() => '<performer?>',
        PlayerBarWord$Time() => '<time>',
      };
      return word.isStrong ? '*$text*' : text;
    })
    .join(line.separator);

List<String> _say(
  PlayerBarTextRule rule,
  PlayerBarFacts facts, [
  SoundKind kind = SoundKind.voiceMessage,
]) => rule.textOf(kind, facts).lines.map(_read).toList();

void main() {
  const android = PlayerBarTextRule$Android();
  const ios = PlayerBarTextRule$Ios();
  const desktop = PlayerBarTextRule$Desktop();
  const web = PlayerBarTextRule$Web();

  test('P-61: a voice message is its sender and when it was sent', () {
    expect(_say(android, _voice()), ['*Anna* <date>']);
    expect(_say(ios, _voice()), ['Anna', '<voiceMessage>']);
    expect(_say(desktop, _voice()), ['*Anna* <date>']);
    expect(_say(web, _voice()), ['Anna', '<time> • <date>']);
  });

  test('P-61: the user reads as "you" where the line names who sent it', () {
    final own = _voice(isOwn: true);
    expect(_say(android, own), ['*<you>* <date>']);
    expect(_say(desktop, own), ['*<you>* <date>']);
    expect(_say(ios, own).first, 'Anna');
    expect(_say(web, own).first, 'Anna');
  });

  test('P-61: a sender not known yet leaves the kind of message', () {
    for (final rule in <PlayerBarTextRule>[android, ios, desktop, web]) {
      final lines = _say(rule, const PlayerBarFacts());
      expect(lines.first, contains('<voiceMessage>'), reason: '$rule');
    }
    expect(_say(ios, const PlayerBarFacts()), ['<voiceMessage>']);
  });

  test('P-61: the second line is the group, or tells more than the first', () {
    expect(_say(ios, _voice(group: 'Climbers')), ['Anna', 'Climbers']);
    expect(_say(ios, _voice(group: 'Anna')), ['Anna', '<voiceMessage>']);
    expect(_say(ios, _voice(), SoundKind.roundMessage), [
      'Anna',
      '<roundMessage>',
    ]);
    expect(_say(ios, _voice(group: 'Anna'), SoundKind.roundMessage), [
      'Anna',
      '<date>',
    ]);
  });

  test('M-24: a track is its performer and its title', () {
    final track = _track(title: 'Song', performer: 'Band', file: 'a.mp3');
    const music = SoundKind.music;
    expect(_say(android, track, music), ['*Band* - Song']);
    expect(_say(ios, track, music), ['Song', 'Band']);
    expect(_say(desktop, track, music), ['*Band* – Song']);
    expect(_say(web, track, music), ['Song', '<time> • Band']);
  });

  test('M-24: a track without tags is unknown, or goes by its file', () {
    final bare = _track(file: 'a.mp3', title: ' ');
    const music = SoundKind.music;
    expect(_say(android, bare, music), ['*<performer?>* - <title?>']);
    expect(_say(ios, bare, music), ['<title?>', '<performer?>']);
    expect(_say(desktop, bare, music), ['*a.mp3*']);
    expect(_say(web, bare, music), ['a.mp3', '<time> • <performer?>']);
    expect(_say(desktop, _track(), music), ['*<title?>*']);
  });

  test('P-61, M-24: long lines are cut where the platform cuts them', () {
    bool cutsMiddle(PlayerBarTextRule rule, SoundKind kind) =>
        rule.textOf(kind, _voice()).lines.first.cutsMiddle;
    expect(cutsMiddle(android, SoundKind.voiceMessage), isTrue);
    expect(cutsMiddle(android, SoundKind.music), isFalse);
    expect(cutsMiddle(ios, SoundKind.music), isTrue);
    expect(cutsMiddle(desktop, SoundKind.voiceMessage), isFalse);
    expect(cutsMiddle(web, SoundKind.voiceMessage), isFalse);
  });

  test('P-61: the time stands beside the line on a desktop only', () {
    bool aside(PlayerBarTextRule rule) =>
        rule.textOf(SoundKind.music, _track()).hasTimeAside;
    expect([android, ios, desktop, web].map(aside), [
      false,
      false,
      true,
      false,
    ]);
  });

  test('P-61: the words of a line', () {
    String said(PlayerBarTextRule rule, PlayerBarFacts facts, SoundKind kind) =>
        rule
            .textOf(kind, facts)
            .lines
            .map(
              (line) => line.words
                  .map(
                    (word) => word.say(
                      ChromeStringsPresets.english.player!,
                      now: _sentAt,
                      use24h: true,
                      time: '0:07',
                    ),
                  )
                  .join(line.separator),
            )
            .join(' / ');
    const voice = SoundKind.voiceMessage;
    expect(said(android, _voice(isOwn: true), voice), 'You at 13:32');
    expect(said(ios, _voice(), voice), 'Anna / Voice message');
    expect(said(web, _voice(), voice), 'Anna / 0:07 • at 13:32');
    expect(
      said(ios, const PlayerBarFacts(), SoundKind.roundMessage),
      'Video message',
    );
    expect(
      said(android, _track(), SoundKind.music),
      'Unknown artist - Unknown title',
    );
  });
}
