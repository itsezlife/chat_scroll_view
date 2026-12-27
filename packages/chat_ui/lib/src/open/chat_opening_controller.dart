import 'dart:async';

import 'package:chat_ui/src/open/chat_opening_policy.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeWidthClass;
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/foundation.dart';

/// Where the open of a chat stands: its [phase], and whether it has run past
/// the policy's delay.
typedef ChatOpeningState = ({ChatOpeningPhase phase, bool hasWaited});

/// A chat's page before the chat is there, with no widget: what stands for
/// the messages, and what was pressed meanwhile.
///
/// The host tells it how the open goes ([open], [fail], [land]) and asks it
/// at each press ([press]). A press that needs the chat is kept, the last one
/// alone, and [land] hands it over to be done. A failure forgets it.
///
/// A listener added twice hears once; after [dispose] every call is a no-op.
final class ChatOpeningController implements ValueListenable<ChatOpeningState> {
  /// The page of a chat of [kind], by [policy], its open just begun.
  ChatOpeningController({required this.policy, required this.kind}) {
    _wait();
  }

  /// What is shown and taken.
  final ChatOpeningPolicy policy;

  /// The kind of the chat.
  final ChatKind kind;

  ChatOpeningState _$value = (
    phase: ChatOpeningPhase.opening,
    hasWaited: false,
  );
  final List<VoidCallback> _$listeners = [];
  Timer? _$delay;
  ChatOpeningPress? _$kept;
  bool _$disposed = false;

  @override
  ChatOpeningState get value => _$value;

  /// The press that waits for the chat; null for none.
  ChatOpeningPress? get kept => _$kept;

  /// What stands where the messages go, in a window of [width].
  ChatOpeningForm formIn(ChromeWidthClass width) => policy.formOf(
    _$value.phase,
    kind: kind,
    hasWaited: _$value.hasWaited,
    width: width,
  );

  /// Whether the page has the control of [press] now.
  bool has(ChatOpeningPress press) =>
      policy.answerTo(press, _$value.phase) != ChatOpeningAnswer.absent;

  /// The chat is read, again after a failure. Nothing while it already is, or
  /// once it is there.
  void open() {
    if (_$disposed || _$value.phase != ChatOpeningPhase.failed) return;
    _wait();
    _set((phase: ChatOpeningPhase.opening, hasWaited: false));
  }

  /// The chat could not be read.
  void fail() {
    if (_$disposed) return;
    _$delay?.cancel();
    _$kept = null;
    _set((phase: ChatOpeningPhase.failed, hasWaited: false));
  }

  /// The chat is there: gives the press that waited for it, once.
  ChatOpeningPress? land() {
    if (_$disposed) return null;
    _$delay?.cancel();
    final kept = _$kept;
    _$kept = null;
    _set((phase: ChatOpeningPhase.opened, hasWaited: false));
    return kept;
  }

  /// What [press] comes to now; one that is to be remembered is.
  ChatOpeningAnswer press(ChatOpeningPress press) {
    if (_$disposed) return ChatOpeningAnswer.absent;
    final answer = policy.answerTo(press, _$value.phase);
    if (answer == ChatOpeningAnswer.remember) _$kept = press;
    return answer;
  }

  @override
  void addListener(VoidCallback listener) {
    if (_$disposed || _$listeners.contains(listener)) return;
    _$listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) => _$listeners.remove(listener);

  /// Stops telling anyone.
  void dispose() {
    _$disposed = true;
    _$delay?.cancel();
    _$listeners.clear();
  }

  void _wait() {
    _$delay?.cancel();
    _$delay = Timer(
      policy.delay,
      () => _set((phase: ChatOpeningPhase.opening, hasWaited: true)),
    );
  }

  void _set(ChatOpeningState next) {
    if (_$disposed || next == _$value) return;
    _$value = next;
    for (final listener in List.of(_$listeners, growable: false)) {
      listener();
    }
  }
}
