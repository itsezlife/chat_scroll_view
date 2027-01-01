import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  const policies = [
    TranscriptionPolicy.android,
    TranscriptionPolicy.ios,
    TranscriptionPolicy.desktop,
    TranscriptionPolicy.web,
  ];
  const hidden = TranscriptionButton.hidden;
  const locked = TranscriptionButton.locked;
  const ready = TranscriptionButton.ready;

  List<TranscriptionButton> buttons(
    MediaItem item, {
    TranscriptionAccess access = TranscriptionAccess.allowed,
    Set<TranscriptionBar> traits = const {},
  }) => [
    for (final policy in policies)
      policy.buttonOf(item, access: access, traits: traits),
  ];

  group('V-51, T-01: which messages have the button', () {
    final bare = MediaItem(
      id: const MediaItemId('v'),
      kind: MediaItemKind.voice,
      descriptor: const ContentDescriptor(key: ContentKey.document('v')),
    );
    final items = <(String, MediaItem, List<TranscriptionButton>)>[
      ('a voice', MediaItemFixtures.voice(), [ready, ready, ready, ready]),
      ('a voice without a waveform', bare, [hidden, ready, ready, ready]),
      (
        'a round video',
        MediaItemFixtures.round(),
        [ready, ready, ready, ready],
      ),
      ('a song', MediaItemFixtures.audio(), [hidden, hidden, hidden, hidden]),
      (
        'a voice opened once',
        MediaItemFixtures.voice(lifetime: MediaLifetime.once),
        [hidden, hidden, hidden, ready],
      ),
    ];
    for (final (name, item, expected) in items) {
      test(name, () => expect(buttons(item), expected));
    }

    const traits = <(TranscriptionBar, List<TranscriptionButton>)>[
      (TranscriptionBar.unsent, [hidden, ready, hidden, hidden]),
      (TranscriptionBar.viewOnce, [hidden, hidden, hidden, ready]),
      (TranscriptionBar.linkPreview, [hidden, hidden, hidden, ready]),
      (TranscriptionBar.quickReply, [hidden, ready, ready, ready]),
      (TranscriptionBar.secret, [hidden, hidden, ready, ready]),
      (TranscriptionBar.scheduled, [ready, hidden, hidden, ready]),
      (TranscriptionBar.ephemeral, [ready, ready, ready, hidden]),
      (TranscriptionBar.actionLog, [ready, ready, hidden, ready]),
    ];
    for (final (trait, expected) in traits) {
      test('${trait.name} message', () {
        expect(buttons(MediaItemFixtures.voice(), traits: {trait}), expected);
      });
    }
  });

  group("V-51, T-02, T-22 and T-23: the host's answers", () {
    const table =
        <
          (
            TranscriptionAccess,
            List<TranscriptionButton>,
            TranscriptionFailure?,
          )
        >[
          (TranscriptionAccess.allowed, [ready, ready, ready, ready], null),
          (
            TranscriptionAccess.locked,
            [locked, locked, locked, ready],
            TranscriptionFailure.locked,
          ),
          (
            TranscriptionAccess.hidden,
            [hidden, hidden, hidden, ready],
            TranscriptionFailure.hidden,
          ),
          (
            TranscriptionAccess.tooLong,
            [ready, ready, ready, ready],
            TranscriptionFailure.tooLong,
          ),
        ];
    for (final (access, expected, refusal) in table) {
      test(access.name, () {
        expect(buttons(MediaItemFixtures.voice(), access: access), expected);
        expect(access.refusal, refusal);
      });
    }
  });

  group('V-52, T-04, T-06 and T-10: a tap', () {
    const ask = TranscriptionTap.transcribe;
    const ignore = TranscriptionTap.ignore;
    const close = TranscriptionTap.close;
    // The state, whether its text is open, and the tap per platform.
    const table = <(TranscriptionState, bool, List<TranscriptionTap>)>[
      (TranscriptionState.none, false, [ask, ask, ask, ask]),
      (TranscriptionState.pending, false, [ignore, ignore, ignore, ignore]),
      (TranscriptionState.pending, true, [ignore, ignore, ignore, ignore]),
      (
        TranscriptionState.downloading(received: 1, total: 2),
        false,
        [ignore, ignore, ignore, ignore],
      ),
      (TranscriptionState.partial('a'), true, [ignore, ignore, ignore, ignore]),
      (TranscriptionState.done('a'), true, [close, close, close, close]),
      (
        TranscriptionState.done('a'),
        false,
        [
          TranscriptionTap.open,
          TranscriptionTap.open,
          TranscriptionTap.open,
          TranscriptionTap.open,
        ],
      ),
      (
        TranscriptionState.failed(TranscriptionFailure.other),
        true,
        [ask, ask, ask, ask],
      ),
    ];
    for (final (state, open, expected) in table) {
      test('$state, ${open ? 'open' : 'closed'}', () {
        expect([
          for (final policy in policies) policy.tapOn(state, open: open),
        ], expected);
      });
    }
  });

  test('V-52, T-09: nothing recognised', () {
    expect(
      [for (final policy in policies) policy.empty],
      [
        TranscriptionEmpty.notice,
        TranscriptionEmpty.notice,
        TranscriptionEmpty.notice,
        TranscriptionEmpty.failure,
      ],
    );
  });

  test('V-52, T-12: what is kept', () {
    expect(
      [for (final policy in policies) (policy.keep, policy.keepsOpen)],
      [
        (TranscriptionKeep.withMessage, true),
        (TranscriptionKeep.withMessage, false),
        (TranscriptionKeep.session, false),
        (TranscriptionKeep.withMessage, false),
      ],
    );
  });

  test("a host's own policy needs no preset", () {
    const own = TranscriptionPolicy(
      kinds: [MediaItemKind.audio],
      bars: {},
      closeCancels: true,
    );
    expect(
      own.buttonOf(
        MediaItemFixtures.audio(),
        access: TranscriptionAccess.allowed,
        traits: TranscriptionBar.values.toSet(),
      ),
      ready,
    );
    expect(
      own.tapOn(const TranscriptionState.partial('a'), open: true),
      TranscriptionTap.cancel,
    );
  });

  test('a state keeps the words out of its text form', () {
    expect(
      '${const TranscriptionState.partial('hush')}',
      isNot(contains('hush')),
    );
    expect('${const TranscriptionState.done('hush')}', isNot(contains('hush')));
  });
}
