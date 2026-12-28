import 'dart:async';

import 'package:chat_ui/src/open/chat_opening_policy.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeWidthClass;
import 'package:content_model/content_model.dart' show ChatKind;
import 'package:flutter/foundation.dart';

/// Where the open of a chat stands: its phase, whether it has run past the
/// policy's delay, and whether a message was sent meanwhile.
typedef ChatOpeningState = ({
  ChatOpeningPhase phase,
  bool hasWaited,
  bool hasSent,
});

/// A chat's page before the chat is there, with no widget: what stands for
/// the messages, and which of its controls are there.
///
/// The host tells it how the open goes ([open], [fail], [land]) and that a
/// message was sent before the chat was there ([send]).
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
    hasSent: false,
  );
  final List<VoidCallback> _$listeners = [];
  Timer? _$delay;
  bool _$disposed = false;

  @override
  ChatOpeningState get value => _$value;

  /// What stands where the messages go, in a window of [width].
  ChatOpeningForm formIn(ChromeWidthClass width) => policy.formOf(
    _$value.phase,
    kind: kind,
    hasWaited: _$value.hasWaited,
    hasSent: _$value.hasSent,
    width: width,
  );

  /// Whether the messages sent meanwhile show before the chat is there.
  bool get showsSent => policy.sent != ChatOpeningSent.withChat;

  /// Whether the page has the control of [press] now.
  bool has(ChatOpeningPress press) => policy.has(press, _$value.phase);

  /// The chat is read, again after a failure. Nothing while it already is, or
  /// once it is there.
  void open() {
    if (_$disposed || _$value.phase != ChatOpeningPhase.failed) return;
    _wait();
    _go(ChatOpeningPhase.opening);
  }

  /// A message was sent while the chat opens. Nothing once it is there.
  void send() {
    if (_$value.phase == ChatOpeningPhase.opened) return;
    _set((phase: _$value.phase, hasWaited: _$value.hasWaited, hasSent: true));
  }

  /// The chat could not be read.
  void fail() {
    if (_$disposed) return;
    _$delay?.cancel();
    _go(ChatOpeningPhase.failed);
  }

  /// The chat is there.
  void land() {
    if (_$disposed) return;
    _$delay?.cancel();
    _go(ChatOpeningPhase.opened);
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
      () => _go(ChatOpeningPhase.opening, hasWaited: true),
    );
  }

  void _go(ChatOpeningPhase phase, {bool hasWaited = false}) =>
      _set((phase: phase, hasWaited: hasWaited, hasSent: _$value.hasSent));

  void _set(ChatOpeningState next) {
    if (_$disposed || next == _$value) return;
    _$value = next;
    for (final listener in List.of(_$listeners, growable: false)) {
      listener();
    }
  }
}
