import 'dart:math';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:content_model/content_model.dart' show UserId;

/// How [GeneratedMessages] builds message body text.
enum GeneratedMessageStyle {
  /// Classic lorem ipsum paragraphs (length varies by id).
  lorem,

  /// Short, medium, and long conversational phrases (~30/50/20 mix).
  varied,

  /// The bodies of [ShowcaseBodies] in turn: custom emoji in the text,
  /// spoilers, mentions, hashtags and the emoji-only layouts.
  showcase,

  /// Runs of [GeneratedMessages.sizeMixRun] messages, each run one size mix
  /// in turn: one-line only, medium only, one-line with medium, one-line with
  /// long, medium with long. Scrolling crosses every density of rows on
  /// screen.
  sizeMix,
}

/// Synthetic messages, ids `0..count-1`, made on demand: the same id is
/// always the same message for a given [seed].
///
/// A generated body passes through [ChatBodyMarkdown.received] when its model
/// is made, once per message (ADR 017).
final class GeneratedMessages {
  /// [count] messages whose text is [style]'s.
  GeneratedMessages({
    required this.count,
    this.style = GeneratedMessageStyle.varied,
    this.seed = 42,
    this.senders = defaultSenders,
    List<String>? showcase,
    DateTime? baseTime,
  }) : showcase = showcase ?? ShowcaseBodies.all,
       baseTime = baseTime ?? DateTime(2026, 1, 1);

  /// Messages per run of one size mix in [GeneratedMessageStyle.sizeMix].
  static const int sizeMixRun = 60;

  /// Who the messages are from unless told.
  static const List<SeedPerson> defaultSenders = [
    SeedPerson(UserId(SeedPerson.firstId + 400), 'Alice'),
    SeedPerson(UserId(SeedPerson.firstId + 401), 'Bob'),
    SeedPerson(UserId(SeedPerson.firstId + 402), 'Charlie'),
    SeedPerson(UserId(SeedPerson.firstId + 403), 'Dana'),
  ];

  /// How many messages there are.
  final int count;

  /// What their text is.
  final GeneratedMessageStyle style;

  /// The bodies of [GeneratedMessageStyle.showcase], in turn; those of
  /// [ShowcaseBodies.all] unless given.
  final List<String> showcase;

  /// Root seed, combined with the message id for per-row determinism.
  final int seed;

  /// Who the messages are from, rotated across the rows.
  final List<SeedPerson> senders;

  /// Anchor timestamp for id `0`; each subsequent id adds one minute.
  final DateTime baseTime;

  /// The message [id], one of `0..count-1`.
  ChatMessage$User message(int id) {
    final rng = Random(seed ^ (id * 0x9E3779B9));
    final time = baseTime.add(Duration(minutes: id));
    final plain = switch (style) {
      GeneratedMessageStyle.lorem => _loremContent(rng, id),
      GeneratedMessageStyle.varied => _variedContent(rng),
      GeneratedMessageStyle.showcase => showcase[id % showcase.length],
      GeneratedMessageStyle.sizeMix => _sizeMixContent(rng, id),
    };
    // A size mix keeps one sender for a few messages, so a run of one-line
    // bodies groups into one-line bubbles as a live chat does.
    final sender =
        senders[(style == GeneratedMessageStyle.sizeMix ? id ~/ 5 : id) %
            senders.length];
    return ChatMessage$User(
      id: id,
      sender: sender.name,
      senderId: sender.id,
      createdAt: time,
      updatedAt: time,
      // Receive fallback — same seam as asset/backend ingest (ADR 017).
      content: ChatBodyMarkdown.received(plain),
    );
  }
}

String _loremContent(Random rng, int id) {
  const words = [
    'lorem',
    'ipsum',
    'dolor',
    'sit',
    'amet',
    'consectetur',
    'adipiscing',
    'elit',
    'sed',
    'do',
    'eiusmod',
    'tempor',
    'incididunt',
    'ut',
    'labore',
    'et',
    'dolore',
    'magna',
    'aliqua',
    'enim',
    'ad',
    'minim',
    'veniam',
    'quis',
    'nostrud',
    'exercitation',
    'ullamco',
    'laboris',
    'nisi',
    'aliquip',
    'ex',
    'ea',
    'commodo',
    'consequat',
  ];
  final wordCount = 3 + (id % 40) + rng.nextInt(8);
  final buffer = StringBuffer('Message $id: ');
  for (var i = 0; i < wordCount; i++) {
    if (i > 0) buffer.write(' ');
    final word = words[rng.nextInt(words.length)];
    buffer.write(i == 0 ? word[0].toUpperCase() + word.substring(1) : word);
  }
  buffer.write('.');
  return buffer.toString();
}

const _shortPhrases = [
  'Hello!',
  'Sure thing.',
  'Got it, thanks.',
  'On my way.',
  'Sounds good.',
  'OK',
  'Yes',
  'No problem',
  'See you later!',
  'BRB',
];

const _mediumPhrases = [
  'The quick brown fox jumps over the lazy dog near the riverbank.',
  'I was thinking we could meet up tomorrow at the coffee shop downtown.',
  'Can you send me the latest version of the document when you get a chance?',
  'The weather has been really unpredictable lately, hard to plan anything.',
  'Just finished reading that book you recommended — it was fantastic!',
  'We should probably discuss the project timeline before the meeting.',
  'I made some changes to the code, let me know if it looks good to you.',
  'The restaurant on 5th avenue has amazing pasta, we should go sometime.',
];

const _longPhrases = [
  'The first rule of Fight Club is: you do not talk about Fight Club. '
      'The second rule of Fight Club is: you DO NOT talk about Fight Club! '
      'Third rule of Fight Club: if someone yells "stop!", goes limp, '
      'or taps out, the fight is over. Fourth rule: only two guys to a fight.',
  'Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod '
      'tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim '
      'veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea '
      'commodo consequat. Duis aute irure dolor in reprehenderit in voluptate '
      'velit esse cillum dolore eu fugiat nulla pariatur.',
  'According to all known laws of aviation, there is no way a bee should be '
      'able to fly. Its wings are too small to get its fat little body off the '
      'ground. The bee, of course, flies anyway because bees do not care what '
      'humans think is impossible. Yellow, black. Yellow, black.',
  'In the beginning the Universe was created. This has made a lot of people '
      'very angry and been widely regarded as a bad move. Many were '
      'increasingly of the opinion that they had all made a big mistake in '
      'coming down from the trees in the first place.',
];

String _variedContent(Random rng) {
  final roll = rng.nextDouble();
  if (roll < 0.3) {
    return _shortPhrases[rng.nextInt(_shortPhrases.length)];
  }
  if (roll < 0.8) {
    return _mediumPhrases[rng.nextInt(_mediumPhrases.length)];
  }
  return _longPhrases[rng.nextInt(_longPhrases.length)];
}

String _pick(Random rng, List<String> phrases) =>
    phrases[rng.nextInt(phrases.length)];

String _sizeMixContent(Random rng, int id) {
  final half = rng.nextBool();
  return switch ((id ~/ GeneratedMessages.sizeMixRun) % 5) {
    0 => _pick(rng, _shortPhrases),
    1 => _pick(rng, _mediumPhrases),
    2 => _pick(rng, half ? _shortPhrases : _mediumPhrases),
    3 => _pick(rng, half ? _shortPhrases : _longPhrases),
    _ => _pick(rng, half ? _mediumPhrases : _longPhrases),
  };
}
