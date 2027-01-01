import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_capabilities/testing.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' show SendActionKind;
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' hide MediaKind;
import 'package:mpx_core/testing.dart';

/// One app's session and one chat's record control over it, on fake time.
final class ChatRecordRig {
  ChatRecordRig(
    this.async, {
    ChatRecordPolicy policy = ChatRecordPolicy.android,
    this.kinds = const {RecordKind.voice, RecordKind.round},
    ChatCapabilities capabilities = const ChatCapabilities(),
    RecordLeave onLeave = RecordLeave.mayLeave,
    this.maySend,
    this.speech,
    RecordSpeechPolicy speechPolicy = RecordSpeechPolicy.android,
    Duration minimum = Duration.zero,
    this.onSpeechSettings,
  }) : policy = policy.copyWith(
         moments: {
           for (final cue in RecordCue.values) cue: ChromeMoment(cue.name),
         },
       ),
       capabilities = FakeChatCapabilitiesSource(capabilities) {
    session = FakeRecordSession(
      store: store,
      sender: desk,
      rules: desk.rules,
      onLeave: onLeave,
      speech: speech,
      speechPolicy: speechPolicy,
      minimum: minimum,
      skin: RecordSkinPolicies.android,
    );
    // Every moment is heard, whatever a platform plays for it.
    ChromeCues.bind(
      ChromeCues(
        sink: sink,
        table: ChromeCueTable({
          for (final cue in RecordCue.values)
            ChromeMoment(cue.name): const ChromeCue(
              haptic: ChromeHapticKind.selection,
            ),
          for (final moment in ChromeMoment.values)
            moment: const ChromeCue(haptic: ChromeHapticKind.selection),
        }),
      ),
    );
    addTearDown(ChromeCues.unbind);
    record = open('chat');
  }

  final FakeAsync async;
  final ChatRecordPolicy policy;
  final Set<RecordKind> kinds;
  final ChatRecordSendRule? maySend;
  final RecordSpeech? speech;
  final VoidCallback? onSpeechSettings;
  final FakeChatCapabilitiesSource capabilities;
  final RecordingCapabilityFeedback feedback = RecordingCapabilityFeedback();
  final RecordingChromeCueSink sink = RecordingChromeCueSink();
  final FakeRecordTakeStore store = FakeRecordTakeStore();
  final List<(Object, RecordedTake)> takes = [];
  final List<SendActionKind?> activity = [];
  final List<RecordRefusal> refusals = [];
  final List<RecordIntent> requests = [];
  final List<ChatRecordQuestion> questions = [];

  final Map<RecordHint, int> hints = {};

  /// The user's next answer; null leaves the question open.
  bool? answer = true;

  /// Whether the outbox takes what it is given.
  bool takesEverything = true;

  /// Holds the outbox's answer back while set.
  Completer<void>? gate;

  late final ChatRecordDesk desk = ChatRecordDesk(
    onTake: (ownerKey, take) async {
      await gate?.future;
      if (takesEverything) takes.add((ownerKey, take));
      return takesEverything;
    },
  );
  late final FakeRecordSession session;
  late final ChatRecordController record;

  ChatRecordController open(Object ownerKey) {
    final record = ChatRecordController(
      session: session,
      desk: desk,
      ownerKey: ownerKey,
      policy: policy,
      kinds: kinds,
      capabilities: capabilities,
      feedback: feedback,
      maySend: maySend,
      onActivity: activity.add,
      onRefused: refusals.add,
      onSpeechSettings: onSpeechSettings,
      confirm: (question) {
        questions.add(question);
        return switch (answer) {
          final answer? => Future.value(answer),
          null => Completer<bool>().future,
        };
      },
      now: () => DateTime(2026).add(async.elapsed),
      clock: () => async.elapsed,
      hintsShown: (hint) => hints[hint] ?? 0,
      onHintShown: (hint, times) => hints[hint] = times,
    )..addRequestListener(requests.add);
    addTearDown(record.dispose);
    async.flushMicrotasks();
    return record;
  }

  RecordPhase get phase => record.value.phase;
  RecordPlayback? get playback => switch (phase) {
    RecordPhase$Preview(:final playback) => playback,
    _ => null,
  };
  RecordedTake? get take => switch (phase) {
    RecordPhase$Preview(:final take) => take,
    _ => null,
  };
  List<String> get moments => [for (final moment in sink.moments) moment.name];

  int _pointer = 0;
  Offset _at = Offset.zero;
  PointerDeviceKind _kind = PointerDeviceKind.touch;

  void down({
    PointerDeviceKind kind = PointerDeviceKind.touch,
    ChatRecordController? on,
  }) {
    _kind = kind;
    _at = const Offset(300, 500);
    (on ?? record).onPointer(
      PointerDownEvent(
        pointer: ++_pointer,
        kind: kind,
        position: _at,
        timeStamp: async.elapsed,
      ),
    );
    async.flushMicrotasks();
  }

  void slide(double dx, double dy) {
    _at = const Offset(300, 500) + Offset(dx, dy);
    record.onPointer(
      PointerMoveEvent(
        pointer: _pointer,
        kind: _kind,
        position: _at,
        timeStamp: async.elapsed,
      ),
    );
    async.flushMicrotasks();
  }

  void up() {
    record.onPointer(
      PointerUpEvent(
        pointer: _pointer,
        kind: _kind,
        position: _at,
        timeStamp: async.elapsed,
      ),
    );
    async.flushMicrotasks();
  }

  void wait(int milliseconds) =>
      async.elapse(Duration(milliseconds: milliseconds));

  void tapButton() {
    down();
    wait(30);
    up();
  }

  /// Holds the button until it records, for a second.
  void hold({PointerDeviceKind kind = PointerDeviceKind.touch}) {
    down(kind: kind);
    wait(200);
    session.record(const Duration(seconds: 1));
  }

  /// A recording that goes on by itself, [seconds] long.
  void lock({int seconds = 1}) {
    record.activate();
    async.flushMicrotasks();
    session.record(Duration(seconds: seconds));
  }

  /// A take of [seconds] in the preview.
  void preview({int seconds = 1}) {
    lock(seconds: seconds);
    record.tap(RecordButton.pause);
    async.flushMicrotasks();
  }
}

/// Capabilities that deny the given kinds to everyone.
ChatCapabilities denying({bool voice = false, bool round = false}) =>
    ChatCapabilities(
      sending: SendingCapabilities(
        media: SendableMedia(
          allowed: MediaKindSet.all.without(
            MediaKindSet.of([
              if (voice) MediaKind.voice,
              if (round) MediaKind.roundVideo,
            ]),
          ),
        ),
      ),
    );

/// Capabilities whose slow mode holds the next send for [seconds].
ChatCapabilities slowFor(int seconds) => const ChatCapabilities().copyWith(
  slowMode: SlowMode.active(
    interval: const Duration(minutes: 1),
    nextSendAt: DateTime(2026).add(Duration(seconds: seconds)),
  ),
);

/// A session a test puts into its phases itself, for one that tells less, or
/// later, than another.
final class ToldRecordSession implements RecordSession {
  @override
  final ValueNotifier<RecordPhase> phase = ValueNotifier(
    const RecordPhase.idle(kind: RecordKind.round),
  );

  @override
  Stream<RecordCue> get cues => const Stream.empty();

  @override
  RecordSkinPolicy get skin => const RecordSkinPolicy();

  @override
  Duration? longestOf(RecordKind kind) => null;

  @override
  RecordDictationOffer dictationFor(Object ownerKey) =>
      RecordDictationOffer.none;

  @override
  Listenable? get dictationChanges => null;

  @override
  Future<void> restore(Object ownerKey) async {}

  @override
  RecordLeave leave(Object ownerKey, {bool mayAsk = true}) =>
      RecordLeave.mayLeave;

  // What a test does not tell it, it does not expect.
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
