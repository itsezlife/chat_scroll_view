/// What the user may edit in a sent message, row by row: the state of the
/// message, what is asked (its text, another file in its place, its own
/// picture in the editor, saving), and the platform where it matters.
///
/// **Seam:** [MessageEditPolicy], over a [ChatCapabilities] value, an
/// [EditableMessage] and the test's own clock.
library;

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:test/test.dart';

final _now = DateTime.utc(2026, 12, 24, 12);
const _everyone = DenialReason.everyone();
const _denied = Capability.denied(_everyone);
const _notSent = DenialReason.notEditable(EditObstacle.notSent);
const _contentFixed = DenialReason.notEditable(EditObstacle.contentFixed);
const _forwarded = DenialReason.notEditable(EditObstacle.forwarded);
const _notOwn = DenialReason.notEditable(EditObstacle.notOwn);
const _windowPassed = DenialReason.notEditable(EditObstacle.windowPassed);
const _albumKind = DenialReason.notEditable(EditObstacle.albumKind);
const _protected = DenialReason.notEditable(EditObstacle.protectedContent);
const _notDownloaded = DenialReason.notEditable(EditObstacle.notDownloaded);

const Map<String, MessageEditPolicy> _platforms = {
  'android': MessageEditPolicy.android,
  'ios': MessageEditPolicy.ios,
  'desktop': MessageEditPolicy.desktop,
  'web': MessageEditPolicy.web,
};

EditableMessage _message({
  EditableContent content = EditableContent.photo,
  Duration age = const Duration(minutes: 1),
  bool isOwn = true,
  bool isSent = true,
  bool isForwarded = false,
  bool isScheduled = false,
  bool isInAlbum = false,
  bool selfDestructs = false,
  bool isProtected = false,
}) => EditableMessage(
  content: content,
  sentAt: _now.subtract(age),
  isOwn: isOwn,
  isSent: isSent,
  isForwarded: isForwarded,
  isScheduled: isScheduled,
  isInAlbum: isInAlbum,
  selfDestructs: selfDestructs,
  isProtected: isProtected,
);

/// One row of the table: the state, and the reason each question is denied
/// for on every platform; null when it is allowed.
typedef _Row = ({
  String state,
  ChatCapabilities chat,
  EditableMessage message,
  DenialReason? text,
  DenialReason? replacement,
  DenialReason? edit,
});

final List<_Row> _rows = [
  (
    state: 'not sent yet, or failed',
    chat: const ChatCapabilities(),
    message: _message(isSent: false),
    text: _notSent,
    replacement: _notSent,
    edit: _notSent,
  ),
  for (final content in [
    EditableContent.sticker,
    EditableContent.roundVideo,
    EditableContent.other,
  ])
    (
      state: 'content with nothing to edit (${content.name})',
      chat: const ChatCapabilities(),
      message: _message(content: content),
      text: _contentFixed,
      replacement: _contentFixed,
      edit: _contentFixed,
    ),
  (
    state: 'forwarded',
    chat: const ChatCapabilities(),
    message: _message(isForwarded: true),
    text: _forwarded,
    replacement: _forwarded,
    edit: _forwarded,
  ),
  (
    state: "someone else's",
    chat: const ChatCapabilities(),
    message: _message(isOwn: false),
    text: _notOwn,
    replacement: _notOwn,
    edit: _notOwn,
  ),
  (
    state: "someone else's, where every message may be edited",
    chat: const ChatCapabilities(
      editing: EditingCapabilities(everyMessage: true),
    ),
    message: _message(isOwn: false),
    text: null,
    replacement: null,
    edit: null,
  ),
  (
    state: 'the user may not write',
    chat: const ChatCapabilities(writeAccess: WriteAccess.join()),
    message: _message(),
    text: const DenialReason.noWriteAccess(WriteAccess.join()),
    replacement: const DenialReason.noWriteAccess(WriteAccess.join()),
    edit: const DenialReason.noWriteAccess(WriteAccess.join()),
  ),
  (
    state: 'the user may not write, but may edit every message',
    chat: const ChatCapabilities(
      writeAccess: WriteAccess.readOnly(),
      editing: EditingCapabilities(everyMessage: true),
    ),
    message: _message(),
    text: null,
    replacement: null,
    edit: null,
  ),
  (
    state: 'the chat denies editing text',
    chat: const ChatCapabilities(editing: EditingCapabilities(text: _denied)),
    message: _message(),
    text: _everyone,
    replacement: null,
    edit: null,
  ),
  (
    state: 'the chat denies editing media',
    chat: const ChatCapabilities(editing: EditingCapabilities(media: _denied)),
    message: _message(),
    text: null,
    replacement: _everyone,
    edit: _everyone,
  ),
  (
    state: 'the window passed',
    chat: const ChatCapabilities(),
    message: _message(age: const Duration(hours: 48)),
    text: _windowPassed,
    replacement: _windowPassed,
    edit: _windowPassed,
  ),
  (
    state: 'a moment before the window passes',
    chat: const ChatCapabilities(),
    message: _message(age: const Duration(hours: 47, minutes: 59)),
    text: null,
    replacement: null,
    edit: null,
  ),
  (
    state: 'old, in a chat without a window',
    chat: const ChatCapabilities(editing: EditingCapabilities(window: null)),
    message: _message(age: const Duration(days: 900)),
    text: null,
    replacement: null,
    edit: null,
  ),
  (
    state: 'scheduled, whatever its date',
    chat: const ChatCapabilities(),
    message: _message(age: const Duration(days: 3), isScheduled: true),
    text: null,
    replacement: null,
    edit: null,
  ),
  (
    state: 'a voice message',
    chat: const ChatCapabilities(),
    message: _message(content: EditableContent.voice),
    text: null,
    replacement: _contentFixed,
    edit: _contentFixed,
  ),
  (
    state: 'self-destructing',
    chat: const ChatCapabilities(),
    message: _message(selfDestructs: true),
    text: null,
    replacement: _contentFixed,
    edit: _contentFixed,
  ),
  (
    state: 'photos may no longer be sent',
    chat: ChatCapabilities(
      sending: SendingCapabilities(
        media: SendableMedia(
          allowed: MediaKindSet.all.without(MediaKindSet.of([MediaKind.photo])),
          denials: const {MediaKind.photo: DenialReason.restricted()},
        ),
      ),
    ),
    message: _message(),
    text: null,
    replacement: const DenialReason.restricted(),
    edit: const DenialReason.restricted(),
  ),
  (
    state: 'text may no longer be sent: an edit is not a send',
    chat: const ChatCapabilities(sending: SendingCapabilities(text: _denied)),
    message: _message(content: EditableContent.text),
    text: null,
    replacement: null,
    edit: _contentFixed,
  ),
  (
    state: 'slow mode holds the next send, not an edit',
    chat: const ChatCapabilities(
      slowMode: SlowMode.active(interval: Duration(seconds: 30), pending: true),
    ),
    message: _message(),
    text: null,
    replacement: null,
    edit: null,
  ),
  (
    state: 'the chat protects its content',
    chat: const ChatCapabilities(
      protection: ChatProtection(copy: false, forward: false, save: false),
    ),
    message: _message(),
    text: null,
    replacement: null,
    edit: null,
  ),
  (
    state: "the user's own, just sent",
    chat: const ChatCapabilities(),
    message: _message(),
    text: null,
    replacement: null,
    edit: null,
  ),
];

void main() {
  for (final MapEntry(key: platform, value: policy) in _platforms.entries) {
    group('opening an edit on $platform:', () {
      for (final row in _rows) {
        test(row.state, () {
          expect(
            {
              'text': policy.textEdit(row.chat, row.message, now: _now).reason,
              'replacement': policy
                  .replacement(
                    row.chat,
                    row.message,
                    kind: MediaKind.photo,
                    now: _now,
                  )
                  .reason,
              'edit': policy
                  .mediaEdit(
                    row.chat,
                    row.message,
                    isDownloaded: true,
                    now: _now,
                  )
                  .reason,
            },
            {
              'text': row.text,
              'replacement': row.replacement,
              'edit': row.edit,
            },
          );
        });
      }
    });
  }

  group('what may stand in the place of what', () {
    const visual = [MediaKind.photo, MediaKind.video];
    const any = [
      MediaKind.photo,
      MediaKind.video,
      MediaKind.animation,
      MediaKind.file,
      MediaKind.audio,
    ];
    const table =
        <(EditableContent, {List<MediaKind> alone, List<MediaKind> album})>[
          (EditableContent.text, alone: any, album: any),
          (EditableContent.photo, alone: any, album: visual),
          (EditableContent.video, alone: any, album: visual),
          (EditableContent.animation, alone: any, album: visual),
          (EditableContent.file, alone: any, album: [MediaKind.file]),
          (EditableContent.audio, alone: any, album: [MediaKind.audio]),
          (EditableContent.voice, alone: [], album: []),
          (EditableContent.roundVideo, alone: [], album: []),
          (EditableContent.sticker, alone: [], album: []),
          (EditableContent.other, alone: [], album: []),
        ];

    test('names every content', () {
      expect([
        for (final (content, alone: _, album: _) in table) content,
      ], EditableContent.values);
    });

    for (final MapEntry(key: platform, value: policy) in _platforms.entries) {
      for (final (content, :alone, :album) in table) {
        test('$platform: ${content.name}', () {
          Iterable<MediaKind> kinds({required bool isInAlbum}) => policy
              .replacements(
                const ChatCapabilities(),
                _message(content: content, isInAlbum: isInAlbum),
                now: _now,
              )
              .kinds;
          expect(kinds(isInAlbum: false), alone);
          expect(kinds(isInAlbum: true), album);
        });
      }
    }

    test('a kind outside the album is refused as such, a voice message as '
        'nothing that replaces', () {
      DenialReason? of(MediaKind kind) => MessageEditPolicy.android
          .replacement(
            const ChatCapabilities(),
            _message(isInAlbum: true),
            kind: kind,
            now: _now,
          )
          .reason;
      expect(of(MediaKind.file), _albumKind);
      expect(of(MediaKind.animation), _albumKind);
      expect(of(MediaKind.voice), _contentFixed);
      expect(of(MediaKind.roundVideo), _contentFixed);
    });

    test('leaves out the kinds the chat denies', () {
      final kinds = MessageEditPolicy.android.replacements(
        ChatCapabilities(
          sending: SendingCapabilities(
            media: SendableMedia(
              allowed: MediaKindSet.of([MediaKind.photo, MediaKind.file]),
            ),
          ),
        ),
        _message(),
        now: _now,
      );
      expect(kinds.kinds, [MediaKind.photo, MediaKind.file]);
    });
  });

  group("the message's own picture in the editor", () {
    const table = {
      'android': (
        bar: {EditableContent.photo, EditableContent.video},
        viewer: {EditableContent.photo},
      ),
      'ios': (
        bar: {
          EditableContent.photo,
          EditableContent.video,
          EditableContent.animation,
        },
        viewer: {EditableContent.photo},
      ),
      'desktop': (bar: {EditableContent.photo}, viewer: <EditableContent>{}),
      'web': (
        bar: {
          EditableContent.photo,
          EditableContent.video,
          EditableContent.animation,
        },
        viewer: {
          EditableContent.photo,
          EditableContent.video,
          EditableContent.animation,
        },
      ),
    };

    for (final MapEntry(key: platform, value: policy) in _platforms.entries) {
      test('$platform: which kinds, from the bar and from the viewer', () {
        Set<EditableContent> opened(EditorEntry entry) => {
          for (final content in EditableContent.values)
            if (policy
                .mediaEdit(
                  const ChatCapabilities(),
                  _message(content: content),
                  entry: entry,
                  isDownloaded: true,
                  now: _now,
                )
                .isAllowed)
              content,
        };
        expect(opened(EditorEntry.bar), table[platform]!.bar);
        expect(opened(EditorEntry.viewer), table[platform]!.viewer);
      });
    }

    const fromViewer = {
      'android': _protected,
      'ios': _protected,
      'desktop': _contentFixed,
      'web': null,
    };
    for (final MapEntry(key: platform, value: policy) in _platforms.entries) {
      test('$platform: from the viewer of protected content', () {
        DenialReason? of(ChatCapabilities chat, {required bool isProtected}) =>
            policy
                .mediaEdit(
                  chat,
                  _message(isProtected: isProtected),
                  entry: EditorEntry.viewer,
                  isDownloaded: true,
                  now: _now,
                )
                .reason;
        expect(
          of(
            const ChatCapabilities(protection: ChatProtection(save: false)),
            isProtected: false,
          ),
          fromViewer[platform],
        );
        expect(
          of(const ChatCapabilities(), isProtected: true),
          fromViewer[platform],
        );
      });
    }

    test('a file not on the device: download first; the web fetches it', () {
      expect(
        {
          for (final MapEntry(key: platform, value: policy)
              in _platforms.entries)
            platform: policy
                .mediaEdit(
                  const ChatCapabilities(),
                  _message(),
                  isDownloaded: false,
                  now: _now,
                )
                .reason,
        },
        {
          'android': _notDownloaded,
          'ios': _notDownloaded,
          'desktop': _notDownloaded,
          'web': null,
        },
      );
    });
  });

  group('saving an edit that was open', () {
    DenialReason? save(
      MessageEditPolicy policy, {
      required Duration age,
      ChatCapabilities chat = const ChatCapabilities(),
    }) => policy
        .textEdit(
          chat,
          _message(age: age),
          moment: EditMoment.save,
          now: _now,
        )
        .reason;

    const window = Duration(hours: 48);
    const table = <String, ({DenialReason? within, DenialReason? after})>{
      'android': (within: null, after: _windowPassed),
      'ios': (within: null, after: null),
      'desktop': (within: null, after: null),
      'web': (within: null, after: null),
    };
    for (final MapEntry(key: platform, value: policy) in _platforms.entries) {
      test('$platform: 4 min 59 s and 5 min after the window', () {
        expect(
          save(policy, age: window + const Duration(minutes: 4, seconds: 59)),
          table[platform]!.within,
        );
        expect(
          save(policy, age: window + const Duration(minutes: 5)),
          table[platform]!.after,
        );
      });

      test('$platform: a right taken away meanwhile is asked again', () {
        const age = Duration(minutes: 1);
        expect(
          save(
            policy,
            age: age,
            chat: const ChatCapabilities(writeAccess: WriteAccess.readOnly()),
          ),
          const DenialReason.noWriteAccess(WriteAccess.readOnly()),
        );
        expect(
          policy
              .replacement(
                const ChatCapabilities(
                  sending: SendingCapabilities(
                    media: SendableMedia(allowed: MediaKindSet.none),
                  ),
                ),
                _message(),
                kind: MediaKind.video,
                moment: EditMoment.save,
                now: _now,
              )
              .reason,
          _everyone,
        );
      });
    }
  });

  group('the time left to save', () {
    Duration? left(
      MessageEditPolicy policy, {
      required Duration age,
      ChatCapabilities chat = const ChatCapabilities(),
      bool isScheduled = false,
    }) => policy.timeToSave(
      chat,
      _message(age: age, isScheduled: isScheduled),
      now: _now,
    );

    test('counts the grace on Android, the window alone elsewhere', () {
      const age = Duration(hours: 47, minutes: 58);
      expect(
        left(MessageEditPolicy.android, age: age),
        const Duration(minutes: 7),
      );
      expect(
        left(MessageEditPolicy.desktop, age: age),
        const Duration(minutes: 2),
      );
    });

    test('stops at zero', () {
      expect(
        left(MessageEditPolicy.desktop, age: const Duration(days: 9)),
        Duration.zero,
      );
    });

    test('is none without a window and for a scheduled message', () {
      expect(
        left(
          MessageEditPolicy.android,
          age: Duration.zero,
          chat: const ChatCapabilities(
            editing: EditingCapabilities.unrestricted,
          ),
        ),
        isNull,
      );
      expect(
        left(MessageEditPolicy.android, age: Duration.zero, isScheduled: true),
        isNull,
      );
    });

    test('is shown over the last 5 minutes on Android and desktop', () {
      expect(
        [for (final policy in _platforms.values) policy.countdownFrom],
        [const Duration(minutes: 5), null, const Duration(minutes: 5), null],
      );
    });
  });

  group('the configuration that lets every message be edited', () {
    test("opens an old message of someone else's in a read-only chat", () {
      const chat = ChatCapabilities(
        writeAccess: WriteAccess.readOnly(),
        editing: EditingCapabilities.unrestricted,
      );
      final message = _message(isOwn: false, age: const Duration(days: 900));
      for (final policy in _platforms.values) {
        expect(policy.textEdit(chat, message, now: _now).isAllowed, isTrue);
      }
    });

    test('is not what a chat has by default', () {
      expect(const ChatCapabilities().editing.everyMessage, isFalse);
      expect(
        const ChatCapabilities().editing.window,
        const Duration(hours: 48),
      );
    });
  });
}
