import 'dart:async';
import 'dart:math';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_session_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/placed_rows.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/showcase_bodies.dart';
import 'package:chat_scroll_view_example/src/backend/fake/history_changes.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/chat_body_markdown.dart';
import 'package:chat_ui/chat_ui.dart' show ChatMessageArchive;

/// How [GeneratedChatDataSource] builds message body text.
enum GeneratedMessageStyle {
  /// Classic lorem ipsum paragraphs (length varies by id).
  lorem,

  /// Short, medium, and long conversational phrases (~30/50/20 mix).
  varied,

  /// The bodies of [ShowcaseBodies] in turn: custom emoji in the text,
  /// spoilers, mentions, hashtags and the emoji-only layouts.
  showcase,

  /// Runs of [sizeMixRun] messages, each run one size mix in turn: one-line
  /// only, medium only, one-line with medium, one-line with long, medium
  /// with long. Scrolling crosses every density of rows on screen.
  sizeMix,
}

/// Messages per run of one size mix in [GeneratedMessageStyle.sizeMix].
const sizeMixRun = 60;

/// In-memory [ChatDataSource] that synthesizes messages on demand.
///
/// Pass [messageCount] to define ids `0..messageCount-1`. Content is
/// deterministic for a given [seed] — the same id always yields the same
/// text until [updateMessage] / [editMessage] replaces it.
///
/// A generated body passes through [ChatBodyMarkdown.received] when its model
/// is made, once per message (ADR 017); [sendMessage] and [editMessage] store
/// the body the composer sent, already detected and encoded, as given.
///
/// ```dart
/// final ds = GeneratedChatDataSource(messageCount: 10_000);
/// ```
///
/// Every message is made on demand, so it is its own [ChatMessageArchive]:
/// a scan of the chat reads it without [fetchDelay].
///
/// The generated rows are its shipped history: the deletes and edits the
/// chat's server keeps of them ([followHistoryChanges]) apply to each one
/// it makes, so they outlive a restart.
class GeneratedChatDataSource extends ChatDataSource
    with PlacedRows
    implements ChatMessageArchive, HistoryChangesSource {
  /// Creates a data source with [messageCount] synthetic messages.
  GeneratedChatDataSource({
    required this.messageCount,
    this.style = GeneratedMessageStyle.varied,
    this.seed = 42,
    this.senders = _defaultSenders,
    this.fetchDelay = Duration.zero,
    List<String>? showcase,
    DateTime? baseTime,
  }) : showcase = showcase ?? ShowcaseBodies.all,
       baseTime = baseTime ?? DateTime(2026, 1, 1) {
    if (messageCount > 0) {
      seedBoundaries(
        oldestKnownId: 0,
        newestKnownId: messageCount - 1,
        reachedOldest: true,
        reachedNewest: true,
      );
    } else {
      seedBoundaries(reachedOldest: true, reachedNewest: true);
    }
  }

  /// Number of messages available at construction (`0..messageCount-1`).
  final int messageCount;

  /// Lorem ipsum vs varied conversational phrases.
  final GeneratedMessageStyle style;

  /// The bodies of [GeneratedMessageStyle.showcase], in turn; those of
  /// [ShowcaseBodies.all] unless given.
  final List<String> showcase;

  /// Root seed — combined with message id for per-row determinism.
  final int seed;

  /// Sender labels rotated across generated rows.
  final List<String> senders;

  /// Artificial latency applied to every [fetchRange] (demo / stress tests).
  final Duration fetchDelay;

  /// Anchor timestamp for id `0`; each subsequent id adds one minute.
  final DateTime baseTime;

  static const _defaultSenders = ['Alice', 'Bob', 'Charlie', 'Dana'];

  HistoryChanges _$history = HistoryChanges();

  @override
  void followHistoryChanges(HistoryChanges changes) {
    _$history = changes;
    if (messageCount <= 0) return;
    switch (changes.keptSpan(0, messageCount - 1)) {
      case (:final oldest, :final newest):
        seedBoundaries(oldestKnownId: oldest, newestKnownId: newest);
      case null:
        seedBoundaries(oldestKnownId: null, newestKnownId: null);
    }
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async {
    if (fetchDelay > Duration.zero) {
      await Future<void>.delayed(fetchDelay);
    }
    return messagesBetween(fromId, toId);
  }

  /// The messages of `[fromId, toId]` as the chat holds them now, without
  /// [fetchDelay]: a row the engine holds, else one the host placed
  /// ([PlacedRows]), else the generated one.
  @override
  Future<List<IChatMessage>> messagesBetween(int fromId, int toId) async {
    if (messageCount <= 0 && newestKnownId == null) return const [];

    final upper = newestKnownId ?? messageCount - 1;
    if (upper < 0) return const [];

    final lo = fromId.clamp(0, upper);
    final hi = toId.clamp(0, upper);

    final result = <IChatMessage>[];
    for (var id = lo; id <= hi; id++) {
      if (_isLocallyRemoved(id)) continue;
      final cached = getMessage(id);
      if (cached != null) {
        result.add(cached);
        continue;
      }
      // A row the host placed (a send, an edit) outlives the chunk's
      // eviction.
      if (placedRow(id) case final placed?) {
        result.add(placed);
        continue;
      }
      if (id < messageCount) {
        if (_$history.apply(_generateMessage(id)) case final message?) {
          result.add(message);
        }
      }
    }
    return result;
  }

  /// Demo integrator: append a new message at the tail via [insertMessage].
  ///
  /// Stores [content] as given: it is the body the composer sent.
  /// [payload] is the rest of what it sent (its link preview and
  /// `invertMedia`), kept as a received message carries it.
  UserChatMessage sendMessage({
    required String sender,
    required String content,
    Map<String, Object?> payload = const {},
  }) {
    final id = nextInsertId;
    final now = DateTime.now();
    final message = UserChatMessage(
      id: id,
      sender: sender,
      senderId: AccountSession$Fake.idOf(sender),
      createdAt: now,
      updatedAt: now,
      content: content,
      payload: payload,
    );
    insertMessage(message, reason: 'demo-send');
    return message;
  }

  /// Demo integrator: edit an existing message via [updateMessage].
  ///
  /// Stores [newContent] as given, like [sendMessage]; the message keeps its
  /// media and payload.
  void editMessage(UserChatMessage message, String newContent) {
    updateMessage(
      UserChatMessage(
        id: message.id,
        sender: message.sender,
        senderId: message.senderId,
        createdAt: message.createdAt,
        updatedAt: DateTime.now(),
        content: newContent,
        media: message.media,
        payload: message.payload,
      ),
      reason: 'demo-edit',
    );
  }

  /// Demo integrator: delete one or more messages via [removeMessages].
  @override
  void removeMessages(Iterable<int> ids, {Object? reason}) =>
      super.removeMessages(ids, reason: reason ?? 'demo-delete');

  bool _isLocallyRemoved(int id) => pendingRemovalIds.contains(id);

  UserChatMessage _generateMessage(int id) {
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
    return UserChatMessage(
      id: id,
      sender: sender,
      senderId: AccountSession$Fake.idOf(sender),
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
  return switch ((id ~/ sizeMixRun) % 5) {
    0 => _pick(rng, _shortPhrases),
    1 => _pick(rng, _mediumPhrases),
    2 => _pick(rng, half ? _shortPhrases : _mediumPhrases),
    3 => _pick(rng, half ? _shortPhrases : _longPhrases),
    _ => _pick(rng, half ? _mediumPhrases : _longPhrases),
  };
}
