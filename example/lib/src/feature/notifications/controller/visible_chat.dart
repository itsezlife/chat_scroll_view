import 'package:content_model/content_model.dart' show CachedChatId;
import 'package:listen/listen.dart' as listen;

/// The chat open and being read now (its read gate open: the app shown,
/// its route current, not a preview), or null: the one chat no notice is
/// shown for. A chat screen reports itself as its gate opens and closes.
final class VisibleChat {
  final listen.ValueNotifier<CachedChatId?> _$chat = listen.ValueNotifier(null);

  bool Function()? _$isAtEnd;

  /// The chat being read, or null.
  listen.ValueListenable<CachedChatId?> get value => _$chat;

  /// [chat] is being read now. [isAtEnd] tells whether it shows its newest
  /// message, asked as one arrives; without it every one is seen.
  void shown(CachedChatId chat, {bool Function()? isAtEnd}) {
    _$isAtEnd = isAtEnd;
    _$chat.value = chat;
  }

  /// Whether a message arriving in [chat] is read as it arrives.
  bool readsOnArrival(CachedChatId chat) =>
      _$chat.value == chat && (_$isAtEnd?.call() ?? true);

  /// [chat] is no longer read; another chat that took its place stays.
  void hidden(CachedChatId chat) {
    if (_$chat.value == chat) _$chat.value = null;
  }

  /// Frees the value.
  void dispose() => _$chat.dispose();
}
