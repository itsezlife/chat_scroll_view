import 'dart:async';

import 'package:chat_ui/src/open/held_open_policy.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// One chat shown as a preview (a card over the chat list, opened by a held
/// press), from the moment it is built until it is expanded into the real
/// screen or closed. The preview's site makes it and puts it above the
/// chat with a [ChatPreviewScope]; the chat screen reads it there.
///
/// Its [value] is whether the chat is in preview: true from the start,
/// false once [expand]ed (for good). A chat screen in preview builds no
/// composer and no bottom fade, shows the preview header, takes no message
/// gesture (tap, long press, double tap, reply swipe, text selection),
/// raises no keyboard, pushes nothing but its info ([openInfo]), and marks
/// nothing read ([ChatReadGate]); its page-down, mention and reaction
/// buttons stay.
///
/// [ready] is the open's wait for the chat's first page: it completes when
/// the chat says its first frame is ready (`HeldOpenScope.ready`, the same
/// call a held route hears) or after [readyTimeout], whichever is first,
/// so the card never opens empty and never waits long.
final class ChatPreviewController extends ChangeNotifier
    implements ValueListenable<bool> {
  /// A preview; [onOpenInfo] is the site's way to the chat's info (it
  /// closes the preview first). The wait for [ready] starts now.
  ChatPreviewController({
    this.onOpenInfo,
    this.readyTimeout = HeldOpenPolicy.timeout,
  }) {
    _$timeout = Timer(readyTimeout, _settleReady);
  }

  /// Opens the chat's info from its preview header; null for none.
  final VoidCallback? onOpenInfo;

  /// The longest the open waits for the chat's first frame.
  final Duration readyTimeout;

  final Completer<void> _$ready = Completer<void>();
  Timer? _$timeout;
  bool _$previewing = true;
  bool _$disposed = false;

  /// Whether the chat is in preview.
  @override
  bool get value => _$previewing;

  /// Completes once the chat's first frame is ready, or after
  /// [readyTimeout].
  Future<void> get ready => _$ready.future;

  /// Whether [ready] completed.
  bool get isReady => _$ready.isCompleted;

  /// The chat says its first frame is ready; a second call, or one after
  /// the timeout, changes nothing.
  void markReady() => _settleReady();

  void _settleReady() {
    _$timeout?.cancel();
    _$timeout = null;
    if (!_$ready.isCompleted) _$ready.complete();
  }

  /// The preview became the real chat screen: [value] is false from now
  /// on. Idempotent.
  void expand() {
    if (_$disposed || !_$previewing) return;
    _$previewing = false;
    _settleReady();
    notifyListeners();
  }

  /// The preview header's avatar was tapped: the chat's info, if the site
  /// gives one.
  void openInfo() {
    if (_$disposed || !_$previewing) return;
    onOpenInfo?.call();
  }

  @override
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _settleReady();
    super.dispose();
  }
}

/// Puts a [ChatPreviewController] above a chat screen. Outside one, a chat
/// is not in preview: every screen works unchanged.
final class ChatPreviewScope extends InheritedNotifier<ChatPreviewController> {
  /// The preview [controller] above [child].
  const ChatPreviewScope({
    required ChatPreviewController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);

  /// The preview above [context], or null; [context] rebuilds when it
  /// expands.
  static ChatPreviewController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ChatPreviewScope>()?.notifier;

  /// Whether the chat around [context] is in preview; false outside one.
  /// [context] rebuilds when it expands.
  static bool previewingOf(BuildContext context) =>
      maybeOf(context)?.value ?? false;

  /// The chat around [context] says its first frame is ready; no change
  /// outside a preview. Called by `HeldOpenScope.ready`, so a chat screen
  /// makes one call for either kind of open.
  static void ready(BuildContext context) => context
      .getInheritedWidgetOfExactType<ChatPreviewScope>()
      ?.notifier
      ?.markReady();
}
